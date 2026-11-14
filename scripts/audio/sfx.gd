## Sfx – audio autoload for HICKS!  (Autoload name: `Sfx`)
##
## Sounds are baked by Godot from code (scripts/audio/bake_audio.gd -> res://audio/**.wav,
## list in scripts/audio/audio_manifest.gd). If a baked file is missing, that variant is
## synthesized at runtime via sfx_gen.gd (identical audio). Works with the Dummy driver.
##
## Public API
##   Sfx.play(sfx_name: String, pos = null, player_id: int = -1) -> void
##       sfx_name: "hicks", "shot", "hit", "chili", "water", "burp",
##                 "explode", "enemy_die", "boss"  (aliases: "hick", "hiccup";
##                 unknown names -> push_warning, ignored, never crashes)
##       pos:      Vector3 or Node3D -> positional AudioStreamPlayer3D (pooled)   [default for 3D]
##                 null / Vector2 / Node2D / anything else -> global AudioStreamPlayer (pooled)
##                 If pos is a Node with a `pid` property and player_id == -1, pid is used.
##       player_id: 0..3 = that player's hiccup voice; also nudges "shot"/"burp" pitch.
##                 -1 = random voice. >= 4 wraps with extra pitch.
##   Sfx.play_hicks(player_id: int = 0, pos = null) -> void   # = play("hicks", pos, player_id)
##   Sfx.music(on: bool) -> void       # seamless chiptune loop on/off (global)
##   Sfx.stop_all() -> void            # stop all SFX (not music)
##   Sfx.sfx_volume_db / Sfx.music_volume_db : float
##
## 3D tuning (split-screen with up to 4 listeners -> gentle falloff), see @export vars below.
## Buses: uses "SFX"/"Music" if they exist, else "Master". Never creates buses.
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
}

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
var music_volume_db := -8.0:
	set(v):
		music_volume_db = v
		if _music_player:
			_music_player.volume_db = v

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
var _music_stream: AudioStream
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
	if _music_thread and not _music_thread.is_alive():
		var pcm: PackedByteArray = _music_thread.wait_to_finish()
		_music_thread = null
		_music_stream = SfxGen.Synth.pcm_to_wav(pcm, true)
		if _music_wanted:
			_start_music()
	if _music_thread == null:
		set_process(false)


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


func music(on: bool) -> void:
	_music_wanted = on
	if not on:
		if _music_player:
			_music_player.stop()
		return
	if _music_stream:
		_start_music()
	# else: starts automatically once the fallback render thread is done.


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
			return s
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
	if ResourceLoader.exists(Manifest.MUSIC):
		var loaded = load(Manifest.MUSIC)
		if loaded is AudioStreamWAV:
			# own copy: a loop still playing at quit then doesn't pin the cached resource
			var s: AudioStreamWAV = loaded.duplicate()
			# enforce seamless loop regardless of import settings
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = Manifest.MUSIC_LOOP_END
			_music_stream = s
			set_process(false)
			return
	# fallback: render on a worker thread
	var gen := _get_gen()
	_music_thread = Thread.new()
	_music_thread.start(gen.render_music_pcm)
	set_process(true)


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
