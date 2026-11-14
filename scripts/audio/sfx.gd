## Sfx – procedural audio autoload for HICKS!  (Autoload name: `Sfx`)
##
## Everything is synthesized in code at startup (AudioStreamWAV, 16-bit PCM, 22050 Hz).
## No external assets. Safe with the headless/Dummy audio driver.
##
## Public API
##   Sfx.play(sfx_name: String, pos = null, player_id: int = -1) -> void
##       sfx_name: "hicks", "shot", "hit", "chili", "water", "burp",
##                 "explode", "enemy_die", "boss"   (unknown names -> push_warning, ignored)
##       pos:      Vector2 (global position) or Node2D -> positional AudioStreamPlayer2D
##                 (if a Node with a `pid` property is passed, it is used as player_id);
##                 null -> non-positional AudioStreamPlayer.
##       player_id: 0..3 picks that player's hiccup voice / pitch (used by "hicks",
##                 also slightly pitches "shot" and "burp"); -1 = random/neutral.
##   Sfx.play_hicks(player_id: int = 0, pos = null) -> void   # shorthand for play("hicks", pos, player_id)
##   Sfx.music(on: bool) -> void       # silly seamless chiptune loop on/off
##   Sfx.stop_all() -> void            # stop all SFX (not music)
##   Sfx.sfx_volume_db: float          # global SFX offset (default 0)
##   Sfx.music_volume_db: float        # music volume (default -8)
##   Sfx.HICKS_PITCH: Array[float]     # per-player pitch multipliers
##
## Buses: uses "SFX"/"Music" buses if they exist, otherwise "Master". Never creates buses.
extends Node

const Synth = preload("res://scripts/audio/synth.gd")

const NAMES := ["hicks", "shot", "hit", "chili", "water", "burp", "explode", "enemy_die", "boss"]
const HICKS_PITCH := [1.0, 1.3, 0.78, 1.6]
const POOL_SIZE := 14
const MAX_SAME_PER_FRAME := 3

## Per-sound base volume in dB.
const GAIN_DB := {
	"hicks": -2.0, "shot": -9.0, "hit": -6.0, "chili": -5.0, "water": -5.0,
	"burp": -2.0, "explode": -3.0, "enemy_die": -6.0, "boss": -1.0,
}

var sfx_volume_db := 0.0
var music_volume_db := -8.0:
	set(v):
		music_volume_db = v
		if _music_player:
			_music_player.volume_db = v

var _bank := {}            # name -> Array[AudioStreamWAV]
var _hicks_bank := []      # player index -> Array[AudioStreamWAV]
var _pool: Array[AudioStreamPlayer] = []
var _pool2d: Array[AudioStreamPlayer2D] = []
var _pool_i := 0
var _pool2d_i := 0
var _rng := RandomNumberGenerator.new()
var _frame_counts := {}
var _frame := -1

var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV
var _music_thread: Thread
var _music_wanted := false
var _sfx_bus := &"Master"
var _music_bus := &"Master"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if AudioServer.get_bus_index("SFX") != -1:
		_sfx_bus = &"SFX"
	if AudioServer.get_bus_index("Music") != -1:
		_music_bus = &"Music"
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = _sfx_bus
		add_child(p)
		_pool.append(p)
		var p2 := AudioStreamPlayer2D.new()
		p2.bus = _sfx_bus
		p2.max_distance = 2200.0
		p2.attenuation = 0.8
		add_child(p2)
		_pool2d.append(p2)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = _music_bus
	_music_player.volume_db = music_volume_db
	add_child(_music_player)
	_build_bank()
	# Music is the expensive one: render it on a worker thread.
	_music_thread = Thread.new()
	_music_thread.start(_render_music_pcm)
	set_process(true)


func _process(_delta: float) -> void:
	if _music_thread and not _music_thread.is_alive():
		var pcm: PackedByteArray = _music_thread.wait_to_finish()
		_music_thread = null
		_music_stream = Synth.pcm_to_wav(pcm, true)
		if _music_wanted:
			_start_music()
	if _music_thread == null:
		set_process(false)


func _exit_tree() -> void:
	if _music_thread:
		_music_thread.wait_to_finish()
		_music_thread = null
	# stop + detach streams so no playback objects leak at quit
	for p in _pool:
		p.stop()
		p.stream = null
	for p in _pool2d:
		p.stop()
		p.stream = null
	if _music_player:
		_music_player.stop()
		_music_player.stream = null


# ---------------------------------------------------------------- public API

func play(sfx_name: String, pos = null, player_id: int = -1) -> void:
	var key := sfx_name.to_lower()
	if player_id < 0 and pos is Node and is_instance_valid(pos) and "pid" in pos:
		player_id = int(pos.get("pid"))
	var stream: AudioStreamWAV
	var pitch := 1.0
	if key == "hicks" or key == "hick" or key == "hiccup":
		key = "hicks"
		var bank_i := _rng.randi() % _hicks_bank.size() if player_id < 0 else player_id % _hicks_bank.size()
		var variants: Array = _hicks_bank[bank_i]
		stream = variants[_rng.randi() % variants.size()]
		pitch = _rng.randf_range(0.94, 1.07)
		if player_id >= _hicks_bank.size():
			pitch *= 1.0 + 0.11 * float(player_id / _hicks_bank.size())
	elif _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rng.randi() % arr.size()]
		pitch = _rng.randf_range(0.95, 1.05)
		if player_id >= 0 and (key == "shot" or key == "burp"):
			pitch *= lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.35)
	else:
		push_warning("Sfx: unknown sound '%s'" % sfx_name)
		return
	if not _rate_ok(key):
		return
	var vol: float = GAIN_DB.get(key, 0.0) + sfx_volume_db
	var p2: Variant = null
	if pos is Vector2:
		p2 = pos
	elif pos is Node2D and is_instance_valid(pos):
		p2 = (pos as Node2D).global_position
	if p2 != null:
		var pl := _next_2d()
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.global_position = p2
		pl.play()
	else:
		var pl := _next()
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.play()


func play_hicks(player_id: int = 0, pos = null) -> void:
	play("hicks", pos, player_id)


func music(on: bool) -> void:
	_music_wanted = on
	if not on:
		if _music_player:
			_music_player.stop()
		return
	if _music_stream:
		_start_music()
	# else: starts automatically once the render thread is done.


func stop_all() -> void:
	for p in _pool:
		p.stop()
	for p in _pool2d:
		p.stop()


# ---------------------------------------------------------------- internals

func _start_music() -> void:
	if _music_player.playing and _music_player.stream == _music_stream:
		return
	_music_player.stream = _music_stream
	_music_player.volume_db = music_volume_db
	_music_player.play()


func _rate_ok(key: String) -> bool:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_frame_counts.clear()
	var c: int = _frame_counts.get(key, 0)
	if c >= MAX_SAME_PER_FRAME:
		return false
	_frame_counts[key] = c + 1
	return true


func _next() -> AudioStreamPlayer:
	for i in _pool.size():
		var idx := (_pool_i + i) % _pool.size()
		if not _pool[idx].playing:
			_pool_i = (idx + 1) % _pool.size()
			return _pool[idx]
	var p := _pool[_pool_i]   # steal oldest-ish
	_pool_i = (_pool_i + 1) % _pool.size()
	return p


func _next_2d() -> AudioStreamPlayer2D:
	for i in _pool2d.size():
		var idx := (_pool2d_i + i) % _pool2d.size()
		if not _pool2d[idx].playing:
			_pool2d_i = (idx + 1) % _pool2d.size()
			return _pool2d[idx]
	var p := _pool2d[_pool2d_i]
	_pool2d_i = (_pool2d_i + 1) % _pool2d.size()
	return p


func _build_bank() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	_hicks_bank.clear()
	for p in HICKS_PITCH.size():
		var arr := []
		for v in 5:
			arr.append(Synth.to_wav(_gen_hicks(rng, HICKS_PITCH[p], p, v)))
		_hicks_bank.append(arr)
	_bank.clear()
	for key in NAMES:
		if key == "hicks":
			continue
		var arr := []
		for v in 3:
			var b: PackedFloat32Array = call("_gen_" + key, rng, v)
			arr.append(Synth.to_wav(Synth.fade_tail(Synth.normalize(b))))
		_bank[key] = arr


# ---------------------------------------------------------------- generators

## Hiccup: glottal click, voiced "ick/hup" with formants and upward pitch glide,
## abrupt glottal stop, tiny "k" click. Sometimes a double "hic-hic".
func _gen_hicks(rng: RandomNumberGenerator, mul: float, player: int, variant: int) -> PackedFloat32Array:
	var dur := rng.randf_range(0.15, 0.24)
	var double := variant == 4 or rng.randf() < 0.15
	var total := dur * (2.1 if double else 1.0) + 0.05
	var out := Synth.buf(total)
	var one := _hicks_once(rng, mul, player, dur)
	Synth.mix_into(out, one, 0)
	if double:
		var two := _hicks_once(rng, mul * 1.12, player, dur * 0.8)
		Synth.mix_into(out, two, int(dur * 1.15 * Synth.RATE), 0.8)
	return Synth.fade_tail(Synth.normalize(out, 0.92), 0.005)


func _hicks_once(rng: RandomNumberGenerator, mul: float, player: int, dur: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0 := rng.randf_range(170.0, 250.0) * mul
	var glide := rng.randf_range(0.5, 1.3)          # how far the pitch shoots up
	var vib_rate := rng.randf_range(18.0, 35.0)
	var vib_depth := rng.randf_range(0.0, 0.06)
	var stop_at := rng.randf_range(0.7, 0.88)       # glottal stop position
	var duty := rng.randf_range(0.15, 0.4)
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f := f0 * (1.0 + glide * pow(k, 0.55)) * (1.0 + vib_depth * sin(TAU * vib_rate * t))
		ph = fmod(ph + f / R, 1.0)
		var s := Synth.osc(3, ph) * 0.6 + Synth.osc(1, ph, duty) * 0.4
		var e := minf(t / 0.006, 1.0)
		if k > stop_at:
			e *= maxf(0.0, 1.0 - (k - stop_at) / 0.04 * dur)  # abrupt choke
			e *= maxf(0.0, 1.0 - (t - stop_at * dur) / 0.006)
		else:
			e *= 1.0 - 0.35 * k
		src[i] = s * e
	# vowel flavour per player + random: "ick", "hup", "eek", "uk"
	var vowels := [[300.0, 2300.0], [550.0, 1000.0], [270.0, 2700.0], [380.0, 900.0]]
	var vw: Array = vowels[(player + rng.randi() % 2) % vowels.size()]
	var f1: float = vw[0] * rng.randf_range(0.85, 1.2) * sqrt(mul)
	var f2: float = vw[1] * rng.randf_range(0.85, 1.15) * sqrt(mul)
	var a := Synth.resonate(src, f1, f1 * 1.4, 90.0)
	var b := Synth.resonate(src, f2, f2 * 1.15, 160.0)
	var out := PackedFloat32Array()
	out.resize(n + int(0.03 * R))
	for i in n:
		out[i] = a[i] * 1.0 + b[i] * 0.7 + src[i] * 0.04
	# normalise voiced part before adding clicks so click level is predictable
	Synth.normalize(out, 0.8)
	# glottal onset click
	for i in int(0.004 * R):
		out[i] += rng.randf_range(-1.0, 1.0) * exp(-float(i) / (0.0012 * R)) * 0.7
	out[0] += 0.6
	# little "k" click right after the stop
	var kpos := int(stop_at * dur * R + 0.004 * R)
	var lp := 0.0
	for i in int(0.012 * R):
		if kpos + i < out.size():
			var w := rng.randf_range(-1.0, 1.0)
			lp += (w - lp) * 0.3
			out[kpos + i] += (w - lp) * exp(-float(i) / (0.003 * R)) * 0.45
	return out


func _gen_shot(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var f0 := rng.randf_range(1100.0, 1600.0)
	var f1 := rng.randf_range(180.0, 320.0)
	var b := Synth.sweep(0.14, f0, f1, 1, 0.002, 0.05, [0.5, 0.25, 0.125][v % 3])
	Synth.mix_into(b, Synth.noise(0.04, 0.001, 0.01, 0.8, rng), 0, 0.5)
	return b


func _gen_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.noise(0.13, 0.001, 0.035, rng.randf_range(0.3, 0.6), rng)
	Synth.mix_into(b, Synth.sweep(0.12, rng.randf_range(220.0, 300.0), 60.0, 0, 0.001, 0.04), 0, 0.9)
	return b


## Chili: sizzle + crackles + rising "whee" whistle.
func _gen_chili(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var dur := 0.5
	var b := Synth.noise(dur, 0.02, 0.25, 0.9, rng)
	for i in b.size():
		b[i] *= 0.35
	for c in 14:
		var at := rng.randi_range(0, b.size() - 400)
		for j in 120:
			b[at + j] += rng.randf_range(-1.0, 1.0) * exp(-j / 25.0) * 0.8
	Synth.mix_into(b, Synth.sweep(0.35, rng.randf_range(500.0, 700.0), rng.randf_range(1500.0, 2100.0), 2, 0.02, 0.2), int(0.05 * Synth.RATE), 0.6)
	return b


## Water: a few bubbly bloops (sine with fast upward glide) + gulp.
func _gen_water(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.42)
	var at := 0
	for k in rng.randi_range(3, 4):
		var f := rng.randf_range(350.0, 700.0)
		var bub := Synth.sweep(rng.randf_range(0.06, 0.1), f, f * rng.randf_range(1.8, 2.6), 0, 0.003, 0.035)
		Synth.mix_into(b, bub, at, rng.randf_range(0.6, 1.0))
		at += int(rng.randf_range(0.06, 0.1) * Synth.RATE)
	return b


## Burp: low buzzy voiced sound with jittery pitch, formant, and wobble.
func _gen_burp(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.45, 0.7)
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0 := rng.randf_range(70.0, 100.0)
	var ph := 0.0
	var jit := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.02
		var f := f0 * (1.0 + 0.25 * sin(PI * k) - 0.3 * k) * (1.0 + jit * 0.25)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.03, 1.0) * (1.0 - k) * (0.75 + 0.25 * sin(TAU * 11.0 * t))
		src[i] = (Synth.osc(3, ph) * 0.7 + Synth.osc(1, ph, 0.3) * 0.3) * e
	var a := Synth.resonate(src, 500.0, 350.0, 120.0)
	var c := Synth.resonate(src, 1100.0, 800.0, 200.0)
	for i in n:
		src[i] = a[i] + c[i] * 0.5 + src[i] * 0.05
	return src


func _gen_explode(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.noise(1.0, 0.003, 0.28, rng.randf_range(0.08, 0.15), rng)
	Synth.mix_into(b, Synth.noise(0.25, 0.001, 0.06, 0.7, rng), 0, 0.4)
	Synth.mix_into(b, Synth.sweep(0.6, rng.randf_range(110.0, 150.0), 30.0, 0, 0.002, 0.2), 0, 1.2)
	return b


## Enemy death: comic descending "wah-wah-waaah" square arpeggio.
func _gen_enemy_die(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.42)
	var base := rng.randf_range(600.0, 900.0)
	var steps := [1.0, 0.84, 0.67, 0.5]
	for i in steps.size():
		var f: float = base * steps[i]
		var seg := Synth.sweep(0.1 if i < 3 else 0.15, f, f * 0.9, 1, 0.002, 0.06, 0.25)
		Synth.mix_into(b, seg, int(i * 0.075 * Synth.RATE), 0.8)
	Synth.mix_into(b, Synth.noise(0.05, 0.001, 0.015, 0.6, rng), 0, 0.4)
	return b


## Boss: big detuned growl/roar with pitch drop + noise.
func _gen_boss(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.3
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var f0 := rng.randf_range(65.0, 90.0)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f := f0 * (1.4 - 0.7 * k) * (1.0 + 0.04 * sin(TAU * 7.0 * t))
		p1 = fmod(p1 + f / R, 1.0)
		p2 = fmod(p2 + f * 1.013 / R, 1.0)
		p3 = fmod(p3 + f * 0.497 / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
		var e := minf(t / 0.08, 1.0) * pow(1.0 - k, 1.5)
		b[i] = (Synth.osc(3, p1) + Synth.osc(3, p2) + Synth.osc(1, p3) * 0.8 + lp * 0.8) * e
	return Synth.resonate(b, 700.0, 400.0, 300.0)


# ---------------------------------------------------------------- music

## Renders the chiptune loop to PCM16 bytes (runs on a worker thread; no Resources here).
## 8 bars of 16 steps, 2400 samples per step (~138 BPM) => exact sample-length loop.
func _render_music_pcm() -> PackedByteArray:
	var R := Synth.RATE
	var STEP := 2400
	var STEPS := 128
	var out := PackedFloat32Array()
	out.resize(STEP * STEPS)
	out.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# chords: C Am F G C Am F G
	var roots := [36, 33, 41, 43, 36, 33, 41, 43]
	var lead := [
		[72, 76, 79, 76, 84, 0, 79, 0],
		[81, 79, 76, 72, 74, 76, 72, 0],
		[77, 81, 84, 81, 77, 0, 76, 77],
		[79, 0, 79, 81, 83, 81, 79, 74],
		[72, 72, 79, 79, 81, 81, 79, 0],
		[77, 77, 76, 76, 74, 74, 72, 0],
		[77, 81, 84, 89, 88, 84, 81, 77],
		[79, 83, 86, 83, 79, 0, 67, 71],
	]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		# lead (square, 8ths) – every note starts with a tiny "hic" pitch blip
		for e in 8:
			var note: int = lead[bar][e]
			if note > 0:
				var duty := 0.25 if bar < 4 else 0.125
				var tone := _chip_note(Synth.midi_hz(note), STEP * 2 - 200, 1, duty, true)
				Synth.mix_into(out, tone, bar_off + e * 2 * STEP, 0.22)
		# bass (triangle, 8ths, octave bounce)
		for e in 8:
			var bn: int = roots[bar] + (12 if e % 2 == 1 else 0)
			var bt := _chip_note(Synth.midi_hz(bn), STEP * 2 - 300, 2, 0.5, false)
			Synth.mix_into(out, bt, bar_off + e * 2 * STEP, 0.38)
		# drums
		for s in 16:
			var at: int = bar_off + s * STEP
			if s == 0 or s == 8 or (s == 10 and bar % 2 == 1):
				Synth.mix_into(out, _kick(), at, 0.6)
			if s == 4 or s == 12 or (bar == 7 and s >= 13):
				Synth.mix_into(out, _snare(rng), at, 0.3)
			if s % 2 == 0:
				Synth.mix_into(out, _hat(rng, 0.012), at, 0.12)
			elif s % 4 == 3:
				Synth.mix_into(out, _hat(rng, 0.03), at, 0.08)
		# hiccup gag in the music at the end of bars 4 and 8
		if bar == 3 or bar == 7:
			var hic := Synth.sweep(0.07, 500.0, 1300.0, 1, 0.002, 0.03, 0.3)
			Synth.mix_into(out, hic, bar_off + 14 * STEP, 0.25)
	# gentle soft clip
	for i in out.size():
		out[i] = tanh(out[i] * 1.1) * 0.9
	return Synth.to_pcm16(out)


func _chip_note(freq: float, samples: int, wave: int, duty: float, hic: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var f := freq
		if hic and t < 0.018:
			f = freq * 2.0          # the "hic" blip
		f *= 1.0 + 0.006 * sin(TAU * 6.0 * t)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.003, 1.0) * (1.0 - 0.5 * float(i) / samples)
		var rel := samples - i
		if rel < 200:
			e *= float(rel) / 200.0
		b[i] = Synth.osc(wave, ph, duty) * e
	return b


func _kick() -> PackedFloat32Array:
	return Synth.sweep(0.12, 160.0, 45.0, 0, 0.001, 0.05)


func _snare(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.noise(0.1, 0.001, 0.035, 0.7, rng)
	Synth.mix_into(b, Synth.sweep(0.05, 260.0, 180.0, 2, 0.001, 0.02), 0, 0.5)
	return b


func _hat(rng: RandomNumberGenerator, decay: float) -> PackedFloat32Array:
	var b := Synth.noise(decay * 4.0, 0.0005, decay, 1.0, rng)
	var prev := 0.0
	for i in b.size():   # crude highpass
		var x := b[i]
		b[i] = x - prev
		prev = x
	return b
