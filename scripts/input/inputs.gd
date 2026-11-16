extends Node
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

signal player_joined(pid: int)
signal player_left(pid: int)
signal device_lost(pid: int)
signal device_returned(pid: int)

const MAX_PLAYERS := 4
const KEYBOARD := -1
const DEADZONE := 0.16          # Lauf-Stick (Drift wird per calibrate abgezogen)
const AIM_DEADZONE := 0.3       # Ziel-Stick: an
const AIM_RELEASE := 0.22       # Ziel-Stick: aus (Hysterese, kein Flackern am Rand)
const MOVE_SNAP_DEG := 5.0      # Lauf-Stick rastet nahe der Achsen gerade ein
const TRIGGER_ON := 0.55
const TRIGGER_OFF := 0.35
const AIM_ASSIST_ANGLE := 0.30   # rad, Kegel für Ziel-Hilfe (nur Pad)
const AIM_ASSIST_RANGE := 18.0   # Meter
const SHOTGUN_RANGE := 11.0      # Koop/Solo-Schrot: Zielhilfe nur so weit (Schrote fliegen ~10 m)
const SHOTGUN_BOT_RANGE := 6.5   # Bots ruecken ab hier ran
const HEARTBEAT_FROM := 0.7      # Hitze-Anteil, ab dem das Pad pocht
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
var _lock: Array = [null, null, null, null]   # pid -> WeakRef aufs Soft-Lock-Ziel
var heat_heartbeat := true
var _beat_t := [0.0, 0.0, 0.0, 0.0]
const ACTIONS := ["chili", "water", "dash", "confirm", "pause", "sprint", "recenter", "jump", "fire"]

var join_enabled := true
## Test-Bots (HICKS_BOT=1): alle Spieler laufen/zielen/essen automatisch.
var bot_mode := OS.get_environment("HICKS_BOT") == "1"
var bots := {}   # pid -> true
var _bot := [{}, {}, {}, {}]
## Solo: jedes Gerät steuert P1 (zuletzt benutztes gewinnt), keine weiteren Beitritte.
var solo := false:
	set(v):
		solo = v
		if v:
			for pid in range(1, MAX_PLAYERS):
				leave(pid)
## pid -> device der beigetretenen Spieler (read-only, für game.gd)
var devices: Dictionary:
	get:
		var d := {}
		for pid in MAX_PLAYERS:
			if slots[pid] != null:
				d[pid] = slots[pid]
		return d
var slots: Array = [null, null, null, null]   # pid -> device id (int) oder null
var connected: Array = [true, true, true, true]
var _last_aim: Array = [Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT]
var _mouse_active := false
var _trig_state := {}   # "dev:axis" -> bool (Hysterese)

# Zustände getrennt für Idle- und Physik-Frames: {device: {action: bool}}
var _cur := [{}, {}]
var _prev := [{}, {}]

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

var _tree_paused := false

## Emote-Hicks: Touchpad-Klick (Pad) / T (Tastatur). Nur Show: Fx, Rumble (Sound hängt Audio an Signal emote), kein Schuss/Schaden.
signal emote(pid: int)
## R3/C: Kamera dieses Spielers zentrieren (Core-Kamera verbindet sich).
signal recenter(pid: int)
const EMOTE_CD := 1.0
var _emote_cd := [0.0, 0.0, 0.0, 0.0]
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
func _aa_range() -> float:
	return AIM_ASSIST_RANGE if _is_versus() else SHOTGUN_RANGE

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

func _devices() -> Array:
	var d: Array = [KEYBOARD]
	d.append_array(Input.get_connected_joypads())
	return d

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

## Menü-Zurück (fest, nicht umbelegbar): Pad O / Kreis, Tastatur Backspace (antippen; halten = Verlassen).
## Nur für Menüs via pressed/any_pressed("back"); nicht in ACTIONS, damit Solo-Wechsel/Rebind unberührt.
func _raw_back(dev: int) -> bool:
	if dev == KEYBOARD:
		return Input.is_physical_key_pressed(KEY_BACKSPACE)
	return _code_on(dev, "b:1")

const _EMPTY := {}
func _edge(i: int, dev: int, a: String) -> bool:
	var c: bool = _cur[i].get(dev, _EMPTY).get(a, false)
	var p: bool = _prev[i].get(dev, _EMPTY).get(a, false)
	return c and not p

func _trigger(dev: int, axis: int) -> bool:
	var k := "%d:%d" % [dev, axis]
	var v := Input.get_joy_axis(dev, axis)
	var on: bool = _trig_state.get(k, false)
	on = v > TRIGGER_OFF if on else v > TRIGGER_ON
	_trig_state[k] = on
	return on

# ---------- Belegung (umbelegbar: chili, water, dash) ----------
signal rebound(action: String, label: String)
signal capture_cancelled
## sprint = L3/Strg halten (Hitze-Kosten macht player.gd), recenter = R3/C (Kamera, Signal recenter).
const REBINDABLE := ["chili", "water", "dash", "sprint", "recenter", "jump"]
## Layout 2 (Damiano): Schultertasten = Chili R2, Wasser L2, Pups-Dash R1/L1 (+ O).
## Layout 3: jump | Leertaste; Tastatur-Dash nur noch Shift.
## Layout 4 (Teamlead): jump = L1, Pups-Dash R1 + O.
const PAD_LAYOUT := 4
const OLD_PAD_V2 := {"dash": ["b:10", "b:9", "b:1"]}
const OLD_KEY_V2 := {"dash": ["k:%d" % KEY_SHIFT, "k:%d" % KEY_SPACE]}
const OLD_PAD_V1 := {"chili": ["t:5", "b:10"], "water": ["t:4", "b:9"], "dash": ["b:1"]}
const DEFAULT_PAD := {"chili": ["t:5"], "water": ["t:4"], "dash": ["b:10", "b:1"], "confirm": ["b:0"], "pause": ["b:6"], "sprint": ["b:7"], "recenter": ["b:8"], "jump": ["b:9"], "fire": ["b:2"]}
const DEFAULT_KEY := {"chili": ["k:%d" % KEY_E, "m:2"], "water": ["k:%d" % KEY_Q], "dash": ["k:%d" % KEY_SHIFT], "confirm": ["k:%d" % KEY_ENTER, "k:%d" % KEY_KP_ENTER], "pause": ["k:%d" % KEY_ESCAPE, "k:%d" % KEY_P], "sprint": ["k:%d" % KEY_CTRL], "recenter": ["k:%d" % KEY_C], "jump": ["k:%d" % KEY_SPACE], "fire": ["m:1", "k:%d" % KEY_F]}
const CFG_PATH := "user://settings.cfg"
const OLD_CFG_PATH := "user://input.cfg"   # Migration
var bind_pad := DEFAULT_PAD.duplicate(true)
var bind_key := DEFAULT_KEY.duplicate(true)
var _capture := {}   # {pid, action, kb}
## Rebind-Profile pro Pad (GUID). Kein Profil -> bind_pad (globaler Standard).
## Hotplug: Lookup läuft live über die GUID des Geräts, ein wieder eingesteckter Pad hat sofort sein Profil.
signal profile_applied(pid: int, guid: String)
var pad_profiles := {}   # guid -> {action: [codes]}
var _guid_cache := {}    # dev -> guid
var _guid_override := {} # Tests: dev -> guid

func pad_guid(dev: int) -> String:
	if dev < 0:
		return ""
	if _guid_override.has(dev):
		return _guid_override[dev]
	if not _guid_cache.has(dev):
		if not dev in Input.get_connected_joypads():
			return ""   # virtuell/getrennt: kein Engine-Fehler, nicht cachen
		var g := Input.get_joy_guid(dev)
		if g == "" or g == "__XINPUT_DEVICE__":
			g = Input.get_joy_name(dev)   # Fallback, besser als nichts
		_guid_cache[dev] = g.strip_edges()
	return _guid_cache[dev]

func _pad_tbl(dev: int) -> Dictionary:
	var g := pad_guid(dev)
	return pad_profiles[g] if g != "" and pad_profiles.has(g) else bind_pad

## Belegung pro Spieler-Slot (Teamlead): Remap wirkt nur auf den eigenen Slot. Kein Slot-Eintrag -> Standard
## (Pad: Modell-Profil/bind_pad, Tastatur: bind_key). Pad und Tastatur getrennt (Solo: beide steuern P1).
var slot_pad: Array = [null, null, null, null]   # pid -> {action: [codes]} oder null
var slot_key: Array = [null, null, null, null]
func _default_tbl(dev: int) -> Dictionary:
	return bind_key if dev == KEYBOARD else _pad_tbl(dev)
func _tbl(dev: int) -> Dictionary:
	var pid := pid_of(dev)
	if pid >= 0:
		var t = (slot_key if dev == KEYBOARD else slot_pad)[pid]
		if t is Dictionary: return t
	return _default_tbl(dev)

func has_profile(pid: int) -> bool:
	return pid >= 0 and pid < MAX_PLAYERS and (slot_pad[pid] != null or slot_key[pid] != null)

## Profil dieses Spielers verwerfen -> zurück auf Standard.
func reset_profile(pid: int) -> void:
	if pid < 0 or pid >= MAX_PLAYERS:
		return
	slot_pad[pid] = null
	slot_key[pid] = null
	save_bindings()

func _code_on(dev: int, code: String) -> bool:
	var t := code.substr(0, 1)
	var id := int(code.substr(2))
	match t:
		"b": return Input.is_joy_button_pressed(dev, id)
		"t": return _trigger(dev, id)
		"k": return Input.is_physical_key_pressed(id)
		"m": return Input.is_mouse_button_pressed(id)
	return false

func _raw(dev: int, a: String) -> bool:
	var t := _tbl(dev)
	# Neue Aktionen (z. B. "fire") fehlen in aelteren gespeicherten Belegungen -> Standard nehmen
	var codes: Array = t.get(a, []) if t.has(a) else _default_tbl(dev).get(a, (DEFAULT_KEY if dev == KEYBOARD else DEFAULT_PAD).get(a, []))
	for c in codes:
		if _code_on(dev, c):
			return true
	return false

const PAD_NAMES := {"b:0": "X", "b:1": "O", "b:2": "[]", "b:3": "/\\", "b:4": "SHARE", "b:6": "OPTIONS", "b:7": "L3", "b:8": "R3", "b:9": "L1", "b:10": "R1", "b:11": "DP-hoch", "b:12": "DP-runter", "b:13": "DP-links", "b:14": "DP-rechts", "b:15": "TOUCH", "t:4": "L2", "t:5": "R2"}
func code_label(code: String) -> String:
	if PAD_NAMES.has(code):
		return PAD_NAMES[code]
	match code.substr(0, 1):
		"k": return GlyphsLib.key_label(int(code.substr(2)))
		"m": return ["", "Linksklick", "Rechtsklick", "Mittelklick"][clampi(int(code.substr(2)), 0, 3)]
		"b": return "Taste %s" % code.substr(2)
	return code

## Nächste Taste des Spielers (Pad oder Tastatur) wird neue Hauptbelegung von action. Options/Esc bricht ab.
const CAPTURE_RESERVED_PAD := [JOY_BUTTON_A, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_TOUCHPAD]
const CAPTURE_RESERVED_KEY := [KEY_ENTER, KEY_KP_ENTER, KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_BACKSPACE, KEY_P, KEY_T]
const CAPTURE_TIMEOUT := 8.0   # ohne Eingabe automatisch abbrechen
func start_capture(pid: int, action: String) -> void:
	if not action in REBINDABLE:
		return
	_capture = {"pid": pid, "action": action, "dev": device_of(pid) if is_joined(pid) else -999, "t": CAPTURE_TIMEOUT}

func _capture_tick(d: float) -> void:
	if _capture.is_empty(): return
	_capture.t = float(_capture.get("t", CAPTURE_TIMEOUT)) - d
	if _capture.t <= 0.0: cancel_capture()

## Kante verschlucken (z.B. das X, mit dem ein Controller zurückkehrt, soll kein Menüpunkt auslösen).
func _consume(dev: int, action: String) -> void:
	for i in 2:
		var st: Dictionary = _prev[i].get(dev, {}).duplicate()
		st[action] = true
		_prev[i][dev] = st

func cancel_capture() -> void:
	if not _capture.is_empty():
		_capture = {}
		capture_cancelled.emit()

func is_capturing() -> bool:
	return not _capture.is_empty()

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

func _migrate_pad(tbl: Dictionary) -> void:
	for old in [OLD_PAD_V1, OLD_PAD_V2]:
		for a in old:
			if tbl.get(a) == old[a]:
				tbl[a] = DEFAULT_PAD[a].duplicate()

func _migrate_key(tbl: Dictionary) -> void:
	for a in OLD_KEY_V2:
		if tbl.get(a) == OLD_KEY_V2[a]:
			tbl[a] = DEFAULT_KEY[a].duplicate()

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

## DS4/DualSense-Lightbar in Spielerfarbe (wie HUD). Godot 4.3 hat keine API -> no-op; ab Godot mit
## Input.set_joy_light (SDL-Backend) automatisch aktiv.
const PLAYER_COLORS := [Color("ff4d4d"), Color("4dc3ff"), Color("ffd94d"), Color("7dff6b")]
## Spielerfarbe wie im Spiel (game.color_of -> Fx.player_color), sonst PLAYER_COLORS.
func _pcol(pid: int) -> Color:
	var g := _game_node()
	if g and g.has_method("color_of"): return g.color_of(pid)
	return PLAYER_COLORS[pid % 4]

## Lightbar (falls die Engine sie kann): Umgefallen = blinkt dunkel/Farbe, sonst Spielerfarbe.
var _lb_acc := 0.0
var _lb_down := {}
func _lightbar_tick(d: float) -> void:
	if not Input.has_method("set_joy_light"): return
	_lb_acc += d
	if _lb_acc < 0.25: return
	_lb_acc = 0.0
	var blink := int(Time.get_ticks_msec() / 250) % 2 == 0
	for pid in joined_pids():
		var dev = slots[pid]
		if dev == null or dev == KEYBOARD or dev >= 100: continue
		var n = _player_node(pid)
		var down: bool = n is Node and n.is_in_group("downed")
		if down:
			Input.call("set_joy_light", dev, _pcol(pid) if blink else _pcol(pid).darkened(0.85))
		elif _lb_down.get(pid, false):
			Input.call("set_joy_light", dev, _pcol(pid))
		_lb_down[pid] = down

func _light(pid: int) -> void:
	var dev = slots[pid]
	if dev != null and dev != KEYBOARD and (slot_pad[pid] != null or pad_profiles.has(pad_guid(dev))):
		profile_applied.emit(pid, pad_guid(dev))   # Join/Reclaim: Profil aktiv
	if dev == null or dev == KEYBOARD or dev >= 100 or not Input.has_method("set_joy_light"):
		return
	if Input.has_method("has_joy_light") and not Input.call("has_joy_light", dev):
		return
	Input.call("set_joy_light", dev, _pcol(pid))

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

## Verlassen: Share (bzw. Rücktaste) 1,5 s halten. Signal leaving(pid, 0..1) für eine HUD-Anzeige.
signal leaving(pid: int, progress: float)
const LEAVE_HOLD := 1.5
var _leave_t := {}   # pid -> Sekunden gehalten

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

## Test: HICKS_HOTJOIN=1 lässt alle 4 s einen virtuellen Spieler beitreten bzw. wieder gehen.
var _hotjoin_env := OS.get_environment("HICKS_HOTJOIN") == "1"
var _hot_t := 4.0
var _hot_pid := -1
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

func reset_players() -> void:
	for pid in MAX_PLAYERS:
		slots[pid] = null
		connected[pid] = true

func is_joined(pid: int) -> bool:
	return pid >= 0 and pid < MAX_PLAYERS and slots[pid] != null

func joined_pids() -> Array:
	var r := []
	for pid in MAX_PLAYERS:
		if slots[pid] != null:
			r.append(pid)
	return r

func device_of(pid: int) -> int:
	return slots[pid] if is_joined(pid) else -999

func pid_of(dev: int) -> int:
	for pid in MAX_PLAYERS:
		if slots[pid] != null and slots[pid] == dev:
			return pid
	return -1

func is_keyboard(pid: int) -> bool:
	return device_of(pid) == KEYBOARD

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

# ---------- Controller verloren: Spiel pausieren ----------
var pause_on_lost := true
var _lost_paused := false
var _was_paused := false   # Pausemenü war schon offen -> beim Fortsetzen nicht entpausieren
var _lost_layer: CanvasLayer

func lost_pids() -> Array:
	var r := []
	for pid in MAX_PLAYERS:
		if slots[pid] != null and not connected[pid]:
			r.append(pid)
	return r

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

# ---------- Abfragen ----------
func _frame() -> int:
	return 1 if Engine.is_in_physics_frame() else 0

func pressed(pid: int, action: String) -> bool:
	if not is_joined(pid):
		return false
	return _edge(_frame(), slots[pid], action)

func held(pid: int, action: String) -> bool:
	if not is_joined(pid):
		return false
	return _cur[_frame()].get(slots[pid], {}).get(action, false)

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

## Menü-Besitzer (Pause pro Spieler): wer pausiert, steuert das Menü allein.
## open_menu(pid) beim Öffnen (pid aus any_pressed("pause")), close_menu() beim Schließen.
## menu_nav()/menu_pressed(action) lesen nur den Besitzer; ohne Besitzer (oder Pad weg) alle Geräte.
var menu_pid := -1
func open_menu(pid: int) -> void:
	menu_pid = pid if is_joined(pid) else -1
func close_menu() -> void:
	menu_pid = -1
func _menu_owner_ok() -> bool:
	return menu_pid >= 0 and is_joined(menu_pid) and not solo and connected[menu_pid]
func menu_nav() -> Vector2i:
	return nav(menu_pid) if _menu_owner_ok() else nav(-1)
func menu_pressed(action: String) -> bool:
	if _menu_owner_ok():
		return pressed(menu_pid, action)
	return any_pressed(action) != -1
func menu_color() -> Color:
	return _pcol(menu_pid) if menu_pid >= 0 else Color.WHITE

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
var deadzone_pid := [1.0, 1.0, 1.0, 1.0]
## Pro-Spieler-Optionen fürs Menü (Build): PLAYER_OPT_DEFS beschreibt die Zeilen, get_popt/set_popt lesen/schreiben,
## gespeichert in user://settings.cfg [opts] popts. "deadzone" spiegelt deadzone_pid (0.3-2.0 = Faktor).
const PLAYER_OPT_DEFS := [
	{"key": "deadzone", "label": "STICK-TOTZONE", "type": "float", "min": 0.3, "max": 2.0, "step": 0.1, "def": 1.0},
	{"key": "aim_assist", "label": "ZIELHILFE", "type": "bool", "def": true},
	{"key": "rumble", "label": "VIBRATION", "type": "float", "min": 0.0, "max": 1.0, "step": 0.1, "def": 1.0},
	{"key": "invert_y", "label": "Y INVERTIEREN", "type": "bool", "def": false},
]
signal player_opt_changed(pid: int, key: String, value)
var popts := [{}, {}, {}, {}]
func _popt_def(key: String):
	for d in PLAYER_OPT_DEFS:
		if d.key == key: return d
	return null
func get_popt(pid: int, key: String):
	var d = _popt_def(key)
	if d == null or pid < 0 or pid >= MAX_PLAYERS: return null
	if key == "deadzone": return deadzone_pid[pid]
	return popts[pid].get(key, d.def)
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
func popt_label(pid: int, key: String) -> String:
	var d = _popt_def(key)
	if d == null: return ""
	var v = get_popt(pid, key)
	if d.type == "bool": return "AN" if v else "AUS"
	return "%d %%" % roundi(float(v) * 100.0)
func reset_popts(pid: int) -> void:
	if pid < 0 or pid >= MAX_PLAYERS: return
	popts[pid] = {}
	deadzone_pid[pid] = 1.0
	save_bindings()
func get_deadzone(pid: int) -> float:
	return deadzone_pid[clampi(pid, 0, MAX_PLAYERS - 1)]
func set_deadzone(pid: int, v: float) -> void:
	if pid < 0 or pid >= MAX_PLAYERS:
		return
	deadzone_pid[pid] = clampf(v, 0.3, 2.0)
	save_bindings()
var _rest := {}   # "dev:ax" -> Ruhe-Offset (Stick-Drift)

## Misst die Ruheposition der Sticks (bei Join automatisch). Nur kleine Offsets werden übernommen.
func calibrate(dev: int) -> void:
	if dev < 0 or dev >= 100:
		return
	for ax in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		var v := Input.get_joy_axis(dev, ax)
		_rest["%d:%d" % [dev, ax]] = v if absf(v) < 0.15 else 0.0

func _axis(dev: int, ax: int) -> float:
	if swap_sticks:
		ax = {JOY_AXIS_LEFT_X: JOY_AXIS_RIGHT_X, JOY_AXIS_LEFT_Y: JOY_AXIS_RIGHT_Y, JOY_AXIS_RIGHT_X: JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_Y: JOY_AXIS_LEFT_Y}.get(ax, ax)
	var r: float = _rest.get("%d:%d" % [dev, ax], 0.0)
	var v := Input.get_joy_axis(dev, ax) - r
	return clampf(v / (1.0 - absf(r)), -1.0, 1.0) if v * r < 0 else clampf(v, -1.0, 1.0)

const OUTER_DZ := 0.94
func _stick(dev: int, ax: int, ay: int, dz: float) -> Vector2:
	var p := pid_of(dev)
	dz = clampf(dz * (deadzone_pid[p] if p >= 0 else deadzone_scale), 0.02, 0.9)
	var v := Vector2(_axis(dev, ax), _axis(dev, ay))
	if p >= 0 and popts[p].get("invert_y", false): v.y = -v.y
	var l := v.length()
	if l < dz:
		return Vector2.ZERO
	return v / l * clampf((l - dz) / (OUTER_DZ - dz), 0.0, 1.0)   # äußere Totzone: abgenutzte Sticks erreichen 1.0

var _aim_on := [false, false, false, false]

## Nahe einer Achse (±MOVE_SNAP_DEG) exakt auf die Achse: gerade Läufe auf Stegen/Brücken.
func _snap_axes(v: Vector2) -> Vector2:
	if v == Vector2.ZERO: return v
	var a := v.angle()
	var q := roundf(a / (PI * 0.5)) * PI * 0.5
	if absf(angle_difference(a, q)) < deg_to_rad(MOVE_SNAP_DEG):
		return Vector2.from_angle(q) * v.length()
	return v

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

# ---------- 3D (Split-Screen) ----------
## Stick-Vektor auf die XZ-Ebene (Bildschirm-oben = -Z). Mit cam: relativ zur Kamera-Blickrichtung.
func to_3d(v: Vector2, cam: Camera3D = null) -> Vector3:
	var r := Vector3(v.x, 0.0, v.y)
	if cam:
		r = r.rotated(Vector3.UP, cam.global_rotation.y)
	return r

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

## Kamera des Spielers: SplitScreen-View, sonst aktive 3D-Kamera.
func camera_of(pid: int) -> Camera3D:
	var ss = _split()
	if ss and ss.views.has(pid):
		return ss.views[pid].camera
	var vp := get_viewport()
	return vp.get_camera_3d() if vp else null

var _ss_ref: WeakRef
func _split():
	if _ss_ref and _ss_ref.get_ref() and is_instance_valid(_ss_ref.get_ref()):
		return _ss_ref.get_ref()
	for n in get_tree().root.find_children("*", "Control", true, false):
		if n.get("views") is Dictionary and n.has_method("rect_for"):
			_ss_ref = weakref(n)
			return n
	return null

func _mouse_in_view(pid: int, c: Camera3D) -> Vector2:
	var root_mp := get_viewport().get_mouse_position()
	var ss = _split()
	if ss and ss.views.has(pid):
		var r: Rect2 = ss.rect_for(pid)
		var vsz := Vector2(c.get_viewport().size)
		return (root_mp - r.position) / r.size * vsz
	return c.get_viewport().get_mouse_position()

## Tutorial-Hinweise (erste ~30 s Solo). Optionen: tutorial_enabled (gespeichert).
var tutorial_enabled := true:
	set(v):
		tutorial_enabled = v
		if not _cfg_loading and is_inside_tree():
			save_bindings()
var _tut_game: WeakRef = null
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

## Schild-Bruch (shield_t springt von >0.15 auf 0): harter Stoß.
var _shield_prev := [0.0, 0.0, 0.0, 0.0]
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

## Frost-Rumble direkt über game.frost_changed – kein Hook in Gegner-Code nötig.
var _game_ref: WeakRef = null
var _hooked: WeakRef = null
func _game_node() -> Node:
	var g = _game_ref.get_ref() if _game_ref else null
	if g != null and is_instance_valid(g) and g.is_inside_tree():
		return g
	_game_ref = null
	g = get_tree().get_first_node_in_group("game")
	if g:
		_game_ref = weakref(g)
	return g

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

## Eisdiele (ab W21): Traktion duck-typed (player.traction, sonst game.traction / game.traction_for(arena), sonst 1).
## 1x Hinweis beim Wechsel, leises Rutsch-Rumble wenn Bewegung und Eingabe auseinanderlaufen.
var _ice_hint_shown := false
var _ice_acc := 0.0
var _cannon_warned := {}
func _traction(n) -> float:
	if n is Node and n.get("traction") is float: return n.traction
	var g := _game_node()
	if g:
		if g.get("traction") is float: return g.traction
		if g.has_method("traction_for"): return float(g.traction_for(g.get("arena_name")))
	return 1.0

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

## Revive-Hinweis 1x pro Lauf, sobald im Koop jemand umfällt.
var _revive_hint_shown := false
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

## Koop-Hinweis "ZUSAMMEN HICKSEN!" einmal pro Lauf: beim 1. Kettenblitz-Fenster
## (2 Menschen <= 20 m, ab 8 s Laufzeit) oder spätestens beim ersten game.hicks_chain.
var _coop_hint_shown := false
var _coop_t := 0.0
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

## Einmaliger Hinweis-Banner unter dem Game-Node (Tutorial-Stil).
## Perks: Bots wählen nach kurzer "Bedenkzeit" den niedrigsten Stand (Solo ohne revive), Tiebreak hicks > chili > revive (Koop: pro Spieler rotiert).
func _on_perk_offer(pid_v = null, ids_v = null) -> void:
	if typeof(pid_v) != TYPE_INT or not (ids_v is Array) or (ids_v as Array).is_empty(): return
	var pid: int = pid_v
	var ids: Array = ids_v
	if not bots.has(pid) or not is_joined(pid): return
	var g := _game_node()
	if g == null: return
	var p = _player_node(pid)
	var perks: Dictionary = p.get("perks") if is_instance_valid(p) and p.get("perks") is Dictionary else {}
	var solo_run: bool = _group("players").size() <= 1
	var pref := ["hicks", "range", "chili", "water", "revive", "hp"]
	if not solo_run:   # Koop: Rollen verteilen (P1 hicks/range, P2 chili/water, P3 revive/hp, ...)
		for i in 2 * (pid % 3): pref.push_back(pref.pop_front())
	else:
		pref = ["hicks", "hp", "chili", "water", "range", "revive"]
	var best := ""
	var best_s := 1e9
	for id in ids:
		var sc := float(perks.get(id, 0)) * 5.0 + 3.0 * float(pref.find(id) if pref.has(id) else 8)   # Rolle 2x zuerst, dann streuen
		if (id == "revive" or id == "range") and solo_run: sc += 100.0   # Solo: kein Mitspieler
		if sc < best_s: best_s = sc; best = id
	if best == "": return
	await get_tree().create_timer(randf_range(0.6, 1.6), false).timeout
	if is_instance_valid(g) and g.has_method("choose_perk") and is_joined(pid):
		g.choose_perk(pid, best)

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

func _show_hint(text: String, col: Color, secs: float) -> void:
	var g := _game_node()
	if g == null: return
	var cl := CanvasLayer.new(); cl.layer = 50; cl.name = "InputHint"
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 12)
	cl.add_child(l); g.add_child(cl)
	var tw := cl.create_tween()
	tw.tween_interval(secs); tw.tween_property(l, "modulate:a", 0.0, 0.5); tw.tween_callback(cl.queue_free)

## Grillmeister: Rumble für Wurst-Anflug (Marker unter dir), Einschlag, FLAMBIER!-Ansage + Explosion.
var _wurst_seen := {}   # instance_id -> Vector3 to
var _fc_seen := {}   # Eiskönig-Frostkreise: instance_id -> true
var _gm_state := {}     # instance_id -> state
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

## Gold-Elite (W12+): Rumble-Ansage zum Stampfer-Tell (0,6 s) für Spieler im Umkreis 4.5.
var _elite_tell_on := {}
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

## Popcorn-Tüte TELL (Salve gleich) r5, Rutsch-Kugel TELL (zielt) r12 aufs Ziel, ROLL-Vorbeirauschen r2.2, Abpraller r6.
var _pc_state := {}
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
var _kn_seen := {}
var _ic_seen := {}
var _gr_seen := {}

## Miniboss wird wütend (<40 % HP): kurzer Doppelstoß für alle in 20 m.
## Themen-Welle (Gegner 308326c): Zombie-Horde = schwerer Herzschlag, Geisterstunde = Gänsehaut-Zittern.
func _on_theme_wave(_n = 0, theme = "") -> void:
	var t := str(theme).to_lower()
	var ev := "theme_zombie" if t.contains("zomb") else ("theme_ghost" if t.contains("geist") or t.contains("ghost") else "")
	if ev != "": rumble_event_all(ev)

## Boss-Phasenwechsel (Core f3ee7b8): langer schwerer Stoß für alle.
## Stampfer (player.stomped) + Sprungpolster (game.jump_pad_used): eigenes Rumble, übertönt jump/land.
var _psig_t := 0.0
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

## Grabscher-Griff: Losreißen per X/O-Mash oder Stick-Schütteln (Richtungswechsel). GRAB_ESCAPE Rucke -> frei.
## Bots rütteln mit 4-7 Rucken/s (nach BOT_SKILL).
const GRAB_ESCAPE := 4.0
var _gr_pts := [0.0, 0.0, 0.0, 0.0]
var _gr_stick := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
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

func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

## Nachtmarkt (Gruppe market_hazards): 1x Tutorial-Warnung, Rumble bei Grill (heiss) und Stand (wackeln/kippen).
var _market_hint_shown := false
var _stall_seen := {}   # instance_id -> fallen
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

func _player_node(pid: int):
	var f := Engine.get_process_frames()
	if f != _pn_frame:
		_pn_frame = f
		_pn.clear()
		for n in _group("players"):
			var id = n.get("pid")
			if typeof(id) == TYPE_INT and not _pn.has(id):
				_pn[id] = n
	var r = _pn.get(pid)
	return r if r != null and is_instance_valid(r) else null
var _pn := {}
var _pn_frame := -1

## get_nodes_in_group einmal pro Frame statt pro Aufruf (Perf).
var _grp := {}
var _grp_frame := -1
var _grp_hooked := false
func _on_node_removed(_n: Node) -> void:
	_grp_frame = -1   # Cache ungültig, sobald irgendein Node den Baum verlässt
	_pn_frame = -1
func _group(g: String) -> Array:
	if not _grp_hooked:
		_grp_hooked = true
		get_tree().node_removed.connect(_on_node_removed)
	var f := Engine.get_process_frames()
	if f != _grp_frame:
		_grp_frame = f
		_grp.clear()
	if not _grp.has(g):
		_grp[g] = get_tree().get_nodes_in_group(g)
	return _grp[g]

func _player_pos(pid: int):
	for n in _group("players"):
		if n is Node2D and n.get("pid") == pid:
			return n.global_position
	return null

# ---------- Test-Bot ----------
func _nearest(group: String, from: Vector3, max_d := 1e9):
	var best = null
	var bd := max_d
	for e in _group(group):
		if not is_instance_valid(e) or not (e is Node3D) or e.is_queued_for_deletion():
			continue
		var d: float = Vector2(e.global_position.x - from.x, e.global_position.z - from.z).length()
		if d < bd:
			bd = d
			best = e
	return best

## Tages-Modifier (Core b0a8220): game.daily_mod oder "".
func _daily_mod() -> String:
	var g = _game_node()
	var m = g.get("daily_mod") if g else null
	return m if m is String else ""

## Versus-Deckung (game.cover_hit) zwischen a und b?
func _cover_blocks(a: Vector3, b: Vector3) -> bool:
	var g = _game_node()
	if g == null or not g.has_method("cover_hit"): return false
	for i in range(1, 8):
		if g.cover_hit(a.lerp(b, i / 8.0)): return true
	return false

## Versus (Core 1af6f71): game.versus -> Bots zielen auf den nächsten lebenden Gegenspieler.
func _is_versus() -> bool:
	var g = get_tree().get_first_node_in_group("game")
	return g != null and g.get("versus") == true
func _nearest_rival(me: Node, from: Vector3):
	var best = null
	var bd := 1e9
	for p in _group("players"):
		if p == me or not is_instance_valid(p) or not (p is Node3D) or p.is_queued_for_deletion(): continue
		if p.get("dead") == true or p.is_in_group("downed"): continue
		var d: float = Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length()
		if d < bd:
			bd = d
			best = p
	return best

## Bot-Sprung: Ziel höher (Plattform), Stufe vor den Füßen oder festgelaufen -> "jump" (Kante, Cooldown 0.7 s).
## Richtung Rampenfuß -> Rampe hoch, wenn goal auf einer Plattform deutlich höher liegt; sonst ZERO.
## Etage 2 (tier 2, keine Rampe): erst auf die Eltern-Plattform, dann an edge+axis*1.4 Anlauf und springen (b.climb_jump).
## max_tier: Rekursion zur Eltern-Plattform nur mit 1 (sonst Endlosschleife, wenn Etage 2 die Eltern-Mitte überdeckt).
func _bot_climb(pos: Vector3, goal: Vector3, b: Dictionary = {}, max_tier := 2) -> Vector2:
	var g = _game_node()
	var pls = g.get("platforms") if g else null
	if not (pls is Array):
		return Vector2.ZERO
	var gx := Vector2(goal.x, goal.z)
	var p := Vector2(pos.x, pos.z)
	var best = null
	for pl in pls:
		if not (pl is Dictionary and pl.get("rect") is Rect2 and pl.get("ramp") is Rect2) or pl.get("bridge", false):
			continue
		if int(pl.get("tier", 1)) > max_tier:
			continue
		if pl.rect.has_point(gx) and float(pl.top) > pos.y + 0.8 and (best == null or float(pl.top) > float(best.top)):
			best = pl
	if best == null:
		return Vector2.ZERO
	if int(best.get("tier", 1)) < 2 and not (best.ramp as Rect2).has_area():
		# Deck ohne eigene Rampe (z.B. Bühne mit Seitenrampen): nächste anliegende Rampe gleicher Höhe
		var alt = null
		for pl in pls:
			if pl is Dictionary and pl.get("ramp") is Rect2 and (pl.ramp as Rect2).has_area() and absf(float(pl.top) - float(best.top)) < 0.3 \
					and best.rect.grow(0.6).has_point(pl.edge) and (alt == null or p.distance_to(pl.edge) < p.distance_to(alt.edge)):
				alt = pl
		if alt == null:
			return Vector2.ZERO
		if alt.rect.has_point(p) or (pos.y > float(best.top) - 0.5):   # auf der Rampe/oben: direkt zum Ziel
			var dv := gx - p
			return dv.normalized() if dv.length() > 0.05 else Vector2.ZERO
		best = alt
	var ax: Vector2 = best.axis
	var edge: Vector2 = best.edge
	var tgt: Vector2
	if int(best.get("tier", 1)) >= 2:
		if max_tier < 2:
			return Vector2.ZERO
		var par = null
		for pl in pls:
			if pl is Dictionary and pl.get("node") == best.get("parent"):
				par = pl
		if par == null:
			return Vector2.ZERO
		if not (par.rect.has_point(p) and pos.y > float(par.top) - 0.4):
			return _bot_climb(pos, Vector3(par.rect.get_center().x, float(par.top), par.rect.get_center().y), b, 1)
		var stage := edge + ax * 1.4
		if p.distance_to(stage) > 0.7:
			tgt = stage
		else:
			tgt = best.rect.get_center()
			b["climb_jump"] = true
	elif best.rect.has_point(p):
		return Vector2.ZERO
	else:
		var foot: Vector2 = edge + ax * float(best.run)
		tgt = (edge - ax * 1.0) if (best.ramp.has_point(p) or p.distance_to(foot) < 1.2) else _climb_detour(p, foot + ax * 0.8, best, ax)
	var v := tgt - p
	return v.normalized() if v.length() > 0.05 else Vector2.ZERO

## Rampenfuß hinter dem Block (z.B. Turm von der Rückseite): um die Ecke statt gegen die Wand.
func _climb_detour(p: Vector2, tgt: Vector2, pl: Dictionary, ax: Vector2) -> Vector2:
	var r: Rect2 = (pl.rect as Rect2).merge(pl.ramp).grow(0.5)
	if r.has_point(p) or not _seg_hits_rect(p, tgt, r):
		return tgt
	var c := r.get_center()
	var perp := ax.orthogonal()
	var side := signf((p - c).dot(perp))
	if side == 0.0: side = 1.0
	var rg := r.grow(1.0)
	var front := tgt; var back := tgt
	for k in 4:
		var q := Vector2(rg.position.x if k % 2 == 0 else rg.end.x, rg.position.y if k < 2 else rg.end.y)
		if (q - c).dot(perp) * side <= 0.0: continue
		if (q - c).dot(ax) > 0.0: front = q
		else: back = q
	return back if _seg_hits_rect(p, front, r) else front

func _seg_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	for i in range(1, 12):
		if r.has_point(a.lerp(b, i / 12.0)):
			return true
	return false

## Boss-Ringe (10 m/s, treffen nur |dy|<1) und Dönerspieß (trifft nur y < boss+1.6): kurz vorher springen.
func _boss_jump_dodge(pos: Vector3) -> bool:
	for bs in get_tree().get_nodes_in_group("bosses"):
		if not (bs is Node3D and is_instance_valid(bs)):
			continue
		var bp: Vector3 = bs.global_position
		var d := Vector2(pos.x - bp.x, pos.z - bp.z)
		var dl := d.length()
		var rg = bs.get("rings")
		if rg is Array:
			for r in rg:
				if r is Array and r.size() > 0:
					var gap := dl - float(r[0])
					if gap > 1.0 and gap < 2.6 and absf(pos.y - bp.y) < 1.5:
						return true
		var sp = bs.get("spiess")
		if sp is Node3D and is_instance_valid(sp) and dl < 11.5 and pos.y < bp.y + 1.0:
			var arms := maxi(1, int(bs.get("spiess_arms")))
			var sdir := signf(float(bs.get("spiess_dir")))
			var ab := atan2(-d.x, -d.y)
			for i in arms:
				var gap := wrapf((ab - (float(bs.get("spiess_ang")) + i * TAU / arms)) * sdir, 0.0, TAU)
				if gap > 0.08 and gap < 0.5:
					return true
	return false

func _bot_jump(b: Dictionary, act: Dictionary, n: Node3D, pos: Vector3, mv: Vector2, tgts: Array) -> void:
	var dt := get_process_delta_time()
	b["jcd"] = float(b.get("jcd", 0.0)) - dt
	b["jhold"] = float(b.get("jhold", 0.0)) - dt
	if b["jhold"] > 0.0:   # halten = volle Sprunghöhe (Core: JUMP_CUT beim Loslassen)
		act["jump"] = true
	var g = _game_node()
	if b["jcd"] > 0.0:
		return
	if n is CharacterBody3D and not n.is_on_floor():   # in der Luft (billig, kein ground_height)
		return
	b["jt"] = float(b.get("jt", 0.0)) - dt
	var probe: bool = b["jt"] <= 0.0   # Boden-Abfrage nur alle ~0.1 s pro Bot (perf 4P)
	if probe: b["jt"] = randf_range(0.08, 0.12)
	var hg: bool = probe and g != null and g.has_method("ground_height")
	var here: float = g.ground_height(pos) if hg else pos.y
	if pos.y > here + 0.3:   # in der Luft
		return
	var want := _boss_jump_dodge(pos) or bool(b.get("climb_jump", false))
	for tg in tgts:
		if tg is Node3D and is_instance_valid(tg) and tg != n:
			var hd: float = tg.global_position.y - pos.y
			var xz := Vector2(tg.global_position.x - pos.x, tg.global_position.z - pos.z).length()
			if hd > 0.6 and xz < 5.0 and not (b.get("reaching", false) and hd > 2.3):   # zu hoch: Rampe statt Hüpfen
				want = true
	if mv.length() > 0.3:
		if hg:
			var ahead: Vector3 = pos + Vector3(mv.x, 0, mv.y).normalized() * 1.2
			var step: float = g.ground_height(ahead) - here
			if step > 0.35 and step < 2.2:
				want = true
		# festgelaufen: will laufen, kommt aber kaum vom Fleck
		var vel = n.get("velocity")
		var hv := Vector2(vel.x, vel.z).length() if vel is Vector3 else 9.0
		b["jst"] = (float(b.get("jst", 0.0)) + dt) if (hv < 0.4 and mv.length() > 0.5) else 0.0
		if b["jst"] > 0.6:
			want = true
			b["jst"] = 0.0
	if want and randf() < 0.5 + 0.5 * BOT_SKILL:
		act["jump"] = true
		b["jcd"] = 0.7
		b["jhold"] = 0.45

## Ziel auf erhöhter Ebene (Drop/Revive): Rampe, Brücke über End-Insel, oder Sprungpolster wenn deutlich kürzer.
## In der Luft nach Polster-Abschuss: auf das Ziel lenken (b["air_goal"]).
const BOT_PAD_REACH := 6.0   # Polster max. so weit (xz) vom Ziel
func _bot_reach(b: Dictionary, n: Node3D, pos: Vector3, goal: Vector3) -> Vector2:
	var p := Vector2(pos.x, pos.z)
	var gx := Vector2(goal.x, goal.z)
	if n is CharacterBody3D and not n.is_on_floor():
		var ag = b.get("air_goal")
		if ag is Vector3 and n.get("pad_lock") != null and pos.y > ag.y - 0.5:
			var av := Vector2(ag.x, ag.z) - p
			return av.normalized() if av.length() > 0.2 else Vector2.ZERO
		if pos.y > goal.y - 0.4 and p.distance_to(gx) < 6.0:   # Sprung hoch genug: aufs Ziel lenken statt drüber hinaus
			var gv := gx - p
			return gv.normalized() if gv.length() > 0.2 else Vector2.ZERO
		return b.get("reach_dir", Vector2.ZERO)   # Zwischensprung: Kurs halten
	b.erase("air_goal")
	var rd := _bot_reach_ground(b, n, pos, goal, p, gx)
	b["reach_dir"] = rd
	return rd

func _bot_reach_ground(b: Dictionary, n: Node3D, pos: Vector3, goal: Vector3, p: Vector2, gx: Vector2) -> Vector2:
	var g = _game_node()
	if g == null or not g.has_method("ground_height"):
		return Vector2.ZERO
	if pos.y > 0.8 and absf(goal.y - pos.y) < 0.8 and p.distance_to(gx) < 12.0:   # schon auf Zielebene (Deck/Brücke): direkt hin
		var sv := gx - p
		return sv.normalized() if sv.length() > 0.2 else Vector2.ZERO
	if goal.y < pos.y + 0.8:
		return Vector2.ZERO
	var dir := Vector2.ZERO
	var pls = g.get("platforms")
	var br = null
	if pls is Array:
		for pl in pls:
			if pl is Dictionary and pl.get("bridge", false) and pl.get("rect") is Rect2 and pl.rect.grow(0.3).has_point(gx) and absf(float(pl.top) - goal.y) < 1.6:
				br = pl
	var cost := p.distance_to(gx)
	if br != null:   # Brücke: über die nähere End-Insel
		if pos.y > float(br.top) - 0.5:
			var v := gx - p
			return v.normalized() if v.length() > 0.2 else Vector2.ZERO
		var r: Rect2 = br.rect
		var long_x := r.size.x >= r.size.y
		var c := r.get_center()
		var ext := (Vector2(r.size.x * 0.5 + 1.5, 0) if long_x else Vector2(0, r.size.y * 0.5 + 1.5))
		var e1 := c - ext; var e2 := c + ext
		var end := e1 if p.distance_to(e1) < p.distance_to(e2) else e2
		dir = _bot_climb(pos, Vector3(end.x, float(br.top), end.y), b)
		cost = p.distance_to(end) + end.distance_to(gx) + 4.0
	else:
		dir = _bot_climb(pos, goal, b)
		cost = p.distance_to(gx) + (6.0 if dir != Vector2.ZERO else 99.0)
	# Polster deutlich kürzer? (Abschuss ~4.5 m hoch, Luftsteuerung aufs Ziel)
	var jp = g.get("jump_pads")
	if jp is Array and goal.y - pos.y < 4.2:
		var best = null
		var bc := cost * 0.75
		for pd in jp:
			if not (pd is Node3D and is_instance_valid(pd)) or n.get("pad_lock") == pd: continue
			var pp := Vector2(pd.global_position.x, pd.global_position.z)
			var reach := pp.distance_to(gx)
			if reach > BOT_PAD_REACH or absf(pd.global_position.y - pos.y) > 1.2: continue
			var c2 := p.distance_to(pp) + reach
			if c2 < bc:
				bc = c2; best = pd
		if best != null:
			b["air_goal"] = goal
			var v: Vector2 = Vector2(best.global_position.x, best.global_position.z) - p
			return v.normalized() if v.length() > 0.15 else Vector2.ZERO
	return dir

## Stampfer-KI: am Boden ein Polster nahe einer Gegnergruppe anlaufen (Abschuss -> Stampfer),
## auf Plattform über Gruppe von der Kante springen, in der Luft auf die Gruppe darunter lenken.
const BOT_PAD_RANGE := 12.0    # Polster max. so weit vom Bot
const BOT_PAD_FOES := 2        # min. Gegner (oder Boss) nahe Polster
const BOT_PAD_FOE_R := 11.0
const BOT_STOMP_MIN_H := 2.6   # = player.STOMP_MIN_H
var bot_pad_plans := 0   # Test-Zähler
func _foes_near(c: Vector3, r: float, dy: float) -> Array:
	var cnt := 0
	var sum := Vector3.ZERO
	for e in _group("enemies"):
		if not (e is Node3D and is_instance_valid(e)): continue
		var ep: Vector3 = e.global_position
		if absf(ep.y - c.y) > dy or Vector2(ep.x - c.x, ep.z - c.z).length() > r: continue
		var w := 3 if e.is_in_group("bosses") else 1
		cnt += w
		sum += ep * w
	return [cnt, (sum / cnt) if cnt > 0 else c]

func _bot_stomp(b: Dictionary, n: Node3D, pos: Vector3) -> Vector2:
	if _is_versus() or not (n is CharacterBody3D):
		b.erase("pad")
		return Vector2.ZERO
	var dt := get_process_delta_time()
	var cd = n.get("_stomp_cd")
	var ready: bool = cd == null or float(cd) <= 0.0
	var p := Vector2(pos.x, pos.z)
	var pad = b.get("pad")
	if pad != null and (not is_instance_valid(pad) or float(b.get("pad_t", 0.0)) <= 0.0 or n.get("pad_lock") == pad):
		b.erase("pad"); pad = null   # abgeschossen / Zeit um
	if not n.is_on_floor():
		if pad != null:   # Zwischensprung auf dem Weg: Kurs halten
			b["pad_t"] = float(b["pad_t"]) - dt
			var pv: Vector2 = Vector2(pad.global_position.x, pad.global_position.z) - p
			return pv.normalized() if pv.length() > 0.15 else Vector2.ZERO
		if not ready: return Vector2.ZERO
		# in der Luft: auf Gruppe darunter lenken (Abschuss oder Kantensprung)
		var lo := _foes_near(pos - Vector3.UP * 4.0, 7.0, 4.0)
		var tg: Vector3 = lo[1]
		if int(lo[0]) >= 1 and pos.y - tg.y > 1.0:
			var v := Vector2(tg.x, tg.z) - p
			return v.normalized() if v.length() > 0.4 else Vector2.ZERO
		return Vector2.ZERO
	if not ready:
		b.erase("pad")
		return Vector2.ZERO
	var g = _game_node()
	# Plattform: Gruppe unten nah -> Kante runter
	if pos.y > BOT_STOMP_MIN_H + 0.3:
		var lo := _foes_near(pos - Vector3.UP * (BOT_STOMP_MIN_H + 1.0), 6.0, 1.6)
		var tg: Vector3 = lo[1]
		if int(lo[0]) >= BOT_PAD_FOES and pos.y - tg.y >= BOT_STOMP_MIN_H:
			var v := Vector2(tg.x, tg.z) - p
			if v.length() > 0.3: return v.normalized()
	b["spt"] = float(b.get("spt", 0.0)) - dt
	if pad == null and b["spt"] <= 0.0 and g != null and g.get("jump_pads") is Array:
		b["spt"] = randf_range(0.4, 0.7)
		var best_s := 0.0
		for pd in g.jump_pads:
			if not (pd is Node3D and is_instance_valid(pd)): continue
			if n.get("pad_lock") == pd: continue
			var pp: Vector3 = pd.global_position
			if absf(pp.y - pos.y) > 1.2: continue
			var d := Vector2(pp.x - pos.x, pp.z - pos.z).length()
			if d > BOT_PAD_RANGE: continue
			var fn := _foes_near(pp, BOT_PAD_FOE_R, 1.5)
			if int(fn[0]) < BOT_PAD_FOES: continue
			var sc := float(fn[0]) - d * 0.15
			if sc > best_s:
				best_s = sc; pad = pd
		if pad != null and randf() < 0.4 + 0.6 * BOT_SKILL:
			b["pad"] = pad
			b["pad_t"] = 5.0
			bot_pad_plans += 1
		else:
			pad = null
	if pad == null: return Vector2.ZERO
	b["pad_t"] = float(b["pad_t"]) - dt
	var v: Vector2 = Vector2(pad.global_position.x, pad.global_position.z) - p
	return v.normalized() if v.length() > 0.15 else Vector2.ZERO

func _bot_think(pid: int) -> void:
	var b: Dictionary = _bot[pid]
	var act := {}
	for a in ACTIONS:
		act[a] = false
	act["emote"] = false
	b["act"] = act
	b["climb_jump"] = false
	var flee := false
	var far := false
	var n = _player_node(pid)
	if not (n is Node3D):
		b["move"] = Vector2.ZERO
		return
	var pos: Vector3 = n.global_position
	var t := Time.get_ticks_msec() / 1000.0
	var wander := Vector2(sin(t * 0.7 + pid * 2.1), cos(t * 0.53 + pid * 1.3))
	var mv := wander * 0.4
	var vs := _is_versus()
	var dm := _daily_mod()
	var keep := 7.0 if dm == "glaskanone" else 5.0   # Glaskanone: halbe HP -> mehr Abstand
	var near := 10.0
	if not vs:   # Schrotflinte: ~10 m Reichweite, Schaden faellt ab -> naeher ran
		keep = 5.0 if dm == "glaskanone" else 3.2
		near = SHOTGUN_BOT_RANGE
	var e = _nearest_rival(n, pos) if vs else _nearest("enemies", pos)
	if e:
		var to := Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z)
		var d := to.length()
		b["aim"] = to.normalized().rotated(sin(t * 1.7 + pid) * (1.0 - BOT_SKILL) * 0.45) if d > 0.01 else b.get("aim", Vector2.RIGHT)
		var dir := to.normalized()
		if d > near:
			mv += dir                       # ranlaufen
			far = d > 15.0
		elif d < keep:
			mv -= dir * 1.2                 # Abstand halten
		mv += dir.orthogonal() * (0.7 if pid % 2 == 0 else -0.7)   # umkreisen
		if vs and _cover_blocks(pos, e.global_position):   # Deckung im Weg: kräftig flankieren statt in den Block ballern
			mv += dir.orthogonal() * (1.4 if pid % 2 == 0 else -1.4) + dir * 0.4
		if d < 3.0 and randf() < 0.05:
			act["dash"] = true
	var pk = _nearest("pickups", pos, 20.0 if vs else 16.0)   # Versus: Turbo/Schild aktiv holen
	if pk:
		mv += Vector2(pk.global_position.x - pos.x, pk.global_position.z - pos.z).normalized() * (1.2 if vs else 0.8)
	# Koop-Revive: umgefallenen Mitspieler (Gruppe downed) bis ~5 m anlaufen und anhicksen (zielen)
	var rv_lvl := int((n.get("perks") as Dictionary).get("revive", 0)) if n.get("perks") is Dictionary else 0
	var dn = null if vs else _nearest("downed", pos, 22.0 + 8.0 * rv_lvl)   # Revive-Rolle läuft weiter zum Helfen
	if dn and dn != n:
		var tv := Vector2(dn.global_position.x - pos.x, dn.global_position.z - pos.z)
		var td := tv.length()
		if td > 0.05:
			b["aim"] = tv / td
			mv = tv / td * (1.0 if td > 5.0 else 0.15) + mv * 0.2
	# Ziel oben auf Plattform (Revive/Pickup): über die Rampe statt drunter kreisen
	var up = dn if (dn and dn != n) else pk
	var reaching := false
	if up is Node3D:
		var cl := _bot_reach(b, n, pos, up.global_position)
		if cl != Vector2.ZERO:
			mv = cl + mv * 0.2
			reaching = true
	b["reaching"] = reaching
	# Ebenen nutzen: Sprungpolster anlaufen / von oben auf Gegnergruppen stampfen
	if not (dn and dn != n) and not reaching:
		var st := _bot_stomp(b, n, pos)
		if st != Vector2.ZERO:
			mv = st + mv * 0.15
	# Gefahren ausweichen (Boss-Slam/Spasmus, Maulwurf-Warnring, Gruppe "hazards")
	# Menschlich: Reaktionszeit + nicht jede Gefahr wird bemerkt (HICKS_BOT_SKILL 0..1, Std 0.7)
	# Eis: früher ausweichen, Wände eher meiden, Bewegung glätten, kaum dashen (rutscht unkontrolliert)
	var tr := _traction(n)
	var ice_m := clampf((1.0 - tr) * 3.0, 0.0, 2.5)
	if ice_m > 0.3 and randf() < 0.8: act["dash"] = false
	var dl := _dangers()
	if dl.size() > int(b.get("dn", 0)):
		b["react"] = randf_range(0.15, 0.45) * (1.6 - BOT_SKILL)
		b["dodge"] = randf() < BOT_SKILL
	b["dn"] = dl.size()
	b["react"] = float(b.get("react", 0.0)) - get_process_delta_time()
	if b.get("react", 0.0) > 0.0 or not b.get("dodge", true):
		dl = []
	for dz in dl:
		var c: Vector3 = dz[0]
		if dz.size() > 2:   # Linie (z.B. Brezel-Dash): nächster Punkt auf der Strecke
			c = Geometry3D.get_closest_point_to_segment(Vector3(pos.x, 0, pos.z), Vector3(c.x, 0, c.z), Vector3(dz[2].x, 0, dz[2].z))
		if c.y > pos.y + DANGER_DY or (pos.y > c.y + DANGER_DY and n is CharacterBody3D and n.is_on_floor()):
			continue   # andere Ebene (Brücke/Etage): Slam/Tablett treffen nur dieselbe Ebene
		var away := Vector2(pos.x - c.x, pos.z - c.z)
		var dd := away.length()
		var r: float = dz[1] + ice_m + (1.0 if dm == "glaskanone" else 0.0)
		if dd < r + 1.5:
			var push := (away / maxf(dd, 0.01)) if dd > 0.05 else wander.normalized()
			mv = push * 2.5 + mv * 0.2
			flee = true
			if dd < r and randf() < 0.25:
				act["dash"] = true
	_bot_jump(b, act, n, pos, mv, [e, pk, dn])
	# zur Mitte zurück, wenn am Rand
	# Arena 60x34 (x -30..30, z -17..17): nur nahe der Wand zurückdrücken
	var pr = _game_node().get("play_rect") if _game_node() else null
	var hx := 26.0; var hz := 13.0; var cx := 0.0; var cz := 0.0
	if pr is Rect2:   # Versus-Arena 32x20 (Core 3a2698b)
		hx = pr.size.x * 0.5 - 4.0; hz = pr.size.y * 0.5 - 4.0
		cx = pr.get_center().x; cz = pr.get_center().y
	if absf(pos.x - cx) > hx - ice_m * 1.5:
		mv.x -= signf(pos.x - cx) * 0.8
	if absf(pos.z - cz) > hz - ice_m * 1.5:
		mv.y -= signf(pos.z - cz) * 0.8
	mv = mv.limit_length(1.0)
	if ice_m > 0.3:   # auf Eis weich gegenlenken statt zappeln
		mv = (b.get("move", Vector2.ZERO) as Vector2).lerp(mv, clampf(tr + 0.25, 0.3, 1.0))
	b["move"] = mv
	var heat = n.get("heat")
	var mh = n.get("max_heat")
	var h01 := float(heat) / (float(mh) if mh else 100.0) if heat != null else 0.0
	var tog: bool = b.get("tog", false)   # nur jeden 2. Frame drücken -> echte Kanten
	b["tog"] = not tog
	if not tog:
		var cold := _near_mint(pos, 12.0)
		# Tages-Mods: Dauerhicks heizt mehr -> Chili seltener, früher Wasser; Gurkenregen: kein Wasser -> Chili nur sehr kühl
		var chili_max := 0.3 if dm in ["dauerhicks", "gurkenregen"] else 0.45
		if (h01 < chili_max and randf() < 0.02) or (cold and h01 < chili_max + 0.05):
			act["chili"] = true   # Pfefferminz-Geist: Frost-Panzer unter 50 % Hitze -> Chili
		if h01 >= (0.6 if dm == "dauerhicks" else 0.70):
			act["water"] = true
	# Sprint kostet Hitze: nur zum Fliehen oder für weite Wege, solange kühl genug
	act["sprint"] = (flee and h01 < 0.6) or (far and h01 < 0.4)
	# Emote: in Ruhephasen (kein Gegner < 14 m) ab und zu, nicht öfter als alle ~5 s
	b["ecd"] = float(b.get("ecd", randf_range(2.0, 6.0))) - get_process_delta_time()
	if not tog and b["ecd"] <= 0.0 and (e == null or pos.distance_to(e.global_position) > 14.0):
		if randf() < 0.3:
			act["emote"] = true
		b["ecd"] = randf_range(4.0, 9.0)

func _script_is(e, f: String) -> bool:
	var sc = e.get_script()
	return sc != null and sc.resource_path.ends_with(f)

func _is_mint(e) -> bool:
	var sc = e.get_script()
	return sc != null and sc.resource_path.ends_with("mint_ghost.gd")

func _near_mint(pos: Vector3, r: float) -> bool:
	for e in _group("enemies"):
		if e is Node3D and _is_mint(e) and e.global_position.distance_to(pos) < r:
			return true
	return false

## Bot-Stärke fürs Solo-/Koop-Menü: 0 LEICHT, 1 MITTEL, 2 SCHWER (gespeichert). HICKS_BOT_SKILL (0..1) überschreibt.
const BOT_LEVELS := ["LEICHT", "MITTEL", "SCHWER"]
const BOT_LEVEL_SKILL := [0.35, 0.7, 0.95]
var BOT_SKILL := clampf(float(OS.get_environment("HICKS_BOT_SKILL")) if OS.get_environment("HICKS_BOT_SKILL") != "" else 0.7, 0.0, 1.0)
var bot_level := 1:
	set(v):
		bot_level = clampi(v, 0, 2)
		var env := OS.get_environment("HICKS_BOT_SKILL")
		BOT_SKILL = clampf(float(env), 0.0, 1.0) if env != "" else BOT_LEVEL_SKILL[bot_level]
		if not _cfg_loading and is_inside_tree(): save_bindings()
func bot_level_name(l := -1) -> String:
	return BOT_LEVELS[clampi(bot_level if l < 0 else l, 0, 2)]
var _dz_frame := -1
var _dz_cache: Array = []
## [[Vector3 pos, float radius], ...], einmal pro Frame gesammelt. Duck-typed, damit fremde Skripte unberührt bleiben.
const DANGER_DY := 1.7   # Höhenunterschied, ab dem eine Gefahr auf anderer Ebene liegt
func _dangers() -> Array:
	var f := Engine.get_process_frames()
	if f == _dz_frame:
		return _dz_cache
	_dz_frame = f
	_dz_cache = []
	for b in _group("bosses"):
		var ph = b.get("phase")
		var r := float(b.get("radius") if b.get("radius") != null else 2.0)
		if b.get("dive_to") is Vector3:   # Wasabi-Wal: eigenes Enum (SWIM,TELL,SUCK,SPOUT,STEAM,DIVE,CRASH)
			var tn = b.get("tell_next")
			if ph == 2 or (ph == 1 and tn == 2):   # SOG: weg vom Maul
				var vis = b.get("visual")
				var face := Vector3.FORWARD.rotated(Vector3.UP, vis.rotation.y) if vis is Node3D else Vector3.ZERO
				_dz_cache.append([b.global_position + face * r, 11.0])
			elif ph == 5 or (ph == 1 and tn == 5):   # ABTAUCHEN: Einschlagstelle
				_dz_cache.append([b.dive_to, 5.0])
			continue
		if ph == 1:   # SPASM: Ring um den Boss
			_dz_cache.append([b.global_position, r + 2.0])
		var tl = b.get("tell_label")
		var mk = b.get("_mark")   # Slam-Zielmarke (+ Lichtsäule bei anderer Ebene) steht bis zum Einschlag
		var slam_tell: bool = (ph == 5 or (ph == 6 and ((tl and tl.visible and tl.text == "HICKS!?") or b.get("tell_next") == 5)))
		if (slam_tell or (is_instance_valid(mk) and mk is Node3D)) and b.get("slam_to") is Vector3:
			_dz_cache.append([b.slam_to, r + 2.5])
	for e in _group("enemies"):
		var br = e.get("blast_r")
		if br != null and e.get("state") == 1:   # Maulwurf WARN
			_dz_cache.append([e.global_position, float(br) + 1.0])
	for e in _group("enemies"):
		if _is_mint(e):
			_dz_cache.append([e.global_position, 3.0])   # kühle Aura
		elif e.get("dash_dir") is Vector3 and e.get("state") in [1, 2] and _script_is(e, "pretzel.gd"):
			_dz_cache.append([e.global_position, 1.6, e.global_position + e.dash_dir * 7.0])   # Brezel TELL/DASH
		elif _script_is(e, "popcorn_bag.gd") and int(e.get("state")) == 1:   # Popcorn-Tüte TELL: Salve r~4
			_dz_cache.append([e.global_position, 4.2])
		elif _script_is(e, "rutsch_kugel.gd") and int(e.get("state")) in [1, 2] and e.get("dir") is Vector3:   # Rutsch-Kugel TELL/ROLL: Bahn meiden
			_dz_cache.append([e.global_position, 1.8, e.global_position + e.dir * 9.0 * (1.1 if int(e.get("state")) == 1 else maxf(float(e.get("timer")), 0.2))])
		elif _script_is(e, "grabscher.gd") and int(e.get("state")) == 3:   # Grabscher CRACK: Erdriss, gleich packt er (r 1.5)
			_dz_cache.append([e.global_position, 2.4])
		elif _script_is(e, "knoedel.gd") and int(e.get("state")) in [1, 2] and e.get("hop_to") is Vector3:   # Knödel CROUCH/AIR: Landezone (Stampf r 1.8)
			_dz_cache.append([e.hop_to, 2.4])
	for m in _group("minibosses"):
		if _script_is(m, "grill_master.gd") and int(m.get("state")) in [2, 3]:   # FLAMBIER!: weg von allen Grills
			for g in _group("market_hazards"):
				if is_instance_valid(g) and g.get("size") is Vector2:
					_dz_cache.append([g.global_position, 4.6])
		elif _script_is(m, "suppenkasper.gd") and int(m.get("state")) in [1, 2]:   # DAMPF!-Ring meiden
			_dz_cache.append([m.global_position, 4.0])
	for h in _group("hazards"):
		if h.is_in_group("ice_hazards"): continue   # Eisflächen schaden nicht, nur glatt
		if h.get("landed") == true: continue   # Tablett liegt schon: Schaden nur beim Aufprall
		var hp = h.get("to")
		_dz_cache.append([hp if hp is Vector3 else h.global_position, float(h.get_meta("hazard_r", 1.5))])
	return _dz_cache

## Bots an/aus für einen Spieler (z.B. Debug).
func set_bot(pid: int, on: bool) -> void:
	if on:
		bots[pid] = true
	else:
		bots.erase(pid)

# ---------- Tastennamen fürs HUD ----------
## Tastenname für Hinweise (folgt der Belegung). pid < 0 oder nicht beigetreten: Pad, wenn einer steckt.
## Spielernamen (Highscore), gespeichert in opts/names. Eingabe-Widget: scripts/input/name_entry.gd
const NAME_LEN := 5
const GlyphsLib := preload("res://scripts/input/glyphs.gd")
var player_names := ["", "", "", ""]
func player_name(pid: int) -> String:
	return player_names[clampi(pid, 0, MAX_PLAYERS - 1)]
## Anzeigename: gespeicherter Name oder "P1".."P4".
func display_name(pid: int) -> String:
	var n := player_name(pid) if pid >= 0 and pid < MAX_PLAYERS else ""
	return n if n != "" else "P%d" % (pid + 1)
## Name für Highscore-Zeilen: Namen der beigetretenen Menschen mit "+" (leer, wenn keiner einen hat).
func team_name() -> String:
	var a: Array = []
	for pid in joined_pids():
		if not bots.has(pid) and player_name(pid) != "": a.append(player_name(pid))
	return "+".join(a)
## Wer tippt den Highscore-Namen: niedrigster menschlicher Spieler (-1 = keiner, z.B. nur Bots).
func name_entry_pid() -> int:
	for pid in joined_pids():
		if not bots.has(pid): return pid
	return -1
func set_player_name(pid: int, n: String) -> void:
	player_names[clampi(pid, 0, MAX_PLAYERS - 1)] = n.strip_edges().to_upper().substr(0, NAME_LEN)
	if not _cfg_loading: save_bindings()

## Controller-Familie fürs Icon-Set: "ps"|"xbox"|"nintendo"|"generic"|"kb".
## pid -1 / nicht beigetreten: zuletzt benutztes Gerät. Signal glyphs_changed(pid) bei Wechsel.
signal glyphs_changed(pid: int)
var _last_dev := KEYBOARD
var _fam_seen := {}   # pid -> fam
var _fam_override := {}   # Tests: dev -> fam
var _fam_cache := {}
func dev_family(dev: int) -> String:
	if dev == KEYBOARD or dev == null: return "kb"
	if _fam_override.has(dev): return _fam_override[dev]
	if dev >= 100: return "ps"
	if not _fam_cache.has(dev):
		if not dev in Input.get_connected_joypads(): return "generic"
		_fam_cache[dev] = GlyphsLib.family_of(pad_guid(dev), Input.get_joy_name(dev))
	return _fam_cache[dev]
func pad_family(pid: int = -1) -> String:
	if pid >= 0 and is_joined(pid) and not bots.has(pid):
		return dev_family(slots[pid])
	return dev_family(_last_dev)
## Code (z.B. "b:0") -> Code fürs Icon-Zeichnen: Glyphs.draw(ci, pos, glyph_code(pid,"confirm"), pad_family(pid))
func glyph_code(pid: int, action: String) -> String:
	var fam := pad_family(pid)
	if action == "back":
		return "k:%d" % KEY_BACKSPACE if fam == "kb" else "b:1"
	var tbl: Dictionary = bind_key if fam == "kb" else bind_pad
	if pid >= 0 and is_joined(pid):
		var sk = slot_key[pid] if fam == "kb" else slot_pad[pid]
		if sk is Dictionary: tbl = sk
		elif fam != "kb" and slots[pid] != KEYBOARD: tbl = _pad_tbl(slots[pid])
	var codes: Array = tbl.get(action, (DEFAULT_KEY if fam == "kb" else DEFAULT_PAD).get(action, []))
	return codes[0] if not codes.is_empty() else ""
func _fam_tick() -> void:
	for pid in range(-1, MAX_PLAYERS):
		var f := pad_family(pid)
		if _fam_seen.get(pid, "") != f:
			var first := not _fam_seen.has(pid)
			_fam_seen[pid] = f
			if not first: glyphs_changed.emit(pid)

func glyph(pid: int, action: String) -> String:
	var fam := pad_family(pid)
	var kb := fam == "kb"
	if action == "move":
		return "WASD" if kb else "L-Stick"
	if action == "aim":
		return "Maus/Pfeile" if kb else "R-Stick"
	var code := glyph_code(pid, action)
	return GlyphsLib.label(code, fam) if code != "" else action

# ---------- Menü-Navigation ----------
## nav(pid=-1) -> Vector2i: Richtung für Menüs, nur im Frame des Drückens bzw. als Wiederholung
## beim Halten (0,35 s, dann alle 0,11 s, nach 1,2 s alle 0,06 s). Quellen: beide Sticks
## (drift-korrigiert, Hysterese an 0,5 / aus 0,3), D-Pad, Pfeile, WASD.
## Achsenwechsel am Stick erst bei klarer Dominanz (x1,4) -> kein Flackern auf der Diagonale.
## pid -1 = jedes Gerät, sonst nur das Gerät dieses Spielers (Solo: alle). menu_nav(): Menü-Besitzer bzw. alle.
const NAV_DELAY := 0.35
const NAV_REPEAT := 0.11
const NAV_REPEAT_FAST := 0.06
const NAV_FAST_AFTER := 1.2
const NAV_ON := 0.5
const NAV_OFF := 0.3
const NAV_AXIS_BIAS := 1.4
var _nav_hold := {}  # dev -> Haltezeit
var _nav_dir := {}   # dev -> Vector2i gehalten
var _nav_t := {}     # dev -> Restzeit bis Wiederholung
var _nav_out := {}   # dev -> Vector2i dieses Frames

func _nav_raw(dev: int) -> Vector2i:
	var v := Vector2.ZERO
	if dev == KEYBOARD:
		v.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		v.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	else:
		var was: Vector2i = _nav_dir.get(dev, Vector2i.ZERO)
		var thr := NAV_OFF if was != Vector2i.ZERO else NAV_ON
		for st in [[JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y], [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]]:
			var s2 := Vector2(_raw_axis(dev, st[0]), _raw_axis(dev, st[1]))
			if s2.length() > thr and s2.length() > v.length():
				v = s2
		if v != Vector2.ZERO and was != Vector2i.ZERO:
			# gehaltene Achse behalten, solange die andere nicht klar dominiert
			if was.x != 0 and absf(v.y) < absf(v.x) * NAV_AXIS_BIAS and absf(v.x) > NAV_OFF * 0.5:
				return Vector2i(int(signf(v.x)), 0)
			if was.y != 0 and absf(v.x) < absf(v.y) * NAV_AXIS_BIAS and absf(v.y) > NAV_OFF * 0.5:
				return Vector2i(0, int(signf(v.y)))
		var dp := Vector2(
			float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
		if dp != Vector2.ZERO:
			v = dp
	if v == Vector2.ZERO:
		return Vector2i.ZERO
	# dominante Achse, keine Diagonalen
	return Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))

## Stick-Achse drift-korrigiert, ohne swap_sticks/invert (Menüs).
func _raw_axis(dev: int, ax: int) -> float:
	var r: float = _rest.get("%d:%d" % [dev, ax], 0.0)
	return clampf(Input.get_joy_axis(dev, ax) - r, -1.0, 1.0)

func _nav_tick(d: float) -> void:
	_nav_out.clear()
	for dev in _devices():
		var r := _nav_raw(dev)
		var was: Vector2i = _nav_dir.get(dev, Vector2i.ZERO)
		if r == Vector2i.ZERO:
			_nav_dir.erase(dev)
			_nav_hold.erase(dev)
			continue
		if r != was:
			_nav_dir[dev] = r
			_nav_t[dev] = NAV_DELAY
			_nav_hold[dev] = 0.0
			_nav_out[dev] = r
		else:
			_nav_hold[dev] = float(_nav_hold.get(dev, 0.0)) + d
			_nav_t[dev] = float(_nav_t.get(dev, NAV_DELAY)) - d
			if _nav_t[dev] <= 0.0:
				_nav_t[dev] = NAV_REPEAT_FAST if _nav_hold[dev] >= NAV_FAST_AFTER else NAV_REPEAT
				_nav_out[dev] = r

func nav(pid: int = -1) -> Vector2i:
	if pid >= 0 and not solo:
		return _nav_out.get(device_of(pid), Vector2i.ZERO)
	for dev in _nav_out:
		return _nav_out[dev]
	return Vector2i.ZERO

# ---------- Rumble ----------
var _cfg_loading := false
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
