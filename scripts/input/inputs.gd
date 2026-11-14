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
##   rumble(pid, weak, strong, dur)
##   Actions: chili (R2/R1 | E), water (L2/L1 | Q), dash (O | Shift/Leertaste), confirm (X | Enter), pause (Options | Esc)
##   Join: X/Enter auf freiem Gerät -> Signal player_joined(pid). join_enabled steuert das.
##   is_joined(pid), joined_pids(), device_of(pid) (-1 = Tastatur), reset_players(), leave(pid)

signal player_joined(pid: int)
signal player_left(pid: int)
signal device_lost(pid: int)
signal device_returned(pid: int)

const MAX_PLAYERS := 4
const KEYBOARD := -1
const DEADZONE := 0.2
const AIM_DEADZONE := 0.35
const TRIGGER_ON := 0.55
const TRIGGER_OFF := 0.35
const AIM_ASSIST_ANGLE := 0.30   # rad, Kegel für Ziel-Hilfe (nur Pad)
const AIM_ASSIST_RANGE := 18.0   # Meter
const HEARTBEAT_FROM := 0.7      # Hitze-Anteil, ab dem das Pad pocht
var aim_assist := true
var heat_heartbeat := true
var _beat_t := [0.0, 0.0, 0.0, 0.0]
const ACTIONS := ["chili", "water", "dash", "confirm", "pause"]

var join_enabled := true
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
	_autojoin_env.call_deferred()
	var dbg = load("res://scripts/input/input_debug.gd")
	if dbg:
		add_child.call_deferred(dbg.new())

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.relative.length() > 2.0:
		_mouse_active = true
		if solo and slots[0] != null:
			slots[0] = KEYBOARD
	elif e is InputEventKey and e.pressed and e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		_mouse_active = false

func _process(d: float) -> void:
	_poll(0)
	_lost_input_check()
	if heat_heartbeat:
		_heartbeat(d)

func _heartbeat(d: float) -> void:
	for n in get_tree().get_nodes_in_group("players"):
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
		now[dev] = st
	_cur[i] = now
	if i == 0 and solo and slots[0] != null:
		_solo_switch(now)
	if i == 0 and join_enabled:
		for dev in now.keys():
			if _edge(i, dev, "confirm") and pid_of(dev) == -1:
				_join(dev)

func _solo_switch(now: Dictionary) -> void:
	for dev in now.keys():
		if dev == slots[0]:
			continue
		var active := false
		for a in ACTIONS:
			if now[dev][a]:
				active = true
		if dev == KEYBOARD:
			for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
				if Input.is_physical_key_pressed(k):
					active = true
		elif _stick(dev, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, 0.5) != Vector2.ZERO or _stick(dev, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, 0.5) != Vector2.ZERO:
			active = true
		if active:
			slots[0] = dev
			if dev != KEYBOARD:
				_mouse_active = false
			return

func _edge(i: int, dev: int, a: String) -> bool:
	var c: bool = _cur[i].get(dev, {}).get(a, false)
	var p: bool = _prev[i].get(dev, {}).get(a, false)
	return c and not p

func _trigger(dev: int, axis: int) -> bool:
	var k := "%d:%d" % [dev, axis]
	var v := Input.get_joy_axis(dev, axis)
	var on: bool = _trig_state.get(k, false)
	on = v > TRIGGER_OFF if on else v > TRIGGER_ON
	_trig_state[k] = on
	return on

func _raw(dev: int, a: String) -> bool:
	if dev == KEYBOARD:
		match a:
			"chili": return Input.is_physical_key_pressed(KEY_E) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			"water": return Input.is_physical_key_pressed(KEY_Q)
			"dash": return Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_SPACE)
			"confirm": return Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER)
			"pause": return Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_physical_key_pressed(KEY_P)
		return false
	match a:
		"chili": return _trigger(dev, JOY_AXIS_TRIGGER_RIGHT) or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER)
		"water": return _trigger(dev, JOY_AXIS_TRIGGER_LEFT) or Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER)
		"dash": return Input.is_joy_button_pressed(dev, JOY_BUTTON_B)      # Kreis
		"confirm": return Input.is_joy_button_pressed(dev, JOY_BUTTON_A)   # Kreuz
		"pause": return Input.is_joy_button_pressed(dev, JOY_BUTTON_START) # Options
	return false

# ---------- Spieler/Slots ----------
func _join(dev: int) -> int:
	if solo and slots[0] != null:
		return 0
	# Controller neu verbunden (evtl. neue ID): verlorenen Slot übernehmen
	for pid in MAX_PLAYERS:
		if slots[pid] != null and not connected[pid] and dev != KEYBOARD:
			slots[pid] = dev
			connected[pid] = true
			device_returned.emit(pid)
			rumble(pid, 0.4, 0.6, 0.25)
			_update_lost_pause()
			return pid
	for pid in MAX_PLAYERS:
		if slots[pid] == null:
			slots[pid] = dev
			connected[pid] = true
			_last_aim[pid] = Vector2.RIGHT
			player_joined.emit(pid)
			rumble(pid, 0.4, 0.6, 0.25)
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
		slots[pid] = null
		player_left.emit(pid)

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
	var pid := pid_of(dev)
	if pid == -1:
		return
	connected[pid] = is_conn
	if is_conn:
		device_returned.emit(pid)
	else:
		device_lost.emit(pid)
	_update_lost_pause()

# ---------- Controller verloren: Spiel pausieren ----------
var pause_on_lost := true
var _lost_paused := false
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
			get_tree().paused = false
		if _lost_layer:
			_lost_layer.queue_free()
			_lost_layer = null
		return
	if not _lost_paused:
		_lost_paused = true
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
	(_lost_layer.get_node("Msg") as Label).text = "*hicks* Controller weg: %s\nWieder anstecken und ✕ drücken\n(Enter = ohne weiterspielen)" % ", ".join(names)

func _lost_input_check() -> void:
	if _lost_paused and Input.is_physical_key_pressed(KEY_ENTER):
		for pid in lost_pids():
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

func _stick(dev: int, ax: int, ay: int, dz: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(dev, ax), Input.get_joy_axis(dev, ay))
	var l := v.length()
	if l < dz:
		return Vector2.ZERO
	return v / l * clampf((l - dz) / (1.0 - dz), 0.0, 1.0)

func get_move(pid: int) -> Vector2:
	if not is_joined(pid):
		return Vector2.ZERO
	var dev: int = slots[pid]
	var v := Vector2.ZERO
	if dev == KEYBOARD:
		v.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		v.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		return v.normalized()
	v = _stick(dev, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, DEADZONE)
	var dp := Vector2(
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
	if dp != Vector2.ZERO:
		v = dp.normalized()
	return v.limit_length(1.0)

func get_aim(pid: int) -> Vector2:
	if not is_joined(pid):
		return Vector2.RIGHT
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
		a = _stick(dev, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, AIM_DEADZONE)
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
	if is_keyboard(pid) and _mouse_active:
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
	if aim_assist and not is_keyboard(pid):
		r = _assist(pid, r)
	return r

func _assist(pid: int, dir: Vector3) -> Vector3:
	var n = _player_node(pid)
	if not (n is Node3D):
		return dir
	var best := dir
	var best_ang := AIM_ASSIST_ANGLE
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var to: Vector3 = e.global_position - n.global_position
		to.y = 0.0
		var dist := to.length()
		if dist < 0.01 or dist > AIM_ASSIST_RANGE:
			continue
		var ang := dir.angle_to(to)
		if ang < best_ang:
			best_ang = ang
			best = to / dist
	# sanft: halb zur Zielrichtung ziehen
	return dir.slerp(best, 0.6).normalized() if best != dir else dir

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

func _player_node(pid: int):
	for n in get_tree().get_nodes_in_group("players"):
		if n.get("pid") == pid:
			return n
	return null

func _player_pos(pid: int):
	for n in get_tree().get_nodes_in_group("players"):
		if n is Node2D and n.get("pid") == pid:
			return n.global_position
	return null

# ---------- Tastennamen fürs HUD ----------
const GLYPH_PAD := {"chili": "R2", "water": "L2", "dash": "○", "confirm": "✕", "pause": "OPTIONS", "move": "L-Stick", "aim": "R-Stick"}
const GLYPH_KEY := {"chili": "E", "water": "Q", "dash": "Shift", "confirm": "Enter", "pause": "Esc", "move": "WASD", "aim": "Maus/Pfeile"}
## Tastenname für Hinweise. pid < 0 oder nicht beigetreten: Pad, wenn einer steckt.
func glyph(pid: int, action: String) -> String:
	var kb := is_keyboard(pid) if is_joined(pid) else Input.get_connected_joypads().is_empty()
	return (GLYPH_KEY if kb else GLYPH_PAD).get(action, action)

# ---------- Rumble ----------
func rumble(pid: int, weak: float, strong: float, dur: float) -> void:
	if not is_joined(pid):
		return
	var dev: int = slots[pid]
	if dev == KEYBOARD:
		return
	Input.start_joy_vibration(dev, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), maxf(dur, 0.0))

func rumble_all(weak: float, strong: float, dur: float) -> void:
	for pid in joined_pids():
		rumble(pid, weak, strong, dur)
