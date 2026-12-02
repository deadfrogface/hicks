extends "res://scripts/audio/sfx_teile/sfx_1.gd"
## Teil 2 von res://scripts/audio/sfx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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
var _raw_count := 0           # baked WAVs read without the import cache (fallback)

const UI_MOVE_REPEAT_WIN := 0.22   # ui_move within this of the previous one = held stick repeat
const UI_MOVE_REPEAT_DB := -4.0
const UI_MOVE_REPEAT_MIN := 0.11
const JOIN_STAGGER := 0.16          # several joins at once (autojoin, 4 pads) -> one after the other
var _ui_move_last := -10.0
var _join_q: Array = []             # [key, pid]
var _join_next := 0.0

var _music_player: AudioStreamPlayer          # the active (newest) music player
var _music_players: Array[AudioStreamPlayer] = []   # ring of 3 for crossfades
var _jingle_player: AudioStreamPlayer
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
	BusSetup.ensure()   # SFX + Music buses, Master limiter, SFX compressor
	_sfx_bus = SFX_BUS if AudioServer.get_bus_index(SFX_BUS) != -1 else &"Master"
	_music_bus = MUSIC_BUS if AudioServer.get_bus_index(MUSIC_BUS) != -1 else &"Master"


func _pt(sec: String) -> void:
	var now := Time.get_ticks_usec()
	_prof[sec] = int(_prof.get(sec, 0)) + now - _prof_last
	_prof_last = now


## Profiler: {section: usec total, "frames", "play_us", "play_n", "voices_max", ...}; reset=true clears.
func profile_snapshot(reset: bool = false) -> Dictionary:
	var d := _prof.duplicate()
	var v := 0
	for p in _pool:
		if p.playing: v += 1
	for p in _pool3d:
		if p.playing: v += 1
	d["voices_now"] = v
	d["loops_now"] = _loops.size()
	for L in _loops:
		d["loop:" + String(L.key)] = int(d.get("loop:" + String(L.key), 0)) + 1
	if reset:
		_prof.clear()
	return d


var _rr_played := {}   # bag -> last stream actually played


func _title_logo_hic() -> bool:
	var cs := get_tree().current_scene
	if cs == null or cs.get_script() == null or not String(cs.get_script().resource_path).ends_with("ui/title.gd"):
		return false
	var inp := get_node_or_null("/root/Inputs")
	if inp and inp.has_method("any_pressed") and int(inp.any_pressed("confirm")) != -1:
		return false
	if InputMap.has_action("confirm") and Input.is_action_just_pressed("confirm"):
		return false
	return not Input.is_action_just_pressed("ui_accept")


func _rr_next(n: int, bag_key: String) -> int:
	if n <= 1:
		return 0
	var bag: Array = _rr_bag.get(bag_key, [])
	if bag.is_empty():
		for i in n:
			bag.append(i)
		for i in range(n - 1, 0, -1):
			var j: int = _rng.randi() % (i + 1)
			var tmp: int = bag[i]
			bag[i] = bag[j]
			bag[j] = tmp
		if n > 1 and int(bag[n - 1]) == int(_rr_last.get(bag_key, -1)):
			var k: int = _rng.randi() % (n - 1)
			var sw: int = bag[n - 1]
			bag[n - 1] = bag[k]
			bag[k] = sw
	var vi: int = int(bag.pop_back())
	_rr_bag[bag_key] = bag
	_rr_last[bag_key] = vi
	return vi


func _is_barrel(pos) -> bool:
	if pos is Node and is_instance_valid(pos):
		var n: Node = pos
		if "kind" in n and n.get("kind") is String:   # scripts/fx/prop.gd: kind = "crate" | "barrel"
			return n.get("kind") == "barrel"
		var txt := (String(n.name) + " " + str(n.get_groups()) + " " + str(n.get_script().resource_path if n.get_script() else "")).to_lower()
		for w in ["barrel", "fass", "water", "wasser"]:
			if w in txt:
				return true
	return false


## Highscore jingle on the Music bus; after a game_over jingle it waits for that one to finish.
func music_highscore() -> void:
	_go_record = true
	_hs_pending = true
	_hs_req_t = Time.get_ticks_msec() / 1000.0


## Pause-menu feel: low-pass sweep on the Music bus (manual; also automatic on tree pause).
func music_paused(on: bool) -> void:
	_pause_manual = on
	_pause_on = on


func _update_pause(delta: float) -> void:
	if AUTO_PAUSE_FILTER and not _pause_manual and is_inside_tree():
		_pause_on = get_tree().paused and _music_on
	var target := 1.0 if _pause_on else 0.0
	var btarget := 1.0 if (_break_on and _music_on and not _is_boss_key(_cur_key)) else 0.0
	if is_equal_approx(_pause_x, target) and is_equal_approx(_break_x, btarget):
		return
	_pause_x = move_toward(_pause_x, target, delta / PAUSE_SWEEP)
	_break_x = move_toward(_break_x, btarget, delta / (BREAK_IN if btarget > _break_x else BREAK_OUT))
	_pause_db = PAUSE_DB * _pause_x + BREAK_DB * _break_x
	var fx := maxf(_pause_x, BREAK_LPF_X * _break_x)
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b == -1:
		return
	for i in AudioServer.get_bus_effect_count(b):
		var e := AudioServer.get_bus_effect(b, i)
		if e is AudioEffectLowPassFilter:
			var on := fx > 0.001
			if AudioServer.is_bus_effect_enabled(b, i) != on:
				AudioServer.set_bus_effect_enabled(b, i, on)
			# exponential sweep 20 kHz -> cutoff
			(e as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(PAUSE_CUTOFF_HZ / 20000.0, fx)
			return


func music(on: bool, track: String = "") -> void:
	if not on:
		_music_on = false
		_break_on = false
		_want_key = ""
		_cur_key = ""
		_fade_all_out()
		return
	if track == "":
		track = _last_track if _last_track != "" else "title"
	music_track(track)


func music_track(track: String, variant: String = "") -> void:
	track = track.to_lower()
	if track == "menu":
		track = "title"
	if track.begins_with("boss"):
		if variant == "" and track.length() > 5:
			variant = track.substr(5)          # "boss_whale" -> "whale"
		track = "boss"
		_boss_variant = _norm_variant(variant) if variant != "" else _detect_boss_variant()
	else:
		_boss_variant = ""
	if not track in TRACKS:
		push_warning("Sfx: unknown music track '%s'" % track)
		return
	if track != "boss":
		_boss_phase = 0
	_last_track = track
	_music_on = true
	_request(_track_key(track))


## Boss music variant: "" (default diaphragm boss) or "whale". Applies at the next bar if the boss plays.
func music_boss_variant(variant: String) -> void:
	_boss_variant = _norm_variant(variant)
	if _music_on and _last_track == "boss":
		_request(_track_key("boss"))


func _norm_variant(v: String) -> String:
	v = v.to_lower()
	if v.contains("whale") or v.contains("wasabi") or v == "wal":
		return "whale"
	return ""


## Whale boss in the tree? (group "bosses" + script/name/scene contains whale/wasabi)
func _detect_boss_variant() -> String:
	if not is_inside_tree():
		return ""
	for b in get_tree().get_nodes_in_group("bosses"):
		if not is_instance_valid(b) or b.get("dead") == true:
			continue
		var sc = b.get_script()
		var path: String = (sc.resource_path if sc is Script else "") + " " + String(b.name) + " " + b.scene_file_path
		if _norm_variant(path) == "whale":
			return "whale"
	return ""


func _stomp_min_h(player) -> float:
	var sc = player.get_script()
	if sc is Script:
		var m: Dictionary = (sc as Script).get_script_constant_map()
		if m.has("STOMP_MIN_H"):
			return float(m["STOMP_MIN_H"])
	return 1.2


## arena family -> step material: 0 wood (nachtmarkt), 1 metal (kueche), 2 ice (eisdiele)
func _step_mat() -> int:
	return 0 if _night else (2 if _ice else 1)


func _on_wave_cleared(_n = 0) -> void:
	if _versus_now() or not _music_on or _is_boss_key(_cur_key):
		return
	_break_on = true
	_apply_wave(false)
	_mb_kick()


func _height_tier(pos) -> int:
	var y := 0.0
	if pos is Vector3:
		y = pos.y
	elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
		y = (pos as Node3D).global_position.y
	else:
		return 0
	return 0 if y < HEIGHT_TIER_Y[0] else (1 if y < HEIGHT_TIER_Y[1] else 2)


func _fall_warn_stop(pv: int) -> void:
	var es: Dictionary = _edge.get(pv, {})
	if es.is_empty():
		return
	es["fall"] = false
	var v = es.get("voice")
	es["voice"] = null
	if v != null and is_instance_valid(v) and v.playing and v.stream in _bank.get("fall_warn", []):
		v.stop()


var _air_conn := {}   # player instance id -> has fell_out (signals connected)


## Boss-music intensity per phase: high-shelf "air" lift on the Music bus, ramps in when the new phase loop
## actually starts (= on the bar, _cur_key switch) and back out when the boss music ends (victory/fight).
func _update_boss_lift(delta: float) -> void:
	var target := 0.0
	if _music_on and _is_boss_key(_cur_key):
		target = BOSS_LIFT[clampi(_cur_key.substr(_cur_key.length() - 1).to_int(), 0, BOSS_LIFT.size() - 1)]
	if _blift < target:
		_blift = minf(_blift + delta / BOSS_LIFT_IN, target)
	elif _blift > target:
		_blift = maxf(_blift - delta / BOSS_LIFT_OUT, target)
	else:
		return
	_blift_comp_db = BOSS_LIFT_COMP_DB * _blift
	var bi := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if bi == -1:
		return
	for i in AudioServer.get_bus_effect_count(bi):
		var e := AudioServer.get_bus_effect(bi, i)
		if e is AudioEffectHighShelfFilter:
			var on := _blift > 0.005
			if AudioServer.is_bus_effect_enabled(bi, i) != on:
				AudioServer.set_bus_effect_enabled(bi, i, on)
			(e as AudioEffectHighShelfFilter).gain = db_to_linear(BOSS_LIFT_DB * _blift)
			return


func music_wave(wave: int) -> void:
	_wave = maxi(wave, 1)
	_break_on = false
	_wave_mb_gone = false
	_mb_kick()
	_theme_eval()
	var st := _endless_stage_for(_wave)
	if st != _endless_stage:
		_endless_stage = st
		if _music_on and _last_track == "fight":
			_request(_track_key("fight"))
	if not (_music_on and (_last_track == "fight" or _last_track == "boss")):
		music_track("fight")
	elif _last_track == "boss" and wave % 5 != 0 and not _boss_alive():
		music_track("fight")   # safety net: new wave, boss gone but nobody switched back (arena music + stinger follow)
	_apply_wave(false)


## Any live boss (group "bosses" or enemy with boss_phase, like game.is_boss) that is not dead?
func _boss_alive() -> bool:
	if not is_inside_tree():
		return false
	for grp in ["bosses", "enemies"]:
		for e in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(e) and (grp == "bosses" or "boss_phase" in e) and e.get("dead") != true and not e.is_queued_for_deletion():
				return true
	return false


func set_heat(player_id: int, heat: float, pos_or_node = null) -> void:
	if heat > 1.0:
		heat /= 100.0
	_heat[player_id] = clampf(heat, 0.0, 1.0)
	if pos_or_node is Node3D and is_instance_valid(pos_or_node):
		_player_nodes[player_id] = weakref(pos_or_node)
	elif pos_or_node is Vector3:
		_player_nodes[player_id] = pos_or_node


## Manual heat intensity for the music layer (0..1); negative = automatic (hottest set_heat player).
func music_heat(x: float) -> void:
	_mheat_manual = clampf(x, 0.0, 1.0) if x >= 0.0 else -1.0


func music_heat_level() -> float:
	return _mheat_g


func music_rhythm_level(kind: String = "chili") -> float:
	return _rhy_water_g if kind == "water" else _rhy_chili_g


## 0..0.9: 0.4 * enemy density (alive / 12) + 0.6 * share of players below 35 % HP or downed.
## Crosses MHEAT_ON (0.70) only when it is crowded AND the team is hurting.
func _danger_level(delta: float) -> float:
	_danger_t -= delta
	if _danger_t > 0.0:
		return _danger
	_danger_t = DANGER_SCAN
	_danger = 0.0
	if not is_inside_tree() or _game_ref == null or _game_ref.get_ref() == null or _versus_now():
		return 0.0
	var n := 0
	for e in _grp("enemies"):
		if is_instance_valid(e) and e.is_in_group("enemies"):
			n += 1
	var pl := []
	for p in _grp("players"):
		if is_instance_valid(p) and p.is_in_group("players"):
			pl.append(p)
	var hurt := 0
	for p in pl:
		if not is_instance_valid(p):
			continue
		var hp = p.get("hp")
		var mh = p.get("max_hp")
		if p.get("alive") == false or p.is_in_group("downed") or ((hp is float or hp is int) and (mh is float or mh is int) and float(mh) > 0.0 and float(hp) < 0.35 * float(mh)):
			hurt += 1
	_danger = clampf(0.4 * minf(n / 12.0, 1.0) + 0.6 * (float(hurt) / maxf(pl.size(), 1)), 0.0, 0.9)
	return _danger


func _update_music_heat(delta: float) -> void:
	var raw := _mheat_manual
	if raw < 0.0:
		raw = 0.0
		for pid in _heat:
			raw = maxf(raw, float(_heat[pid]))
		raw = maxf(raw, _danger_level(delta))
	var tau := MHEAT_RISE if raw > _mheat_smooth else MHEAT_FALL
	_mheat_smooth += (raw - _mheat_smooth) * clampf(delta / tau, 0.0, 1.0)
	if _mheat_manual >= 0.0:
		_mheat_smooth = raw
	var h := _mheat_smooth
	if not _mheat_on and h >= MHEAT_ON:
		_mheat_on = true
	elif _mheat_on and h < MHEAT_OFF:
		_mheat_on = false
	var target := lerpf(MHEAT_MIN_LIN, 1.0, clampf((h - MHEAT_ON) / (1.0 - MHEAT_ON), 0.0, 1.0)) if _mheat_on else 0.0
	if _mheat_g < target:
		_mheat_g = minf(_mheat_g + delta / MHEAT_IN, target)
	elif _mheat_g > target:
		_mheat_g = maxf(_mheat_g - delta / MHEAT_OUT, target)
	if _fight_sync and _fight_sync.stream_count > SfxGen.FIGHT_STEMS.size():
		var i: int = SfxGen.FIGHT_STEMS.size()
		_fight_sync.set_sync_stream_volume(i, STEM_OFF_DB if _mheat_g < 0.001 else maxf(linear_to_db(_mheat_g), STEM_OFF_DB))
	for sy in _endless_syncs.values():
		sy.set_sync_stream_volume(1, STEM_OFF_DB if _mheat_g < 0.001 else maxf(linear_to_db(_mheat_g), STEM_OFF_DB))
	# boss loops have no stems: mild phaser shimmer on the Music bus instead
	var boss := _music_on and _is_boss_key(_cur_key)
	_set_music_phaser(_mheat_g if boss else 0.0)


func _set_music_phaser(x: float) -> void:
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b == -1:
		return
	for i in AudioServer.get_bus_effect_count(b):
		var e := AudioServer.get_bus_effect(b, i)
		if e is AudioEffectPhaser:
			var on := x > 0.01
			if AudioServer.is_bus_effect_enabled(b, i) != on:
				AudioServer.set_bus_effect_enabled(b, i, on)
			if on:
				(e as AudioEffectPhaser).depth = maxf(MHEAT_PHASER_DEPTH * x, 0.1)
			_mheat_comp_db = MHEAT_PHASER_COMP_DB * minf(x * 1.5, 1.0) if on else 0.0
			return


func _scan_rhythm() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cn := 0
	var seen := {}
	for pid in _heat:
		var h := float(_heat[pid])
		var on: bool = bool(_chili_on_pid.get(pid, false))
		if on and h < CHILI_OFF:
			on = false
		elif (not on) and h >= CHILI_ON:
			on = true
		_chili_on_pid[pid] = on
		if on:
			cn += 1
			seen[pid] = true
	for pid in _chili_on_pid:
		if bool(_chili_on_pid[pid]) and not seen.has(pid):
			cn += 1
	var wn := 0
	var wseen := {}
	var expired: Array = []
	for pid in _water_until:
		if now >= float(_water_until[pid]):
			expired.append(pid)
			continue
		wn += 1
		wseen[pid] = true
	for pid in expired:
		_water_until.erase(pid)
	for pid in _hicks_mode.keys():
		if hicks_mode(pid) == "pickle" and not wseen.has(pid):
			wn += 1
	_rhy_chili_want = clampi(cn, 0, 4)
	_rhy_water_want = clampi(wn, 0, 4)


func _rhythm_on_bar() -> void:
	_scan_rhythm()
	_rhy_chili_n = _rhy_chili_want
	_rhy_water_n = _rhy_water_want


func _update_music_rhythm(delta: float) -> void:
	_scan_rhythm()
	var ct: float = float(RHYTHM_LIN[clampi(_rhy_chili_n, 0, 4)])
	var wt: float = float(RHYTHM_LIN[clampi(_rhy_water_n, 0, 4)])
	if _rhy_chili_g < ct:
		_rhy_chili_g = minf(_rhy_chili_g + delta / RHYTHM_FADE, ct)
	elif _rhy_chili_g > ct:
		_rhy_chili_g = maxf(_rhy_chili_g - delta / RHYTHM_FADE, ct)
	if _rhy_water_g < wt:
		_rhy_water_g = minf(_rhy_water_g + delta / RHYTHM_FADE, wt)
	elif _rhy_water_g > wt:
		_rhy_water_g = maxf(_rhy_water_g - delta / RHYTHM_FADE, wt)
	_apply_rhythm_vols()


func _rhythm_stem_for(key: String, kind: String) -> String:
	if key == "fight" or key.begins_with("fight"):
		return "fight_%s" % kind
	if key.begins_with("endless_s") or key.begins_with("night_s") or _is_ice_key(key):
		var st := key.substr(key.length() - 1).to_int()
		return "endless_s%d_%s" % [st, kind] if st > 0 else "fight_%s" % kind
	if key.begins_with("versus_s"):
		return "versus_%s" % kind
	if key.begins_with("boss_p") or key.begins_with("whale_p"):
		return "%s_%s" % [key, kind]
	return ""


func _apply_rhythm_vols() -> void:
	var cd := STEM_OFF_DB if _rhy_chili_g < 0.001 else maxf(linear_to_db(_rhy_chili_g), STEM_OFF_DB)
	var wd := STEM_OFF_DB if _rhy_water_g < 0.001 else maxf(linear_to_db(_rhy_water_g), STEM_OFF_DB)
	var arr: Array = [_fight_sync]
	arr.append_array(_endless_syncs.values())
	arr.append_array(_versus_syncs.values())
	arr.append_array(_boss_syncs.values())
	for sy in arr:
		if sy == null:
			continue
		if sy.has_meta("chili"):
			sy.set_sync_stream_volume(int(sy.get_meta("chili")), cd)
		if sy.has_meta("water"):
			sy.set_sync_stream_volume(int(sy.get_meta("water")), wd)


func _add_rhythm_slots(sync: AudioStreamSynchronized, key: String, first: int) -> int:
	var i := first
	for kind in ["chili", "water"]:
		var sk := _rhythm_stem_for(key, kind)
		if sk == "" or not _music.has(sk):
			if sk != "" and _render_queue.has(sk):
				_render_queue.erase(sk)
				_render_queue.push_front(sk)
			continue
		if i >= sync.stream_count:
			sync.stream_count = i + 1
		sync.set_sync_stream(i, _music[sk])
		var g: float = _rhy_water_g if kind == "water" else _rhy_chili_g
		sync.set_sync_stream_volume(i, STEM_OFF_DB if g < 0.001 else maxf(linear_to_db(g), STEM_OFF_DB))
		sync.set_meta(kind, i)
		i += 1
	return i


func _layered_sync(key: String, cache: Dictionary) -> AudioStream:
	if cache.has(key):
		return cache[key]
	if not _music.has(key):
		return _music.get(key)
	var chili := _rhythm_stem_for(key, "chili")
	var water := _rhythm_stem_for(key, "water")
	var extra := (1 if _music.has(chili) else 0) + (1 if _music.has(water) else 0)
	if extra == 0:
		return _music[key]
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = 1 + extra
	sync.set_sync_stream(0, _music[key])
	_add_rhythm_slots(sync, key, 1)
	cache[key] = sync
	return sync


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
	_queue_save()


func set_category_volume(cat: String, linear: float) -> void:
	if not cat in CATEGORIES:
		push_warning("Sfx: unknown category '%s'" % cat)
		return
	_cat_vol[cat] = clampf(linear, 0.0, 1.0)
	_queue_save()


func get_category_volume(cat: String) -> float:
	return _cat_vol.get(cat, 1.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for b in SETTINGS_BUSES:
		if AudioServer.get_bus_index(b) != -1:
			cfg.set_value("bus", b, get_bus_volume(b))
	for c in CATEGORIES:
		cfg.set_value("category", c, get_category_volume(c))
	cfg.set_value("ambient", "intensity", _amb_intensity)
	cfg.save(SETTINGS_PATH)
	_save_due = -1.0


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var was := autosave_settings
	autosave_settings = false
	for b in SETTINGS_BUSES:
		if cfg.has_section_key("bus", b) and AudioServer.get_bus_index(b) != -1:
			set_bus_volume(b, float(cfg.get_value("bus", b, 1.0)))
	for c in CATEGORIES:
		if cfg.has_section_key("category", c):
			_cat_vol[c] = clampf(float(cfg.get_value("category", c, 1.0)), 0.0, 1.0)
	_amb_intensity = clampf(float(cfg.get_value("ambient", "intensity", 0.5)), 0.0, 1.0)
	autosave_settings = was


func _queue_save() -> void:
	if autosave_settings:
		_save_due = Time.get_ticks_msec() / 1000.0 + 0.5


func ambient_intensity(x: float) -> void:
	_amb_intensity = clampf(x, 0.0, 1.0)


func get_bus_volume(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i == -1 or AudioServer.is_bus_mute(i):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(i)), 0.0, 1.0)


# ---------------------------------------------------------------- loading

func _get_gen() -> SfxGen:
	if _gen == null:
		_gen = SfxGen.new()
	return _gen


## Ohne Import-Cache (frischer Clone, nie im Editor geoeffnet) schlaegt load() fuer jede WAV fehl und alles
## wuerde zur Laufzeit synthetisiert (Start haengt, Musik fehlt). Dann die gebackenen WAVs roh einlesen.
static var _raw_mode := -1
static func _use_raw(path: String) -> bool:
	if _raw_mode < 0:
		_raw_mode = 0 if DirAccess.dir_exists_absolute("res://.godot/imported") else 1
	return _raw_mode == 1 and FileAccess.file_exists(path)

## Minimaler RIFF/WAVE-PCM-Leser (8/16 Bit, mono/stereo) -> AudioStreamWAV
static func load_wav_raw(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 44 or f.get_buffer(4).get_string_from_ascii() != "RIFF":
		return null
	f.get_32()
	if f.get_buffer(4).get_string_from_ascii() != "WAVE":
		return null
	var ch := 1
	var rate := 22050
	var bits := 16
	var data := PackedByteArray()
	while f.get_position() + 8 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var sz := f.get_32()
		var next := f.get_position() + sz + (sz & 1)
		if id == "fmt ":
			if f.get_16() != 1: return null   # nur PCM
			ch = f.get_16()
			rate = f.get_32()
			f.get_32()
			f.get_16()
			bits = f.get_16()
		elif id == "data":
			data = f.get_buffer(sz)
		f.seek(next)
	if data.is_empty() or (bits != 8 and bits != 16):
		return null
	var w := AudioStreamWAV.new()
	if bits == 8:
		for i in data.size(): data[i] = (data[i] + 128) & 0xFF   # WAV 8 Bit ist unsigned, Godot signed
		w.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		w.format = AudioStreamWAV.FORMAT_16_BITS
	w.stereo = ch == 2
	w.mix_rate = rate
	w.data = data
	return w

func _load_one(path: String, key: String) -> AudioStream:
	if _use_raw(path):
		var r := load_wav_raw(path)
		if r:
			_baked_count += 1
			return r
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStream:
			_baked_count += 1
			# path-less copy: a sound still playing at quit must not pin the resource cache
			return s.duplicate()
	# import cache incomplete/broken (.import present, .sample missing): read the baked WAV itself
	if _raw_mode == 0 and FileAccess.file_exists(path):
		var r2 := load_wav_raw(path)
		if r2:
			_raw_count += 1
			return r2
	_synth_count += 1
	return _get_gen().make_wav(key)


func _load_bank() -> void:
	_hicks_bank.clear()
	for p_keys in SfxGen.hicks_keys():
		var arr := []
		for key in p_keys:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_hicks_bank.append(arr)
	_pickle_bank.clear()
	for p_keys in SfxGen.hicks_pickle_keys():
		var arr := []
		for key in p_keys:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_pickle_bank.append(arr)
	_bank.clear()
	var groups := SfxGen.sfx_keys()
	for n in groups:
		var arr := []
		for key in groups[n]:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_bank[n] = arr


## One status line when the game had to fall back (no/incomplete import cache, missing WAVs),
## so a player's console log shows why audio is missing or the start was slow.
func _report_load() -> void:
	if _synth_count > 0 or _raw_count > 0 or _raw_mode == 1 or not _render_queue.is_empty():
		print("Sfx: %d sounds baked, %d read raw (import cache missing/incomplete), %d synthesized, %d music tracks queued for synthesis" % [_baked_count, _raw_count, _synth_count, _render_queue.size()])
	if _bank.is_empty():
		push_error("Sfx: no sounds loaded - res://audio/ missing?")


func _load_music() -> void:
	for key in SfxGen.MUSIC_TRACKS:
		var path: String = Manifest.DIR_MUSIC + key + ".wav"
		var raw: AudioStreamWAV = load_wav_raw(path) if _use_raw(path) else null
		if raw or ResourceLoader.exists(path) or FileAccess.file_exists(path):
			var loaded = raw if raw else (load(path) if ResourceLoader.exists(path) else null)
			if not loaded is AudioStreamWAV and FileAccess.file_exists(path):
				loaded = load_wav_raw(path)   # import cache incomplete: baked WAV directly
				if loaded: _raw_count += 1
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
	if track == "fight" and _versus_now() and SfxGen.MUSIC_TRACKS.has("versus_s%d" % _vs_stage):
		return "versus_s%d" % _vs_stage
	if track == "fight" and _night and SfxGen.MUSIC_TRACKS.has("night_s%d" % _endless_stage):
		return "night_s%d" % _endless_stage
	if track == "fight" and _ice and SfxGen.MUSIC_TRACKS.has("ice_s%d" % _endless_stage):
		return "ice_s%d" % _endless_stage
	if track == "fight" and _endless_stage > 0:
		return "endless_s%d" % _endless_stage
	if track == "boss":
		if _boss_variant == "whale" and SfxGen.MUSIC_TRACKS.has("whale_p1"):
			return "whale_p%d" % maxi(_boss_phase, 1)
		return "boss_p%d" % maxi(_boss_phase, 1)
	return track


## ---- beat clock ----------------------------------------------------------------
func _beat_len(key: String) -> float:
	return float(SfxGen.STEPS_PER_BEAT.get(key, 4)) * SfxGen.MUSIC_TRACKS[key] / SfxGen.Synth.RATE


func _beat_ok() -> bool:
	return _music_on and _music_player != null and _music_player.playing and SfxGen.MUSIC_TRACKS.has(_cur_key)


## Playback position of the active music player as heard (latency-compensated), wrapped to the loop.
func _music_heard_pos() -> float:
	var loop_len := float(SfxGen.MUSIC_TRACKS[_cur_key] * SfxGen.MUSIC_STEPS) / SfxGen.Synth.RATE
	var p := _music_player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return fposmod(p * _music_player.pitch_scale, loop_len)


func get_bpm() -> float:
	if not _beat_ok():
		return 0.0
	return 60.0 / _beat_len(_cur_key) * _music_player.pitch_scale


func get_beat_phase() -> float:
	if not _beat_ok():
		return 0.0
	return fposmod(_music_heard_pos() / _beat_len(_cur_key), 1.0)


func _song_family(k: String) -> String:
	if _is_boss_key(k):
		return "boss"
	if k.begins_with("fight") or k.begins_with("endless") or k.begins_with("night_s") or _is_ice_key(k) or k.begins_with("versus_s"):
		return "fight"
	return k


func _is_boss_key(k: String) -> bool:
	return k.begins_with("boss") or k.begins_with("whale_p")


## Intensity stage s0..s6 by wave: kitchen W1-5 builds with its stems (_wave_layers), from W6 the
## arena tracks climb every ~2.5 waves (W6-7 s0, W8-9 s1, W11-12 s2, W13-14 s3, W16-17 s4, W18-19 s5,
## W21+ s6). Boss waves keep the stage; the switch happens on the next bar (_request).
func _endless_stage_for(wave: int) -> int:
	if wave < 6:
		return 0
	if wave % 5 == 0:
		return _endless_stage   # boss wave: keep
	return clampi(int(0.4 * float(wave - 6) + 0.5), 0, SfxGen.ENDLESS_STAGES)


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


## endless stage: full mix + its heat stem, sample-locked (heat volume driven by _update_music_heat)
## Heat stem for a full-mix key: endless_sN -> endless_sN_heat; night_sN shares the same-tempo stem.
func _is_ice_key(k: String) -> bool:
	return k.length() == 6 and k.begins_with("ice_s")


func _heat_key_for(key: String) -> String:
	if key.begins_with("night_s") or _is_ice_key(key):
		var st := key.substr(key.length() - 1).to_int()
		return "endless_s%d_heat" % st if st > 0 else "fight_" + SfxGen.HEAT_STEM
	return key + "_heat"


func _endless_sync(key: String) -> AudioStream:
	if _endless_syncs.has(key):
		return _endless_syncs[key]
	var hk := _heat_key_for(key)
	if not _music.has(hk):
		if _render_queue.has(hk):
			_render_queue.erase(hk)
			_render_queue.push_front(hk)
		return _music.get(key)
	var sync := AudioStreamSynchronized.new()
	var fam := "night" if key.begins_with("night_s") else ("ice" if _is_ice_key(key) else "kueche")
	var slots := _mb_slot_keys(fam, key.substr(key.length() - 1).to_int())
	sync.stream_count = 2 + 2 + slots.size()   # mix + heat + chili + water + mb (unused rhythm slots dropped below)
	sync.set_sync_stream(0, _music[key])
	sync.set_sync_stream(1, _music[hk])
	sync.set_sync_stream_volume(1, STEM_OFF_DB if _mheat_g < 0.001 else linear_to_db(_mheat_g))
	var nx := _add_rhythm_slots(sync, key, 2)
	_mb_add_slots(sync, slots, nx)
	if sync.stream_count > nx + slots.size():
		sync.stream_count = nx + slots.size()
	_endless_syncs[key] = sync
	return sync


## Baked/rendered mini-boss layers for an arena family + stage: [[kind, track], ...] (missing -> rendered next).
func _mb_slot_keys(fam: String, st: int) -> Array:
	var out := []
	for kind in MB_SLOTS.get(fam, []):
		var k := "mb_%s_s%d" % [kind, st]
		if _music.has(k):
			out.append([kind, k])
		elif _render_queue.has(k):
			_render_queue.erase(k)
			_render_queue.push_front(k)
	return out


func _mb_add_slots(sync: AudioStreamSynchronized, slots: Array, first: int) -> void:
	var m := {}
	for i in slots.size():
		sync.set_sync_stream(first + i, _music[slots[i][1]])
		sync.set_sync_stream_volume(first + i, _mb_db_for(slots[i][0]))
		m[slots[i][0]] = first + i
	sync.set_meta("mb", m)


func _stream_for(key: String) -> AudioStream:
	if key == "fight" and _fight_sync != null:
		return _fight_sync
	if (key.begins_with("endless_s") or key.begins_with("night_s") or _is_ice_key(key)) and _music.has(key):
		return _endless_sync(key)
	if key.begins_with("versus_s") and _music.has(key):
		return _layered_sync(key, _versus_syncs)
	if _is_boss_key(key) and _music.has(key):
		return _layered_sync(key, _boss_syncs)
	return _music.get(key)


## Fight stems -> one AudioStreamSynchronized (sample-locked, shared start/seek).
func _try_build_fight_sync() -> void:
	if _fight_sync != null:
		if _fight_sync.has_meta("chili") or not _music.has("fight_chili"):
			return
		_fight_sync = null
		_stem_tweens.clear()
		_endless_syncs.clear()
		_versus_syncs.clear()
		_boss_syncs.clear()
	for st in SfxGen.FIGHT_STEMS:
		if not _music.has("fight_" + st):
			return
	var heat_key := "fight_" + SfxGen.HEAT_STEM
	if not _music.has(heat_key) and SfxGen.MUSIC_TRACKS.has(heat_key):
		return   # fallback: wait for the heat stem too (full fight mix plays meanwhile)
	var sync := AudioStreamSynchronized.new()
	var n_st: int = SfxGen.FIGHT_STEMS.size()
	var slots := _mb_slot_keys("kueche", 0)
	if not slots.is_empty() and not _music.has(heat_key):
		slots = []   # keep the heat stem at index n_st
	var has_heat := _music.has(heat_key)
	sync.stream_count = n_st + (1 if has_heat else 0) + 2 + slots.size()
	for i in n_st:
		sync.set_sync_stream(i, _music["fight_" + SfxGen.FIGHT_STEMS[i]])
	var nx := n_st
	if has_heat:
		sync.set_sync_stream(n_st, _music[heat_key])
		sync.set_sync_stream_volume(n_st, STEM_OFF_DB if _mheat_g < 0.001 else linear_to_db(_mheat_g))
		nx = n_st + 1
	nx = _add_rhythm_slots(sync, "fight", nx)
	_mb_add_slots(sync, slots, nx)
	if sync.stream_count > nx + slots.size():
		sync.stream_count = nx + slots.size()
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
	if _break_on:
		layers = mini(layers, 2)   # breather: base + lead
	for i in mini(_fight_sync.stream_count, SfxGen.FIGHT_STEMS.size()):   # heat stem: _update_music_heat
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


func _duck(stream: AudioStream, amount_db: float = DUCK_DB) -> void:
	var length := 1.5
	if stream:
		length = stream.get_length()
	var until := Time.get_ticks_msec() / 1000.0 + maxf(length - 0.5, 0.2)
	for r in _duck_reqs:   # same depth already held: just extend (no re-attack)
		if is_equal_approx(float(r[0]), amount_db):
			r[1] = maxf(float(r[1]), until)
			return
	_duck_reqs.append([amount_db, until])


## Duck request with an explicit hold (s) instead of the stream length.
func _duck_for(amount_db: float, hold: float) -> void:
	var until := Time.get_ticks_msec() / 1000.0 + hold
	for r in _duck_reqs:
		if is_equal_approx(float(r[0]), amount_db):
			r[1] = maxf(float(r[1]), until)
			return
	_duck_reqs.append([amount_db, until])


func _tell_duck(hold: float = TELL_HOLD) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	while not _tell_times.is_empty() and now - float(_tell_times[0]) > TELL_SPAM_WIN:
		_tell_times.pop_front()
	_tell_times.append(now)
	var k := 0.5 if _tell_times.size() >= TELL_SPAM_N else 1.0
	_tell_until = maxf(_tell_until, now + hold)
	_duck_for(TELL_MUSIC_DB * k, hold)


## Stinger duck envelope (music + ambience): deepest live request, one-pole attack/release.
func _update_duck(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var target := 0.0
	for i in range(_duck_reqs.size() - 1, -1, -1):
		var r: Array = _duck_reqs[i]
		if now >= float(r[1]):
			_duck_reqs.remove_at(i)
		else:
			target = minf(target, float(r[0]))
	# stingers duck relative to the density duck: with the music already down, a smaller extra dip is enough
	target *= 1.0 - STINGER_DENSITY_SCALE * clampf(-_dyn_duck_db / DYN_DUCK_MAX_DB, 0.0, 1.0)
	var tc := DUCK_ATTACK if target < _duck_db else DUCK_RELEASE
	_duck_db += (target - _duck_db) * clampf(delta / tc, 0.0, 1.0)
	var tt := 1.0 if now < _tell_until else 0.0
	if _tell_times.size() >= TELL_SPAM_N:
		tt *= 0.5
	_tell_x += (tt - _tell_x) * clampf(delta / (TELL_ATTACK if tt > _tell_x else TELL_RELEASE), 0.0, 1.0)
	if absf(_duck_db) < 0.01 and target == 0.0:
		_duck_db = 0.0


## ---- mini-boss music layer --------------------------------------------------------------------
func _mb_db_for(kind: String) -> float:
	if kind in ACCENT_KINDS:
		return linear_to_db(_acc_g * _acc_mul) if kind == _acc_cur and _acc_g > 0.001 else STEM_OFF_DB
	return linear_to_db(_mb_g * _mb_lift) if kind == _mb_cur and _mb_g > 0.001 else STEM_OFF_DB


func _mb_kick() -> void:   # intro/die sound played -> rescan right away
	_mb_scan_acc = MB_SCAN


func _mb_scan() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var best := ""
	var best_t := -1.0
	var best_rage := false
	var live := {}
	for e in _grp("minibosses"):
		if not is_instance_valid(e) or not e.is_in_group("minibosses") or e.is_queued_for_deletion() or e.get("dead") == true:
			continue
		var id: int = e.get_instance_id()
		if not _mb_seen.has(id):
			var sc = e.get_script()
			var kind: String = MB_KINDS.get(String(sc.resource_path).get_file() if sc is Script else "", "")
			_mb_seen[id] = [now, kind]
		live[id] = true
		var info: Array = _mb_seen[id]
		if info[1] != "" and float(info[0]) > best_t:
			best_t = float(info[0])
			best = info[1]
			best_rage = e.get("is_raging") == true
	if best == "" and _theme_layer != "":
		best = _theme_layer
		best_t = _theme_t - MB_INTRO_S + THEME_LAYER_DELAY
	var acc := _accent_kind(live.is_empty())
	if acc != _accent:
		_accent = acc
		_acc_req = acc
	_mb_rage_on = best_rage and best == _mb_cur
	for id in _mb_seen.keys():   # forget freed/dead ones
		if not live.has(id):
			_mb_seen.erase(id)
			_wave_mb_gone = true
	var want_on := _mb_cur if _mb_up else ""
	var pending: String = _mb_req if _mb_req != "-" else want_on
	if best != pending:
		_mb_req = best
		_mb_req_after = best_t + MB_INTRO_S if best != "" else now


## Bar line: apply a due layer request (fade starts exactly on the downbeat).
func _mb_on_bar() -> void:
	_acc_apply_req()
	if _mb_req == "-" or Time.get_ticks_msec() / 1000.0 < _mb_req_after:
		return
	_mb_apply_req()


func _accent_kind(no_mb: bool) -> String:
	if not _music_on or _versus_now() or not _is_ice_key(_cur_key) or not no_mb:
		return ""
	var k: String = WAVE_ACCENT.get((_wave - 1) % 15 + 1, "")
	if k == "wv":
		return k if (_wave_mb_gone or _break_on) else ""
	return "" if _break_on else k


func _acc_apply_req() -> void:
	if _acc_req == "-":
		return
	if _acc_req == "":
		_acc_up = false
	else:
		if _acc_req != _acc_cur:
			_acc_g = 0.0
		_acc_cur = _acc_req
		_acc_up = true
	_acc_req = "-"


func _mb_apply_req() -> void:
	if _mb_req == "":
		_mb_up = false
	else:
		if _mb_req != _mb_cur:
			_mb_g = 0.0   # different boss: new layer from silence (old slot drops to off)
		_mb_cur = _mb_req
		_mb_up = true
		_mb_rage_on = false
	_mb_req = "-"


func _update_mb(delta: float) -> void:
	_mb_scan_acc += delta
	if _mb_scan_acc >= MB_SCAN and is_inside_tree():
		_mb_scan_acc = 0.0
		_mb_scan()
	if _mb_req != "-" and not (_music_on and _beat_ok()) and Time.get_ticks_msec() / 1000.0 >= _mb_req_after:
		_mb_apply_req()   # no music / no beat clock: don't wait for a bar
	if _acc_req != "-" and not (_music_on and _beat_ok()):
		_acc_apply_req()
	var atgt := 1.0 if _acc_up else 0.0
	if _acc_g != atgt:
		_acc_g = minf(_acc_g + delta / ACC_FADE_IN, 1.0) if _acc_up else maxf(_acc_g - delta / ACC_FADE_OUT, 0.0)
	if _acc_g <= 0.0 and not _acc_up:
		_acc_cur = ""
	_acc_mul = move_toward(_acc_mul, db_to_linear(ACC_UNDER_THEME_DB) if (_mb_cur != "" and _mb_g > 0.0) else 1.0, delta)
	var tgt := 1.0 if _mb_up else 0.0
	if _mb_g != tgt:
		_mb_g = minf(_mb_g + delta / MB_FADE_IN, 1.0) if _mb_up else maxf(_mb_g - delta / MB_FADE_OUT, 0.0)
	_mb_lift = move_toward(_mb_lift, db_to_linear(MB_RAGE_DB) if _mb_rage_on else 1.0, delta)
	if is_equal_approx(_mb_g * _mb_lift, _mb_applied) and is_equal_approx(_acc_g * _acc_mul, _acc_applied):
		return
	_mb_applied = _mb_g * _mb_lift
	_acc_applied = _acc_g * _acc_mul
	var syncs: Array = _endless_syncs.values()
	if _fight_sync:
		syncs.append(_fight_sync)
	for sy in syncs:
		var m: Dictionary = sy.get_meta("mb", {})
		for kind in m:
			sy.set_sync_stream_volume(int(m[kind]), _mb_db_for(kind))
	if _mb_g <= 0.0 and not _mb_up:
		_mb_cur = ""


## ---- Versus ----------------------------------------------------------------------------------
func _vs_const(g, cname: String, def: float) -> float:
	var sc = g.get_script() if (g is Object and is_instance_valid(g)) else null
	if sc is Script:
		var m: Dictionary = (sc as Script).get_script_constant_map()
		if m.has(cname) and (m[cname] is float or m[cname] is int):
			return float(m[cname])
	return def


func _vs_arm(after: float) -> void:
	var bl := _beat_len(_cur_key) * 2.0 if _beat_ok() else 0.7
	_vs_cd_step = clampf(bl, 0.3, maxf((after - 0.2) / 3.0, 0.3))
	_vs_cd_at = _vs_t + after
	_vs_cd_next = 0
	while _vs_cd_next < 3 and _vs_cd_at - float(3 - _vs_cd_next) * _vs_cd_step < _vs_t:
		_vs_cd_next += 1   # too late for "3" (short gap): start at "2"


## Is the running game a versus match? (game ref, else first node in group "game")
func _versus_now() -> bool:
	var g = _game_node()
	return g != null and is_instance_valid(g) and g.get("versus") == true


## Stop pool voices currently playing one of `key`'s streams.
func _stop_key_voices(key: String) -> void:
	if not _bank.has(key):
		return
	var arr: Array = _bank[key]
	for pl in _pool:
		if pl.playing and pl.stream in arr:
			pl.stop()


## Versus end screen: versus.gd (Build) times the podium entries itself (last places first) and calls
## stats_tick(i) per entry / stats_done(1) for the winner. Within VS_END_WINDOW after vs_match_won those
## are played as vs_podium thumps (v0 low places, v1 2nd, v2 winner) + go_mvp crown in the winner's voice.
const VS_END_WINDOW := 4.0
var _vs_end_t := -100.0
var _vs_end_winner := -1
var _vs_end_n := 0


## Grabscher release at `pos`: still HOLDing with grab time left -> freed early (Input escape calls
## _release() directly; struggle() plays gr_break itself, the following release is throttled away).
func _gr_early_release(pos: Vector3) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node3D):
			continue
		var sc = e.get_script()
		if sc == null or not String(sc.resource_path).ends_with("grabscher.gd"):
			continue
		if e.global_position.distance_to(pos) > 0.3:
			continue
		var sm = sc.get_script_constant_map().get("S")
		var hold := int(sm.get("HOLD", -99)) if sm is Dictionary else -99
		var tm = e.get("timer")
		return e.get("state") == hold and (tm is float) and tm > 0.05
	return false


## waves.theme_wave(n, theme) (emitted right before music_wave(n) of the same wave).
func _on_theme_wave(_n = 0, theme = "") -> void:
	_theme_set(String(theme) if (theme is String or theme is StringName) else "")


## Re-read waves.wave_theme (music_wave(n) runs for every wave; "" -> layer leaves on the next bar).
func _theme_eval() -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	var wv = g.get("waves") if (g is Node and is_instance_valid(g)) else null
	var th = wv.get("wave_theme") if (wv is Node and is_instance_valid(wv)) else null
	if th is String or th is StringName:
		_theme_set(String(th))


func _theme_set(theme: String) -> void:
	var k: String = THEME_LAYER.get(theme, "")
	if k == _theme_layer:
		return
	_theme_layer = k
	_theme_t = Time.get_ticks_msec() / 1000.0
	_mb_kick()


## ---- delayed one-shots (real time, keeps running while paused) ------------------------------
var _sched: Array = []   # [due (s), name, v]
func _sched_add(delay: float, sname: String, v: int = -1) -> void:
	_sched.append([Time.get_ticks_msec() / 1000.0 + delay, sname, v])


## ---- boss telegraph (diaphragm_boss / wasabi_whale, group "bosses", polled – no hook needed) ------
## phase -> TELL (TELL_TIME 0.85 s): boss_tell at the boss, v by tell_next (SLAM 1, INHALE/SUCK 2, else 0);
## diaphragm SLAM start (target disc locked, boss jumps): boss_lock v0 at slam_to; whale DIVE last
## 0.55 s (target fixed): boss_lock v1 at dive_to. Untyped + is_instance_valid (bosses get freed).
var _boss_tell_state := {}   # instance id -> [last phase, dive locked]


var _boss_enum_cache := {}   # script path -> phase enum dict
func _boss_phase_enum(b) -> Dictionary:
	var sc = b.get_script()
	if sc == null:
		return {}
	var k: String = sc.resource_path
	if not _boss_enum_cache.has(k):
		var m: Dictionary = sc.get_script_constant_map()
		_boss_enum_cache[k] = m.get("P", {}) if m.get("P") is Dictionary else {}
	return _boss_enum_cache[k]


## ---- Daily challenge modifier ------------------------------------------------------------------
## game.daily_mod_set(id) (emitted deferred at setup, so game.daily_mod is also read when the game node is
## found): stinger mod_<id> (unknown id -> mod_generic) on the next beat, transposed to the music key,
## + cheap Music-bus colour (no new stems): eiszeit reverb + high shelf up, nachtschicht high shelf down
## (dark/muffled), glaskanone mild overdrive; dauerhicks/gurkenregen/turbo: none (turbo pitch would detune
## the key-matched stingers). Cleared when the game node changes/is freed or a new mod is set.
const MOD_KNOWN := ["eiszeit", "nachtschicht", "glaskanone", "dauerhicks", "turbo", "gurkenregen"]
var _mod_id := ""
var _mod_game_id := 0
var _mod_pending := ""
var _mod_pending_t := 0.0
var _mod_fx: Array = []


func _on_daily_mod_set(id = "") -> void:
	var m: String = String(id) if (id is String or id is StringName) else ""
	if m == "" or m == _mod_id:
		return
	_mod_clear_fx()
	_mod_id = m
	_mod_pending = "mod_" + m if MOD_KNOWN.has(m) else "mod_generic"
	_mod_pending_t = Time.get_ticks_msec() / 1000.0
	_mod_apply_fx(m)


func _mod_apply_fx(m: String) -> void:
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b == -1:
		return
	var fx: Array = []
	match m:
		"eiszeit":
			var rv := AudioEffectReverb.new()
			rv.room_size = 0.55
			rv.damping = 0.3
			rv.wet = 0.12
			rv.dry = 1.0
			var hs := AudioEffectHighShelfFilter.new()
			hs.cutoff_hz = 6000.0
			hs.gain = 1.4
			fx = [rv, hs]
		"nachtschicht":
			var hs := AudioEffectHighShelfFilter.new()
			hs.cutoff_hz = 2500.0
			hs.gain = 0.45
			fx = [hs]
		"glaskanone":
			var d := AudioEffectDistortion.new()
			d.mode = AudioEffectDistortion.MODE_OVERDRIVE
			d.drive = 0.12
			d.pre_gain = 0.0
			d.post_gain = -2.0
			d.keep_hf_hz = 16000.0
			fx = [d]
	for e in fx:
		AudioServer.add_bus_effect(b, e)
		_mod_fx.append(e)


func _mod_clear_fx() -> void:
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b != -1:
		for i in range(AudioServer.get_bus_effect_count(b) - 1, -1, -1):
			if _mod_fx.has(AudioServer.get_bus_effect(b, i)):
				AudioServer.remove_bus_effect(b, i)
	_mod_fx.clear()


## Active daily modifier id ("" if none) as Sfx sees it.
func daily_mod() -> String:
	return _mod_id


## ---- Versus power-ups --------------------------------------------------------------------------
## powerup_turbo/_schild start a quiet loop on the player (duration = Core's 6 s / 8 s, refreshed on re-pickup,
## node-bound = freed-safe); shield_break and powerup_changed(kind, false) stop it early.
var _pu_loops := {}   # "turbo:<instance id>" -> loop handle


## ---- game over / stats screen loop ----------------------------------------------------------
## game.run_stats_ready(stats) (Core, right before game_over): arms the stats screen; if no
## music_game_over() follows within 0.5 s, the game_over jingle (+ highscore on a table rank) is played here.
func _on_run_stats_ready(stats = null) -> void:
	_run_stats = stats if stats is Array else []
	for e in _run_stats:
		if e is Dictionary and (e.get("record") == true or e.get("new_record") == true or e.get("highscore") == true):
			_go_record = true
	if _stats_state == 0 and _go_pending_t < 0.0:
		_go_pending_t = Time.get_ticks_msec() / 1000.0


## Is the stats-screen loop playing? (game over screen)
func stats_music_playing() -> bool:
	return _stats_state == 2 and _stats_player != null and _stats_player.playing


## Is the mini-boss layer audible right now? (kind or "")
func miniboss_layer() -> String:
	return _mb_cur if _mb_g > 0.01 else ""


## ---- perks ---------------------------------------------------------------------------------
func _perk_timeout_s() -> float:
	var g = _game_ref.get_ref() if _game_ref else null
	if g and is_instance_valid(g) and g.get_script():
		return float(g.get_script().get_script_constant_map().get("PERK_TIMEOUT", 8.0))
	return 8.0


func _on_perk_offer(a = null, _ids = null) -> void:
	var pid := _as_pid(a)
	if pid < 0:
		return   # freed node / garbage
	var now := Time.get_ticks_msec() / 1000.0
	_perk_deadline[pid] = now + _perk_timeout_s()
	# several players offered in the same frame/round -> one jingle
	if _perk_offer_pending < 0.0 and now - _perk_offer_last > 2.0:
		_perk_offer_pending = now


## Arena stinger key that belongs to a music key ("" for boss/title/...).
func _arena_stinger_for(k: String) -> String:
	if k.begins_with("night_s"):
		return "arena_nachtmarkt"
	if _is_ice_key(k):
		return "arena_eisdiele"
	if k == "fight" or k.begins_with("endless_s"):
		return "arena_kueche"
	return ""


func _key_stage(k: String) -> int:
	var i := k.rfind("_s")
	return clampi(k.substr(i + 2, 1).to_int(), 0, SfxGen.ENDLESS_STAGES) if i >= 0 else 0


func _free_music_player() -> AudioStreamPlayer:
	var best: AudioStreamPlayer = null
	for mp in _music_players:
		if mp == _music_player and mp.playing:
			continue
		if not mp.playing:
			return mp
		if best == null or float(mp.get_meta("x")) < float(best.get_meta("x")):
			best = mp
	if best == null:
		best = _music_players[0] if _music_players[0] != _music_player else _music_players[1]
	best.stop()
	return best


func _fade_all_out() -> void:
	for mp in _music_players:
		if mp.playing:
			mp.set_meta("dir", -1.0 * XFADE / MUSIC_FADE_OUT)


func _update_fades(delta: float) -> void:
	var base := music_volume_db + _wave_boost_db + _mheat_comp_db + _blift_comp_db + _pause_db + maxf(minf(_duck_db, _dyn_duck_db), MUSIC_DUCK_FLOOR_DB) + linear_to_db(maxf(get_category_volume("music"), 0.0001))
	for mp in _music_players:
		var x: float = mp.get_meta("x")
		var dir: float = mp.get_meta("dir")
		if dir != 0.0:
			x = clampf(x + dir * delta / XFADE, 0.0, 1.0)
			mp.set_meta("x", x)
			if (dir > 0.0 and x >= 1.0) or (dir < 0.0 and x <= 0.0):
				mp.set_meta("dir", 0.0)
				if x <= 0.0:
					mp.stop()
		var g := sin(x * PI * 0.5)
		mp.volume_db = base + linear_to_db(maxf(g, 0.0001))
	if _jingle_player and _jingle_player.playing:
		pass




# ---------------------------------------------------------------- internals

func _oh_state(pid: int) -> Dictionary:
	if _oh.has(pid):
		return _oh[pid]
	var st := {"on": false, "kon": false, "sv": 0.0, "kv": 0.0}
	for k in ["steam", "kettle"]:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = _sfx_bus
		p3.attenuation_model = attenuation_model
		p3.unit_size = unit_size
		p3.max_distance = max_distance
		p3.panning_strength = panning_strength
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p3)
		var p2 := AudioStreamPlayer.new()
		p2.bus = _sfx_bus
		add_child(p2)
		st[k + "3"] = p3
		st[k + "2"] = p2
	_oh[pid] = st
	return st


func _oh_pos(pid: int) -> Variant:
	var v = _player_nodes.get(pid)
	if v is Vector3:
		return v
	if v is WeakRef:
		var n = v.get_ref()
		if n is Node3D and is_instance_valid(n) and n.is_inside_tree():
			return n.global_position + Vector3.UP
	return null


## ---- sprint -------------------------------------------------------------------
## Manual sprint state (optional; the "players" group is polled automatically).
func set_sprint(pid: int, on: bool, node = null) -> void:
	_sprint_manual[pid] = {"on": on, "node": weakref(node) if node is Node3D else null}


## ---- pickups / hiccup modes ---------------------------------------------------
## Hiccup mode for a player: "pickle" (sour, fast, high) or "" (normal); dur <= 0 = until reset.
func set_hicks_mode(pid: int, mode: String, dur: float = PICKLE_TIME) -> void:
	if mode == "":
		_hicks_mode.erase(pid)
		return
	var now := Time.get_ticks_msec() / 1000.0
	_hicks_mode[pid] = {"mode": mode, "until": now + dur if dur > 0.0 else -1.0}


func hicks_mode(pid: int) -> String:
	if not _hicks_mode.has(pid):
		return ""
	var m: Dictionary = _hicks_mode[pid]
	if m.until > 0.0 and Time.get_ticks_msec() / 1000.0 >= float(m.until):
		_hicks_mode.erase(pid)
		return ""
	return m.mode


## Semitones from C to the running music's key (folded to -6..+6).
func _chain_semis() -> int:
	var k := _cur_key if _music_on else ""
	var st := 0
	if k.begins_with("endless_s"):
		st = k.substr(9, 1).to_int()
	elif k.begins_with("night_s"):
		st = k.substr(7, 1).to_int()
	elif _is_ice_key(k):
		st = k.substr(5, 1).to_int()
	elif k.begins_with("boss_p"):
		st = 4 + int(SfxGen.BOSS_TRANSPOSE[clampi(k.substr(6).to_int(), 1, 4) - 1])
	elif k.begins_with("whale_p"):
		st = 3 + int(SfxGen.WHALE_TRANSPOSE[clampi(k.substr(7).to_int(), 1, 4) - 1])
	if st > 6:
		st -= 12
	return st


## Number -> int, player node with numeric pid -> pid, anything else -> -1 (never crashes).
func _as_pid(x) -> int:
	if x is int:
		return x
	if x is float:
		return int(x)
	if typeof(x) == TYPE_OBJECT and is_instance_valid(x) and "pid" in x:
		var v = x.get("pid")
		if v is int or v is float:
			return int(v)
	return -1


## Valid (not freed) Node or null – safe for previously freed instances.
func _live_node(x) -> Node:
	if typeof(x) != TYPE_OBJECT or not is_instance_valid(x):
		return null
	return x as Node


## ---- tutorial hint blip: automatic for hint banners/overlays ----------------------------------------
## tutorial_hint plays when a hint overlay enters the tree: CanvasLayer/Control named InputHint* (inputs.gd
## _show_hint banners), *TutorialOverlay* / *TutorialHint* / *HintOverlay*, or any node in group
## "tutorial_hint"; overlays with a signal hint_shown / tutorial_hint / hint get it connected. The
## Tutorial step node (tutorial.gd) keeps its own tutorial_prompt. Manual: Sfx.play("tutorial_hint").
const HINT_NAMES := ["InputHint", "TutorialOverlay", "TutorialHint", "HintOverlay"]
const HINT_SIGNALS := ["hint_shown", "tutorial_hint", "hint"]
const HINT_REPEAT_WINDOW := 20.0      # s: hints closer than this count as repeats
const HINT_REPEAT_DB := 1.5           # each repeat this much softer ...
const HINT_REPEAT_MAX_DB := 4.5       # ... down to this
var _hint_last := -100.0
var _hint_rep := 0
var _hint_vi := 0


## ---- group cache (perf): per-frame scans used get_nodes_in_group every frame. Cached per group, refreshed
## when a node of that group enters/leaves the tree (node_added immediately + deferred after _ready, which is
## where add_to_group happens; node_removed) and at the latest every GRP_TTL_FRAMES frames (add/remove_from_group at
## runtime, e.g. players on down/revive). Callers keep is_instance_valid + is_in_group checks while iterating.
const GRP_TTL_FRAMES := 15   # ~0.25 s at 60 fps (frame-based: no clock read per call)
var _grp_c := {}          # group -> Array (do not mutate)
var _grp_dirty := {}      # group -> true
var _grp_fr := {}         # group -> process frame of the last refresh
var _grp_hooked := false


func _grp(g: String) -> Array:
	if not is_inside_tree():
		return []
	if not _grp_hooked:
		_grp_hooked = true
		if not get_tree().node_removed.is_connected(_grp_on_removed):
			get_tree().node_removed.connect(_grp_on_removed)
	var f := Engine.get_process_frames()
	if not _grp_dirty.has(g) and f - int(_grp_fr.get(g, -100000)) < GRP_TTL_FRAMES:
		return _grp_c[g]
	_grp_c[g] = get_tree().get_nodes_in_group(g)
	_grp_fr[g] = f
	_grp_dirty.erase(g)
	return _grp_c[g]


## Live game node: weak ref first, else the cached "game" group.
func _game_node():
	var g = _game_ref.get_ref() if _game_ref else null
	if g != null and is_instance_valid(g) and g.is_inside_tree():
		return g
	for n in _grp("game"):
		if is_instance_valid(n) and n.is_in_group("game"):
			return n
	return null


func _grp_mark(n) -> void:
	if not is_instance_valid(n):
		return
	for g in _grp_c:
		if n.is_in_group(g):
			_grp_dirty[g] = true


func _grp_on_removed(n) -> void:
	_grp_mark(n)
