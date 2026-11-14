## Sfx – audio autoload for HICKS!  (Autoload name: `Sfx`)
##
## Sounds are baked by Godot from code (scripts/audio/bake_audio.gd -> res://audio/**.wav,
## list in scripts/audio/audio_manifest.gd). If a baked file is missing, that variant is
## synthesized at runtime via sfx_gen.gd (identical audio). Works with the Dummy driver.
##
## Public API
##   Sfx.play(sfx_name: String, pos = null, player_id: int = -1) -> void
##       sfx_name: "hicks", "shot", "hit", "chili", "water", "burp", "explode", "enemy_die",
##                 "boss", "igel_fart", "igel_roll", "frog_yawn", "frog_suck", "frog_snap",
##                 "combo", "life_lost"  (aliases: "hick", "hiccup"; unknown -> push_warning)
##       pos:      Vector3 or Node3D -> positional AudioStreamPlayer3D (pooled)   [default for 3D]
##                 null / Vector2 / Node2D / anything else -> global AudioStreamPlayer (pooled)
##                 If pos is a Node with a `pid` property and player_id == -1, pid is used.
##       player_id: 0..3 = that player's hiccup voice; also nudges "shot"/"burp" pitch.
##                 -1 = random voice. >= 4 wraps with extra pitch.
##                 For "combo" this is the combo LEVEL (1 = lowest ping, rises per level).
##   Sfx.play_hicks(player_id: int = 0, pos = null) -> void   # = play("hicks", pos, player_id)
##   Sfx.play_combo(level: int, pos = null) -> void           # = play("combo", pos, level)
##   Sfx.set_heat(player_id: int, heat: float) -> void        # 0..1, raises that player's hiccup pitch
##       Hiccups: player base pitch, random +-11 %, ~10 % squeaky/deep outliers,
##       never the same variant twice in a row per player.
##   play("boss_stinger", null, phase)  # phase 1..4 stinger (ducks the music briefly)
##   Sfx.stop_all() -> void            # stop all SFX (not music)
##
## Music (global, seamless loops; tracks: "title", "fight", "boss")
##   Sfx.music(on: bool, track: String = "") -> void
##       music(true)  -> resumes the last track, or "title" if none was played yet
##                       (backwards compatible with the old single loop)
##       music(true, "fight") == music_track("fight");  music(false) stops.
##   Sfx.music_track(track: String) -> void   # "title" | "fight" | "boss" (uses current boss phase)
##       Switching while music plays happens on the next bar line (no tempo glitch).
##   Sfx.music_boss_phase(phase: int, stinger: bool = true) -> void
##       1..4, each phase is a faster baked loop; if the boss loop is playing it switches on
##       the next bar, keeping the bar position. On an actual phase change a stinger plays
##       (unless stinger == false) and the music ducks briefly. Leaving "boss" resets the phase.
##   Sfx.music_wave(wave: int) -> void
##       Fight intensity by wave: stems fade in over ~1.5 s (W1 base, W2 +lead, W3 +extra,
##       W4+ +hiccup-gag layer, W6+ slightly louder). Stems play sample-locked in one
##       AudioStreamSynchronized. If neither fight nor boss is playing, starts "fight".
##   Sfx.current_track() -> String
##
## Buses (created at runtime if missing; both send to Master): "SFX", "Music".
##   Sfx.set_bus_volume(bus: String, linear: float) -> void   # 0..1, 0 = mute
##   Sfx.get_bus_volume(bus: String) -> float                 # 0..1 (0 if muted)
##   Sfx.sfx_volume_db / Sfx.music_volume_db : float          # extra per-player offsets
##   Layout reference: res://audio/default_bus_layout.tres (project.godot not changed).
##
## 3D tuning (split-screen with up to 4 listeners -> gentle falloff), see @export vars below.
extends Node

const SfxGen = preload("res://scripts/audio/sfx_gen.gd")
const Manifest = preload("res://scripts/audio/audio_manifest.gd")

const NAMES := SfxGen.NAMES
const HICKS_PITCH := SfxGen.HICKS_PITCH
const POOL_SIZE := 14
const POOL_3D_SIZE := 20
const MAX_SAME_PER_FRAME := 3

## Per-sound base volume in dB.
const GAIN_DB := {
	"hicks": -2.0, "shot": -9.0, "hit": -6.0, "chili": -5.0, "water": -5.0,
	"burp": -2.0, "explode": -3.0, "enemy_die": -6.0, "boss": -1.0,
	"igel_fart": -3.0, "igel_roll": -8.0, "frog_yawn": -3.0, "frog_suck": -5.0,
	"frog_snap": -4.0, "combo": -7.0, "life_lost": -2.0,
}
const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
const TRACKS := ["title", "fight", "boss"]
const HICKS_RAND := 0.11          # +- random pitch per hiccup
const HICKS_OUTLIER_CHANCE := 0.1 # chance of a very high / very low hiccup
const HICKS_HEAT_PITCH := 0.15    # pitch raise at heat 1.0
const STEM_OFF_DB := -60.0
const WAVE_FADE := 1.5            # seconds for stem fades
const DUCK_DB := -10.0

# --- 3D positional settings (applied to the AudioStreamPlayer3D pool in _ready) ---
## Inverse-distance falloff: gentle, never fully silent before max_distance.
@export var attenuation_model := AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
## Distance (m) at which volume starts dropping; large so all split-screen listeners hear it.
@export var unit_size := 18.0
## Beyond this distance (m) the sound is inaudible.
@export var max_distance := 100.0
## 0 = mono-ish, 1 = full panning. Reduced because several cameras share one output.
@export var panning_strength := 0.5
## Extra dB headroom for 3D sounds.
@export var max_db := 3.0

var sfx_volume_db := 0.0
var music_volume_db := -8.0
var _duck_db := 0.0            # tweened by stingers
var _wave_boost_db := 0.0
var _wave := 1
var _fight_sync: AudioStreamSynchronized
var _stem_tweens := {}
var _duck_tween: Tween
var _last_hick := {}           # bank index -> last variant index
var _heat := {}                # player id -> 0..1

var _bank := {}            # name -> Array[AudioStream]
var _hicks_bank := []      # player index -> Array[AudioStream]
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool_i := 0
var _pool3d_i := 0
var _rng := RandomNumberGenerator.new()
var _frame_counts := {}
var _frame := -1
var _gen: SfxGen
var _baked_count := 0
var _synth_count := 0

var _music_player: AudioStreamPlayer
var _music := {}             # baked track key ("title", "boss_p2", ...) -> AudioStreamWAV
var _music_on := false
var _cur_key := ""           # key currently assigned to the player
var _want_key := ""          # key that should be playing
var _last_track := ""        # "title" | "fight" | "boss" (for music(true))
var _boss_phase := 1
var _switch_bar := -1        # bar index (0..7) at which to switch, -1 = immediately
var _switch_deadline := 0.0
var _last_pos := 0.0
var _render_queue: Array[String] = []
var _music_thread: Thread
var _thread_key := ""
var _sfx_bus := &"Master"
var _music_bus := &"Master"


func _enter_tree() -> void:
	_sfx_bus = _ensure_bus(SFX_BUS)
	_music_bus = _ensure_bus(MUSIC_BUS)


func _ensure_bus(bus: StringName) -> StringName:
	if AudioServer.get_bus_index(bus) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, &"Master")
	return bus if AudioServer.get_bus_index(bus) != -1 else &"Master"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if AudioServer.get_bus_index(_sfx_bus) == -1:
		_enter_tree()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = _sfx_bus
		add_child(p)
		_pool.append(p)
	for i in POOL_3D_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = _sfx_bus
		p3.attenuation_model = attenuation_model
		p3.unit_size = unit_size
		p3.max_distance = max_distance
		p3.panning_strength = panning_strength
		p3.max_db = max_db
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p3)
		_pool3d.append(p3)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = _music_bus
	_music_player.volume_db = music_volume_db
	add_child(_music_player)
	_load_bank()
	_load_music()


func _process(_delta: float) -> void:
	# fallback renders (only when baked files are missing)
	if _music_thread and not _music_thread.is_alive():
		var pcm: PackedByteArray = _music_thread.wait_to_finish()
		_music_thread = null
		_music[_thread_key] = SfxGen.Synth.pcm_to_wav(pcm, true)
		_try_build_fight_sync()
	if _music_thread == null and not _render_queue.is_empty():
		_thread_key = _render_queue.pop_front()
		var gen := _get_gen()
		if gen == null:
			_render_queue.clear()
		else:
			var t := Thread.new()
			if t.start(gen.render_music_pcm.bind(_thread_key)) == OK:
				_music_thread = t
	_update_music()
	if _music_player:
		_music_player.volume_db = music_volume_db + _wave_boost_db + _duck_db


func _exit_tree() -> void:
	if _music_thread:
		_music_thread.wait_to_finish()
		_music_thread = null
	for p in _pool:
		p.stop()
		p.stream = null
	for p in _pool3d:
		p.stop()
		p.stream = null
	if _music_player:
		_music_player.stop()
		_music_player.stream = null


# ---------------------------------------------------------------- public API

func play(sfx_name: String, pos = null, player_id: int = -1) -> void:
	var key := sfx_name.to_lower()
	if player_id < 0 and pos is Node and is_instance_valid(pos) and "pid" in pos:
		var pv = pos.get("pid")
		if pv is int:
			player_id = pv
	var stream: AudioStream
	var pitch := 1.0
	if key == "hicks" or key == "hick" or key == "hiccup":
		key = "hicks"
		if _hicks_bank.is_empty():
			return
		var bank_i := _rng.randi() % _hicks_bank.size() if player_id < 0 else player_id % _hicks_bank.size()
		var variants: Array = _hicks_bank[bank_i]
		var vi := _rng.randi() % variants.size()
		if variants.size() > 1 and vi == _last_hick.get(bank_i, -1):
			vi = (vi + 1 + _rng.randi() % (variants.size() - 1)) % variants.size()
		_last_hick[bank_i] = vi
		stream = variants[vi]
		pitch = 1.0 + _rng.randf_range(-HICKS_RAND, HICKS_RAND)
		if _rng.randf() < HICKS_OUTLIER_CHANCE:
			pitch *= _rng.randf_range(1.45, 1.8) if _rng.randf() < 0.6 else _rng.randf_range(0.6, 0.72)
		if player_id >= _hicks_bank.size():
			pitch *= 1.0 + 0.11 * float(player_id / _hicks_bank.size())
		if player_id >= 0:
			pitch *= 1.0 + HICKS_HEAT_PITCH * float(_heat.get(player_id, 0.0))
	elif key == "boss_stinger" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[clampi(player_id, 1, arr.size()) - 1]
		player_id = -1
		_duck(stream)
	elif key == "combo" and _bank.has(key):
		var arr: Array = _bank[key]
		var lvl := maxi(player_id, 1)
		stream = arr[mini(lvl, arr.size()) - 1]
		if lvl > arr.size():   # beyond the baked levels: keep climbing (whole tones), capped
			pitch = pow(2.0, minf(float(lvl - arr.size()) * 2.0, 12.0) / 12.0)
		player_id = -1
	elif _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rng.randi() % arr.size()]
		pitch = _rng.randf_range(0.95, 1.05)
		if player_id >= 0 and (key == "shot" or key == "burp"):
			pitch *= lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.35)
	else:
		push_warning("Sfx: unknown sound '%s'" % sfx_name)
		return
	if stream == null or not _rate_ok(key):
		return
	var vol: float = GAIN_DB.get(key, 0.0) + sfx_volume_db
	var p3: Variant = null
	if pos is Vector3:
		p3 = pos
	elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
		p3 = (pos as Node3D).global_position
	if p3 != null:
		var pl := _next_3d()
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.global_position = p3
		pl.play()
	else:
		# global (UI, or legacy Vector2/Node2D callers)
		var pl := _next()
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.play()


func play_hicks(player_id: int = 0, pos = null) -> void:
	play("hicks", pos, player_id)


func play_combo(level: int, pos = null) -> void:
	play("combo", pos, maxi(level, 1))


func music(on: bool, track: String = "") -> void:
	if not on:
		_music_on = false
		_want_key = ""
		_cur_key = ""
		if _music_player:
			_music_player.stop()
		return
	if track == "":
		track = _last_track if _last_track != "" else "title"
	music_track(track)


func music_track(track: String) -> void:
	track = track.to_lower()
	if track.begins_with("boss"):
		track = "boss"
	if not track in TRACKS:
		push_warning("Sfx: unknown music track '%s'" % track)
		return
	if track != "boss":
		_boss_phase = 0
	_last_track = track
	_music_on = true
	_request(_track_key(track))


func music_boss_phase(phase: int, stinger: bool = true) -> void:
	phase = clampi(phase, 1, SfxGen.BOSS_PHASES)
	var changed := phase != _boss_phase
	_boss_phase = phase
	if changed and stinger:
		play("boss_stinger", null, phase)
	if _music_on and _last_track == "boss":
		_request(_track_key("boss"))


func music_wave(wave: int) -> void:
	_wave = maxi(wave, 1)
	if not (_music_on and (_last_track == "fight" or _last_track == "boss")):
		music_track("fight")
	_apply_wave(false)


func set_heat(player_id: int, heat: float) -> void:
	_heat[player_id] = clampf(heat, 0.0, 1.0)


func current_track() -> String:
	return _last_track if _music_on else ""


func set_bus_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		push_warning("Sfx: unknown bus '%s'" % bus)
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(i, linear <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))


func get_bus_volume(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i == -1 or AudioServer.is_bus_mute(i):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(i)), 0.0, 1.0)


func stop_all() -> void:
	for p in _pool:
		p.stop()
	for p in _pool3d:
		p.stop()


# ---------------------------------------------------------------- loading

func _get_gen() -> SfxGen:
	if _gen == null:
		_gen = SfxGen.new()
	return _gen


func _load_one(path: String, key: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStream:
			_baked_count += 1
			# path-less copy: a sound still playing at quit must not pin the resource cache
			return s.duplicate()
	_synth_count += 1
	return _get_gen().make_wav(key)


func _load_bank() -> void:
	_hicks_bank.clear()
	for p_keys in SfxGen.hicks_keys():
		var arr := []
		for key in p_keys:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_hicks_bank.append(arr)
	_bank.clear()
	var groups := SfxGen.sfx_keys()
	for n in groups:
		var arr := []
		for key in groups[n]:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_bank[n] = arr
	if _synth_count > 0:
		print_verbose("Sfx: %d baked, %d synthesized at runtime" % [_baked_count, _synth_count])


func _load_music() -> void:
	for key in SfxGen.MUSIC_TRACKS:
		var path: String = Manifest.DIR_MUSIC + key + ".wav"
		if ResourceLoader.exists(path):
			var loaded = load(path)
			if loaded is AudioStreamWAV:
				# own copy: a loop still playing at quit then doesn't pin the cached resource
				var s: AudioStreamWAV = loaded.duplicate()
				# enforce seamless loop regardless of import settings
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = SfxGen.MUSIC_TRACKS[key] * SfxGen.MUSIC_STEPS
				_music[key] = s
				continue
		_render_queue.append(key)   # fallback: rendered lazily on a worker thread
	_try_build_fight_sync()
	if not _render_queue.is_empty():
		print_verbose("Sfx: %d music tracks will be synthesized at runtime" % _render_queue.size())
	set_process(true)


func _track_key(track: String) -> String:
	return "boss_p%d" % maxi(_boss_phase, 1) if track == "boss" else track


## Ask for a music key; starts now if nothing plays, else switches on the next bar line.
func _request(key: String) -> void:
	_want_key = key
	if _render_queue.has(key):   # prioritise the wanted track
		_render_queue.erase(key)
		_render_queue.push_front(key)
	if _cur_key == key and _music_player.playing and _music_player.stream == _stream_for(key):
		_switch_bar = -1
		return
	if _cur_key != "" and _music_player.playing:
		var bar := _bar_len(_cur_key)
		var pos := _music_player.get_playback_position()
		_switch_bar = (int(pos / bar) + 1) % 8
		_last_pos = pos
		_switch_deadline = Time.get_ticks_msec() / 1000.0 + bar * 1.5
	else:
		_switch_bar = -1


func _bar_len(key: String) -> float:
	return 16.0 * SfxGen.MUSIC_TRACKS[key] / SfxGen.Synth.RATE


func _has_stream(key: String) -> bool:
	return _music.has(key) or (key == "fight" and _fight_sync != null)


func _stream_for(key: String) -> AudioStream:
	if key == "fight" and _fight_sync != null:
		return _fight_sync
	return _music.get(key)


## Fight stems -> one AudioStreamSynchronized (sample-locked, shared start/seek).
func _try_build_fight_sync() -> void:
	if _fight_sync != null:
		return
	for st in SfxGen.FIGHT_STEMS:
		if not _music.has("fight_" + st):
			return
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = SfxGen.FIGHT_STEMS.size()
	for i in SfxGen.FIGHT_STEMS.size():
		sync.set_sync_stream(i, _music["fight_" + SfxGen.FIGHT_STEMS[i]])
	_fight_sync = sync
	_apply_wave(true)
	# if the full fight mix is playing, hand over on the next bar
	if _cur_key == "fight" and _music_player.playing:
		_request("fight")


func _wave_layers(wave: int) -> int:
	return clampi(wave, 1, SfxGen.FIGHT_STEMS.size())


func _apply_wave(instant: bool) -> void:
	_wave_boost_db = 1.5 if _wave >= 6 else 0.0
	if _fight_sync == null:
		return
	var layers := _wave_layers(_wave)
	for i in _fight_sync.stream_count:
		var target := 0.0 if i < layers else STEM_OFF_DB
		var cur := _fight_sync.get_sync_stream_volume(i)
		if _stem_tweens.has(i) and _stem_tweens[i].is_valid():
			_stem_tweens[i].kill()
		if instant or is_equal_approx(cur, target):
			_fight_sync.set_sync_stream_volume(i, target)
			continue
		var tw := create_tween()
		# fade in fast-ish in the dB domain from -30 so it doesn't sit silent for a second
		var from := maxf(cur, -30.0) if target > cur else cur
		tw.tween_method(_set_stem_db.bind(i), from, target, WAVE_FADE)
		_stem_tweens[i] = tw


func _set_stem_db(db: float, i: int) -> void:
	if _fight_sync:
		_fight_sync.set_sync_stream_volume(i, db)


func _duck(stream: AudioStream) -> void:
	var length := 1.5
	if stream:
		length = stream.get_length()
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(self, "_duck_db", DUCK_DB, 0.08)
	_duck_tween.tween_interval(maxf(length - 0.5, 0.2))
	_duck_tween.tween_property(self, "_duck_db", 0.0, 0.6)


func _update_music() -> void:
	if not _music_on or _want_key == "" or not _has_stream(_want_key):
		return
	if _cur_key == _want_key and _music_player.playing and _music_player.stream == _stream_for(_cur_key):
		return
	var start_bar := 0
	if _cur_key != "" and _music_player.playing and _switch_bar >= 0:
		var pos := _music_player.get_playback_position() + AudioServer.get_time_since_last_mix()
		var target := _switch_bar * _bar_len(_cur_key)
		var wrapped := pos < _last_pos - 0.5
		_last_pos = pos
		var due := (pos >= target and (_switch_bar > 0 or wrapped)) or (_switch_bar == 0 and wrapped)
		if not due and Time.get_ticks_msec() / 1000.0 < _switch_deadline:
			return
		# boss phase change keeps the bar position, other songs start from the top
		if (_cur_key.begins_with("boss") and _want_key.begins_with("boss")) or _cur_key == _want_key:
			start_bar = _switch_bar
	_cur_key = _want_key
	_switch_bar = -1
	_music_player.stream = _stream_for(_cur_key)
	_music_player.play(start_bar * _bar_len(_cur_key))


# ---------------------------------------------------------------- internals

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
	var p := _pool[_pool_i]   # steal
	_pool_i = (_pool_i + 1) % _pool.size()
	return p


func _next_3d() -> AudioStreamPlayer3D:
	for i in _pool3d.size():
		var idx := (_pool3d_i + i) % _pool3d.size()
		if not _pool3d[idx].playing:
			_pool3d_i = (idx + 1) % _pool3d.size()
			return _pool3d[idx]
	var p := _pool3d[_pool3d_i]
	_pool3d_i = (_pool3d_i + 1) % _pool3d.size()
	return p
