extends "res://scripts/audio/sfx_teile/sfx_3.gd"
## Teil 4 von res://scripts/audio/sfx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	_connect_ui_inputs.call_deferred()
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
	for i in 3:
		var mp := AudioStreamPlayer.new()
		mp.bus = _music_bus
		mp.volume_db = -80.0
		mp.set_meta("x", 0.0)      # equal-power fade position 0..1 (gain = sin(x*pi/2))
		mp.set_meta("dir", 0.0)    # +1 fading in, -1 fading out, 0 steady
		add_child(mp)
		_music_players.append(mp)
	_music_player = _music_players[0]
	_jingle_player = AudioStreamPlayer.new()
	_jingle_player.bus = _music_bus
	add_child(_jingle_player)
	_stats_player = AudioStreamPlayer.new()
	_stats_player.bus = _music_bus
	_stats_player.volume_db = -80.0
	add_child(_stats_player)
	_load_bank()
	_load_music()
	_report_load()
	_connect_inputs.call_deferred()
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") != -1 else _music_bus
	add_child(_ambient_player)
	if _music.has("ambient"):
		_ambient_player.stream = _music["ambient"]
	_ambient_night_player = AudioStreamPlayer.new()
	_ambient_night_player.bus = _ambient_player.bus
	add_child(_ambient_night_player)
	_ambient_ice_player = AudioStreamPlayer.new()
	_ambient_ice_player.bus = _ambient_player.bus
	add_child(_ambient_ice_player)
	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = _ambient_player.bus
	add_child(_wind_player)
	load_settings()


func _process(delta: float) -> void:
	if not _join_q.is_empty():
		_join_tick()
	var prof := profile_enabled
	if prof:
		_prof_last = Time.get_ticks_usec()
		_prof["frames"] = int(_prof.get("frames", 0)) + 1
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
	if prof: _pt("render")
	_update_music()
	if prof: _pt("music")
	_update_beat()
	if prof: _pt("beat")
	_flush_jitter()
	_update_duck(delta)
	_update_dyn_duck(delta)
	if prof: _pt("dyn_duck")
	_update_fades(delta)
	if prof: _pt("fades")
	_update_ambient(delta)
	_update_wind(delta)
	_update_title_guard()
	if prof: _pt("ambient")
	_update_overheat(delta)
	if prof: _pt("overheat")
	_update_frost(delta)
	if prof: _pt("frost")
	_update_sprint(delta)
	_update_air(delta)
	_update_edge(delta)
	_update_heart(delta)
	if prof: _pt("sprint")
	_update_game_hooks(delta)
	_update_tutorial()
	if prof: _pt("hooks")
	_update_loops(delta)
	if prof: _pt("loops")
	_update_music_heat(delta)
	_update_boss_lift(delta)
	_update_music_rhythm(delta)
	if prof: _pt("music_heat")
	_update_announce()
	_sweep_arena_loops()
	_update_perks()
	_update_mb(delta)
	_update_stats(delta)
	_update_versus(delta)
	_update_sched()
	_update_boss_tell()
	_update_mod()
	_update_highscore()
	_update_pause(delta)
	if _save_due > 0.0 and Time.get_ticks_msec() / 1000.0 >= _save_due:
		save_settings()
	if prof: _pt("misc")


## Back to the title (pause menu / game over / scene change): title.gd _ready asks for "title", but the old
## game node's NOTIFICATION_PREDELETE (game.gd _notification -> Sfx.music(false)) can land AFTER that and the
## title stayed silent. For the first seconds of a title scene, music that got switched off is restarted;
## the arena ambience fades out on entering the title.
func _update_title_guard() -> void:
	var cs := get_tree().current_scene if is_inside_tree() else null
	if cs == null:
		return
	var id := cs.get_instance_id()
	if id != _title_scene_id:
		_title_scene_id = id
		var sc = cs.get_script()
		_title_guard_until = Time.get_ticks_msec() / 1000.0 + TITLE_GUARD_S if (sc is Script and (sc as Script).resource_path.ends_with("ui/title.gd")) else -1.0
		if _title_guard_until > 0.0:
			ambient(false)   # quit via pause menu never stops the arena ambience (game over does)
	if _title_guard_until > 0.0 and not _music_on and Time.get_ticks_msec() / 1000.0 < _title_guard_until:
		music_track("title")


func _update_edge(delta: float) -> void:
	_edge_acc += delta
	if _edge_acc < EDGE_SCAN:
		return
	var dt := _edge_acc
	_edge_acc = 0.0
	var g = _game_node()
	var gh_ok: bool = g != null and g.has_method("ground_height")
	var now := Time.get_ticks_msec() / 1000.0
	for p in _grp("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or not p.is_in_group("players"):
			continue
		var pv = p.get("pid")
		if not pv is int:
			continue
		var cb := p as CharacterBody3D
		var es: Dictionary = _edge.get(pv, {})
		if es.is_empty():
			es = {"near": 0.0, "away": 9.0, "armed": true, "t": -99.0, "fall": false, "voice": null}
			_edge[pv] = es
		var pos := cb.global_position
		# below the arena floor: falling out (fell_out comes at player.FALL_RESPAWN_Y)
		if pos.y < VOID_Y and cb.velocity.y < -1.0 and p.get("alive") != false:
			if not es["fall"]:
				es["fall"] = true
				es["voice"] = _play_tracked("fall_warn", p, pv)
		elif es["fall"] and pos.y >= 0.0:
			_fall_warn_stop(pv)   # caught (or respawned without fell_out)
		if not gh_ok or p.get("alive") == false or not cb.is_on_floor() or pos.y < EDGE_MIN_Y:
			es["near"] = 0.0
			es["away"] = float(es["away"]) + dt
			if float(es["away"]) >= EDGE_REARM:
				es["armed"] = true
			continue
		var hv := Vector2(cb.velocity.x, cb.velocity.z)
		var near := false
		if hv.length() < EDGE_SLOW:
			var dirs: Array = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
			if hv.length() > 0.4:
				dirs = [hv.normalized()]
			for d in dirs:
				var q := Vector3(pos.x + d.x * EDGE_PROBE, pos.y, pos.z + d.y * EDGE_PROBE)
				if pos.y - float(g.ground_height(q)) >= EDGE_DROP:
					near = true
					break
		if near:
			es["away"] = 0.0
			es["near"] = float(es["near"]) + dt
			if es["armed"] and float(es["near"]) >= EDGE_HOLD and now - float(es["t"]) >= EDGE_THROTTLE:
				es["armed"] = false
				es["t"] = now
				play("edge_teeter", p, pv)
		else:
			es["near"] = 0.0
			es["away"] = float(es["away"]) + dt
			if float(es["away"]) >= EDGE_REARM:
				es["armed"] = true


## Signal autoconnect for one player node; returns whether it has fell_out (-> no teleport fallback).
func _air_connect(p) -> bool:
	if _air_conn.size() > 32:
		for id in _air_conn.keys():
			if not is_instance_id_valid(id):
				_air_conn.erase(id)
	if p.has_signal("jumped") and not p.is_connected("jumped", _on_jumped):
		p.connect("jumped", _on_jumped)
	if p.has_signal("jumped"):
		_jump_api = true
	if p.has_signal("landed") and not p.is_connected("landed", _on_landed):
		p.connect("landed", _on_landed)
	if p.has_signal("landed"):
		_land_api = true
	for sn in ["stomped", "stomp"]:
		if p.has_signal(sn) and not p.is_connected(sn, _on_stomped):
			p.connect(sn, _on_stomped)
	var fell: bool = p.has_signal("fell_out")
	if fell and not p.is_connected("fell_out", _on_fell_out):
		p.connect("fell_out", _on_fell_out)
	return fell


func _update_air(delta: float) -> void:
	if not is_inside_tree():
		return
	for p in _grp("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or not p.is_in_group("players"):
			continue
		var pid_i: int = p.get_instance_id()
		if not _air_conn.has(pid_i):
			_air_conn[pid_i] = _air_connect(p)   # once per player instance (was: has_signal/is_connected x5 per frame)
		var fell_api: bool = _air_conn[pid_i]
		var pv = p.get("pid")
		if not pv is int or p.get("alive") == false:
			continue
		var cb := p as CharacterBody3D
		var y: float = cb.global_position.y
		var ps: Dictionary = _pst.get(pv, {})
		if ps.is_empty():
			ps = {"y": y, "acc": 0.0}
			_pst[pv] = ps
		# fall_respawn: player.fell_out (core 9734285) plays it directly (_on_fell_out); the teleport detection
		# (y < -2 jumps up onto the surface in one frame) is only the fallback for builds without the signal.
		if not fell_api and float(ps["y"]) < -2.0 and y - float(ps["y"]) > RESPAWN_JUMP_Y:
			_fall_respawn_play(p, pv)
		ps["y"] = y
		# platform steps (wood / metal / ice by arena), only while walking on something above the ground
		var hv := Vector2(cb.velocity.x, cb.velocity.z).length()
		if y > STEP_MIN_Y and hv > STEP_MIN_SPEED and cb.is_on_floor():
			ps["acc"] = float(ps["acc"]) + hv * delta
			if float(ps["acc"]) >= STEP_STRIDE:
				ps["acc"] = 0.0
				_air_play("plat_step", p, _step_mat() * 4 + _rr_next(4, "plat_step:%d" % int(pv)))
		else:
			ps["acc"] = minf(float(ps["acc"]), STEP_STRIDE * 0.6)   # first step comes soon after stepping up
		if _jump_api and _land_api:
			continue   # Core signals drive jump/land: no fallback detection (no doubles)
		var vy: float = cb.velocity.y
		if not _air.has(pv):
			_air[pv] = {"vy": vy, "air": false, "peak": y}
			continue
		var st: Dictionary = _air[pv]
		var pvy: float = st["vy"]
		if vy > JUMP_AUTO_VY and vy > pvy + 4.0 and not _jump_api:   # jump impulse (also out of a hiccup hop)
			_air_play("jump", p, -1)
		if not st["air"]:
			if vy > 0.5 or vy < -2.0:   # take-off (jump/hop) or walked off a ledge
				st["air"] = true
				st["peak"] = y
		else:
			st["peak"] = maxf(float(st["peak"]), y)
			if pvy < -2.5 and vy > pvy + 2.0:   # fall stopped by a floor
				st["air"] = false
				var h: float = float(st["peak"]) - y
				if h >= LAND_AUTO_MIN_H and not _land_api:
					_air_play("land", p, 0 if h < LAND_H[0] else (1 if h < LAND_H[1] else 2))
			elif absf(vy) < 0.05 and absf(pvy) < 0.05:
				st["air"] = false
		st["vy"] = vy


## game.boss_phase_changed(boss, n) (Core): shockwave hit at the boss + phase music. music_boss_phase dedups the
## stinger when the boss already pushed the same phase itself. Untyped: boss may already be freed.
func _on_boss_phase_changed(boss = null, n = 0) -> void:
	var ph: int = int(n) if (n is int or n is float) else 0
	if ph < 2:
		return
	var pos = null
	if is_instance_valid(boss) and boss is Node3D:
		pos = (boss as Node3D).global_position
		if _boss_variant == "" and _last_track == "boss":
			_boss_variant = _detect_boss_variant()
	play("boss_phase", pos, ph - 2)
	music_boss_phase(ph)


func music_boss_phase(phase: int, stinger: bool = true) -> void:
	phase = clampi(phase, 1, SfxGen.BOSS_PHASES)
	if _last_track == "boss" and _boss_variant == "":
		_boss_variant = _detect_boss_variant()
	var changed := phase != _boss_phase
	_boss_phase = phase
	if changed and stinger:
		play("boss_stinger", null, phase)
	if _music_on and _last_track == "boss":
		_request(_track_key("boss"))


## Announcer: kind "wave" (arg = wave number), "boss", "last_player" (arg = pid), "revive" (arg = pid).
func announce(kind: String, arg := -1) -> void:
	var k := kind.to_lower()
	k = ANNOUNCE_KINDS.get(k, ALIASES.get(k, k))
	if k == "announce_revive":   # player.gd:401 revive() -> revive sound at the player (after it rejoined "players")
		call_deferred("_on_revived", arg)
	if not k.begins_with("announce_"):
		push_warning("Sfx: unknown announce '%s'" % kind)
		return
	_ann_request(k, arg)


func _update_announce() -> void:
	if _ann_queue.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _ann_busy_until:
		return
	while not _ann_queue.is_empty():
		var it: Dictionary = _ann_queue.pop_front()
		if it.key == "boss_stinger" or now - float(it.t) <= float(ANNOUNCE_MAX_WAIT.get(it.key, 4.0)):
			_ann_play(it)
			return


## Fade the music out and play the sad game-over jingle on the Music bus (no loop).
func music_game_over() -> void:
	_go_pending_t = -1.0
	if _stats_state != 0 and _jingle_player and _jingle_player.playing and _jingle_player.get_meta("key", "") == "game_over":
		return   # already running (run_stats_ready fallback or double call)
	_play_jingle("game_over")
	_stats_state = 1
	_stats_t = 0.0
	_stats_g = 0.0
	var g := get_tree().get_first_node_in_group("game") if is_inside_tree() else null
	_stats_game = weakref(g) if g else null


## Fade the music out and play the victory jingle on the Music bus (no loop).
func music_victory() -> void:
	_play_jingle("victory")


func ambient(on: bool) -> void:
	if _ambient_player == null:
		return
	if on:
		if _render_queue.has("ambient"):   # fallback: render it next
			_render_queue.erase("ambient")
			_render_queue.push_front("ambient")
		if _ambient_player.stream == null and _music.has("ambient"):
			_ambient_player.stream = _music["ambient"]
		if not _ambient_player.playing and _ambient_player.stream:
			_ambient_player.play()
		_amb_dir = 1.0
	else:
		_amb_dir = -1.0


func _update_ambient(delta: float) -> void:
	if _ambient_player == null:
		return
	if _amb_dir != 0.0:
		_amb_x = clampf(_amb_x + _amb_dir * delta / AMBIENT_FADE, 0.0, 1.0)
		if _amb_x <= 0.0 and _amb_dir < 0.0:
			_amb_dir = 0.0
			_ambient_player.stop()
		elif _amb_x >= 1.0 and _amb_dir > 0.0:
			_amb_dir = 0.0
	# fallback-rendered stream may arrive later
	if _amb_x > 0.0 and not _ambient_player.playing and _music.has("ambient"):
		_ambient_player.stream = _music["ambient"]
		_ambient_player.play()
	var g := sin(_amb_x * PI * 0.5) * maxf(get_category_volume("ambience"), 0.0)
	# arena crossfade kitchen <-> night market <-> eisdiele (equal power: gains = sqrt of weights)
	_amb_night = move_toward(_amb_night, 1.0 if _night else 0.0, delta / AMBIENT_FADE)
	_amb_ice = move_toward(_amb_ice, 1.0 if _ice else 0.0, delta / AMBIENT_FADE)
	var gk := sqrt(clampf(1.0 - _amb_night - _amb_ice, 0.0, 1.0))
	var gn := sqrt(_amb_night)
	var gi := sqrt(_amb_ice)
	# ducked with the music (stingers) + SFX-density sidechain; SFX itself is never ducked
	var amb_target := minf(_duck_db, _dyn_duck_db * (1.0 + AMB_SIDECHAIN_DB / DYN_DUCK_MAX_DB))
	_amb_duck_db = maxf(amb_target, -12.0)
	var base := ambient_volume_db + lerpf(-9.0, 3.0, _amb_intensity) + _amb_duck_db
	_ambient_player.volume_db = base + linear_to_db(maxf(g * gk, 0.0001))
	if _ambient_night_player:
		var want := _amb_x > 0.0 and gn > 0.001 and _music.has("ambient_night")
		if want and not _ambient_night_player.playing:
			_ambient_night_player.stream = _music["ambient_night"]
			_ambient_night_player.play()
		elif not want and _ambient_night_player.playing:
			_ambient_night_player.stop()
		_ambient_night_player.volume_db = base + NIGHT_AMB_DB + linear_to_db(maxf(g * gn, 0.0001))
	if _ambient_ice_player:
		var want_i := _amb_x > 0.0 and gi > 0.001 and _music.has("ambient_ice")
		if want_i and not _ambient_ice_player.playing:
			_ambient_ice_player.stream = _music["ambient_ice"]
			_ambient_ice_player.play()
		elif not want_i and _ambient_ice_player.playing:
			_ambient_ice_player.stop()
		_ambient_ice_player.volume_db = base + ICE_AMB_DB + linear_to_db(maxf(g * gi, 0.0001))


func _update_beat() -> void:
	if not _beat_ok():
		_beat_idx = -1
		_beat_player = null
		if not _music_on:
			_beat_song = ""
		return
	if _bk_key != _cur_key:   # per-track constants, cached (this runs every frame)
		_bk_key = _cur_key
		_bk_fam = _song_family(_cur_key)
		_bk_bl = _beat_len(_cur_key)
		_bk_per_loop = SfxGen.MUSIC_STEPS / int(SfxGen.STEPS_PER_BEAT.get(_cur_key, 4))
	var fam := _bk_fam
	if fam != _beat_song:
		_beat_song = fam
		_beat_n = -1
		_bar_n = -1
		_beat_player = null
	var bl := _bk_bl
	var per_loop: int = _bk_per_loop
	var p := _music_heard_pos()
	var idx := int(p / bl) % per_loop
	if _beat_player != _music_player or _beat_key != _cur_key:
		# new player (switch/crossfade/tempo change): wait until it has really been mixed
		# (position starts moving), then fire only if we are right on a fresh beat
		var raw := _music_player.get_playback_position()
		if _beat_wait_player != _music_player:
			_beat_wait_player = _music_player
			_beat_wait_pos = raw
			return
		if raw == _beat_wait_pos:
			return
		_beat_wait_player = null
		var fresh := fposmod(p / bl, 1.0) < 0.25 and idx != _beat_idx
		_beat_player = _music_player
		_beat_key = _cur_key
		_beat_idx = idx
		if fresh:
			_emit_beat(idx)
		return
	if idx == _beat_idx:
		return
	var d := posmod(idx - _beat_idx, per_loop)
	if d > per_loop / 2:
		return   # position jittered backwards (mix chunk boundary): keep the last beat, no double
	if d > 2:
		d = 1   # seek / hitch: don't burst
	for i in d:
		_emit_beat(posmod(idx - d + 1 + i, per_loop))
	_beat_idx = idx


func _emit_beat(idx_in_loop: int) -> void:
	_beat_n += 1
	if idx_in_loop % 4 == 0:
		_bar_n += 1
		_mb_on_bar()
		_rhythm_on_bar()
		bar.emit(_bar_n)
	_mod_on_beat()
	beat.emit(_beat_n)
	if _perk_offer_pending >= 0.0:
		_on_beat_perk()


func _update_music() -> void:
	if not _music_on or _want_key == "" or not _has_stream(_want_key):
		return
	if _cur_key == _want_key and _music_player.playing and _music_player.stream == _stream_for(_cur_key):
		return
	if _jingle_player and _jingle_player.playing and not _music_player.playing and String(_jingle_player.get_meta("key", "")) == "victory":
		return   # let the victory jingle finish; the next wave's music (+ arena stinger) starts right after it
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
		if (_cur_key.begins_with("boss") and _want_key.begins_with("boss")) or (_cur_key.begins_with("whale_p") and _want_key.begins_with("whale_p")) or _cur_key == _want_key:
			start_bar = _switch_bar
	var had_music := _music_player.playing
	_cur_key = _want_key
	_switch_bar = -1
	var np := _free_music_player()
	np.stream = _stream_for(_cur_key)
	np.play(start_bar * _bar_len(_cur_key))
	if had_music:
		_music_player.set_meta("dir", -1.0)      # equal-power crossfade
		np.set_meta("x", 0.0)
	else:
		np.set_meta("x", 0.15)                   # short click-free fade-in
	np.set_meta("dir", 1.0)
	_music_player = np
	if _stinger_pending != "":
		if Time.get_ticks_msec() / 1000.0 > _stinger_until:
			_stinger_pending = ""   # stale (arena changed long ago) -> no late stinger
		elif _stinger_pending == _arena_stinger_for(_cur_key):
			play(_stinger_pending, null, _key_stage(_cur_key))
			_stinger_pending = ""


func _update_versus(delta: float) -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	if g == null or g.get("versus") != true:
		_vs_cd_at = -1.0
		_vs_seen_pending = false
		if _vs_stage != 0 or _want_key.begins_with("versus_s"):
			_vs_stage = 0
			if _music_on and _last_track == "fight" and _want_key.begins_with("versus_s"):
				_request(_track_key("fight"))   # back to coop music
		return
	if _music_on and _last_track == "fight" and not _want_key.begins_with("versus_s"):
		_vs_stage = 0
		_request(_track_key("fight"))   # versus detected after the music started (bar-synced)
	if not get_tree().paused:
		_vs_t += delta
	# first round: game waits VS_START_DELAY after the 2nd player (no signal) -> arm on _vs_pending
	var vr = g.get("vs_round")
	var pend: bool = g.get("_vs_pending") == true and (vr is int and vr == 0)
	if pend and not _vs_seen_pending:
		_vs_arm(_vs_const(g, "VS_START_DELAY", 2.0) - 0.3)   # its timer started a bit before we see it
	_vs_seen_pending = pend
	if _vs_cd_at >= 0.0 and _vs_cd_next < 3 and _vs_t >= _vs_cd_at - float(3 - _vs_cd_next) * _vs_cd_step:
		play("versus_round_start", null, _vs_cd_next)
		_vs_cd_next += 1


func _on_vs_round_started(_round = 0) -> void:
	_vs_cd_at = -1.0
	play("versus_round_start", null, 3)
	var g = _game_ref.get_ref() if _game_ref else null
	_vs_music(g.get("vs_wins") if g else {})


func _on_vs_round_won(pid = -1, wins = {}) -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	var p: int = pid if pid is int else -1
	var need := int(_vs_const(g, "VS_WIN", 3.0))
	if p >= 0 and wins is Dictionary and int(wins.get(p, 0)) >= need:
		return   # match won: vs_match_won follows with the fanfare
	play("versus_round_win", null, p)
	_vs_arm(_vs_const(g, "VS_ROUND_GAP", 3.0))


func _on_vs_match_won(pid = -1, wins = {}) -> void:
	_vs_cd_at = -1.0
	var p: int = int(pid) if (pid is int or pid is float) else -1
	if p < 0 and _jingle_player and _jingle_player.playing and _jingle_player.get_meta("key", "") == "versus_match_win":
		_jingle_player.stop()   # a stray fanfare (e.g. play("versus_match_win") before the signal) never stays
	music_versus_match_win(p)
	if p < 0:
		_stop_key_voices("versus_round_draw")   # versus.gd may have played the round "hm?" first: jingle only
	_vs_end_t = Time.get_ticks_msec() / 1000.0
	_vs_end_winner = p
	_vs_end_n = (wins as Dictionary).size() if wins is Dictionary else 0


func _update_sched() -> void:
	if _sched.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var keep: Array = []
	for e in _sched:
		if now >= float(e[0]):
			play(String(e[1]), null, int(e[2]))
		else:
			keep.append(e)
	_sched = keep
func _update_boss_tell() -> void:
	if not is_inside_tree():
		return
	var bosses := _grp("bosses")
	if bosses.is_empty():
		if not _boss_tell_state.is_empty():
			_boss_tell_state.clear()
		return
	for b in bosses:
		if not is_instance_valid(b) or not (b is Node3D) or not b.is_in_group("bosses") or b.is_queued_for_deletion():
			continue
		var ph = b.get("phase")
		if not ph is int:
			continue
		var pm = _boss_phase_enum(b)
		if pm.is_empty():
			continue
		var id: int = b.get_instance_id()
		var st: Array = _boss_tell_state.get(id, [-1, false])
		var tell_i := int(pm.get("TELL", -99))
		if ph != st[0]:
			if ph == tell_i:
				var nx = b.get("tell_next")
				var v := 0
				if nx is int and nx == int(pm.get("SLAM", -99)): v = 1
				elif nx is int and (nx == int(pm.get("INHALE", -99)) or nx == int(pm.get("SUCK", -99))): v = 2
				play("boss_tell", b, v)
			elif ph == int(pm.get("SLAM", -99)):
				var to = b.get("slam_to")
				play("boss_lock", to if to is Vector3 else b, 0)
			st[1] = false
			st[0] = ph
		if ph == int(pm.get("DIVE", -99)) and not st[1]:
			var pt = b.get("ptimer")
			if pt is float and pt <= 0.55:
				st[1] = true
				var dt = b.get("dive_to")
				play("boss_lock", dt if dt is Vector3 else b, 1)
		_boss_tell_state[id] = st


func _mod_fire() -> void:
	if _mod_pending == "":
		return
	var k := _mod_pending
	_mod_pending = ""
	if not _bank.has(k):
		k = "mod_generic"
	play(k)


## Beat line: play a pending mod stinger on the beat.
func _mod_on_beat() -> void:
	if _mod_pending != "":
		_mod_fire()


func _update_mod() -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	var gid: int = g.get_instance_id() if g else 0
	if gid != _mod_game_id:   # new run / scene reload / back to title
		_mod_game_id = gid
		if _mod_id != "":
			_mod_clear_fx()
			_mod_id = ""
			_mod_pending = ""
		if g:
			var dm = g.get("daily_mod")
			if (dm is String or dm is StringName) and String(dm) != "":
				_on_daily_mod_set(String(dm))
	if _mod_pending != "" and Time.get_ticks_msec() / 1000.0 - _mod_pending_t > 2.0:
		_mod_fire()   # no beat clock (music not running yet): don't wait forever


func _go_fallback() -> void:
	if _go_pending_t < 0.0 or Time.get_ticks_msec() / 1000.0 - _go_pending_t < 0.5:
		return
	_go_pending_t = -1.0
	if _stats_state != 0:
		return
	music_game_over()
	var hs: Script = load(HS_SCRIPT) if ResourceLoader.exists(HS_SCRIPT) else null
	var lr = hs.get("last_rank") if hs else null
	if (lr is int and lr >= 0) or _go_record:
		music_highscore()


func _update_stats(delta: float) -> void:
	_go_fallback()
	if _stats_state == 0 or _stats_player == null:
		return
	var gone := false
	if _stats_game != null:
		var g = _stats_game.get_ref()
		gone = g == null or not is_instance_valid(g) or g.is_queued_for_deletion()
	if _music_on or gone:   # new run / title / scene reload
		_stats_g = maxf(_stats_g - delta / STATS_FADE_OUT, 0.0)
		if _stats_g <= 0.0:
			_stats_player.stop()
			_stats_state = 0
			_go_record = false
	elif _stats_state == 1:
		if _hs_pending or (_jingle_player and _jingle_player.playing):
			_stats_t = 0.0
			return
		_stats_t += delta
		if _stats_t < STATS_GAP:
			return
		if not _music.has("stats_loop"):
			if _render_queue.has("stats_loop"):
				_render_queue.erase("stats_loop")
				_render_queue.push_front("stats_loop")
			return
		_stats_player.stream = _music["stats_loop"]
		_stats_player.play()
		_stats_state = 2
	else:
		_stats_g = minf(_stats_g + delta / STATS_FADE_IN, 1.0)
	if _stats_player.playing:
		_stats_player.volume_db = music_volume_db + linear_to_db(maxf(_stats_g * get_category_volume("music"), 0.0001))


func _on_perk_chosen(a = null, _id = null, level = 1) -> void:
	var pid := _as_pid(a)
	if pid < 0:
		return   # freed node / garbage
	_perk_deadline.erase(pid)
	var lv := int(level) if (level is int or level is float) else 1
	var nd = _player_node(pid) if pid >= 0 else null
	_perk_pick_pid = pid
	play("perk_pick", nd if nd is Node3D and nd.is_inside_tree() else null, maxi(lv, 1))
	_perk_pick_pid = -1


func _on_beat_perk() -> void:
	if _perk_offer_pending >= 0.0:
		_perk_offer_pending = -1.0
		_perk_offer_last = Time.get_ticks_msec() / 1000.0
		play("perk_offer")


func _update_perks() -> void:
	if _perk_offer_pending < 0.0 and _perk_deadline.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _perk_offer_pending >= 0.0 and (not (_music_on and _beat_ok()) or now - _perk_offer_pending > PERK_BEAT_WAIT):
		_on_beat_perk()   # no music / no beat in time -> now
	if _perk_deadline.is_empty():
		return
	var g = _game_ref.get_ref() if _game_ref else null
	var pend = g.get("perk_pending") if g and is_instance_valid(g) else null
	var first := INF
	for pid in _perk_deadline.keys():
		if pend is Dictionary and not pend.has(pid):
			_perk_deadline.erase(pid)   # chosen/cleared without a signal we saw
			continue
		first = minf(first, float(_perk_deadline[pid]))
	if first == INF:
		_perk_tick_sec = -1
		return
	var left := first - now
	var sec := int(ceil(left))
	if left > 0.0 and sec <= PERK_TICKS and sec != _perk_tick_sec:
		_perk_tick_sec = sec
		play("perk_timeout", null, sec)
	elif left <= 0.0:
		_perk_tick_sec = -1


## Per-player overheat loops driven by set_heat (hysteresis, smoothing, shared gain).
func _update_overheat(delta: float) -> void:
	if _heat.is_empty():
		return
	_oh_acc += delta
	if _oh_acc < SLOW_TICK:
		return
	delta = _oh_acc
	_oh_acc = 0.0
	var active := 0
	for pid in _heat:
		var h: float = _heat[pid]
		if h >= OH_OFF or (_oh.has(pid) and _oh[pid].sv > 0.01):
			active += 1
	var share := -OH_SHARE_DB_PER_DOUBLING * log(maxf(active, 1)) / log(2.0)
	var cat := linear_to_db(maxf(get_category_volume("ambient"), 0.0001))
	for pid in _heat:
		var h: float = _heat[pid]
		if not _oh.has(pid) and h < OH_ON:
			continue
		var st := _oh_state(pid)
		if not st.on and h >= OH_ON:
			st.on = true
		elif st.on and h < OH_OFF:
			st.on = false
		if not st.kon and h >= OH_KETTLE_ON:
			st.kon = true
		elif st.kon and h < OH_KETTLE_OFF:
			st.kon = false
		var x := clampf((h - OH_ON) / (1.0 - OH_ON), 0.0, 1.0)
		var kx := clampf((h - OH_KETTLE_ON) / (1.0 - OH_KETTLE_ON), 0.0, 1.0)
		var s_t := lerpf(0.35, 1.0, x) if st.on else 0.0
		var k_t := lerpf(0.5, 1.0, kx) if st.kon else 0.0
		var a := clampf(delta / OH_SMOOTH, 0.0, 1.0)
		st.sv += (s_t - st.sv) * a
		st.kv += (k_t - st.kv) * a
		var pos = _oh_pos(pid)
		var wm: float = float(PLAYER_VOICES[int(pid) % PLAYER_VOICES.size()].get("whistle", 1.0))
		var fr: Dictionary = _frost.get(pid, {})
		if fr.get("on", false):
			share += CLASH_DB   # frost loop on the same player -> mix both quieter
		_oh_drive(st, "steam", st.sv, OH_STEAM_DB + share + cat, lerpf(0.9, 1.35, x) * sqrt(wm), pos)
		_oh_drive(st, "kettle", st.kv, OH_KETTLE_DB + share + cat, lerpf(1.0, 1.12, kx) * wm, pos)


func _oh_drive(st: Dictionary, k: String, lin: float, db: float, pitch: float, pos) -> void:
	var p3: AudioStreamPlayer3D = st[k + "3"]
	var p2: AudioStreamPlayer = st[k + "2"]
	if lin < 0.001:
		if p3.playing:
			p3.stop()
		if p2.playing:
			p2.stop()
		return
	if not _music.has(k):
		if _render_queue.has(k):   # fallback: render it next
			_render_queue.erase(k)
			_render_queue.push_front(k)
		return
	var use: Node = p3 if pos != null else p2
	var other: Node = p2 if pos != null else p3
	if other.playing:
		other.stop()
	if use.stream != _music[k]:
		use.stream = _music[k]
	if pos != null:
		p3.global_position = pos
	use.volume_db = db + linear_to_db(lin)
	use.pitch_scale = pitch
	if not use.playing:
		use.play(_rng.randf_range(0.0, 5.0))


func _update_sprint(delta: float) -> void:
	if not is_inside_tree():
		return
	_sprint_acc += delta
	if _sprint_acc < SPRINT_TICK:
		return
	_sprint_acc = 0.0
	var now := Time.get_ticks_msec() / 1000.0
	var seen := {}
	for n in _grp("players"):
		if not is_instance_valid(n) or not (n is Node3D) or not n.is_in_group("players") or not ("pid" in n):
			continue
		var pid := _as_pid(n.get("pid"))
		if pid < 0:
			continue
		var on: bool = n.get("sprinting") == true and n.get("alive") != false and not n.is_in_group("downed")
		if _sprint_manual.has(pid):
			on = on or bool(_sprint_manual[pid].on)
		seen[pid] = true
		_sprint_step(pid, on, n, now)
		if _ice:
			_slide_step(pid, n)
	for pid in _sprint_manual:   # manual-only players (no node in the group)
		if not seen.has(pid):
			var wr = _sprint_manual[pid].node
			var node = wr.get_ref() if wr is WeakRef else null
			_sprint_step(pid, bool(_sprint_manual[pid].on) and node != null, node, now)
	for pid in _sprint.keys():
		if not seen.has(pid) and not _sprint_manual.has(pid) and _sprint[pid].h >= 0:
			loop_stop(int(_sprint[pid].h))
			_sprint.erase(pid)


func _sprint_step(pid: int, on: bool, node, now: float) -> void:
	var S: Dictionary = _sprint.get(pid, {"on": false, "t_on": -1.0, "t_off": -1.0, "h": -1})
	if on:
		S.t_off = -1.0
		if S.t_on < 0.0:
			S.t_on = now
		if not S.on and now - float(S.t_on) >= SPRINT_ON_DELAY and node is Node3D:
			S.on = true
			play("sprint_start", node, pid)
			S.h = loop_start("sprint", node)
	else:
		S.t_on = -1.0
		if S.on:
			if S.t_off < 0.0:
				S.t_off = now
			if now - float(S.t_off) >= SPRINT_OFF_DELAY:
				S.on = false
				if int(S.h) >= 0:
					loop_stop(int(S.h))
				S.h = -1
	_sprint[pid] = S


## Connect game.pickup / game.sour_changed whenever a (new) game node appears (group "game").
func _update_game_hooks(delta: float) -> void:
	_game_scan_t -= delta
	if _game_scan_t > 0.0 or not is_inside_tree():
		return
	_game_scan_t = 0.5
	var g = _game_node()
	if g and (_tut_ref == null or _tut_ref.get_ref() == null):
		var tut = g.get_node_or_null("Tutorial")
		if tut and "step" in tut:
			_tut_ref = weakref(tut)
			_tut_step = -1
			_tut_done = false
	if g:
		var wv = g.get("waves")
		if wv is Node and is_instance_valid(wv) and wv.has_signal("theme_wave") and not wv.is_connected("theme_wave", _on_theme_wave):
			wv.connect("theme_wave", _on_theme_wave)
		if wv is Node and is_instance_valid(wv) and wv.has_signal("wave_cleared") and not wv.is_connected("wave_cleared", _on_wave_cleared):
			wv.connect("wave_cleared", _on_wave_cleared)
	if g == null or (_game_ref != null and _game_ref.get_ref() == g):
		return
	_game_ref = weakref(g)
	_air.clear()
	_pst.clear()
	_theme_layer = ""
	_stinger_ok_after = Time.get_ticks_msec() / 1000.0 + ARENA_STINGER_QUIET
	_stinger_pending = ""
	for sn in CHAIN_SIGNALS:
		if g.has_signal(sn) and not g.is_connected(sn, _on_chain):
			g.connect(sn, _on_chain)
	for sn in CHAIN_MULTI_SIGNALS:
		if g.has_signal(sn) and not g.is_connected(sn, _on_chain_multi):
			g.connect(sn, _on_chain_multi)
	for sn in REVIVE_SIGNALS:
		if g.has_signal(sn) and not g.is_connected(sn, _on_revived):
			g.connect(sn, _on_revived)
	for sn in PERK_SIGNALS:
		var cb := Callable(self, PERK_SIGNALS[sn])
		if g.has_signal(sn) and not g.is_connected(sn, cb):
			g.connect(sn, cb)
	if g.has_signal("arena_changed") and not g.is_connected("arena_changed", _on_arena):
		g.connect("arena_changed", _on_arena)
	var an = g.get("arena_name")
	if an is String or an is StringName:
		set_arena(String(an))
	if g.has_signal("pickup") and not g.is_connected("pickup", _on_pickup):
		g.connect("pickup", _on_pickup)
	if g.has_signal("sour_changed") and not g.is_connected("sour_changed", _on_sour):
		g.connect("sour_changed", _on_sour)
	if g.has_signal("daily_mod_set") and not g.is_connected("daily_mod_set", _on_daily_mod_set):
		g.connect("daily_mod_set", _on_daily_mod_set)
	for sn in ["vs_round_started", "vs_round_won", "vs_match_won"]:
		var cb := Callable(self, "_on_" + sn)
		if g.has_signal(sn) and not g.is_connected(sn, cb):
			g.connect(sn, cb)
	if g.has_signal("run_stats_ready") and not g.is_connected("run_stats_ready", _on_run_stats_ready):
		g.connect("run_stats_ready", _on_run_stats_ready)
	if g.has_signal("jump_pad_used") and not g.is_connected("jump_pad_used", _on_jump_pad):
		g.connect("jump_pad_used", _on_jump_pad)
	if g.has_signal("boss_phase_changed") and not g.is_connected("boss_phase_changed", _on_boss_phase_changed):
		g.connect("boss_phase_changed", _on_boss_phase_changed)


## ---- hiccup chain ---------------------------------------------------------------
func play_chain(length: int, pids: Array = [], pos = null) -> void:
	length = clampi(length, 2, 4)
	var zapped := 0
	for pid in pids:
		var n = pid if pid is Node3D and is_instance_valid(pid) and pid.is_inside_tree() else _player_node(_as_pid(pid))
		if n:
			play("chain_zap", n)
			zapped += 1
	if zapped == 0:
		play("chain_zap", pos)
	play("chain_chord", null, length)


## Flexible signal handler: (length, pids[, pos]) or (pids[, pos]) or (length).
func _on_chain(a = 2, b = null, c = null) -> void:
	if typeof(a) == TYPE_OBJECT or typeof(b) == TYPE_OBJECT:
		# Core: hicks_chain(a: Node, b: Node, hits) – nodes may already be freed
		var pids: Array = []
		var sum := Vector3.ZERO
		var cnt := 0
		for x in [a, b]:
			var nd := _live_node(x)
			if nd == null:
				continue
			var pid := _as_pid(nd)
			if pid >= 0:
				pids.append(pid)
			if nd is Node3D and nd.is_inside_tree():
				sum += nd.global_position
				cnt += 1
		var n := 2
		if c is int or c is float:
			n = clampi(int(c), 2, 4)
		elif c is Array:
			n = clampi(c.size(), 2, 4)
		if Time.get_ticks_msec() - _chain_multi_ms < CHAIN_DEDUPE_MS:
			return
		# deferred to end of frame so a same-frame hicks_chain_multi can replace it
		if _chain_pending.is_empty():
			call_deferred("_flush_chain")
		_chain_pending.append([n, pids, sum / cnt if cnt > 0 else null])
		return
	if a is Array:
		play_chain(a.size(), a, b if b is Vector3 else null)
	else:
		play_chain(int(a) if (a is int or a is float) else 2, b if b is Array else [], c if c is Vector3 else (b if b is Vector3 else null))


## Revive: (player Node | pid [, ...]) – freed-safe, pid-aware, positional; once per pid per REVIVE_DEDUPE.
func _on_revived(a = null, b = null) -> void:
	var nd := _live_node(a)
	var pid := _as_pid(nd) if nd else _as_pid(a)
	if pid < 0 and _live_node(b):
		nd = _live_node(b)
		pid = _as_pid(nd)
	if nd == null and pid >= 0:
		nd = _player_node(pid)
		if nd == null:
			var v = _player_nodes.get(pid)
			nd = _live_node(v.get_ref()) if v is WeakRef else null
	if pid < 0:
		return   # freed node / garbage: nothing to attach it to
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_revive_last.get(pid, -100.0)) < REVIVE_DEDUPE:
		return
	_revive_last[pid] = now
	var pos = nd if nd is Node3D and nd.is_inside_tree() else null
	play("revive", pos, pid)


func _flush_chain() -> void:
	if _chain_pending.is_empty():
		return
	var lst := _chain_pending
	_chain_pending = []
	for p in lst:
		play_chain(p[0], p[1], p[2])


## Core: hicks_chain_multi(players: Array, hits) – KETTE x3/x4; freed-safe, beats hicks_chain.
func _on_chain_multi(players = [], _hits = 0) -> void:
	if not (players is Array) or (players as Array).size() < 3:
		return  # 2er chain: hicks_chain handles it
	var pids: Array = []
	var sum := Vector3.ZERO
	var cnt := 0
	for x in players:
		var nd := _live_node(x)
		if nd == null:
			continue
		var pid := _as_pid(nd)
		if pid >= 0:
			pids.append(pid)
		if nd is Node3D and nd.is_inside_tree():
			sum += nd.global_position
			cnt += 1
	if pids.is_empty() and cnt == 0:
		return  # all freed / garbage: nothing to place it on
	# drop the same-frame hicks_chain of this group (its pids are a subset)
	_chain_pending = _chain_pending.filter(func(p): return not (p[1] as Array).all(func(q): return q in pids))
	_chain_multi_ms = Time.get_ticks_msec()
	play_chain(clampi((players as Array).size(), 3, 4), pids, sum / cnt if cnt > 0 else null)


func _on_node_added(n) -> void:
	if not is_instance_valid(n):
		return
	if not _grp_c.is_empty():
		_grp_mark(n)
		if n is CharacterBody3D or n.get_parent() == get_tree().root:
			_grp_mark.call_deferred(n)
	if n is Node3D and not (n is CollisionObject3D) and not (n is VisualInstance3D):
		var sc = n.get_script()
		if sc is Script and (sc as Script).resource_path.ends_with("/pickup.gd"):
			_drop_spawned.call_deferred(n)
		return
	if not (n is CanvasLayer or n is Control):
		return
	if n.get_script() == null and not n.is_in_group("tutorial_hint") and not _hint_named(n) and not _is_hint_banner(n):
		return
	_hint_check.call_deferred(n)


func _drop_spawned(n) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or not n.is_in_group("pickups"):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var cs := get_tree().current_scene
	var sid := cs.get_instance_id() if cs else 0
	if sid != _scene_id:
		_scene_id = sid
		_scene_t0 = now
	if now - _scene_t0 < DROP_GRACE:
		return
	while not _drop_times.is_empty() and now - float(_drop_times[0]) > 1.0:
		_drop_times.pop_front()
	if _drop_times.size() >= DROP_RAIN_N:
		return
	_drop_times.append(now)
	var k := str(n.get("kind")).to_lower()
	_drop_type = 0 if (k == "chili" or k == "chilli") else (1 if (k == "water" or k == "wasser") else 2)
	play("drop_ping", (n as Node3D).global_position + Vector3.UP * 0.3)
	_drop_type = -1


func _update_heart(delta: float) -> void:
	_hb_acc += delta
	var now := Time.get_ticks_msec() / 1000.0
	var scan := _hb_acc >= 0.1
	if scan:
		_hb_acc = 0.0
	if not scan and _hb.is_empty():
		return
	var g = _game_node()
	var stop_all_hb: bool = g == null or g.get("over") == true or get_tree().paused
	var hurt := 0
	var beats := []
	for p in _grp("players"):
		if not is_instance_valid(p) or not (p is Node3D) or not p.is_in_group("players"):
			continue
		var pv = p.get("pid")
		if not pv is int:
			continue
		var hp = p.get("hp")
		var mh = p.get("max_hp")
		var x := 1.0
		if (hp is float or hp is int) and (mh is float or mh is int) and float(mh) > 0.0:
			x = float(hp) / float(mh)
		var st: Dictionary = _hb.get(pv, {})
		var ok: bool = not stop_all_hb and p.get("alive") != false and not p.is_in_group("downed") and x > 0.0
		var on: bool = bool(st.get("on", false))
		if ok and (x < HB_ON or (on and x < HB_OFF)):
			if not on:
				st = {"on": true, "next": now + 0.15, "n": 0}
				_hb[pv] = st
			hurt += 1
			if now >= float(st["next"]):
				var k := clampf(x / HB_ON, 0.0, 1.0)
				st["next"] = now + lerpf(HB_FAST, HB_SLOW, k)
				st["n"] = int(st["n"]) + 1
				beats.append([p, int(st["n"])])
		elif on:
			_hb.erase(pv)   # heal / down / death / game over: no more beats (the running one is 0.3 s)
	for pv in _hb.keys():
		if not _is_pid_present(pv):
			_hb.erase(pv)
	if beats.is_empty():
		return
	var share := -HB_SHARE_DB * log(maxf(hurt, 1)) / log(2.0)
	var danger := HB_DANGER_DB if _mheat_on else 0.0
	for b in beats:
		var fade := -6.0 * (1.0 - clampf(float(b[1] - 1) / HB_FADE_BEATS, 0.0, 1.0))
		_hb_db = share + danger + fade
		play("heartbeat", b[0])
	_hb_db = 0.0


func _hint_check(n) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	for sig in HINT_SIGNALS:
		if n.has_signal(sig):
			var cb := Callable(self, "_on_hint_signal")
			if not n.is_connected(sig, cb):
				n.connect(sig, cb)
			return   # signal-driven overlay: blip on the signal, not on creation
	if n.is_in_group("tutorial_hint") or _hint_named(n) or _is_hint_banner(n):
		play("tutorial_hint")


func _on_hint_signal(_a = null, _b = null, _c = null) -> void:
	play("tutorial_hint")


## ---- tutorial (watches scripts/input/tutorial.gd, no hook needed) -----------------
func _update_tutorial() -> void:
	if _tut_ref == null:
		return
	var tut = _tut_ref.get_ref()
	if tut == null or not is_instance_valid(tut):
		_tut_ref = null
		return
	var stp := int(tut.get("step"))
	var n_steps: int = (tut.get("STEPS") as Array).size() if tut.get("STEPS") is Array else 99
	if stp != _tut_step:
		_tut_step = stp
		_tut_done = false
		var inp := get_node_or_null("/root/Inputs")
		if stp < n_steps and (inp == null or inp.get("tutorial_enabled") != false):
			play("tutorial_prompt")
	var da = tut.get("_done_at")
	if not _tut_done and da is float and da > 0.0:
		_tut_done = true
		play("tutorial_done")


func _on_pickup(pid_in = -1, kind = "") -> void:
	var pid := _as_pid(pid_in)
	var k := str(kind).to_lower()
	var node = _player_node(pid)
	if k in PICKLE_KINDS:
		play("pickle_pickup", node, pid)
		set_hicks_mode(pid, "pickle", PICKLE_TIME)
	elif k == "water" or k == "wasser":
		_water_until[pid] = Time.get_ticks_msec() / 1000.0 + WATER_HOLD
		play("water_pickup", node, pid)   # collecting != drinking: own cool glass bloop (drink_water plays "water")
	elif k == "chili" or k == "chilli":
		play("chili_pickup", node, pid)   # collecting != eating: crunch + fiery pluck run (eat_chili plays "chili")
	elif _bank.has(k + "_pickup"):
		play(k + "_pickup", node, pid)
	else:
		play("pickup", node, pid)


## Inputs.emote(pid) -> player emote taunt (positional at the player node if found).
func _connect_inputs() -> void:
	var inp := get_node_or_null("/root/Inputs")
	if inp and inp.has_signal("emote") and not inp.is_connected("emote", _on_emote):
		inp.connect("emote", _on_emote)


func _on_emote(pid_in = -1) -> void:
	var pid := _as_pid(pid_in)
	if pid < 0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_emote_t.get(pid, -10.0)) < EMOTE_THROTTLE:
		return
	_emote_t[pid] = now
	var node = null
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("players"):
			if n is Node3D and "pid" in n and _as_pid(n.get("pid")) == pid:
				node = n
				break
	play("emote", node, pid)


func _update_loops(delta: float) -> void:
	if _loops.is_empty():
		_loop_acc = 0.0
		return
	_loop_acc += delta
	if _loop_acc < SLOW_TICK and not _loops_dirty:
		return
	delta = _loop_acc
	_loop_acc = 0.0
	_loops_dirty = false
	var now := Time.get_ticks_msec() / 1000.0
	var counts := {}
	for L in _loops:
		if not L.out:
			counts[L.key] = int(counts.get(L.key, 0)) + 1
	for L in _loops.duplicate():
		var node: Node3D = null
		if L.node != null:
			var n = L.node.get_ref()
			if n is Node3D and is_instance_valid(n) and n.is_inside_tree():
				node = n
			elif not L.out:
				_loop_release(L, false)
		if not L.out and L.until > 0.0 and now >= L.until:
			_loop_release(L, false)
		if L.out:
			L.g -= delta / LOOP_FADE_OUT
			if L.g <= 0.0:
				_loop_finish(L)
				continue
		else:
			L.g = minf(L.g + delta / LOOP_FADE_IN, 1.0)
		var pl: Node = L.p3 if L.p3 else L.p2
		var sk: String = L.get("sk", LOOPS[L.key].get("stream", L.key))
		if not _music.has(sk):
			continue
		if pl.stream != _music[sk]:
			pl.stream = _music[sk]
		if L.p3:
			if node:
				L.p3.global_position = node.global_position + Vector3.UP * 0.8
			elif L.pos != null:
				L.p3.global_position = L.pos
		var cfg: Dictionary = LOOPS[L.key]
		var cat := get_category_volume(String(cfg.get("cat", "ambient")))
		var dens := LOOP_DENSITY_DB * log(maxf(int(counts.get(L.key, 1)), 1)) / log(2.0)
		var clash := 0.0
		if L.key == "frost" and node and "pid" in node and _oh.has(node.get("pid")) and _oh[node.get("pid")].sv > 0.05:
			clash = CLASH_DB
		pl.volume_db = float(cfg.get("db", 0.0)) + sfx_volume_db - dens + clash + linear_to_db(maxf(cat * L.g * float(L.vol), 0.0001))
		var rise := float(cfg.get("rise", 1.0))
		if rise != 1.0:   # pitch climbs over the loop's duration (or 3 s if open-ended)
			var span := (float(L.until) - float(L.t)) if L.until > 0.0 else 3.0
			L.pitch_now = float(L.pitch) * lerpf(1.0, rise, clampf((now - float(L.t)) / maxf(span, 0.1), 0.0, 1.0))
			pl.pitch_scale = L.pitch_now
		else:
			pl.pitch_scale = L.pitch
		if not pl.playing:
			pl.play(_rng.randf_range(0.0, maxf(pl.stream.get_length() - 0.05, 0.0)))
