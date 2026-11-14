## SfxGen – deterministic procedural generators for every HICKS! sound.
## Used by bake_audio.gd (writes res://audio/*.wav) and by sfx.gd as runtime fallback.
## Each variant key ("shot_v1", "hicks_p2_v3", ...) is seeded by hash(key), so baking
## and fallback synthesis produce identical audio.
extends RefCounted

const Synth = preload("res://scripts/audio/synth.gd")

const NAMES := ["hicks", "shot", "hit", "chili", "water", "burp", "explode", "enemy_die", "boss"]
const HICKS_PITCH := [1.0, 1.3, 0.78, 1.6]
const HICKS_PLAYERS := 4
const HICKS_VARIANTS := 5
const SFX_VARIANTS := 3
## Music loop: 8 bars x 16 steps x 2400 samples @ 22050 Hz (exact sample-length loop).
const MUSIC_STEP := 2400
const MUSIC_STEPS := 128


## All variant keys of non-hiccup sounds, grouped: {"shot": ["shot_v0", ...], ...}
static func sfx_keys() -> Dictionary:
	var d := {}
	for n in NAMES:
		if n == "hicks":
			continue
		var arr := []
		for v in SFX_VARIANTS:
			arr.append("%s_v%d" % [n, v])
		d[n] = arr
	return d


## Hiccup keys per player: [["hicks_p0_v0", ...], ...]
static func hicks_keys() -> Array:
	var out := []
	for p in HICKS_PLAYERS:
		var arr := []
		for v in HICKS_VARIANTS:
			arr.append("hicks_p%d_v%d" % [p, v])
		out.append(arr)
	return out


## Generate the float buffer for a variant key (e.g. "boss_v2", "hicks_p1_v4").
func make(key: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	if key.begins_with("hicks_p"):
		var parts := key.split("_")   # hicks, pN, vM
		var p := int(parts[1].substr(1))
		var v := int(parts[2].substr(1))
		return _gen_hicks(rng, HICKS_PITCH[p % HICKS_PITCH.size()], p, v)
	var cut := key.rfind("_v")
	var sname := key.substr(0, cut)
	var vv := int(key.substr(cut + 2))
	if not has_method("_gen_" + sname):
		push_warning("SfxGen: no generator for '%s'" % key)
		return Synth.buf(0.05)
	var b: PackedFloat32Array = call("_gen_" + sname, rng, vv)
	return Synth.fade_tail(Synth.normalize(b))


func make_wav(key: String) -> AudioStreamWAV:
	return Synth.to_wav(make(key))


## Music loop as looping AudioStreamWAV (call from main thread).
func make_music_wav() -> AudioStreamWAV:
	return Synth.pcm_to_wav(render_music_pcm(), true)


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
func render_music_pcm() -> PackedByteArray:
	var R := Synth.RATE
	var STEP := MUSIC_STEP
	var STEPS := MUSIC_STEPS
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
