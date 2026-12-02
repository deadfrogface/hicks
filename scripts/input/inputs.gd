extends "res://scripts/input/inputs_teile/inputs_1.gd"
## Aufgeteilt in 1 Teile unter res://scripts/input/inputs_teile (Vererbungskette, Code nur verschoben).
## Autoload "Inputs" – PS-Controller + Tastatur für bis zu 4 lokale Spieler.
## API:
##   get_move(pid) -> Vector2 (Länge 0..1, Deadzone + D-Pad)
##   get_aim(pid)  -> Vector2 (normiert, behält letzte Richtung; Tastatur: Pfeile oder Maus)
##   pressed(pid, action) -> bool  (gerade gedrückt; funktioniert in _process UND _physics_process)
##   held(pid, action) -> bool
##   any_pressed(action) -> int    (pid oder -1; für Menüs, inkl. nicht beigetretener Geräte = -2)
##   get_move3/get_aim3(pid, cam=null) -> Vector3 auf XZ (3D, Maus-Zielen per Raycast im eigenen Split-Viewport)
##   solo = true: alle Geräte steuern P1, kein weiterer Beitritt
##   Pro Spieler: PLAYER_OPT_DEFS, get_popt/set_popt/step_popt/popt_label/reset_popts (deadzone, aim_assist, rumble, invert_y)
##   rumble(pid, weak, strong, dur), rumble_event(pid, "hicks"|"hit"|"chili"|...), rumble_enabled, rumble_strength (0-1, gespeichert)
##   nav(pid=-1) -> Vector2i Menü-Richtung mit Halte-Wiederholung (Sticks, D-Pad, Pfeile, WASD)
##   Umbelegen: start_capture(pid, action) -> Signal rebound(action, label); reset_bindings(); glyph() folgt
##   Optionen: swap_sticks, deadzone_scale (0.3-2), calibrate(dev) gegen Stick-Drift (auto bei Join)
##   HICKS_BOT=1: alle Spieler werden Test-Bots (set_bot(pid, on))
##   Actions: chili (R2/R1 | E), water (L2/L1 | Q), dash (R1/O | Shift), jump (L1 | Leertaste), confirm (X | Enter), pause (Options | Esc)
##   Join: X/Enter auf freiem Gerät -> Signal player_joined(pid). join_enabled steuert das.
##   is_joined(pid), joined_pids(), device_of(pid) (-1 = Tastatur), reset_players(), leave(pid); Share/Rücktaste 1,5 s halten = verlassen (Signal leaving(pid, 0..1))

## Ziel-Hilfe (nur Pad): Stärke 0..1 (Optionen-Slider 0-100 %). 0 = aus. Soft-Lock hält das zuletzt
## erfasste Ziel, solange es grob im Kegel bleibt.
var aim_assist_strength := 0.6:
	set(v):
		aim_assist_strength = clampf(v, 0.0, 1.0)
		if not _cfg_loading: save_bindings()
## Kompatibel (bool): true stellt nur dann Standard 60 % her, wenn die Stärke 0 war.
var aim_assist: bool:
	get: return aim_assist_strength > 0.0
	set(v):
		if not v: aim_assist_strength = 0.0
		elif aim_assist_strength <= 0.0: aim_assist_strength = 0.6
## Solo: jedes Gerät steuert P1 (zuletzt benutztes gewinnt), keine weiteren Beitritte.
var solo := false:
	set(v):
		solo = v
		if v:
			for pid in range(1, MAX_PLAYERS):
				leave(pid)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	process_physics_priority = -1000
	Input.joy_connection_changed.connect(_on_joy_changed)
	load_bindings()
	_autojoin_env.call_deferred()
	var dbg = load("res://scripts/input/input_debug.gd")
	if dbg:
		add_child.call_deferred(dbg.new())

func _input(e: InputEvent) -> void:
	if not _capture.is_empty():
		_capture_input(e)
		return
	if (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		if e.device < 100: _last_dev = e.device
	elif (e is InputEventKey and e.pressed) or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 2.0):
		_last_dev = KEYBOARD
	if e is InputEventMouseMotion and e.relative.length() > 2.0:
		_mouse_active = true
		if solo and slots[0] != null:
			slots[0] = KEYBOARD
	elif e is InputEventKey and e.pressed and e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		_mouse_active = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop_rumble_all()   # kein Dauerbrummen bei Alt-Tab / Schließen

func _process(d: float) -> void:
	_poll(0)
	_capture_tick(d)
	_nav_tick(d)
	_leave_tick(d)
	_hotjoin_tick(d)
	_lost_input_check()
	_emote_tick(d)
	_frost_hook()
	_player_sig_hook(d)
	_tutorial_hook()
	_coop_tick(d)
	_market_tick()
	_grillmeister_tick()
	_revive_hint_tick()
	_ice_tick(d)
	_grab_tick(d)
	_lightbar_tick(d)
	_whale_suck_tick()
	if not get_tree().paused:
		for pid in joined_pids():
			if not bots.has(pid) and _edge(0, slots[pid], "recenter"):
				recenter.emit(pid)
	var pz := get_tree().paused
	if pz and not _tree_paused:
		stop_rumble_all()   # Pause/Game Over: laufende Muster sofort aus
	_tree_paused = pz
	if heat_heartbeat and not pz:
		_heartbeat(d)
func _emote_tick(d: float) -> void:
	if get_tree().paused:
		return
	for pid in MAX_PLAYERS:
		_emote_cd[pid] = maxf(0.0, _emote_cd[pid] - d)
		if _emote_cd[pid] > 0.0 or not is_joined(pid) or not pressed(pid, "emote"):
			continue
		var n = _player_node(pid)
		if not (n is Node3D) or n.get("alive") == false or n.is_in_group("downed"):
			continue
		_emote_cd[pid] = EMOTE_CD
		emote.emit(pid)
		var top: Vector3 = n.global_position + Vector3.UP * 2.2
		var fx = get_node_or_null("/root/Fx")
		if fx:
			if fx.has_method("pop_text"): fx.pop_text(top, "HICKS!", PLAYER_COLORS[pid])
			if fx.has_method("burst"): fx.burst(top - Vector3.UP * 0.6, PLAYER_COLORS[pid].lightened(0.3), 6)
		if n.get("squash") != null:
			n.set("squash", 1.0)
		rumble_event(pid, "hicks")

## Alle Vibrationen und laufenden Muster stoppen.
func stop_rumble_all() -> void:
	for pid in MAX_PLAYERS:
		_pattern_gen[pid] += 1
		_r_active_until[pid] = 0
		_r_active_prio[pid] = 0
		var dev = slots[pid]
		if dev != null and dev != KEYBOARD:
			Input.stop_joy_vibration(dev)

func _heartbeat(d: float) -> void:
	for n in _group("players"):
		var pid = n.get("pid")
		if typeof(pid) != TYPE_INT or not is_joined(pid) or is_keyboard(pid) or n.get("dead") == true or n.is_in_group("downed"):
			continue
		var h = n.get("heat")
		var mh = n.get("max_heat")
		if h == null:
			continue
		var h01: float = float(h) / (float(mh) if mh else 100.0)
		if h01 < HEARTBEAT_FROM:
			_beat_t[pid] = 0.0
			continue
		_beat_t[pid] -= d
		if _beat_t[pid] <= 0.0:
			var k := inverse_lerp(HEARTBEAT_FROM, 1.0, clampf(h01, 0.0, 1.0))
			_beat_t[pid] = lerpf(0.9, 0.3, k)   # schneller, je heißer
			if Time.get_ticks_msec() >= _r_active_until[pid]:
				rumble(pid, 0.15 + 0.35 * k, 0.1 + 0.5 * k, 0.07)

func _physics_process(_d: float) -> void:
	_poll(1)

func _poll(i: int) -> void:
	_prev[i] = _cur[i]
	var now := {}
	for dev in _devices():
		var st := {}
		for a in ACTIONS:
			st[a] = _raw(dev, a)
		st["back"] = _raw_back(dev)
		st["emote"] = _code_on(dev, "k:%d" % KEY_T) if dev == KEYBOARD else _code_on(dev, "b:15")
		now[dev] = st
	for pid in bots.keys():
		if is_joined(pid):
			if i == 0:
				_bot_think(pid)
			now[slots[pid]] = _bot[pid].get("act", {})
	_cur[i] = now
	if i == 0:
		_fam_tick()
	if i == 0 and solo and slots[0] != null:
		_solo_switch(now)
	if i == 0:
		var reclaim := not lost_pids().is_empty()
		for dev in now.keys():
			if _edge(i, dev, "confirm") and pid_of(dev) == -1:
				# Rückkehr eines abgezogenen Controllers geht immer, neue Beitritte nur mit join_enabled
				if join_enabled or (reclaim and dev != KEYBOARD):
					_join(dev)

func _solo_switch(now: Dictionary) -> void:
	for dev in now.keys():
		if dev == slots[0]:
			continue
		var active := false
		for a in ACTIONS:
			if now[dev].get(a, false):
				active = true
		if dev == KEYBOARD:
			for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
				if Input.is_physical_key_pressed(k):
					active = true
		elif _stick(dev, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, 0.5) != Vector2.ZERO or _stick(dev, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, 0.5) != Vector2.ZERO:
			active = true
		if active:
			slots[0] = dev
			_light(0)
			if not connected[0]:
				connected[0] = true
				device_returned.emit(0)
				_update_lost_pause()
			if dev != KEYBOARD:
				_mouse_active = false
			return

## Profil dieses Spielers verwerfen -> zurück auf Standard.
func reset_profile(pid: int) -> void:
	if pid < 0 or pid >= MAX_PLAYERS:
		return
	slot_pad[pid] = null
	slot_key[pid] = null
	save_bindings()

func _capture_input(e: InputEvent) -> void:
	var dev: int = _capture.dev
	var code := ""
	var kb := false
	var pdev := -1
	if e is InputEventJoypadButton and e.pressed and (dev == -999 or e.device == dev):
		if e.button_index == JOY_BUTTON_START:
			cancel_capture(); return
		if e.button_index in CAPTURE_RESERVED_PAD:
			return   # X=Bestätigen, Share=Verlassen, PS, D-Pad=Laufen bleiben fest
		code = "b:%d" % e.button_index
		pdev = e.device
	elif e is InputEventJoypadMotion and (dev == -999 or e.device == dev) and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and e.axis_value > 0.6:
		code = "t:%d" % e.axis
		pdev = e.device
	elif e is InputEventKey and e.pressed and not e.echo and (dev == -999 or dev == KEYBOARD):
		if e.physical_keycode == KEY_ESCAPE:
			cancel_capture(); return
		if e.physical_keycode in CAPTURE_RESERVED_KEY:
			return   # Bewegen, Zielen, Bestätigen, Zurück/Verlassen, Pause, Emote bleiben fest
		code = "k:%d" % e.physical_keycode
		kb = true
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] and (dev == -999 or dev == KEYBOARD):
		code = "m:%d" % e.button_index
		kb = true
	if code == "":
		return
	var act: String = _capture.action
	var tbl: Dictionary = bind_key if kb else bind_pad
	var cpid: int = int(_capture.get("pid", -1))
	if cpid >= 0 and cpid < MAX_PLAYERS and is_joined(cpid):
		var sl: Array = slot_key if kb else slot_pad
		if not sl[cpid] is Dictionary:
			sl[cpid] = _default_tbl(KEYBOARD if kb else pdev).duplicate(true)
		tbl = sl[cpid]
	# Konflikt: andere Aktion mit derselben Taste bekommt die alte Belegung
	var old: Array = tbl[act].duplicate()
	for other in REBINDABLE:
		if other != act and code in tbl[other]:
			tbl[other].erase(code)
			if tbl[other].is_empty() and not old.is_empty():
				tbl[other].append(old[0])
	tbl[act] = [code]
	_capture = {}
	save_bindings()
	if get_viewport(): get_viewport().set_input_as_handled()
	rebound.emit(act, code_label(code))

func reset_bindings() -> void:
	bind_pad = DEFAULT_PAD.duplicate(true)
	bind_key = DEFAULT_KEY.duplicate(true)
	pad_profiles.clear()
	slot_pad = [null, null, null, null]
	slot_key = [null, null, null, null]
	save_bindings()

func save_bindings() -> void:
	if _cfg_loading:
		return
	var c := ConfigFile.new()
	c.load(CFG_PATH)   # fremde Sektionen erhalten
	for a in REBINDABLE:
		c.set_value("pad", a, bind_pad[a])
		c.set_value("key", a, bind_key[a])
	c.set_value("pad", "_layout", PAD_LAYOUT)
	c.set_value("opts", "swap_sticks", swap_sticks)
	c.set_value("opts", "deadzone_scale", deadzone_scale)
	c.set_value("opts", "rumble_enabled", rumble_enabled)
	c.set_value("opts", "rumble_strength", rumble_strength)
	c.set_value("opts", "aim_assist_strength", aim_assist_strength)
	c.set_value("opts", "deadzone_pid", deadzone_pid)
	c.set_value("opts", "popts", popts)
	c.set_value("opts", "names", player_names)
	c.set_value("opts", "tutorial_enabled", tutorial_enabled)
	c.set_value("opts", "bot_level", bot_level)
	if c.has_section("pad_profiles"):
		c.erase_section("pad_profiles")
	for k in MAX_PLAYERS:
		c.set_value("slot_bind", "p%d" % k, {"pad": slot_pad[k] if slot_pad[k] != null else {}, "key": slot_key[k] if slot_key[k] != null else {}})
	var i := 0
	for g in pad_profiles:
		c.set_value("pad_profiles", "p%d" % i, {"guid": g, "bind": pad_profiles[g]})
		i += 1
	c.save(CFG_PATH)

func load_bindings() -> void:
	var c := ConfigFile.new()
	if c.load(CFG_PATH) != OK and c.load(OLD_CFG_PATH) != OK:
		return
	for a in REBINDABLE:
		bind_pad[a] = c.get_value("pad", a, bind_pad[a])
		bind_key[a] = c.get_value("key", a, bind_key[a])
	pad_profiles.clear()
	if c.has_section("pad_profiles"):
		for k in c.get_section_keys("pad_profiles"):
			var e = c.get_value("pad_profiles", k)
			if e is Dictionary and e.get("guid", "") != "" and e.get("bind") is Dictionary:
				var b: Dictionary = DEFAULT_PAD.duplicate(true)
				for a in REBINDABLE:
					if e.bind.get(a) is Array:
						b[a] = e.bind[a]
				pad_profiles[e.guid] = b
	for k in MAX_PLAYERS:
		var sb = c.get_value("slot_bind", "p%d" % k, null) if c.has_section("slot_bind") else null
		slot_pad[k] = null
		slot_key[k] = null
		if sb is Dictionary:
			for pair in [["pad", DEFAULT_PAD], ["key", DEFAULT_KEY]]:
				var src = sb.get(pair[0])
				if src is Dictionary and not src.is_empty():
					var t: Dictionary = pair[1].duplicate(true)
					for a in REBINDABLE:
						if src.get(a) is Array: t[a] = src[a]
					if pair[0] == "pad": slot_pad[k] = t
					else: slot_key[k] = t
	if int(c.get_value("pad", "_layout", 1)) < PAD_LAYOUT:   # alte Standardbelegung -> neue, eigene Umbelegungen bleiben
		_migrate_pad(bind_pad)
		for g in pad_profiles: _migrate_pad(pad_profiles[g])
		_migrate_key(bind_key)
		call_deferred("save_bindings")
	set_block_signals(true)
	_cfg_loading = true
	swap_sticks = c.get_value("opts", "swap_sticks", false)
	deadzone_scale = c.get_value("opts", "deadzone_scale", 1.0)
	var dzp = c.get_value("opts", "deadzone_pid") if c.has_section_key("opts", "deadzone_pid") else null
	if dzp is Array and dzp.size() == MAX_PLAYERS:
		for i in MAX_PLAYERS:
			deadzone_pid[i] = clampf(float(dzp[i]), 0.3, 2.0)
	aim_assist_strength = c.get_value("opts", "aim_assist_strength", 0.6)
	var po = c.get_value("opts", "popts") if c.has_section_key("opts", "popts") else null
	if po is Array and po.size() == MAX_PLAYERS:
		for i in MAX_PLAYERS:
			popts[i] = {}
			if po[i] is Dictionary:
				for d in PLAYER_OPT_DEFS:
					if d.key != "deadzone" and po[i].has(d.key):
						popts[i][d.key] = bool(po[i][d.key]) if d.type == "bool" else clampf(float(po[i][d.key]), d.min, d.max)
	var nms = c.get_value("opts", "names") if c.has_section_key("opts", "names") else null
	if nms is Array and nms.size() == MAX_PLAYERS:
		for i in MAX_PLAYERS: player_names[i] = str(nms[i]).substr(0, NAME_LEN)
	rumble_enabled = c.get_value("opts", "rumble_enabled", true)
	tutorial_enabled = c.get_value("opts", "tutorial_enabled", true)
	bot_level = int(c.get_value("opts", "bot_level", 1))
	rumble_strength = c.get_value("opts", "rumble_strength", 1.0)
	_cfg_loading = false
	set_block_signals(false)
	if not FileAccess.file_exists(CFG_PATH):
		save_bindings()   # input.cfg -> settings.cfg

# ---------- Spieler/Slots ----------
func _join(dev: int) -> int:
	if solo and slots[0] != null:
		if not connected[0] and dev != KEYBOARD:
			slots[0] = dev
			connected[0] = true
			_consume(dev, "confirm")
			device_returned.emit(0)
			_update_lost_pause()
		_light(0)
		return 0
	# Controller neu verbunden (evtl. neue ID): verlorenen Slot übernehmen
	for pid in MAX_PLAYERS:
		if slots[pid] != null and not connected[pid] and dev != KEYBOARD:
			slots[pid] = dev
			connected[pid] = true
			calibrate(dev)
			_consume(dev, "confirm")
			device_returned.emit(pid)
			_light(pid)
			rumble(pid, 0.4, 0.6, 0.25)
			_update_lost_pause()
			return pid
	for pid in MAX_PLAYERS:
		if slots[pid] == null:
			slots[pid] = dev
			connected[pid] = true
			_last_aim[pid] = Vector2.RIGHT
			if bot_mode:
				bots[pid] = true
			calibrate(dev)
			player_joined.emit(pid)
			_light(pid)
			rumble_event(pid, "join")
			return pid
	return -1

## Manuell beitreten (z.B. Tests/Solo-Start). dev = -1 Tastatur.
func join_device(dev: int) -> int:
	var p := pid_of(dev)
	return p if p != -1 else _join(dev)

## Test-Spieler ohne echtes Gerät (für Headless-Tests mit 2-4 Spielern). Gibt pid zurück.
## Mit Env HICKS_PLAYERS=N treten beim Start automatisch N Spieler bei (1. = Tastatur).
func join_virtual() -> int:
	var dev := 100
	while pid_of(dev) != -1:
		dev += 1
	return _join(dev)

func _autojoin_env() -> void:
	var n := int(OS.get_environment("HICKS_PLAYERS"))
	if n <= 0:
		return
	join_device(KEYBOARD)
	while joined_pids().size() < mini(n, MAX_PLAYERS):
		join_virtual()

## Alias für join_device.
func join(dev: int) -> int:
	return join_device(dev)

func leave(pid: int) -> void:
	if pid >= 0 and pid < MAX_PLAYERS and slots[pid] != null:
		if not _capture.is_empty() and int(_capture.get("pid", -9)) == pid:
			cancel_capture()   # Spieler weg -> Belegen abbrechen
		var was_lost: bool = not connected[pid]
		slots[pid] = null
		connected[pid] = true
		player_left.emit(pid)
		if was_lost: _update_lost_pause()

func _leave_tick(d: float) -> void:
	if solo or not join_enabled:
		_leave_t.clear()
		return
	for pid in joined_pids():
		var dev := device_of(pid)
		var h := false
		if dev == KEYBOARD:
			h = Input.is_physical_key_pressed(KEY_BACKSPACE)
		elif dev < 100:
			h = Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK) or Input.is_joy_button_pressed(dev, JOY_BUTTON_GUIDE)
		if h and joined_pids().size() <= 1:
			# letzter Spieler kann nicht mitten im Lauf gehen (game.gd ignoriert das sonst -> Slot-Desync)
			if not _leave_t.has(pid):
				_leave_t[pid] = -999.0
				rumble_event(pid, "hit", 0.4)
			continue
		if not h:
			if _leave_t.has(pid):
				_leave_t.erase(pid)
				leaving.emit(pid, 0.0)
			continue
		_leave_t[pid] = float(_leave_t.get(pid, 0.0)) + d
		leaving.emit(pid, minf(_leave_t[pid] / LEAVE_HOLD, 1.0))
		if _leave_t[pid] >= LEAVE_HOLD:
			_leave_t.erase(pid)
			rumble_event(pid, "life_lost")
			leave(pid)
func _hotjoin_tick(d: float) -> void:
	if not _hotjoin_env:
		return
	_hot_t -= d
	if _hot_t > 0.0:
		return
	_hot_t = float(OS.get_environment("HICKS_HOTJOIN_T")) if OS.get_environment("HICKS_HOTJOIN_T") != "" else 4.0
	# Zyklus 1P -> 4P -> 1P: aufbauen bis voll, dann abbauen bis einer übrig
	var n := joined_pids().size()
	if n >= MAX_PLAYERS: _hot_pid = 1
	elif n <= 1: _hot_pid = 0
	if _hot_pid == 1:
		var last: int = joined_pids().back()
		print("HOTJOIN leave P%d" % (last + 1))
		leave(last)
	else:
		var np := join_virtual()
		print("HOTJOIN join P%d" % (np + 1))

func _on_joy_changed(dev: int, is_conn: bool) -> void:
	_fam_cache.erase(dev)
	_guid_cache.erase(dev)   # neues Gerät auf derselben ID -> GUID neu lesen
	var pid := pid_of(dev)
	if pid == -1:
		return
	connected[pid] = is_conn
	if is_conn:
		calibrate.call_deferred(dev)   # neues Gerät/Drift neu messen
		_light.call_deferred(pid)
		device_returned.emit(pid)
	else:
		Input.stop_joy_vibration(dev)
		_r_active_until[pid] = 0
		device_lost.emit(pid)
		if not _capture.is_empty() and _capture.dev == dev:
			cancel_capture()
	_update_lost_pause()

func _update_lost_pause() -> void:
	var lost := lost_pids()
	if not pause_on_lost or not get_tree().current_scene or get_tree().current_scene.scene_file_path.find("main") == -1:
		lost = []
	if lost.is_empty():
		if _lost_paused:
			_lost_paused = false
			if not _was_paused:
				get_tree().paused = false
		if _lost_layer:
			_lost_layer.queue_free()
			_lost_layer = null
		return
	if not _lost_paused:
		_lost_paused = true
		_was_paused = get_tree().paused
		get_tree().paused = true
	if not _lost_layer:
		_lost_layer = CanvasLayer.new()
		_lost_layer.layer = 120
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, 0.6)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lost_layer.add_child(bg)
		var l := Label.new()
		l.name = "Msg"
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 40)
		_lost_layer.add_child(l)
		add_child(_lost_layer)
	var names := []
	for pid in lost:
		names.append("P%d" % (pid + 1))
	(_lost_layer.get_node("Msg") as Label).text = "*hicks* Controller weg: %s\nWieder anstecken und X drücken\n(Enter = ohne weiterspielen)" % ", ".join(names)

func _lost_input_check() -> void:
	if _lost_paused and Input.is_physical_key_pressed(KEY_ENTER):
		for pid in lost_pids():
			if pid == 0 and (solo or joined_pids().size() == 1):
				# P1 nicht rauswerfen: Tastatur übernimmt
				slots[0] = KEYBOARD
				connected[0] = true
				device_returned.emit(0)
			else:
				leave(pid)
		_update_lost_pause()

## Für Menüs: liefert pid des Drückers, -2 wenn ein nicht beigetretenes Gerät gedrückt hat, sonst -1.
func any_pressed(action: String) -> int:
	var i := _frame()
	for dev in _cur[i].keys():
		if _edge(i, dev, action):
			var p := pid_of(dev)
			if p == -1 and solo and slots[0] != null:
				return 0
			return p if p != -1 else -2
	return -1
func _menu_owner_ok() -> bool:
	return menu_pid >= 0 and is_joined(menu_pid) and not solo and connected[menu_pid]
func menu_nav() -> Vector2i:
	return nav(menu_pid) if _menu_owner_ok() else nav(-1)
func menu_pressed(action: String) -> bool:
	if _menu_owner_ok():
		return pressed(menu_pid, action)
	return any_pressed(action) != -1

## Optionen (gespeichert in input.cfg): Sticks tauschen (Linkshänder), Deadzone-Faktor.
var swap_sticks := false:
	set(v):
		swap_sticks = v
		save_bindings()
## Global (kompatibel): setzt alle Spieler. Pro Spieler: set_deadzone/get_deadzone.
var deadzone_scale := 1.0:
	set(v):
		deadzone_scale = clampf(v, 0.3, 2.0)
		for i in MAX_PLAYERS:
			deadzone_pid[i] = deadzone_scale
		save_bindings()
func set_popt(pid: int, key: String, v) -> void:
	var d = _popt_def(key)
	if d == null or pid < 0 or pid >= MAX_PLAYERS: return
	if d.type == "bool": v = bool(v)
	else: v = snappedf(clampf(float(v), d.min, d.max), 0.01)
	if key == "deadzone": deadzone_pid[pid] = v
	else: popts[pid][key] = v
	player_opt_changed.emit(pid, key, v)
	if key == "rumble" and v > 0.0 and is_joined(pid): rumble(pid, 0.3, 0.5, 0.15)   # Vorschau
	save_bindings()
## Menü-Komfort: Wert um step (float) bzw. umschalten (bool).
func step_popt(pid: int, key: String, dir: int) -> void:
	var d = _popt_def(key)
	if d == null: return
	if d.type == "bool": set_popt(pid, key, not bool(get_popt(pid, key)))
	else: set_popt(pid, key, float(get_popt(pid, key)) + d.step * signf(dir))
func reset_popts(pid: int) -> void:
	if pid < 0 or pid >= MAX_PLAYERS: return
	popts[pid] = {}
	deadzone_pid[pid] = 1.0
	save_bindings()
func set_deadzone(pid: int, v: float) -> void:
	if pid < 0 or pid >= MAX_PLAYERS:
		return
	deadzone_pid[pid] = clampf(v, 0.3, 2.0)
	save_bindings()

func _axis(dev: int, ax: int) -> float:
	if swap_sticks:
		ax = {JOY_AXIS_LEFT_X: JOY_AXIS_RIGHT_X, JOY_AXIS_LEFT_Y: JOY_AXIS_RIGHT_Y, JOY_AXIS_RIGHT_X: JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_Y: JOY_AXIS_LEFT_Y}.get(ax, ax)
	var r: float = _rest.get("%d:%d" % [dev, ax], 0.0)
	var v := Input.get_joy_axis(dev, ax) - r
	return clampf(v / (1.0 - absf(r)), -1.0, 1.0) if v * r < 0 else clampf(v, -1.0, 1.0)
func _stick(dev: int, ax: int, ay: int, dz: float) -> Vector2:
	var p := pid_of(dev)
	dz = clampf(dz * (deadzone_pid[p] if p >= 0 else deadzone_scale), 0.02, 0.9)
	var v := Vector2(_axis(dev, ax), _axis(dev, ay))
	if p >= 0 and popts[p].get("invert_y", false): v.y = -v.y
	var l := v.length()
	if l < dz:
		return Vector2.ZERO
	return v / l * clampf((l - dz) / (OUTER_DZ - dz), 0.0, 1.0)   # äußere Totzone: abgenutzte Sticks erreichen 1.0

func get_move(pid: int) -> Vector2:
	if not is_joined(pid):
		return Vector2.ZERO
	if bots.has(pid):
		return _bot[pid].get("move", Vector2.ZERO)
	var dev: int = slots[pid]
	var v := Vector2.ZERO
	if dev == KEYBOARD:
		v.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		v.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		return v.normalized()
	v = _snap_axes(_stick(dev, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, DEADZONE))
	var dp := Vector2(
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
	if dp != Vector2.ZERO:
		v = dp.normalized()
	return v.limit_length(1.0)

func get_aim(pid: int) -> Vector2:
	if not is_joined(pid):
		return Vector2.RIGHT
	if bots.has(pid):
		_last_aim[pid] = _bot[pid].get("aim", _last_aim[pid])
		return _last_aim[pid]
	var dev: int = slots[pid]
	var a := Vector2.ZERO
	if dev == KEYBOARD:
		a.x = float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
		a.y = float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
		if a == Vector2.ZERO and _mouse_active:
			var p = _player_pos(pid)
			if p != null:
				var vp := get_viewport()
				var m: Vector2 = vp.get_canvas_transform().affine_inverse() * vp.get_mouse_position()
				a = m - p
				if a.length() < 4.0:
					a = Vector2.ZERO
	else:
		a = _stick(dev, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, AIM_RELEASE if _aim_on[pid] else AIM_DEADZONE)
		_aim_on[pid] = a != Vector2.ZERO
		if a == Vector2.ZERO:
			# Kein rechter Stick: in Laufrichtung zielen
			a = _stick(dev, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, AIM_DEADZONE)
	if a != Vector2.ZERO:
		_last_aim[pid] = a.normalized()
	return _last_aim[pid]

func get_move3(pid: int, cam: Camera3D = null) -> Vector3:
	return to_3d(get_move(pid), cam if cam else camera_of(pid))

func get_aim3(pid: int, cam: Camera3D = null) -> Vector3:
	var c: Camera3D = cam if cam else camera_of(pid)
	if is_keyboard(pid) and _mouse_active and not bots.has(pid):
		var n = _player_node(pid)
		if n is Node3D and c:
			var mp := _mouse_in_view(pid, c)
			var o := c.project_ray_origin(mp)
			var d := c.project_ray_normal(mp)
			var y: float = n.global_position.y
			if absf(d.y) > 0.001:
				var hit: Vector3 = o + d * ((y - o.y) / d.y)
				var a: Vector3 = hit - n.global_position
				a.y = 0.0
				if a.length() > 0.1:
					a = a.normalized()
					_last_aim[pid] = Vector2(a.x, a.z).rotated(-c.global_rotation.y)
					return a
	var r := to_3d(get_aim(pid), c).normalized()
	if aim_assist_strength > 0.0 and not is_keyboard(pid) and popts[clampi(pid, 0, MAX_PLAYERS - 1)].get("aim_assist", true):
		r = _assist(pid, r)
	return r

func _assist(pid: int, dir: Vector3) -> Vector3:
	var n = _player_node(pid)
	if not (n is Node3D):
		return dir
	var s := aim_assist_strength
	var best := dir
	var best_ang := AIM_ASSIST_ANGLE * (0.5 + s)
	var best_e = null
	# Soft-Lock: altes Ziel bevorzugen, solange es im 1,6-fachen Kegel bleibt
	var lk = _lock[pid].get_ref() if _lock[pid] else null
	if lk is Node3D and is_instance_valid(lk) and lk.is_in_group("enemies"):
		var lt: Vector3 = lk.global_position - n.global_position
		lt.y = 0.0
		var ll := lt.length()
		if ll > 0.01 and ll <= _aa_range() and dir.angle_to(lt) < best_ang * 1.6:
			return dir.slerp(lt / ll, 0.8 * s).normalized()
	_lock[pid] = null
	# Magnetismus: nahe Gegner haben einen breiteren Kegel (größer im Bild) und ziehen stärker
	var best_sc := 1.0
	var aa_r := _aa_range()
	var best_d := aa_r
	for e in _group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var to: Vector3 = e.global_position - n.global_position
		to.y = 0.0
		var dist := to.length()
		if dist < 0.01 or dist > aa_r:
			continue
		var cone := best_ang * (1.0 + 1.5 * clampf(1.0 - dist / 6.0, 0.0, 1.0))
		var sc := dir.angle_to(to) / cone
		if sc < best_sc:
			best_sc = sc
			best = to / dist
			best_e = e
			best_d = dist
	if best_e == null:
		return dir
	_lock[pid] = weakref(best_e)
	var pull := 0.8 * s * lerpf(1.0, 0.55, best_d / AIM_ASSIST_RANGE)
	return dir.slerp(best, pull).normalized()

## Tutorial-Hinweise (erste ~30 s Solo). Optionen: tutorial_enabled (gespeichert).
var tutorial_enabled := true:
	set(v):
		tutorial_enabled = v
		if not _cfg_loading and is_inside_tree():
			save_bindings()
func _tutorial_hook() -> void:
	var g := _game_node()
	if g == null or (_tut_game and _tut_game.get_ref() == g):
		return
	_tut_game = weakref(g)
	var is_solo: bool = g.is_solo() if g.has_method("is_solo") else solo
	if not tutorial_enabled or not is_solo or bots.has(0) or OS.get_environment("HICKS_BOT") != "":
		return
	var tut: Node = load("res://scripts/input/tutorial.gd").new()
	tut.name = "Tutorial"
	g.add_child(tut)

## Gurkenglas: game.pickup(pid, kind) -> Muster "gurke".
func _on_pickup(pid: int, kind) -> void:
	if str(kind).to_lower().begins_with("gurk"):
		rumble_event(pid, "gurke")
	elif kind == "turbo" or kind == "schild":
		rumble_event(pid, "powerup")
func _shield_tick() -> void:
	for pid in MAX_PLAYERS:
		var n = _player_node(pid) if is_joined(pid) else null
		var st := float(n.get("shield_t")) if n is Node and n.get("shield_t") != null else 0.0
		if st <= 0.0 and _shield_prev[pid] > 0.15: rumble_event(pid, "shield_break")
		_shield_prev[pid] = st

## Wasabi-Wal SOG (phase 2): ziehendes Dauer-Rumble, stärker je näher am Maul und je länger der Sog läuft.
func _whale_suck_tick() -> void:
	if get_tree().paused or not rumble_enabled:
		return
	for b in _group("bosses"):
		if not (b.get("dive_to") is Vector3) or b.get("phase") != 2:
			continue
		var r := float(b.get("radius") if b.get("radius") != null else 3.0)
		var vis = b.get("visual")
		var mouth: Vector3 = b.global_position + (Vector3.FORWARD.rotated(Vector3.UP, vis.rotation.y) * r if vis is Node3D else Vector3.ZERO)
		var ramp := clampf(1.0 - float(b.get("ptimer") if b.get("ptimer") != null else 0.0) / 2.2, 0.0, 1.0)
		for pid in joined_pids():
			if bots.has(pid):
				continue
			var n = _player_node(pid)
			if not (n is Node3D):
				continue
			var d := Vector2(n.global_position.x - mouth.x, n.global_position.z - mouth.z).length()
			var k := clampf(1.0 - d / 24.0, 0.15, 1.0)
			rumble_event(pid, "whale_suck", k * (0.5 + 0.5 * ramp))

func _frost_hook() -> void:
	var g := _game_node()
	if g == null or (_hooked and _hooked.get_ref() == g): return
	_hooked = weakref(g)
	if g.has_signal("frost_changed") and not g.is_connected("frost_changed", _on_frost):
		g.connect("frost_changed", _on_frost)
	if g.has_signal("pickup") and not g.is_connected("pickup", _on_pickup):
		g.connect("pickup", _on_pickup)
	_coop_hint_shown = false
	_coop_t = 0.0
	_market_hint_shown = false
	_stall_seen.clear()
	_wurst_seen.clear()
	_fc_seen.clear()
	_gm_state.clear()
	for sig in ["hicks_chain", "chain_window"]:
		if g.has_signal(sig) and not g.is_connected(sig, _on_chain):
			g.connect(sig, _on_chain)
	_revive_hint_shown = false
	if g.get_node_or_null("MateArrows") == null:
		var ma = preload("res://scripts/input/mate_arrows.gd").new()
		ma.name = "MateArrows"; ma.game = g
		g.add_child(ma)
	_ice_hint_shown = false
	if g.has_signal("player_revived") and not g.is_connected("player_revived", _on_revived):
		g.connect("player_revived", _on_revived)
	if g.has_signal("player_spawned") and not g.is_connected("player_spawned", _on_dropin):
		g.connect("player_spawned", _on_dropin)
	if g.has_signal("perk_offer") and not g.is_connected("perk_offer", _on_perk_offer):
		g.connect("perk_offer", _on_perk_offer)
	if g.has_signal("perk_chosen") and not g.is_connected("perk_chosen", _on_perk_chosen):
		g.connect("perk_chosen", _on_perk_chosen)
	for sig in ["hicks_chain", "hicks_chain_multi"]:
		if g.has_signal(sig) and not g.is_connected(sig, _on_chain_rumble):
			g.connect(sig, _on_chain_rumble)
	if g.has_signal("jump_pad_used") and not g.is_connected("jump_pad_used", _on_pad_launch):
		g.connect("jump_pad_used", _on_pad_launch)
	if g.has_signal("boss_phase_changed") and not g.is_connected("boss_phase_changed", _on_boss_phase):
		g.connect("boss_phase_changed", _on_boss_phase)
	for w in g.find_children("*", "", true, false):
		if w.has_signal("theme_wave") and not w.is_connected("theme_wave", _on_theme_wave):
			w.connect("theme_wave", _on_theme_wave)

func _ice_tick(d: float) -> void:
	var g := _game_node()
	if g == null or get_tree().paused: return
	var icy: bool = g.get("arena_name") == "eisdiele"
	if icy and not _ice_hint_shown:
		_ice_hint_shown = true
		if tutorial_enabled and joined_pids().size() > bots.size():
			_show_hint("EISDIELE! Glatt - frueh bremsen, Softeis friert ein!", Color(0.6, 0.85, 1.0), 3.5)
	# Softeis-Kanone zielt (tell >= 0): Ziel bekommt 1x Warn-Rumble pro Schuss
	for c in _group("eis_hazards"):
		if not is_instance_valid(c) or c.get("tell") == null: continue
		var tl: float = c.tell
		var id: int = c.get_instance_id()
		if tl >= 0.0 and not _cannon_warned.get(id, false):
			_cannon_warned[id] = true
			var tg = c.get("target")
			if is_instance_valid(tg) and tg.get("pid") != null and not bots.has(int(tg.pid)):
				rumble_event(int(tg.pid), "softeis_tell")
		elif tl < 0.0:
			_cannon_warned[id] = false
	_ice_acc += d
	if _ice_acc < 0.12: return
	_ice_acc = 0.0
	for pid in joined_pids():
		if bots.has(pid): continue
		var n = _player_node(pid)
		if not (n is CharacterBody3D) or n.is_in_group("downed"): continue
		if float(n.get("sticky_t") if n.get("sticky_t") != null else 0.0) > 0.0 and get_move(pid).length() > 0.3:
			rumble_event(pid, "sticky")   # Zuckerwatte klebt: zähes Brummen beim Laufen
		var tr := _traction(n)
		if tr >= 0.8: continue
		var v := Vector2(n.velocity.x, n.velocity.z)
		if v.length() < 3.0: continue
		var mv := get_move(pid)
		var mis := 1.0 if mv.length() < 0.2 else clampf(1.0 - mv.normalized().dot(v.normalized()), 0.0, 1.0)
		if mis > 0.5:
			rumble_event(pid, "ice_slide", clampf((mis - 0.3) * (1.0 - tr) * v.length() / 10.0, 0.08, 0.4))

## Revive-Rumble: Wiederbelebter voll, Helfer in 8 m leicht.
func _on_revived(pid = 0) -> void:
	if typeof(pid) != TYPE_INT: return
	rumble_event(pid, "revive")
	var rn = _player_node(pid)
	if not (rn is Node3D): return
	for q in joined_pids():
		if q == pid: continue
		var n = _player_node(q)
		if n is Node3D and _xz(n.global_position).distance_to(_xz(rn.global_position)) < 8.5:
			rumble_event(q, "revive", 0.6)
func _revive_hint_tick() -> void:
	if _revive_hint_shown or not tutorial_enabled or joined_pids().size() < 2 or joined_pids().size() <= bots.size():
		return
	if _group("downed").is_empty(): return
	_revive_hint_shown = true
	_show_hint("MITSPIELER UMGEFALLEN! Anzielen + 2 s hicksen = Revive", Color(0.55, 1.0, 0.6), 3.0)

## Kettenblitz-Rumble: hicks_chain(a, b, hits) oder hicks_chain_multi(players: Array, hits).
## 2er = "chain", 3er/4er = "chain_multi" (stärker). hits hebt die Stärke leicht.
func _on_chain_rumble(a = null, b = null, c = null) -> void:
	var nodes: Array = a if a is Array else [a, b]
	var hits: int = int(c) if (c is int or c is float) else (int(b) if a is Array and (b is int or b is float) else 0)
	var n := 0
	for x in nodes:
		if is_instance_valid(x) and x.get("pid") != null: n += 1
	var ev := "chain_multi" if n >= 3 else "chain"
	for x in nodes:
		if is_instance_valid(x) and x.get("pid") != null:
			rumble_event(int(x.pid), ev, clampf(0.75 + 0.05 * hits, 0.75, 1.0))
func _coop_tick(d: float) -> void:
	if _coop_hint_shown or get_tree().paused or _game_node() == null:
		return
	_coop_t += d
	if _coop_t < 8.0 or Engine.get_process_frames() % 15 != 0:
		return
	var ps := []
	for pid in joined_pids():
		if bots.has(pid): continue
		var n = _player_node(pid)
		if n is Node3D and not n.is_in_group("downed"): ps.append(n.global_position)
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			if ps[i].distance_to(ps[j]) <= 20.0:
				_on_chain()
				return
func _on_chain(_a = null, _b = null, _c = null) -> void:
	if _coop_hint_shown or not tutorial_enabled or joined_pids().size() - bots.size() < 2:
		return
	_coop_hint_shown = true
	_show_hint("ZUSAMMEN HICKSEN! Gleichzeitig hicksen -> Kettenblitz", Color(0.6, 0.9, 1.0), 2.5)

func _on_perk_chosen(pid_v = null, _id = null, _lvl = null) -> void:
	if typeof(pid_v) == TYPE_INT and is_joined(pid_v): rumble_event(pid_v, "pickup")

## Drop-in mitten im Lauf: neben einen lebenden Mitspieler setzen statt Arena-Mitte, Hinweis + Rumble.
func _on_dropin(p: Node) -> void:
	var g := _game_node()
	if g == null or not g.get("started") or g.get("over") or not is_instance_valid(p):
		return
	var mate: Node3D = null
	for o in _group("players"):
		if o != p and is_instance_valid(o) and o.get("alive") != false and not o.is_in_group("downed"):
			mate = o
			break
	if mate:
		var off := Vector3(1.6, 0, 0).rotated(Vector3.UP, randf() * TAU)
		var pos := mate.global_position + off
		pos.x = clampf(pos.x, -28.0, 28.0); pos.z = clampf(pos.z, -15.0, 15.0); pos.y = 0.0
		p.position = pos
	var pid: int = p.get("pid") if p.get("pid") != null else 0
	_show_hint("P%d IST DABEI!" % (pid + 1), _pcol(pid), 1.6)
	rumble_event(pid, "join")
func _grillmeister_tick() -> void:
	if get_tree().paused: return
	_elite_tick_rumble()
	_snack_tick_rumble()
	_shield_tick()
	var hz := _group("hazards")
	var now_ids := {}
	for h in hz:
		if not is_instance_valid(h) or not (_script_is(h, "sausage.gd") or _script_is(h, "soup_blob.gd")): continue
		var id: int = h.get_instance_id()
		now_ids[id] = true
		if not _wurst_seen.has(id):
			_wurst_seen[id] = h.to
			for pid in joined_pids():
				var n = _player_node(pid)
				if n is Node3D and _xz(n.global_position).distance_to(_xz(h.to)) < 2.5:
					rumble_event(pid, "wurst_warn")
	for id in _wurst_seen.keys():
		if now_ids.has(id): continue
		var to: Vector3 = _wurst_seen[id]
		_wurst_seen.erase(id)
		for pid in joined_pids():
			var n = _player_node(pid)
			if not (n is Node3D): continue
			var dd := _xz(n.global_position).distance_to(_xz(to))
			if dd < 1.4: rumble_event(pid, "wurst_land")
			elif dd < 5.0: rumble_event(pid, "wurst_land", clampf(0.6 - dd / 10.0, 0.15, 0.5))
	# Eiskönig: Frostkreis unter dir -> 1 s anschwellendes Kribbeln (Ansage), Frost selbst kommt über frost_changed
	var fc_now := {}
	for h in hz:
		if not is_instance_valid(h) or not _script_is(h, "frost_circle.gd"): continue
		var id: int = h.get_instance_id()
		fc_now[id] = true
		if _fc_seen.has(id): continue
		_fc_seen[id] = true
		var rr: float = float(h.get("r")) + 1.5
		for pid in joined_pids():
			var n = _player_node(pid)
			if n is Node3D and _xz(n.global_position).distance_to(_xz(h.global_position)) < rr:
				rumble_event(pid, "ek_tell")
	for id in _fc_seen.keys():
		if not fc_now.has(id): _fc_seen.erase(id)
	for m in _group("minibosses"):
		if not is_instance_valid(m): continue
		if m.has_signal("raged") and not m.is_connected("raged", _on_raged):
			m.connect("raged", _on_raged)
		if _script_is(m, "suppenkasper.gd"):   # DAMPF!: Ring r3.2 um den Kasper (TELL=1, STEAM=2)
			var sid: int = m.get_instance_id()
			var sst: int = int(m.state)
			if sst == int(_gm_state.get(sid, -1)): continue
			_gm_state[sid] = sst
			for pid in joined_pids():
				var n = _player_node(pid)
				if not (n is Node3D): continue
				var dk := _xz(n.global_position).distance_to(_xz(m.global_position))
				if sst == 1 and dk < 5.0: rumble_event(pid, "flambe_tell")
				elif sst == 2 and dk < 3.6: rumble_event(pid, "flambe", 0.7)
			continue
		if not _script_is(m, "grill_master.gd"): continue
		var id: int = m.get_instance_id()
		var st: int = int(m.state)
		var was: int = int(_gm_state.get(id, -1))
		_gm_state[id] = st
		if st == was: continue
		if st == 2 or st == 3:   # TELL / FLAMBE
			for pid in joined_pids():
				var n = _player_node(pid)
				if not (n is Node3D): continue
				var near := 99.0
				for g in _group("market_hazards"):
					if is_instance_valid(g) and g.get("size") is Vector2:
						near = minf(near, _xz(n.global_position).distance_to(_xz(g.global_position)))
				if st == 2 and near < 6.0: rumble_event(pid, "flambe_tell")
				elif st == 3 and near < 8.0: rumble_event(pid, "flambe", 1.0 if near < 3.5 else 0.4)
func _elite_tick_rumble() -> void:
	var on := {}
	for e in _group("enemies"):
		if not is_instance_valid(e) or not e.has_meta("gold_elite") or not (e is Node3D): continue
		var tl = e.get("_em_tell")
		if not (tl is float) or tl <= 0.0: continue
		var id: int = e.get_instance_id()
		on[id] = true
		if _elite_tell_on.has(id): continue
		for pid in joined_pids():
			var n = _player_node(pid)
			if n is Node3D and _xz(n.global_position).distance_to(_xz(e.global_position)) < 4.5:
				rumble_event(pid, "elite_tell")
	_elite_tell_on = on
func _snack_tick_rumble() -> void:
	var seen := {}
	for e in _group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e): continue
		var pc := _script_is(e, "popcorn_bag.gd")
		var rk := not pc and _script_is(e, "rutsch_kugel.gd")
		if not (pc or rk): continue
		var id: int = e.get_instance_id()
		var st := int(e.get("state"))
		var old_st: int = _pc_state.get(id, -1)
		var bnc := bool(e.get("_bounced")) if rk else false
		seen[id] = st + (10 if bnc else 0)
		var ep := _xz(e.global_position)
		for pid in joined_pids():
			var n = _player_node(pid)
			if not (n is Node3D): continue
			var d := _xz(n.global_position).distance_to(ep)
			if pc and st == 1 and old_st != 1 and d < 5.0: rumble_event(pid, "snack_tell")
			elif rk:
				if st == 1 and old_st % 10 != 1 and d < 12.0: rumble_event(pid, "snack_tell")
				elif st == 2 and d < 2.2: rumble_event(pid, "ice_slide")
				if bnc and old_st >= 0 and old_st < 10 and d < 6.0: rumble_event(pid, "wurst_land")
	_pc_state = seen
	# Eiszapfen (Möwe / Versus-Regen): neuer Ansage-Ring unter dir -> snack_tell
	var iseen := {}
	for h in _group("hazards"):
		if not (h is Node3D) or not is_instance_valid(h) or not _script_is(h, "icicle.gd"): continue
		var hid: int = h.get_instance_id()
		iseen[hid] = true
		if _ic_seen.has(hid): continue
		for pid in joined_pids():
			var n = _player_node(pid)
			if n is Node3D and _xz(n.global_position).distance_to(_xz(h.global_position)) < float(h.get("r")) + 1.0:
				rumble_event(pid, "snack_tell")
	_ic_seen = iseen
	# Grabscher: Erdriss-Ansage (CRACK) unter/neben dir -> snack_tell, einmal pro Riss
	var gseen := {}
	for e in _group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e) or not _script_is(e, "grabscher.gd") or int(e.get("state")) != 3: continue
		var gid: int = e.get_instance_id()
		gseen[gid] = true
		if _gr_seen.has(gid): continue
		for pid in joined_pids():
			var n = _player_node(pid)
			if n is Node3D and _xz(n.global_position).distance_to(_xz(e.global_position)) < 3.5:
				rumble_event(pid, "snack_tell")
	_gr_seen = gseen
	# Knödel-Hopser: Landezone blinkt unter dir (CROUCH) -> snack_tell, einmal pro Sprung
	var kseen := {}
	for e in _group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e) or not _script_is(e, "knoedel.gd") or int(e.get("state")) != 1 or not (e.get("hop_to") is Vector3): continue
		var kid: int = e.get_instance_id()
		kseen[kid] = true
		if _kn_seen.has(kid): continue
		for pid in joined_pids():
			var n = _player_node(pid)
			if n is Node3D and _xz(n.global_position).distance_to(_xz(e.hop_to)) < 2.6 and absf(n.global_position.y - e.hop_to.y) < 1.5:
				rumble_event(pid, "snack_tell")
	_kn_seen = kseen

## Miniboss wird wütend (<40 % HP): kurzer Doppelstoß für alle in 20 m.
## Themen-Welle (Gegner 308326c): Zombie-Horde = schwerer Herzschlag, Geisterstunde = Gänsehaut-Zittern.
func _on_theme_wave(_n = 0, theme = "") -> void:
	var t := str(theme).to_lower()
	var ev := "theme_zombie" if t.contains("zomb") else ("theme_ghost" if t.contains("geist") or t.contains("ghost") else "")
	if ev != "": rumble_event_all(ev)
func _player_sig_hook(dt: float) -> void:
	_psig_t -= dt
	if _psig_t > 0.0: return
	_psig_t = 0.5
	for p in _group("players"):
		if is_instance_valid(p) and p.has_signal("stomped") and not p.is_connected("stomped", _on_stomped):
			p.connect("stomped", _on_stomped)
		if is_instance_valid(p) and p.has_signal("fell_out") and not p.is_connected("fell_out", _on_fell_out):
			p.connect("fell_out", _on_fell_out)

## Aus der Arena gefallen (Core setzt per safe_point zurück): Rumble + Bot-Sprung/Kletter-Zustand leeren.
func _on_fell_out(p = null) -> void:
	if not (p is Node) or not is_instance_valid(p) or p.get("pid") == null: return
	var pid := int(p.pid)
	rumble_event(pid, "fell_out")
	if bots.has(pid) and _bot[pid] is Dictionary:
		for k in ["jhold", "climb_jump", "jst"]:
			_bot[pid].erase(k)

func _on_stomped(p = null, fall_speed = 0.0) -> void:
	if not (p is Node) or not is_instance_valid(p) or p.get("pid") == null: return
	rumble_event(int(p.pid), "stomp", clampf(float(fall_speed) / 14.0, 0.6, 1.0))

func _on_pad_launch(_pad = null, p = null) -> void:
	if not (p is Node) or not is_instance_valid(p) or p.get("pid") == null: return
	rumble_event(int(p.pid), "pad_launch")

func _on_boss_phase(_boss = null, _n = 0) -> void:
	rumble_event_all("boss_phase")

func _on_raged(e = null) -> void:
	if not (e is Node3D) or not is_instance_valid(e): return
	for pid in joined_pids():
		var n = _player_node(pid)
		if n is Node3D and _xz(n.global_position).distance_to(_xz(e.global_position)) < 20.0:
			rumble_event(pid, "boss_stomp", 0.7)
func _grab_tick(d: float) -> void:
	if get_tree().paused: return
	for pid in joined_pids():
		var n = _player_node(pid)
		if not (n is Node3D) or not n.is_in_group("grabbed"):
			_gr_pts[pid] = 0.0
			_gr_stick[pid] = Vector2.ZERO
			continue
		var add := 0.0
		if bots.has(pid):
			add = d * (4.0 + 3.0 * clampf(BOT_SKILL, 0.0, 1.0))
		else:
			if pressed(pid, "confirm") or pressed(pid, "dash"): add += 1.0
			var mv := get_move(pid)
			if mv.length() > 0.6:
				var last: Vector2 = _gr_stick[pid]
				if last == Vector2.ZERO:
					_gr_stick[pid] = mv.normalized()
				elif absf(mv.angle_to(last)) > 1.9:   # Ruck in Gegenrichtung
					add += 1.0
					_gr_stick[pid] = mv.normalized()
		if add <= 0.0: continue
		var before := int(_gr_pts[pid])
		_gr_pts[pid] += add
		if int(_gr_pts[pid]) > before: rumble_event(pid, "struggle")
		if _gr_pts[pid] >= GRAB_ESCAPE:
			_gr_pts[pid] = 0.0
			for e in _group("enemies"):
				if is_instance_valid(e) and e.get("victim") == n and e.has_method("_release"):
					e._release()
					var fx = get_node_or_null("/root/Fx")
					if fx and fx.has_method("pop_text"): fx.pop_text(n.global_position + Vector3.UP * 2.0, "LOSGERISSEN!", PLAYER_COLORS[pid])
					rumble_event(pid, "powerup")
					break
func _market_tick() -> void:
	if get_tree().paused: return
	var hz := _group("market_hazards")
	if hz.is_empty(): return
	if not _market_hint_shown:
		_market_hint_shown = true
		if tutorial_enabled and joined_pids().size() > bots.size():
			_show_hint("NACHTMARKT! Grill = HEISS  -  roter Streifen = Stand kippt!", Color(1.0, 0.6, 0.25), 3.5)
	for h in hz:
		if not is_instance_valid(h) or not (h is Node3D): continue
		var sz = h.get("size")
		if sz is Vector2:   # Grillplatte
			for pid in joined_pids():
				var n = _player_node(pid)
				if not (n is Node3D) or n.get("dead") == true: continue
				var l: Vector3 = h.to_local(n.global_position)
				if absf(l.x) < sz.x * 0.5 + 0.2 and absf(l.z) < sz.y * 0.5 + 0.2:
					rumble_event(pid, "grill_burn")
		elif h.get("fallen") != null:   # Marktstand
			var id: int = h.get_instance_id()
			var f: bool = h.fallen
			var was: bool = _stall_seen.get(id, false)
			_stall_seen[id] = f
			for pid in joined_pids():
				var n = _player_node(pid)
				if not (n is Node3D) or n.get("dead") == true: continue
				var l: Vector3 = h.to_local(n.global_position)
				var inside := absf(l.x) < 1.2 and l.z < 0.5 and l.z > -4.3
				if f and not was:
					var dd: float = h.global_position.distance_to(n.global_position)
					if inside: rumble_event(pid, "stall_crash")
					elif dd < 12.0: rumble_event(pid, "stall_crash", clampf(1.0 - dd / 12.0, 0.2, 0.6))
				elif not f and inside:
					rumble_event(pid, "stall_warn")

func _on_frost(pid: int, on: bool) -> void:
	if on: rumble_event(pid, "frost")
var bot_level := 1:
	set(v):
		bot_level = clampi(v, 0, 2)
		var env := OS.get_environment("HICKS_BOT_SKILL")
		BOT_SKILL = clampf(float(env), 0.0, 1.0) if env != "" else BOT_LEVEL_SKILL[bot_level]
		if not _cfg_loading and is_inside_tree(): save_bindings()
func bot_level_name(l := -1) -> String:
	return BOT_LEVELS[clampi(bot_level if l < 0 else l, 0, 2)]
## Name für Highscore-Zeilen: Namen der beigetretenen Menschen mit "+" (leer, wenn keiner einen hat).
func team_name() -> String:
	var a: Array = []
	for pid in joined_pids():
		if not bots.has(pid) and player_name(pid) != "": a.append(player_name(pid))
	return "+".join(a)
func set_player_name(pid: int, n: String) -> void:
	player_names[clampi(pid, 0, MAX_PLAYERS - 1)] = n.strip_edges().to_upper().substr(0, NAME_LEN)
	if not _cfg_loading: save_bindings()

func nav(pid: int = -1) -> Vector2i:
	if pid >= 0 and not solo:
		return _nav_out.get(device_of(pid), Vector2i.ZERO)
	for dev in _nav_out:
		return _nav_out[dev]
	return Vector2i.ZERO
var rumble_enabled := true:
	set(v):
		rumble_enabled = v
		if not _cfg_loading:
			save_bindings()
## 0..1, gespeichert. Beim Ändern kurzer Probe-Rumble auf allen Pads.
var rumble_strength := 1.0:
	set(v):
		rumble_strength = clampf(v, 0.0, 1.0)
		if not _cfg_loading and is_inside_tree():
			save_bindings()
			rumble_event_all("pickup")

## Rumble-Muster pro Ereignis: Liste von [weak, strong, dauer, pause_danach].
const RUMBLE_PATTERNS := {
	"hicks":     [[0.55, 0.0, 0.05, 0.03], [0.2, 0.0, 0.04, 0.0]],          # kurzer Doppel-Hüpfer
	"shotgun":   [[0.7, 0.85, 0.06, 0.0], [0.35, 0.25, 0.09, 0.0]],         # Schrotflinte (Koop/Solo): harter Kick + Nachhall
	"shot":      [[0.25, 0.0, 0.03, 0.0]],
	"hit":       [[0.3, 0.8, 0.12, 0.04], [0.0, 0.3, 0.08, 0.0]],
	"chili":     [[0.2, 0.0, 0.05, 0.05], [0.4, 0.1, 0.05, 0.05], [0.7, 0.3, 0.1, 0.0]],  # steigend
	"water":     [[0.0, 0.25, 0.25, 0.0]],                                  # weiches Gluckern
	"burp":      [[0.1, 0.6, 0.08, 0.02], [0.5, 0.2, 0.15, 0.0]],
	"explode":   [[1.0, 1.0, 0.35, 0.05], [0.6, 0.8, 0.25, 0.05], [0.2, 0.4, 0.3, 0.0]],
	"kill":      [[0.35, 0.1, 0.04, 0.0]],
	"pickup":    [[0.3, 0.0, 0.03, 0.04], [0.3, 0.0, 0.03, 0.0]],
	"downed":    [[0.8, 0.8, 0.2, 0.15], [0.4, 0.4, 0.2, 0.15], [0.2, 0.2, 0.3, 0.0]],
	"revive":    [[0.2, 0.0, 0.05, 0.05], [0.4, 0.0, 0.05, 0.05], [0.6, 0.2, 0.12, 0.0]],
	"life_lost": [[0.9, 0.9, 0.3, 0.1], [0.3, 0.6, 0.4, 0.0]],
	"boss_stomp":[[0.2, 1.0, 0.25, 0.05], [0.0, 0.5, 0.2, 0.0]],
	"fell_out":  [[0.6, 0.3, 0.08, 0.06], [0.0, 0.5, 0.12, 0.0]],
	"stomp":     [[0.8, 0.7, 0.1, 0.02], [0.25, 0.15, 0.12, 0.0]],
	"pad_launch":[[0.0, 0.6, 0.08, 0.02], [0.35, 0.3, 0.14, 0.0]],
	"boss_die":  [[1.0, 1.0, 0.2, 0.1], [1.0, 1.0, 0.2, 0.1], [0.5, 0.8, 0.6, 0.0]],
	"victory":   [[0.3, 0.0, 0.08, 0.06], [0.0, 0.4, 0.08, 0.06], [0.5, 0.0, 0.08, 0.06], [0.0, 0.6, 0.08, 0.06], [0.8, 0.8, 0.3, 0.0]],
	"spit_hit":  [[0.6, 0.2, 0.12, 0.0]],
	"mega_hicks": [[0.0, 0.5, 0.06, 0.04], [0.0, 0.7, 0.06, 0.04], [1.0, 1.0, 0.25, 0.0]],
	"overheat":  [[0.25, 0.0, 0.1, 0.08], [0.45, 0.0, 0.1, 0.08], [0.65, 0.1, 0.15, 0.0]],
	"overheat_tick": [[0.3, 0.0, 0.04, 0.0]],
	"frost":     [[0.35, 0.0, 0.03, 0.03], [0.0, 0.3, 0.03, 0.03], [0.35, 0.0, 0.03, 0.03], [0.0, 0.3, 0.03, 0.03], [0.25, 0.0, 0.03, 0.0]],
	"join":      [[0.4, 0.6, 0.25, 0.0]],
	"gurke":     [[0.5, 0.0, 0.04, 0.02], [0.3, 0.0, 0.03, 0.02], [0.45, 0.0, 0.03, 0.02], [0.2, 0.0, 0.03, 0.02], [0.4, 0.15, 0.03, 0.02], [0.15, 0.0, 0.03, 0.02], [0.6, 0.35, 0.08, 0.0]],   # saures Kribbeln, dann Plopp
	"whale_suck": [[0.25, 0.55, 0.14, 0.0]],   # Dauersog, Takt 0,12 s, scale = Nähe zum Maul
	"grill_burn": [[0.1, 0.45, 0.05, 0.02], [0.05, 0.3, 0.04, 0.0]],   # Brutzeln, solange man drauf steht
	"stall_warn": [[0.0, 0.25, 0.04, 0.0]],   # Wackel-Tick im Warnstreifen
	"stall_crash": [[1.0, 0.8, 0.12, 0.0], [0.6, 0.3, 0.2, 0.0]],   # Umkippen
	"wurst_warn": [[0.0, 0.3, 0.05, 0.08], [0.0, 0.3, 0.05, 0.0]],   # Doppel-Tick: Wurst kommt auf dich
	"wurst_land": [[0.7, 0.4, 0.09, 0.0]],   # Platsch
	"flambe_tell": [[0.15, 0.0, 0.1, 0.05], [0.3, 0.1, 0.1, 0.05], [0.5, 0.2, 0.12, 0.0]],   # anschwellen
	"flambe": [[1.0, 1.0, 0.18, 0.0], [0.5, 0.6, 0.25, 0.0]],   # Stichflamme
	"chain": [[0.3, 0.9, 0.07, 0.03], [0.6, 0.5, 0.1, 0.0]],
	"ice_slide": [[0.0, 0.25, 0.1, 0.0]],
	"sticky": [[0.18, 0.0, 0.14, 0.0]],   # zäh, tief
	"struggle": [[0.0, 0.55, 0.05, 0.0]],
	"jump":     [[0.0, 0.25, 0.04, 0.0]],                                   # Absprung: leichter Tick
	"land":     [[0.45, 0.2, 0.06, 0.0]],                                   # Landung (Core: rumble_event(pid,"land"))
	"boss_phase": [[1.0, 1.0, 0.25, 0.05], [0.4, 0.8, 0.35, 0.0]],   # Phasenwechsel: Wumms + Nachbeben
	"theme_zombie": [[0.0, 0.6, 0.12, 0.18], [0.0, 0.45, 0.1, 0.45], [0.0, 0.6, 0.12, 0.18], [0.0, 0.45, 0.1, 0.0]],   # Herzschlag x2
	"theme_ghost": [[0.25, 0.0, 0.08, 0.05], [0.3, 0.0, 0.08, 0.05], [0.35, 0.0, 0.08, 0.05], [0.25, 0.0, 0.25, 0.0]],   # Zittern  # Losreißen: kurzer harter Puls pro Ruck
	"elite_tell": [[0.3, 0.0, 0.08, 0.06], [0.3, 0.0, 0.08, 0.06], [0.1, 0.6, 0.18, 0.0]],   # Gold-Stampfer: tick-tick-WUMM
	"ek_tell": [[0.0, 0.15, 0.12, 0.08], [0.1, 0.3, 0.12, 0.08], [0.25, 0.5, 0.15, 0.0]],   # Frostkreis knistert unter dir   # Kufen-Surren beim Rutschen
	"powerup": [[0.2, 0.3, 0.06, 0.03], [0.0, 0.6, 0.12, 0.0]],
	"shield_break": [[0.9, 0.5, 0.12, 0.0], [0.3, 0.2, 0.1, 0.0]],
	"snack_tell": [[0.15, 0.3, 0.07, 0.05], [0.15, 0.3, 0.07, 0.05], [0.0, 0.5, 0.1, 0.0]],
	"softeis_tell": [[0.0, 0.2, 0.06, 0.1], [0.0, 0.35, 0.06, 0.1], [0.2, 0.5, 0.08, 0.0]],   # Kanone lädt auf dich   # Kettenblitz-Zap
	"chain_multi": [[0.4, 1.0, 0.07, 0.03], [0.7, 0.7, 0.08, 0.03], [1.0, 0.5, 0.14, 0.0]],   # 3er/4er
}
var _pattern_gen := [0, 0, 0, 0]

## Mix gegen Dauerrumble: Priorität (niedrig wird nie über höher gespielt), Cooldown pro Ereignis,
## und ein Belastungs-Budget pro Spieler (viel Rumble kurz hintereinander -> leise Ereignisse fallen weg).
const RUMBLE_PRIO := {"shot": 1, "kill": 1, "pickup": 1, "hicks": 1, "shotgun": 1, "water": 1, "chili": 1,
	"hit": 2, "burp": 2, "spit_hit": 2, "overheat": 2, "frost": 2, "gurke": 2, "whale_suck": 2, "grill_burn": 2, "stall_warn": 2, "stall_crash": 3, "wurst_warn": 2, "wurst_land": 2, "flambe_tell": 2, "flambe": 3, "chain": 2, "ice_slide": 1, "softeis_tell": 2, "ek_tell": 2, "elite_tell": 2, "snack_tell": 2, "powerup": 2, "shield_break": 3, "sticky": 1, "struggle": 2, "jump": 1, "land": 1, "stomp": 2, "pad_launch": 2, "fell_out": 2, "boss_phase": 3, "theme_zombie": 3, "theme_ghost": 3, "chain_multi": 3, "revive": 2, "join": 2,
	"explode": 3, "downed": 3, "life_lost": 3, "boss_stomp": 3, "boss_die": 3, "victory": 3, "mega_hicks": 3}
const RUMBLE_COOLDOWN := {"shot": 0.09, "kill": 0.12, "hicks": 0.09, "shotgun": 0.09, "pickup": 0.15, "hit": 0.3, "spit_hit": 0.3, "burp": 0.2, "explode": 0.25, "boss_stomp": 0.3, "overheat": 1.0, "frost": 0.4, "overheat_tick": 0.28, "mega_hicks": 0.5, "gurke": 0.5, "whale_suck": 0.11, "grill_burn": 0.12, "stall_warn": 0.09, "stall_crash": 0.5, "wurst_warn": 0.15, "wurst_land": 0.12, "flambe_tell": 0.6, "flambe": 0.5, "chain": 0.2, "ice_slide": 0.2, "softeis_tell": 0.8, "ek_tell": 0.8, "elite_tell": 0.8, "snack_tell": 0.7, "powerup": 0.3, "shield_break": 0.5, "sticky": 0.35, "struggle": 0.06, "jump": 0.15, "land": 0.2, "stomp": 0.3, "pad_launch": 0.4, "fell_out": 0.8, "chain_multi": 0.3}
const RUMBLE_BUDGET := 0.55   # ab dieser Last: Prio 1 aus, Prio 2 halb
var _r_active_prio := [0, 0, 0, 0]
var _r_active_until := [0, 0, 0, 0]   # msec
var _r_last := [{}, {}, {}, {}]        # event -> msec
var _r_load := [0.0, 0.0, 0.0, 0.0]
var _r_load_t := [0, 0, 0, 0]

func _rumble_load(pid: int) -> float:
	var now := Time.get_ticks_msec()
	_r_load[pid] = maxf(0.0, _r_load[pid] - (now - _r_load_t[pid]) / 1000.0 * 0.6)
	_r_load_t[pid] = now
	return _r_load[pid]

## Spielt ein benanntes Muster (s. RUMBLE_PATTERNS). scale skaliert die Stärke.
func rumble_event(pid: int, event: String, scale := 1.0) -> void:
	if event == "hicks" and not _is_versus():
		event = "shotgun"   # Koop/Solo feuert Schrot (player.gd), Versus die schmale Salve
	if not RUMBLE_PATTERNS.has(event) or not is_joined(pid):
		return
	var now := Time.get_ticks_msec()
	var prio: int = RUMBLE_PRIO.get(event, 2)
	if now - int(_r_last[pid].get(event, -100000)) < int(RUMBLE_COOLDOWN.get(event, 0.0) * 1000.0):
		return
	if now < _r_active_until[pid] and prio < _r_active_prio[pid]:
		return
	var load := _rumble_load(pid)
	if load > RUMBLE_BUDGET and prio < 3:
		if prio == 1:
			return
		scale *= 0.5
	_r_last[pid][event] = now
	var pat: Array = RUMBLE_PATTERNS[event]
	var total := 0.0
	var energy := 0.0
	for st in pat:
		total += st[2] + st[3]
		energy += st[2] * maxf(st[0], st[1]) * scale
	_r_load[pid] += energy
	_r_active_prio[pid] = prio
	_r_active_until[pid] = now + int(total * 1000.0)
	_pattern_gen[pid] += 1
	var gen: int = _pattern_gen[pid]
	for step in pat:
		if _pattern_gen[pid] != gen:
			return   # neueres Muster hat übernommen
		rumble(pid, step[0] * scale, step[1] * scale, step[2])
		var wait: float = step[2] + step[3]
		if wait > 0.0:
			await get_tree().create_timer(wait, true, false, true).timeout

func rumble_event_all(event: String, scale := 1.0) -> void:
	for pid in joined_pids():
		rumble_event(pid, event, scale)

func rumble(pid: int, weak: float, strong: float, dur: float) -> void:
	if not rumble_enabled or not is_joined(pid):
		return
	var ps: float = float(popts[pid].get("rumble", 1.0))
	weak *= rumble_strength * ps
	strong *= rumble_strength * ps
	if weak <= 0.0 and strong <= 0.0:
		return
	var dev: int = slots[pid]
	if dev == KEYBOARD:
		return
	Input.start_joy_vibration(dev, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), maxf(dur, 0.0))

func rumble_all(weak: float, strong: float, dur: float) -> void:
	for pid in joined_pids():
		rumble(pid, weak, strong, dur)
