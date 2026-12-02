extends "res://scripts/audio/sfx_teile/sfx_2.gd"
## Teil 3 von res://scripts/audio/sfx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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
	for mp in _music_players:
		mp.stop()
		mp.stream = null
	if _jingle_player:
		_jingle_player.stop()
		_jingle_player.stream = null
	if _stats_player:
		_stats_player.stop()
		_stats_player.stream = null
	if _ambient_player:
		_ambient_player.stop()
		_ambient_player.stream = null
	if _ambient_night_player:
		_ambient_night_player.stop()
		_ambient_night_player.stream = null
	if _ambient_ice_player:
		_ambient_ice_player.stop()
		_ambient_ice_player.stream = null
	if _wind_player:
		_wind_player.stop()
		_wind_player.stream = null
	for st in _oh.values():
		for k in ["steam3", "steam2", "kettle3", "kettle2"]:
			st[k].stop()
			st[k].stream = null
	for L in _loops.duplicate():
		_loop_release(L, true)
	if _save_due > 0.0:
		save_settings()


# ---------------------------------------------------------------- public API

func play(sfx_name: String, pos = null, player_id: int = -1) -> void:
	if not profile_enabled:
		_play(sfx_name, pos, player_id)
		return
	var t0 := Time.get_ticks_usec()
	_play(sfx_name, pos, player_id)
	var dt := Time.get_ticks_usec() - t0
	_prof["play_us"] = int(_prof.get("play_us", 0)) + dt
	_prof["play_n"] = int(_prof.get("play_n", 0)) + 1
	var pk: String = "k:" + String(ALIASES.get(sfx_name.to_lower(), sfx_name.to_lower()))
	_prof[pk] = int(_prof.get(pk, 0)) + dt
	_prof["n" + pk] = int(_prof.get("n" + pk, 0)) + 1


func _play(sfx_name: String, pos = null, player_id: int = -1) -> void:
	var key: String = sfx_name.to_lower()
	var mk: String = ALIASES.get(key, key)
	if mk.ends_with("_intro") or mk.ends_with("_die"):
		_mb_kick()
	key = ALIASES.get(key, key)
	if key == "ui_select" and _title_logo_hic():
		key = "title_hic"   # title.gd:55 uses ui_select for the logo hiccup -> own soft blip (confirm stays ui_select)
	if LAND_VARIANT.has(key):
		_land_v = int(LAND_VARIANT[key])
		key = "land"
	if not _air_auto:
		if key == "jump":
			_jump_api = true
		elif key == "land":
			_land_api = true
	if (key == "stats_tick" or key == "stats_done") and _vs_end_t > 0.0:
		var rm := _vs_end_remap(key, player_id)
		key = rm[0]
		player_id = rm[1]
	if key == "gr_release" and pos is Vector3 and _gr_early_release(pos):
		key = "gr_break"   # torn free early (Input mash/shake or shot free) = "LOSGERISSEN!", not the timeout release
	if key.begins_with("ui_"):
		pos = null   # menu sounds are always global
	if pos is Node3D and is_instance_valid(pos) and "pid" in pos:
		var pv = pos.get("pid")
		if pv is int:
			_player_nodes[pv] = weakref(pos)
			if player_id < 0:
				player_id = pv
	if key == "water" and player_id >= 0:
		_water_until[player_id] = Time.get_ticks_msec() / 1000.0 + WATER_HOLD
	if key == "chili" and player_id >= 0 and float(_heat.get(player_id, 0.0)) < CHILI_ON:
		_chili_on_pid[player_id] = true   # brief pulse until set_heat catches up
	if key == "prop_hit" or key == "prop_break":
		key = ("barrel_" if _is_barrel(pos) else "crate_") + key.substr(5)
	if key == "highscore":
		music_highscore()
		return
	if key.begins_with("tutorial_") or key == "chain_chord":
		pos = null   # global
	if (key.begins_with("announce_") or key == "boss_stinger") and not _ann_bypass:
		_ann_request(key, player_id)
		return
	if key.begins_with("announce_"):
		pos = null   # announcer is always global
	var stream: AudioStream
	var pitch := 1.0
	var extra_db := 0.0
	var rr_bag := ""          # no-repeat guard after the rate/interval checks (see below)
	var rr_cands: Array = []
	if key == "hicks" or key == "hick" or key == "hiccup":
		key = "hicks"
		if _hicks_bank.is_empty():
			return
		var bank_i := _rng.randi() % _hicks_bank.size() if player_id < 0 else player_id % _hicks_bank.size()
		var variants: Array = _hicks_bank[bank_i]
		var pickle := player_id >= 0 and hicks_mode(player_id) == "pickle" and _pickle_bank.size() > bank_i
		if pickle:
			variants = _pickle_bank[bank_i]
			var pv := _rr_next(variants.size(), "pickle:%d" % bank_i)
			_last_pickle[bank_i] = pv
			stream = variants[pv]
			pitch = _rng.randf_range(0.97, 1.06) * (1.0 + HICKS_HEAT_PITCH * float(_heat.get(player_id, 0.0)))
			if player_id >= _hicks_bank.size():
				pitch *= 1.0 + 0.11 * float(player_id / _hicks_bank.size())
		else:
			var vi := _rr_next(variants.size(), "hicks:%d" % bank_i)
			_last_hick[bank_i] = vi
			stream = variants[vi]
			pitch = 1.0 + _rng.randf_range(-HICKS_RAND, HICKS_RAND)
			if _rng.randf() < HICKS_OUTLIER_CHANCE:
				pitch *= _rng.randf_range(1.45, 1.8) if _rng.randf() < 0.6 else _rng.randf_range(0.6, 0.72)
			if player_id >= _hicks_bank.size():
				pitch *= 1.0 + 0.11 * float(player_id / _hicks_bank.size())
			if player_id >= 0:
				pitch *= 1.0 + HICKS_HEAT_PITCH * float(_heat.get(player_id, 0.0))
	elif key == "mega_hicks" and _bank.has(key):
		var arr: Array = _bank[key]
		var base_i := (player_id if player_id >= 0 else _rng.randi() % 4) % 4 * 2
		stream = arr[mini(base_i + _rng.randi() % 2, arr.size() - 1)]
		pitch = _rng.randf_range(0.97, 1.03)
		if player_id >= 4:
			pitch *= 1.0 + 0.11 * float(player_id / 4)
		player_id = -1
		_duck(stream, MEGA_DUCK_DB)
	elif (key == "suppenkasper_intro" or key == "zuckerwatte_intro") and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[(1 if _wave >= 11 else 0) % arr.size()]   # first appearance (W4/W8) vs. endless (W19/W23) key
		pos = null   # jingle: global
		_duck(stream, INTRO_DUCK_DB)
	elif (key == "eiskoenig_intro" or key == "eiskoenig_die") and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[(1 if _wave >= 20 else 0) % arr.size()] if key == "eiskoenig_intro" else arr[_rr_next(arr.size(), key)]
		if key == "eiskoenig_intro":
			pos = null   # jingle: global
		_duck(stream, INTRO_DUCK_DB if key == "eiskoenig_intro" else EK_DIE_DUCK_DB)
	elif key == "grillmeister_intro" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pos = null   # jingle: global
		_duck(stream, INTRO_DUCK_DB)
	elif key == "grillmeister_sizzle" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.96, 1.04)
		if _interval_peek(key):
			_duck(stream, FLAMBE_DUCK_DB)
	elif key == "revive" and _bank.has(key):
		var arr: Array = _bank[key]   # player colour: sung a bit higher/lower per voice
		stream = arr[_rr_next(arr.size(), key)]
		pitch = lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.4) if player_id >= 0 else 1.0
		player_id = -1
	elif key == "chain_chord" and _bank.has(key):
		var arr: Array = _bank[key]   # v = length-2, built in C -> transpose to the music's key
		stream = arr[clampi(maxi(player_id, 2) - 2, 0, arr.size() - 1)]
		pitch = pow(2.0, float(_chain_semis()) / 12.0)
		player_id = -1
		_duck(stream, CHAIN_DUCK_DB)
	elif key == "pickle_pickup" and _bank.has(key):
		var arr: Array = _bank[key]   # v = 2*player + k
		var pp := (player_id if player_id >= 0 else _rng.randi() % 4) % 4
		stream = arr[mini(pp * 2 + _rng.randi() % 2, arr.size() - 1)]
		pitch = _rng.randf_range(0.98, 1.03)
		player_id = -1
	elif key == "emote" and _bank.has(key):
		var arr: Array = _bank[key]   # v = 3*player + k, never the same twice in a row per player
		var pp := (player_id if player_id >= 0 else _rng.randi() % 4) % 4
		var k := _rng.randi() % 3
		if k == int(_last_emote.get(pp, -1)):
			k = (k + 1 + _rng.randi() % 2) % 3
		_last_emote[pp] = k
		stream = arr[mini(pp * 3 + k, arr.size() - 1)]
		pitch = _rng.randf_range(0.98, 1.03)
		if player_id >= 4:
			pitch *= 1.0 + 0.11 * float(player_id / 4)
		player_id = -1
	elif key == "overheat" and _bank.has(key):
		var arr: Array = _bank[key]
		var urgent: bool = float(_heat.get(player_id, 0.0)) >= OH_KETTLE_ON
		if arr.size() >= 8:   # v = 2*player + urgent (player colour)
			stream = arr[(maxi(player_id, 0) % 4) * 2 + (1 if urgent else 0)]
		else:
			stream = arr[mini((2 if urgent else 0) + _rng.randi() % 2, arr.size() - 1)]
		pitch = _rng.randf_range(0.95, 1.05)
		player_id = -1
	elif LOOPS.has(key) and not _bank.has(key):
		loop_start(key, pos, float(LOOPS[key].get("duration", 2.0)))
		return
	elif key == "mole_warn" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = 1.0   # exact length: must end right before the burst
	elif key == "mole_burp" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.94, 1.04)
		if _interval_peek(key):
			_duck(stream, MOLE_DUCK_DB)
	elif key.begins_with("announce_") and _bank.has(key):
		var arr: Array = _bank[key]
		var i := 0
		if key == "announce_wave":
			var wv := maxi(player_id, 1)
			i = mini(wv, arr.size()) - 1
			if wv > arr.size():
				pitch = minf(1.0 + 0.03 * float(wv - arr.size()), 1.25)
		elif arr.size() > 1:
			i = player_id % 4 if player_id >= 0 else arr.size() - 1
			i = mini(i, arr.size() - 1)
		stream = arr[i]
		player_id = -1
		_duck(stream, ANNOUNCE_DUCK_DB)
	elif key == "boss_stinger" and _bank.has(key):
		var arr: Array = _bank[key]
		if _boss_variant == "whale" and _bank.has("whale_stinger"):
			arr = _bank["whale_stinger"]
		stream = arr[clampi(player_id, 1, arr.size()) - 1]
		player_id = -1
		_duck(stream)
	elif key == "perk_offer" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = pow(2.0, float(_chain_semis()) / 12.0)   # built in A minor/C -> music key
		pos = null
		player_id = -1
		_duck(stream, PERK_DUCK_DB)
	elif key == "perk_pick" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = level 1..; _perk_pick_pid = player colour
		stream = arr[_rr_next(arr.size(), key)]
		var lv := clampi(player_id, 1, PERK_LEVEL_SEMIS.size()) - 1
		pitch = pow(2.0, float(PERK_LEVEL_SEMIS[lv] + _chain_semis()) / 12.0)
		if _perk_pick_pid >= 0:
			pitch *= lerpf(1.0, HICKS_PITCH[_perk_pick_pid % HICKS_PITCH.size()], 0.3)
		player_id = -1
	elif key == "perk_timeout" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = seconds left; 1 = last tick (higher, accented)
		stream = arr[0 if player_id == 1 else 1 + _rng.randi() % maxi(arr.size() - 1, 1)] if arr.size() > 1 else arr[0]
		pitch = 1.5 if player_id == 1 else 1.0
		pos = null
		player_id = -1
	elif key == "popcorn_pop" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.88, 1.15)   # every volley a bit different
	elif key.begins_with("mod_") and _bank.has(key):
		var arr: Array = _bank[key]   # built in C / A minor -> music key
		stream = arr[0]
		pitch = pow(2.0, float(_chain_semis()) / 12.0)
		pos = null
		player_id = -1
		_duck(stream, PERK_DUCK_DB)
	elif (key == "powerup_turbo" or key == "powerup_schild" or key == "shield_break") and _bank.has(key):
		var arr: Array = _bank[key]   # pid-aware: pitch toward the player's voice; turbo/schild start the active loop on the player
		stream = arr[_rr_next(arr.size(), key)]
		pitch = lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.3) * _rng.randf_range(0.98, 1.02) if player_id >= 0 else _rng.randf_range(0.97, 1.03)
		_powerup_loop(key, pos)
	elif key == "rutschkugel_bounce" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id >= 0: speed in m/s (9 = dash) -> pitch
		stream = arr[_rr_next(arr.size(), key)]
		pitch = clampf(0.8 + float(player_id) / 30.0, 0.8, 1.3) if player_id >= 0 else _rng.randf_range(0.95, 1.08)
		player_id = -1
	elif key == "laternengeist_shot" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.96, 1.04)
		_lg_attach.call_deferred(pos)   # the orb is added right after this call: give it its hum loop
	elif key == "elite_spawn" and _bank.has(key):
		var arr: Array = _bank[key]   # a whole elite pack: each further spawn within 1.5 s 3 dB quieter (max -9)
		var now := Time.get_ticks_msec() / 1000.0
		_elite_burst = _elite_burst + 1 if now - _elite_burst_t < 1.5 else 0
		_elite_burst_t = now
		extra_db = -3.0 * minf(float(_elite_burst), 3.0)
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.97, 1.03)
	elif key == "versus_round_start" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = 0..2 count, 3 (or -1) = "LOS!"
		var vi := clampi(player_id if player_id >= 0 else 3, 0, arr.size() - 1)
		stream = arr[vi]
		pos = null
		player_id = -1
		if vi == arr.size() - 1:
			_duck(stream, CHAIN_DUCK_DB)
	elif (key == "versus_round_win" or key == "versus_round_draw") and Time.get_ticks_msec() / 1000.0 - _vs_end_t < 1.0:
		return   # match already decided: end jingle only (versus.gd plays round_draw on a match draw)
	elif key == "versus_round_win" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = winner pid (-1 = draw -> versus_round_draw)
		if player_id < 0 and _bank.has("versus_round_draw"):
			arr = _bank["versus_round_draw"]
			key = "versus_round_draw"
		stream = arr[_rr_next(arr.size(), key)] if player_id < 0 else arr[player_id % arr.size()]
		pos = null
		player_id = -1
		_duck(stream, PERK_DUCK_DB - 2.0)
	elif key == "versus_match_win":
		music_versus_match_win(player_id)
		return
	elif key == "stats_tick" and _bank.has(key):
		var arr: Array = _bank[key]
		var now := Time.get_ticks_msec() / 1000.0
		_stats_tick_n = player_id if player_id >= 0 else (_stats_tick_n + 1 if now - _stats_tick_t < 0.35 else 0)
		_stats_tick_t = now
		var n := mini(_stats_tick_n, 14)
		stream = arr[_rr_next(arr.size(), key)]
		pitch = pow(2.0, float(12 * (n / 5) + int(COMBO_TICK_DEGREES[n % 5])) / 12.0) * _rng.randf_range(0.995, 1.005)
		pos = null
		player_id = -1
	elif key == "stats_done" and _bank.has(key):
		var arr: Array = _bank[key]
		var rec := player_id == 1 or _go_record
		stream = arr[mini(1 if rec else 0, arr.size() - 1)]
		_go_extras(rec)
		_stats_tick_n = 0
		pos = null
		player_id = -1
	elif (key == "stomp" or key == "plat_step") and _bank.has(key):
		var arr: Array = _bank[key]
		var fv := _force_v
		_force_v = -1
		if fv < 0:
			fv = 1 if key == "stomp" else _step_mat() * 4 + _rr_next(4, "plat_step:%d" % player_id)
		stream = arr[clampi(fv, 0, arr.size() - 1)]
		if key == "plat_step":
			pitch = _rng.randf_range(0.94, 1.06)
			var m0: int = clampi(fv, 0, arr.size() - 1) / 4 * 4
			rr_cands = arr.slice(m0, mini(m0 + 4, arr.size()))
			rr_bag = "plat_step:%d" % player_id
		else:
			var now_s := Time.get_ticks_msec() / 1000.0
			if now_s - float(_stomp_t.get(player_id, -9.0)) < 0.2:
				return   # same stomp from signal + direct Sfx.stomp/play call: once
			extra_db += [-4.0, -1.5, 0.0][clampi(fv, 0, 2)]
			_stomp_t[player_id] = now_s
			if _last_land_t >= 0.0 and Time.get_ticks_msec() / 1000.0 - _last_land_t < 0.2:
				_stop_key_voices("land")   # landed() came first: the stomp replaces that thud
	elif key == "drop_ping" and _bank.has(key):
		var arr: Array = _bank[key]
		var ty := clampi(_drop_type if _drop_type >= 0 else 2, 0, 2)
		_drop_type = -1
		stream = arr[mini(ty * 2 + _rr_next(2, "drop_ping:%d" % ty), arr.size() - 1)]
		pitch = _rng.randf_range(0.98, 1.02) * DROP_TIER_PITCH[_height_tier(pos)]
		player_id = -1
	elif key == "land" and _bank.has(key):
		var arr: Array = _bank[key]   # v0 light / v1 medium / v2 heavy: land(who, height) / land_soft / land_heavy, default medium
		var li := clampi(_land_v if _land_v >= 0 else 1, 0, 2)
		if arr.size() >= 6:   # v0-2 light/medium/heavy, v3-5 alternates of the same heights
			rr_cands = [arr[li], arr[li + 3]]
			rr_bag = "land:%d" % li
			stream = rr_cands[_rr_next(2, rr_bag)]
		else:
			stream = arr[mini(li, arr.size() - 1)]
		extra_db += [-4.0, -1.5, 0.0][li]   # light drop quieter, heavy one full
		_land_v = -1
		pitch = _rng.randf_range(0.95, 1.05)
	elif (key == "go_mvp" or key == "vs_podium" or key == "boss_tell" or key == "boss_lock" or key == "boss_phase") and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = variant (go_mvp: pid voice, vs_podium: 0 low/1 2nd/2 winner, boss_*: kind)
		stream = arr[(player_id if player_id >= 0 else _rng.randi()) % arr.size()]
		pitch = _rng.randf_range(0.98, 1.02)
		if key.begins_with("go_") or key == "vs_podium":
			pos = null
		player_id = -1
	elif (key == "wave_zombies" or key == "wave_geister") and _bank.has(key):
		var arr: Array = _bank[key]   # theme wave stinger (waves._announce_theme): global, music ducked like the arena stinger
		stream = arr[0]
		pos = null
		player_id = -1
		_duck(stream, ARENA_STINGER_DUCK_DB)
	elif key == "miniboss_rage" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.97, 1.03)
		_duck(stream, CHAIN_DUCK_DB)
		_mb_kick()
		pos = null   # global accent
	elif key.begins_with("arena_") and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[clampi(player_id, 0, arr.size() - 1)]   # v = stage (key + tempo of the target music)
		player_id = -1
		pos = null
		_duck(stream, ARENA_STINGER_DUCK_DB)
	elif key == "tutorial_hint" and _bank.has(key):
		var arr: Array = _bank[key]   # rotate variants (never the same twice), music key, softer when repeated
		var now := Time.get_ticks_msec() / 1000.0
		_hint_rep = _hint_rep + 1 if now - _hint_last < HINT_REPEAT_WINDOW else 0
		if not _interval_peek(key):
			return
		_hint_last = now
		_hint_vi = (_hint_vi + 1 + _rng.randi() % maxi(arr.size() - 1, 1)) % arr.size()
		stream = arr[_hint_vi]
		pitch = pow(2.0, float(_chain_semis()) / 12.0) * _rng.randf_range(0.995, 1.005)
		extra_db = -minf(float(_hint_rep) * HINT_REPEAT_DB, HINT_REPEAT_MAX_DB)
		pos = null
		player_id = -1
	elif key == "combo_tick" and _bank.has(key):
		var arr: Array = _bank[key]
		var lvl := maxi(player_id, 1) - 1
		var semis: int = 12 * (lvl / 5) + int(COMBO_TICK_DEGREES[lvl % 5])
		stream = arr[mini(1 if lvl >= 7 else 0, arr.size() - 1)]
		pitch = pow(2.0, minf(float(semis), 26.0) / 12.0) * 0.75   # level 1 = G5-ish
		player_id = -1
	elif key == "combo" and _bank.has(key):
		var arr: Array = _bank[key]
		var lvl := maxi(player_id, 1)
		stream = arr[mini(lvl, arr.size()) - 1]
		if lvl > arr.size():   # beyond the baked levels: keep climbing (whole tones), capped
			pitch = pow(2.0, minf(float(lvl - arr.size()) * 2.0, 12.0) / 12.0)
		player_id = -1
	elif (key == "ui_join" or key == "ui_leave") and _bank.has(key):
		var arr: Array = _bank[key]   # v = pid (player's own hiccup voice + key)
		stream = arr[maxi(player_id, 0) % arr.size()]
		player_id = -1
		pos = null
	elif key == "ui_move" and _bank.has(key):
		var arr: Array = _bank[key]   # 4 pentatonic ticks, no-repeat; stick hold-repeat gets quieter
		var now_m := Time.get_ticks_msec() / 1000.0
		stream = arr[_rr_next(arr.size(), key)]
		rr_bag = key
		rr_cands = arr
		pitch = _rng.randf_range(0.99, 1.01)
		if now_m - _ui_move_last < UI_MOVE_REPEAT_WIN:
			if now_m - _ui_move_last < UI_MOVE_REPEAT_MIN:
				return   # accelerated stick repeat: max ~9 ticks/s
			extra_db = UI_MOVE_REPEAT_DB
		_ui_move_last = now_m
	elif _bank.has(key):
		var arr: Array = _bank[key]
		var bag := "%s:%d" % [key, player_id] if (key == "shot" or key.ends_with("_shot")) and player_id >= 0 else key
		stream = arr[_rr_next(arr.size(), bag)]
		rr_bag = bag
		rr_cands = arr
		if key == "shot" or key.ends_with("_shot"):
			pitch = _rng.randf_range(1.0 - SHOT_RAND, 1.0 + SHOT_RAND)
		elif key in TELL_TIGHT_PITCH:
			pitch = _rng.randf_range(0.98, 1.02)
		else:
			pitch = _rng.randf_range(0.95, 1.05)
		if player_id >= 0 and (key == "shot" or key == "burp" or key == "powerup_turbo" or key == "powerup_schild" or key == "shield_break"):
			pitch *= lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.35)
	else:
		push_warning("Sfx: unknown sound '%s'" % sfx_name)
		return
	if key in HEIGHT_PITCH_KEYS:
		pitch *= HEIGHT_PITCH[_height_tier(pos)]
	elif key == "heartbeat":
		extra_db += _hb_db
		player_id = -1
	if stream == null or not _rate_ok(key) or not _interval_ok(key):
		return
	# a pick dropped by the rate/interval limits still advanced the bag: never play the same file twice in a row
	if rr_bag != "" and rr_cands.size() > 1 and stream == _rr_played.get(rr_bag):
		var ci := rr_cands.find(stream)
		stream = rr_cands[(ci + 1 + _rng.randi() % (rr_cands.size() - 1)) % rr_cands.size()]
	if rr_bag != "":
		_rr_played[rr_bag] = stream
	if VOL_RAND_DB > 0.0 and (key in VOL_RAND_EXTRA or (_tier(key) < 3 and not key.ends_with("_tell"))):
		extra_db += _rng.randf_range(-VOL_RAND_DB, VOL_RAND_DB)
	if (key == "hicks" or key == "shot") and (HICKS_JITTER > 0.0 or SHOT_JITTER > 0.0):
		var jmax: float = HICKS_JITTER if key == "hicks" else SHOT_JITTER
		if jmax > 0.0:
			var delay := _rng.randf_range(0.0, jmax)
			if player_id >= 0:
				delay += 0.0015 * float(player_id % 4)   # tiny per-pid offset, breaks 4P lock
			if delay >= 0.001:
				var p3 = null
				if pos is Vector3:
					p3 = pos
				elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
					p3 = (pos as Node3D).global_position
				_jitter_q.append({"t": Time.get_ticks_msec() / 1000.0 + delay, "key": key,
					"stream": stream, "pitch": pitch, "extra_db": extra_db, "pos": pos, "p3": p3, "pid": player_id})
				return
	_fire_voice(key, stream, pitch, extra_db, pos)


func _fire_voice(key: String, stream: AudioStream, pitch: float, extra_db: float, pos) -> void:
	var cat_lin := get_category_volume(SfxGen.CATEGORY.get(key, "impact"))
	if cat_lin <= 0.0:
		return
	var active := _count_active(key)
	var vol: float = GAIN_DB.get(key, 0.0) + sfx_volume_db + linear_to_db(cat_lin) + extra_db
	if key in SUB_GROUP:
		var sub := 0
		for k in SUB_GROUP:
			sub += _count_active(k)
		if sub >= SUB_LIMIT and not _is_priority(key):
			return
		vol -= SUB_DB_PER_DOUBLING * log(1.0 + sub) / log(2.0)
	if _is_priority(key):
		vol += PRIORITY_BOOST_DB
	else:
		vol -= float(DENSITY_OVERRIDE.get(key, DENSITY_DB_PER_DOUBLING)) * log(1.0 + active) / log(2.0)
	var tier := _tier(key)
	var gv := _act_voices
	if tier == 1 and gv >= GLOBAL_SOFT_LIMIT:
		if profile_enabled:
			_prof["drop:" + key] = int(_prof.get("drop:" + key, 0)) + 1
		return
	if tier < 3:
		vol -= float(TIER_DUCK_DB[tier]) * clampf(float(gv - TIER_DUCK_FROM) / float(GLOBAL_VOICE_LIMIT - TIER_DUCK_FROM), 0.0, 1.0)
	if _is_carpet(key):
		if _chaos_x >= CHAOS_STEAL_X and active >= maxi(2, int(VOICE_LIMIT.get(key, VOICE_LIMIT_DEFAULT)) / 2):
			if profile_enabled:
				_prof["chaos_drop:" + key] = int(_prof.get("chaos_drop:" + key, 0)) + 1
			return
		vol += TELL_CARPET_DB * _tell_x - CHAOS_CARPET_DB * _chaos_x
	elif key in TELL_DUCK_KEYS:
		# elite tells: hold through the whole tell (baked to world_elite.gd TELL), action then lands on a clear bed
		_tell_duck(clampf(stream.get_length() / maxf(pitch, 0.5), TELL_HOLD, 0.9) if key in TELL_TIGHT_PITCH else TELL_HOLD)
	_last_stream = stream
	var p3 = null
	if pos is Vector3:
		p3 = pos
	elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
		p3 = (pos as Node3D).global_position
	if p3 != null:
		var pl: AudioStreamPlayer3D = _acquire(_pool3d, key, active)
		if pl == null:
			if profile_enabled:
				_prof["drop:" + key] = int(_prof.get("drop:" + key, 0)) + 1
			return
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.global_position = p3
		pl.play()
		if profile_enabled:
			_prof["p:" + key] = int(_prof.get("p:" + key, 0)) + 1
	else:
		var pl: AudioStreamPlayer = _acquire(_pool, key, active)
		if pl == null:
			if profile_enabled:
				_prof["drop:" + key] = int(_prof.get("drop:" + key, 0)) + 1
			return
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.play()
		if profile_enabled:
			_prof["p:" + key] = int(_prof.get("p:" + key, 0)) + 1


## ---- UI: join/leave from the Inputs autoload (Build has no sfx call there), logo hiccup on the title.
func _connect_ui_inputs() -> void:
	var inp := get_node_or_null("/root/Inputs")
	if inp == null:
		return
	if inp.has_signal("player_joined") and not inp.is_connected("player_joined", _on_player_joined):
		inp.connect("player_joined", _on_player_joined)
	if inp.has_signal("player_left") and not inp.is_connected("player_left", _on_player_left):
		inp.connect("player_left", _on_player_left)


func _on_player_joined(pid: int) -> void:
	if Time.get_ticks_msec() < 1500:
		return   # boot autojoin (HICKS_PLAYERS / solo pad) stays silent
	_join_q.append(["ui_join", pid])
	_join_tick()


func _on_player_left(pid: int) -> void:
	_join_q.append(["ui_leave", pid])
	_join_tick()


func _join_tick() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _join_next or _join_q.is_empty():
		return
	var e: Array = _join_q.pop_front()
	_join_next = now + JOIN_STAGGER
	play(String(e[0]), null, int(e[1]))


func _flush_jitter() -> void:
	if _jitter_q.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var keep: Array = []
	for it in _jitter_q:
		if now < float(it.t):
			keep.append(it)
			continue
		var pos = it.pos
		if pos != null and typeof(pos) == TYPE_OBJECT and not is_instance_valid(pos):
			pos = it.p3
		_fire_voice(String(it.key), it.stream, float(it.pitch), float(it.extra_db), pos)
	_jitter_q = keep


func play_hicks(player_id: int = 0, pos = null) -> void:
	play("hicks", pos, player_id)


func play_combo(level: int, pos = null) -> void:
	play("combo", pos, maxi(level, 1))


## Tiny rising blip per combo hit (pid only detunes a hair so simultaneous ticks don't phase).
func play_combo_tick(level: int, _pid := -1, pos = null) -> void:
	play("combo_tick", pos, maxi(level, 1))


func _update_highscore() -> void:
	if not _hs_pending or _jingle_player == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _jingle_player.playing and _jingle_player.get_meta("key", "") == "game_over":
		var st := _jingle_player.stream
		if st and _jingle_player.get_playback_position() < st.get_length() - 0.25:
			return
	elif now - _hs_req_t < 0.25:
		return   # grace: music_game_over() may follow right after (game.gd records the score first)
	_hs_pending = false
	_play_jingle("highscore")


## ---- Springen / Ebenen ----------------------------------------------------------------------
## Explicit hooks (preferred): Sfx.jump(who) on take-off, Sfx.land(who, fall_height_m) on touch-down.
## who = player node or pid. Height picks the variant: < 1.2 m light, < 3 m medium, else heavy.
## Until the game calls them, _update_air() detects real jumps/drops from the player bodies
## (velocity.y > JUMP_AUTO_VY / drop >= LAND_AUTO_MIN_H) - hiccup hops (HOP_VEL 5, ~0.5 m) stay silent.
func jump(who = null) -> void:
	_jump_api = true
	_air_play("jump", who, -1)


func land(who = null, height = 1.5) -> void:
	_land_api = true
	var h: float = float(height) if (height is float or height is int) else 1.5
	_air_play("land", who, 0 if h < LAND_H[0] else (1 if h < LAND_H[1] else 2))


## Sprung-Angriff (Core): Sfx.stomp(who, fall_height_m) - or play("stomp", pos, pid), or a player signal
## stomped(player, fall_speed) (auto-connected). < 2.7 m v0 (normal jump, -4 dB), < 4 m v1, else v2. Priority + sub budget.
func stomp(who = null, height = 2.0) -> void:
	var h: float = float(height) if (height is float or height is int) else 2.0
	_air_play("stomp", who, 0 if h < STOMP_H[0] else (1 if h < STOMP_H[1] else 2))


func _on_stomped(player = null, fall_speed = 0.0) -> void:
	var v: float = absf(float(fall_speed)) if (fall_speed is float or fall_speed is int) else 0.0
	var h := v * v / (2.0 * LAND_GRAVITY) if v > 0.0 else 2.0
	if is_instance_valid(player):
		var fh = player.get("last_fall_h")
		if fh is float or fh is int:
			h = float(fh)
	stomp(player if is_instance_valid(player) else null, h)


func _air_play(key: String, who, lv: int) -> void:
	var pid := -1
	var pos = null
	if who is int:
		pid = who
		pos = _player_node(pid)
	elif is_instance_valid(who) and who is Node3D:
		pos = who
		var pv = who.get("pid")
		pid = pv if pv is int else -1
	if key == "land":
		if Time.get_ticks_msec() / 1000.0 - float(_stomp_t.get(pid, -9.0)) < 0.25:
			return   # same touch-down already got the stomp hit
		_land_v = lv
		_last_land_t = Time.get_ticks_msec() / 1000.0
	elif key == "stomp" or key == "plat_step":
		_force_v = lv
	_air_auto = true
	play(key, pos, pid)
	_air_auto = false


## Core player signals (player.gd): jumped(player), landed(player, fall_speed) - auto-connected per player.
func _on_jumped(player = null) -> void:
	if is_instance_valid(player):
		var lc = player.get("_launch_cd")
		if (lc is float or lc is int) and float(lc) > 0.35:
			return   # player.launch() (jump pad) also emits jumped: the pad "boing" is the take-off sound
	_air_play("jump", player if is_instance_valid(player) else null, -1)


## game.jump_pad_used(pad, player): spring boing at the player (untyped: either may be freed)
func _on_jump_pad(pad = null, player = null) -> void:
	var pid := -1
	var pos = null
	if is_instance_valid(player) and player is Node3D:
		pos = player
		var pv = player.get("pid")
		pid = pv if pv is int else -1
	elif is_instance_valid(pad) and pad is Node3D:
		pos = (pad as Node3D).global_position
	play("jump_pad", pos, pid)


## ---- Hoehenwind (tier 2) ----------------------------------------------------------------------
## Players standing on a tier-2 platform (game.platforms entry "tier" 2, on its top) -> wind loop on the
## Ambient bus: 0 up -> silent, any -> WIND_MIN, all alive -> 1. Ducked like the ambience, fades on the way down.
func _update_wind(delta: float) -> void:
	if _wind_player == null:
		return
	_wind_scan -= delta
	if _wind_scan <= 0.0:
		_wind_scan = 0.2
		_wind_target = 0.0
		var g = _game_node()
		var plats = g.get("platforms") if g else null
		if plats is Array:
			var alive := 0
			var up := 0
			for p in _grp("players"):
				if not is_instance_valid(p) or not (p is Node3D) or not p.is_in_group("players") or p.get("alive") == false:
					continue
				alive += 1
				var pp := (p as Node3D).global_position
				for pl in plats:
					if pl is Dictionary and int(pl.get("tier", 1)) == 2 and pl.get("rect") is Rect2 \
							and (pl["rect"] as Rect2).grow(0.3).has_point(Vector2(pp.x, pp.z)) and absf(pp.y - float(pl.get("top", 0.0))) < 0.6:
						up += 1
						break
			if up > 0 and alive > 0:
				_wind_target = lerpf(WIND_MIN, 1.0, float(up - 1) / maxf(alive - 1, 1))
	if _wind_x < _wind_target:
		_wind_x = minf(_wind_x + delta / WIND_IN, _wind_target)
	elif _wind_x > _wind_target:
		_wind_x = maxf(_wind_x - delta / WIND_OUT, _wind_target)
	if _wind_x <= 0.0:
		if _wind_player.playing:
			_wind_player.stop()
		return
	if not _wind_player.playing and _music.has("ambient_wind"):
		_wind_player.stream = _music["ambient_wind"]
		_wind_player.play()
	var gw := sin(_wind_x * PI * 0.5) * maxf(get_category_volume("ambience"), 0.0)
	_wind_player.volume_db = ambient_volume_db + WIND_DB + _amb_duck_db + _pause_db + linear_to_db(maxf(gw, 0.0001))


func _on_landed(player = null, fall_speed = 0.0) -> void:
	var v: float = absf(float(fall_speed)) if (fall_speed is float or fall_speed is int) else 0.0
	var h := v * v / (2.0 * LAND_GRAVITY)   # impact speed -> equivalent drop height
	if is_instance_valid(player) and player.has_signal("stomped"):
		var fh = player.get("last_fall_h")   # player.gd sets it right before landed(); >= STOMP_MIN_H -> stomped() follows
		if fh is float or fh is int:
			h = float(fh)
			if h >= _stomp_min_h(player):
				return   # the stomp hit replaces the landing thud
	if h < LAND_AUTO_MIN_H:
		return   # hiccup hops / tiny steps stay silent
	_air_play("land", player if is_instance_valid(player) else null, 0 if h < LAND_H[0] else (1 if h < LAND_H[1] else 2))


## player.fell_out(player): emitted after _fall_respawn() moved the player onto game.safe_point(), so the
## positional cue lands at the safe point (no separate safe_point hook needed). Dedup 0.5 s per player.
func _on_fell_out(player = null) -> void:
	if not is_instance_valid(player):
		return
	var pv = player.get("pid")
	if pv is int:
		_fall_warn_stop(pv)
	_fall_respawn_play(player, pv if pv is int else 0)


func _fall_respawn_play(p, pv: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_fell_t.get(pv, -10.0)) < 0.5:
		return
	_fell_t[pv] = now
	if _pst.has(pv) and p is Node3D:
		_pst[pv]["y"] = (p as Node3D).global_position.y   # no fallback re-trigger on the same teleport
	play("fall_respawn", p, pv)


## play() and return the voice that started it (to stop it later), or null.
func _play_tracked(key: String, at, pid: int):
	play(key, at, pid)
	var arr: Array = _bank.get(key, [])
	for v in _pool3d + _pool:
		if v.playing and v.stream in arr and v.get_playback_position() < 0.1:
			return v
	return null


func _ann_request(key: String, arg: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	# same line again right away (e.g. several revives at wave clear) -> once
	if now - float(_ann_last.get(key, -100.0)) < 0.6:
		return
	for q in _ann_queue:
		if q.key == key:
			q.arg = maxi(q.arg, arg) if key == "announce_wave" else q.arg
			return
	var item := {"key": key, "arg": arg, "t": now}
	if now >= _ann_busy_until and _ann_queue.is_empty():
		_ann_play(item)
	elif key == "boss_stinger":
		_ann_queue.push_front(item)
	else:
		_ann_queue.append(item)


func _ann_play(item: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_ann_bypass = true
	_last_stream = null
	play(item.key, null, item.arg)
	_ann_bypass = false
	_ann_last[item.key] = now
	var len := _last_stream.get_length() if _last_stream else 0.5
	_ann_busy_until = now + maxf(len - 0.35, 0.3) + ANNOUNCE_GAP


func _play_jingle(key: String, vi: int = 0) -> void:
	music(false)
	_boss_phase = 0
	_boss_variant = ""
	if not _bank.has(key) or _jingle_player == null:
		return
	_jingle_player.stream = _bank[key][clampi(vi, 0, _bank[key].size() - 1)]
	_jingle_player.set_meta("key", key)
	_jingle_player.volume_db = music_volume_db + 4.0 + GAIN_DB.get(key, 0.0) + linear_to_db(maxf(get_category_volume("jingle"), 0.0001))
	_jingle_player.play()


func stop_all() -> void:
	_jitter_q.clear()
	_hb.clear()
	_edge.clear()
	_water_until.clear()
	_chili_on_pid.clear()
	_rhy_chili_n = 0
	_rhy_water_n = 0
	_rhy_chili_want = 0
	_rhy_water_want = 0
	_rhy_chili_g = 0.0
	_rhy_water_g = 0.0
	_ann_queue.clear()
	_ann_busy_until = 0.0
	_hicks_mode.clear()
	for pid in _frost:
		_frost[pid].lvl = 0.0
	for p in _pool:
		p.stop()
	for p in _pool3d:
		p.stop()
	for pid in _heat:
		_heat[pid] = 0.0
	for st in _oh.values():
		st.on = false
		st.kon = false
		st.sv = 0.0
		st.kv = 0.0
		for k in ["steam3", "steam2", "kettle3", "kettle2"]:
			st[k].stop()
	for L in _loops.duplicate():
		_loop_release(L, true)


## Carpet = repeated background voices: shots, hits, steps (never tier-3 feedback/tells).
func _is_carpet(key: String) -> bool:
	if _tier(key) >= 3:
		return false
	return key == "shot" or key.ends_with("_shot") or key == "hit" or key.ends_with("_hit") or key.ends_with("_step") or _tier(key) == 1


func _vs_music(wins) -> void:
	var lead := 0
	if wins is Dictionary:
		for k in wins:
			lead = maxi(lead, int(wins[k]))
	var g = _game_ref.get_ref() if _game_ref else null
	var need := int(_vs_const(g, "VS_WIN", 3.0))
	var st := 2 if lead >= need - 1 else (1 if lead >= 1 else 0)
	music_wave(8 if st == 2 else (4 if st == 1 else 2))
	_vs_set_stage(st)


## Versus music stage (versus_s0 neutral / s1 lead / s2 match point), bar-synced switch.
func _vs_set_stage(st: int) -> void:
	_vs_stage = st
	if _music_on and _last_track == "fight" and _want_key != _track_key("fight"):
		_request(_track_key("fight"))
func _vs_end_remap(key: String, v: int) -> Array:
	if Time.get_ticks_msec() / 1000.0 - _vs_end_t > VS_END_WINDOW or not _versus_now():
		return [key, v]
	if key == "stats_tick":
		if _vs_end_winner < 0:   # draw: the tied top blocks (last two entries) share the neutral 2nd-place thump
			return ["vs_podium", 1 if (v >= 0 and v >= _vs_end_n - 2) else 0]
		return ["vs_podium", 1 if (v >= 0 and v == _vs_end_n - 2) else 0]
	if _vs_end_winner >= 0:
		_sched_add(0.15, "go_mvp", _vs_end_winner)
	return ["vs_podium", 2]


## Game over screen (game_over.gd: stats_done when the numbers finish): "NEUER REKORD!" stamp on a
## record, MVP crown pling (coop, highest score, same pick as the screen) in the MVP's voice.
func _go_extras(rec: bool) -> void:
	if _versus_now():
		return
	if rec:
		_sched_add(0.12, "go_record")
	if _run_stats.size() > 1:
		var best := -1
		var mvp := -1
		for e in _run_stats:
			if e is Dictionary and int(e.get("score", 0)) > best:
				best = int(e.get("score", 0))
				mvp = int(e.get("pid", 0))
		if mvp >= 0:
			_sched_add(0.55 if rec else 0.3, "go_mvp", mvp)


## Versus match fanfare (Music bus jingle, music off); v = winner pid.
func music_versus_match_win(pid: int = 0) -> void:
	if _jingle_player and _jingle_player.playing and String(_jingle_player.get_meta("key", "")).begins_with("versus_match_"):
		return   # no double (signal + direct call), never a fanfare over the draw jingle
	if pid < 0:
		_play_jingle("versus_match_draw")   # draw: no winner fanfare, no P1 voice
		return
	_play_jingle("versus_match_win", pid % 4)


func _powerup_loop(key: String, node) -> void:
	if not (node is Node3D) or not is_instance_valid(node):
		return
	var kind := "turbo" if key == "powerup_turbo" else "schild"
	var id := "%s:%d" % [kind, node.get_instance_id()]
	if key == "shield_break":
		if _pu_loops.has("schild:%d" % node.get_instance_id()):
			loop_stop(int(_pu_loops["schild:%d" % node.get_instance_id()]))
			_pu_loops.erase("schild:%d" % node.get_instance_id())
		return
	_pu_loops[id] = loop_start(kind, node, 6.0 if kind == "turbo" else 8.0)
	if node.has_signal("powerup_changed") and not node.has_meta("_sfx_pu_hooked"):
		node.set_meta("_sfx_pu_hooked", true)
		node.connect("powerup_changed", _on_powerup_changed.bind(node))


func _on_powerup_changed(kind, on, node) -> void:
	if on == true or not is_instance_valid(node):
		return
	var id := "%s:%d" % [String(kind), node.get_instance_id()]
	if _pu_loops.has(id):
		loop_stop(int(_pu_loops[id]))
		_pu_loops.erase(id)


## ---- Laternen-Geist ----------------------------------------------------------------------------
## Orb (lantern_ember.gd) gets a positional hum loop bound to the node (freed-safe via loop_start).
func _lg_attach(pos = null) -> void:
	if not is_inside_tree():
		return
	var parents := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e is Node3D and e.get_parent() and (pos == null or not (pos is Vector3) or (e as Node3D).global_position.distance_to(pos) < 1.0):
			parents[e.get_parent()] = true
	if parents.is_empty() and get_tree().current_scene:
		parents[get_tree().current_scene] = true
	for par in parents:
		for c in (par as Node).get_children():
			if c is Node3D and not c.has_meta("_sfx_hum") and not c.is_queued_for_deletion():
				var sc = c.get_script()
				if sc is Script and String(sc.resource_path).ends_with("lantern_ember.gd"):
					c.set_meta("_sfx_hum", true)
					loop_start("laternengeist_irrlicht", c)


## Leftover arena-bound loops (grill_sizzle, ice_slide, scoop_roll) after an arena change -> release.
func _sweep_arena_loops() -> void:
	if _arena_sweep_at < 0.0 or Time.get_ticks_msec() / 1000.0 < _arena_sweep_at:
		return
	_arena_sweep_at = -1.0
	for L in _loops.duplicate():
		if L.out or not ARENA_LOOPS.has(L.key):
			continue
		var need: String = ARENA_LOOPS[L.key]
		if (need == "night" and not _night) or (need == "ice" and not _ice) or (need == "kueche" and (_night or _ice)):
			_loop_release(L, false)


# ---------------------------------------------------------------- generic loops

func loop_start(loop_name: String, node_or_pos = null, duration: float = 0.0) -> int:
	var key: String = ALIASES.get(loop_name.to_lower(), loop_name.to_lower())
	if not LOOPS.has(key):
		push_warning("Sfx: unknown loop '%s'" % loop_name)
		return -1
	var node: Node3D = null
	var pos = null
	if node_or_pos is Node3D and is_instance_valid(node_or_pos):
		node = node_or_pos
		if not node.is_inside_tree():
			return -1
	elif node_or_pos is Vector3:
		pos = node_or_pos
	var now := Time.get_ticks_msec() / 1000.0
	if node:
		for L in _loops:
			if L.key == key and not L.out and L.node != null and L.node.get_ref() == node:
				L.until = now + duration if duration > 0.0 else -1.0
				return L.h
	var cfg: Dictionary = LOOPS[key]
	var same := _loops.filter(func(L): return L.key == key and not L.out)
	if same.size() >= int(cfg.get("limit", 3)):
		same.sort_custom(func(a, b): return a.t < b.t)
		_loop_release(same[0], true)
	var L := {"h": _loop_next, "key": key, "node": weakref(node) if node else null, "pos": pos,
		"p3": null, "p2": null, "t": now, "until": now + duration if duration > 0.0 else -1.0,
		"g": 0.0, "out": false, "pitch": _rng.randf_range(0.95, 1.05), "vol": 1.0}
	if node and (key == "frost" or key == "turbo" or key == "schild") and _as_pid(node) >= 0:
		var hp: float = HICKS_PITCH[_as_pid(node) % HICKS_PITCH.size()]
		L.pitch = sqrt(hp) * _rng.randf_range(0.98, 1.02)   # teeth chatter in the player's colour
	_loop_next += 1
	if node or pos != null:
		L.p3 = _loop_free3.pop_back() if not _loop_free3.is_empty() else _new_loop3()
	else:
		L.p2 = _loop_free2.pop_back() if not _loop_free2.is_empty() else _new_loop2()
	if node:
		# one connection per node (several loops may share it; bound callables of the same method
		# count as "already connected" in Godot 4.3)
		var cb := _on_loop_node_gone.bind(node.get_instance_id())
		if not node.tree_exiting.is_connected(cb):
			node.tree_exiting.connect(cb, CONNECT_ONE_SHOT)
	_loops.append(L)
	_loops_dirty = true
	var sk: String = cfg.get("stream", key)
	if cfg.has("stream_pid"):
		var lp := 0
		if node and _as_pid(node) >= 0:
			lp = _as_pid(node) % 4
		sk = String(cfg.stream_pid) % lp
		L.pitch = _rng.randf_range(0.98, 1.02)
	L.sk = sk
	if cfg.has("rise"):
		L.pitch = _rng.randf_range(0.97, 1.03)
	if not _music.has(sk) and _render_queue.has(sk):   # fallback: render it next
		_render_queue.erase(sk)
		_render_queue.push_front(sk)
	return L.h


## Eisdiele: per-player ice slide loop from drift (velocity not where the stick points / gliding).
func _slide_step(pid: int, n) -> void:
	if not (is_instance_valid(n) and n is Node3D):
		return
	var v = n.get("vel")
	if not (v is Vector3):
		v = n.get("velocity")
	var amt := 0.0
	if v is Vector3 and n.get("alive") != false:
		var vx := Vector2(v.x, v.z)
		var spd := vx.length()
		if spd > 3.0:
			var m := Vector2.ZERO
			var inp := get_node_or_null("/root/Inputs")
			if inp and inp.has_method("get_move3"):
				var m3: Vector3 = inp.get_move3(pid)
				m = Vector2(m3.x, m3.z)
			var d := m.normalized() if m.length() > 0.2 else Vector2.ZERO
			var mis := (vx - d * spd).length() / spd   # 0 = going where steered, 1 = gliding, 2 = reverse
			var tr: float = float(n.call("traction")) if n.has_method("traction") else 0.3
			amt = clampf(mis * 0.7, 0.0, 1.0) * clampf(spd / 6.0, 0.0, 1.0) * clampf((1.0 - tr) * 1.3, 0.0, 1.0)
	var h: int = int(_slide.get(pid, -1))
	if h >= 0 and not _loops.any(func(L): return L.h == h and not L.out):
		h = -1   # stolen by the limit / node gone
		_slide.erase(pid)
	if h < 0 and amt >= SLIDE_ON:
		h = loop_start("ice_slide", n)
		if h >= 0:
			_slide[pid] = h
	elif h >= 0 and amt < SLIDE_OFF:
		loop_stop(h)
		_slide.erase(pid)
	if h >= 0 and _slide.has(pid):
		loop_set(h, lerpf(0.45, 1.0, amt), lerpf(0.92, 1.12, amt))


## ---- arena (night market) ------------------------------------------------------
func set_arena(arena_name: String) -> void:
	var a := arena_name.to_lower()
	if a == _arena:
		return
	var first := _arena == ""
	_arena = a
	var night := a in NIGHT_ARENAS
	var ice := a in ICE_ARENAS
	if night == _night and ice == _ice:
		return
	_night = night
	_ice = ice
	var now := Time.get_ticks_msec() / 1000.0
	_arena_sweep_at = now + ARENA_SWEEP_S
	if not first and now >= _stinger_ok_after:
		_stinger_pending = "arena_nachtmarkt" if night else ("arena_eisdiele" if ice else "arena_kueche")
		_stinger_until = now + ARENA_STINGER_WAIT
	else:
		_stinger_pending = ""
	var need := []
	if night:
		need = ["ambient_night", "night_s%d" % _endless_stage]
	elif ice:
		need = ["ambient_ice", "ice_s%d" % _endless_stage]
	for k in need:
		if not _music.has(k) and _render_queue.has(k):   # fallback: render next
			_render_queue.erase(k)
			_render_queue.push_front(k)
	if not ice:
		for pid in _slide.keys():
			loop_stop(int(_slide[pid]))
		_slide.clear()
	if _music_on and _last_track == "fight":
		_request(_track_key("fight"))   # bar-synced crossfade


func _on_arena(arena_name = "") -> void:
	set_arena(str(arena_name) if arena_name != null else "")


func _is_pid_present(pv) -> bool:
	for p in _grp("players"):
		if is_instance_valid(p) and p.get("pid") == pv:
			return true
	return false


func _hint_named(n) -> bool:
	if not (is_instance_valid(n) and n is Node):
		return false
	var nm := String(n.name)
	for h in HINT_NAMES:
		if nm.begins_with(h) or nm.contains(h):
			return true
	return false


## inputs.gd _show_hint banner: plain CanvasLayer (layer 50) with a Label child; its name falls back to
## "@CanvasLayer@N" when an older "InputHint" is still fading out.
func _is_hint_banner(n) -> bool:
	if not (is_instance_valid(n) and n is Node):
		return false
	return n is CanvasLayer and n.get_script() == null and (n as CanvasLayer).layer == 50 \
		and n.get_child_count() > 0 and n.get_child(0) is Label


func _player_node(pid: int):
	if is_inside_tree():
		for n in _grp("players"):
			if is_instance_valid(n) and n is Node3D and n.is_in_group("players") and "pid" in n and _as_pid(n.get("pid")) == pid:
				return n
	return null


func _on_sour(pid_in = -1, on_in = false) -> void:
	var pid := _as_pid(pid_in)
	if pid < 0:
		return
	var on: bool = bool(on_in) if (on_in is bool or on_in is int or on_in is float) else false
	if on:
		if hicks_mode(pid) != "pickle":
			set_hicks_mode(pid, "pickle", PICKLE_TIME)
	else:
		set_hicks_mode(pid, "")


## Change a running loop's level (linear 0..1+) and optionally its pitch.
func loop_set(handle: int, volume_linear: float, pitch: float = -1.0) -> void:
	for L in _loops:
		if L.h == handle and not L.out:
			L.vol = maxf(volume_linear, 0.0)
			if pitch > 0.0:
				L.pitch = pitch


## Frost on a player: call while the cold acts (amount 0..1); held FROST_HOLD s, then decays.
func set_frost(pid: int, amount: float, node = null) -> void:
	var f: Dictionary = _frost.get(pid, {"lvl": 0.0, "t": 0.0, "on": false, "h": -1})
	f.lvl = maxf(float(f.lvl), clampf(amount, 0.0, 1.0))
	f.t = Time.get_ticks_msec() / 1000.0
	_frost[pid] = f
	if node is Node3D and is_instance_valid(node):
		_player_nodes[pid] = weakref(node)


func frost_level(pid: int) -> float:
	return float(_frost.get(pid, {}).get("lvl", 0.0))


func _update_frost(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for pid in _frost:
		var f: Dictionary = _frost[pid]
		if now - float(f.t) > FROST_HOLD:
			f.lvl = maxf(float(f.lvl) - FROST_DECAY * delta, 0.0)
		if not f.on and f.lvl >= FROST_ON and now >= float(f.get("retry", 0.0)):
			var target = null
			var v = _player_nodes.get(pid)
			if v is WeakRef:
				target = v.get_ref()
			elif v is Vector3:
				target = v
			f.h = loop_start("frost", target)
			f.on = f.h >= 0
		elif f.on and f.lvl < FROST_OFF:
			loop_stop(int(f.h))
			f.on = false
			f.h = -1
		if f.on:
			if loop_count("frost") == 0 or not _loops.any(func(L): return L.h == f.h and not L.out):
				f.on = false   # stolen (limit) or node gone -> don't fight for the slot every frame
				f.h = -1
				f.retry = now + 0.75
			else:
				loop_set(int(f.h), lerpf(0.5, 1.0, clampf((float(f.lvl) - FROST_ON) / (1.0 - FROST_ON), 0.0, 1.0)))


func loop_stop(what) -> void:
	for L in _loops.duplicate():
		if L.out:
			continue
		var hit := false
		if what is int:
			hit = L.h == what
		elif what is String or what is StringName:
			hit = L.key == ALIASES.get(String(what).to_lower(), String(what).to_lower())
		elif what is Object and L.node != null:
			hit = L.node.get_ref() == what
		if hit:
			_loop_release(L, false)


func loop_count(loop_name: String = "") -> int:
	var key: String = ALIASES.get(loop_name.to_lower(), loop_name.to_lower())
	return _loops.filter(func(L): return not L.out and (key == "" or L.key == key)).size()


func _on_loop_node_exit(h: int) -> void:
	loop_stop(h)


## The node of one or more loops leaves the tree: release all of them (freed-safe, by instance id).
func _on_loop_node_gone(id: int) -> void:
	for L in _loops.duplicate():
		if L.out or L.node == null:
			continue
		var n = L.node.get_ref()
		if n == null or not is_instance_valid(n) or n.get_instance_id() == id:
			_loop_release(L, false)


func _new_loop3() -> AudioStreamPlayer3D:
	var p3 := AudioStreamPlayer3D.new()
	p3.bus = _sfx_bus
	p3.attenuation_model = attenuation_model
	p3.unit_size = unit_size
	p3.max_distance = max_distance
	p3.panning_strength = panning_strength
	p3.max_db = max_db
	p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p3)
	return p3


func _new_loop2() -> AudioStreamPlayer:
	var p2 := AudioStreamPlayer.new()
	p2.bus = _sfx_bus
	add_child(p2)
	return p2


## fade out (or cut when `hard`), then return the player to the free list
func _loop_release(L: Dictionary, hard: bool) -> void:
	L.out = true
	_loops_dirty = true
	if hard:
		L.g = 0.0
		_loop_finish(L)


func _loop_finish(L: Dictionary) -> void:
	if L.p3:
		L.p3.stop()
		L.p3.stream = null
		_loop_free3.append(L.p3)
	if L.p2:
		L.p2.stop()
		L.p2.stream = null
		_loop_free2.append(L.p2)
	_loops.erase(L)


## Mix tier of a sound name (3 protect, 2 normal, 1 detail), cached.
func _tier(key: String) -> int:
	var c = _tier_cache.get(key)
	if c != null:
		return c
	var t := 2
	var cat: String = SfxGen.CATEGORY.get(key, "impact")
	if key in TIER_DETAIL:
		t = 1
	elif key in TIER_FEEDBACK or _is_priority(key) or cat == "jingle" or cat == "ui":
		t = 3
	else:
		for suf in TIER_TELL_SUFFIX:
			if key.ends_with(suf):
				t = 3
		if t == 2 and cat == "ambient":
			t = 1
	_tier_cache[key] = t
	return t


func _is_priority(key: String) -> bool:
	if _prio_set.is_empty():
		for k in PRIORITY:
			_prio_set[k] = true
	return _prio_set.has(key) or key.begins_with("ui_")


## Music ducking from SFX density: peak follower on the SFX bus + active voice count.
func _update_dyn_duck(delta: float) -> void:
	_dd_acc += delta
	if _dd_acc < SLOW_TICK:
		return
	delta = _dd_acc
	_dd_acc = 0.0
	var target := 0.0
	var sb := AudioServer.get_bus_index(_sfx_bus)
	if sb != -1 and _sfx_bus != &"Master":
		var pk := maxf(AudioServer.get_bus_peak_volume_left_db(sb, 0), AudioServer.get_bus_peak_volume_right_db(sb, 0))
		var lin := db_to_linear(pk) if pk > -150.0 else 0.0
		# envelope follower (attack/release)
		var tc := DYN_DUCK_ATTACK if lin > _sfx_env else DYN_DUCK_RELEASE
		_sfx_env += (lin - _sfx_env) * clampf(delta / tc, 0.0, 1.0)
		var env_db := linear_to_db(maxf(_sfx_env, 0.000001))
		target = -DYN_DUCK_MAX_DB * clampf((env_db - DYN_DUCK_START_DB) / (DYN_DUCK_FULL_DB - DYN_DUCK_START_DB), 0.0, 1.0)
	_active_map()
	var voices := _act_voices
	target = minf(target, -DYN_DUCK_MAX_DB * clampf((voices - 6) / 12.0, 0.0, 1.0))
	var tc2 := DYN_DUCK_ATTACK if target < _dyn_duck_db else DYN_DUCK_RELEASE
	_dyn_duck_db += (target - _dyn_duck_db) * clampf(delta / tc2, 0.0, 1.0)
	var cx := clampf(float(voices - 10) / 8.0, 0.0, 1.0)
	if _sfx_env > 0.0:
		cx = maxf(cx, clampf((linear_to_db(_sfx_env) - CHAOS_ENV_FROM_DB) / (CHAOS_ENV_FULL_DB - CHAOS_ENV_FROM_DB), 0.0, 1.0))
	_chaos_x += (cx - _chaos_x) * clampf(delta / (DYN_DUCK_ATTACK if cx > _chaos_x else DYN_DUCK_RELEASE), 0.0, 1.0)


## would _interval_ok pass? (no side effect)
func _interval_peek(key: String) -> bool:
	if not MIN_INTERVAL.has(key):
		return true
	return Time.get_ticks_msec() - int(_last_play.get(key, -100000)) >= int(MIN_INTERVAL[key] * 1000.0)


func _interval_ok(key: String) -> bool:
	if not MIN_INTERVAL.has(key):
		return true
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(key, -100000)) < int(MIN_INTERVAL[key] * 1000.0):
		return false
	_last_play[key] = now
	return true


func _rate_ok(key: String) -> bool:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_frame_counts.clear()
	var c: int = _frame_counts.get(key, 0)
	if c >= (4 if key in ["mega_hicks", "emote", "sprint_start", "chain_zap"] else MAX_SAME_PER_FRAME):   # 4 players may MEGA/emote at once
		return false
	_frame_counts[key] = c + 1
	return true


func _count_active(key: String) -> int:
	return int(_active_map().get(key, 0))


## Active voices per sound name, rebuilt once per frame (play()/dyn duck share it; _acquire keeps it current).
func _active_map() -> Dictionary:
	var f := Engine.get_process_frames()
	if f != _act_frame:
		_act_frame = f
		_act.clear()
		_act_voices = 0
		for p in _pool:
			if p.playing:
				var k: String = p.get_meta("key", "")
				_act[k] = int(_act.get(k, 0)) + 1
				if not k.begins_with("ui_"):
					_act_voices += 1
		for p in _pool3d:
			if p.playing:
				var k: String = p.get_meta("key", "")
				_act[k] = int(_act.get(k, 0)) + 1
				_act_voices += 1
	return _act


## Pick a player: steal the oldest same-name voice when over its limit, else a free
## one, else the oldest voice overall.
func _acquire(pool: Array, key: String, active: int) -> Node:
	var limit: int = VOICE_LIMIT.get(key, VOICE_LIMIT_DEFAULT)
	var pick: Node = null
	_active_map()
	var budget_full := _act_voices >= GLOBAL_VOICE_LIMIT and not key.begins_with("ui_")
	if active < limit and not budget_full:   # common case: first free voice, no scan of the busy ones
		for p in pool:
			if not p.playing:
				pick = p
				break
	if pick == null:
		var kprio := _is_priority(key)
		var ktier := _tier(key)
		var victim: Node = null   # lowest tier, then oldest; never above our own tier
		var vt := 0
		var vtier := 99
		var oldest_same: Node = null
		var st := 0
		var free: Node = null
		for p in pool:
			if not p.playing:
				if free == null:
					free = p
				continue
			var t: int = p.get_meta("t", 0)
			if (oldest_same == null or t < st) and p.get_meta("key", "") == key:
				oldest_same = p
				st = t
			if bool(p.get_meta("prio", false)) and not kprio:
				continue
			var ptier: int = p.get_meta("tier", 2)
			if ptier > ktier:
				continue
			if ptier < vtier or (ptier == vtier and t < vt):
				victim = p
				vt = t
				vtier = ptier
		if active >= limit and oldest_same != null:
			pick = oldest_same
		elif budget_full:
			if victim != null and vtier < ktier:
				pick = victim
			elif ktier >= 3 and free != null:
				pick = free   # tier 3 may overrun the budget while the pool has room
			else:
				pick = victim if victim != null else oldest_same
		elif free != null:
			pick = free
		else:
			pick = victim   # pool exhausted: lowest tier / oldest, else drop
		if pick == null:
			return null
	_active_map()
	if pick.playing:
		var ok: String = pick.get_meta("key", "")
		_act[ok] = maxi(int(_act.get(ok, 0)) - 1, 0)
		_act_voices -= 1
		pick.stop()
	_act[key] = int(_act.get(key, 0)) + 1
	_act_voices += 1
	pick.set_meta("key", key)
	pick.set_meta("prio", _is_priority(key))
	pick.set_meta("tier", _tier(key))
	pick.set_meta("t", Time.get_ticks_usec())
	return pick
