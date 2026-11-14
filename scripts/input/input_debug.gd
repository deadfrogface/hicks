extends CanvasLayer
## Controller-Testanzeige: F1 (oder Share/Create am Controller) ein/aus.
## Zeigt alle Geräte, Sticks, Trigger, Tasten und Spieler-Zuordnung. Wird von Inputs automatisch angehängt.

var label: Label
var _share_t := {}
var _share_prev := {}

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.position = Vector2(12, 12)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	visible = false

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F1:
		visible = not visible

func _process(_d: float) -> void:
	for dev in Input.get_connected_joypads():
		var s := Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK)
		var held: float = _share_t.get(dev, 0.0)
		if s:
			_share_t[dev] = held + _d
		elif _share_prev.get(dev, false):
			# kurz tippen = Anzeige an/aus (lang halten = Spiel verlassen, siehe Inputs)
			if held < 0.5:
				visible = not visible
				if visible:
					Input.start_joy_vibration(dev, 0.5, 0.5, 0.3)
			_share_t[dev] = 0.0
		_share_prev[dev] = s
	if not visible:
		return
	var t := "CONTROLLER-TEST (F1 / Share)\n"
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		t += "Kein Controller erkannt.\n"
	for dev in pads:
		var pid: int = Inputs.pid_of(dev)
		t += "\n[%d] %s  -> %s\n" % [dev, Input.get_joy_name(dev), ("Spieler %d" % (pid + 1)) if pid >= 0 else "frei (X = beitreten)"]
		t += "  L (%.2f, %.2f)  R (%.2f, %.2f)  L2 %.2f  R2 %.2f\n" % [
			Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y),
			Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y),
			Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT)]
		var b := []
		for i in 21:
			if Input.is_joy_button_pressed(dev, i):
				b.append(str(i))
		t += "  Tasten: %s\n" % ", ".join(b)
	for pid in Inputs.joined_pids():
		var acts := []
		for a in Inputs.ACTIONS:
			if Inputs.held(pid, a):
				acts.append(a)
		t += "\nSpieler %d (%s): move %s aim %s %s" % [pid + 1, "Tastatur" if Inputs.is_keyboard(pid) else "Pad", Inputs.get_move(pid).snapped(Vector2(0.01, 0.01)), Inputs.get_aim(pid).snapped(Vector2(0.01, 0.01)), " ".join(acts)]
	label.text = t
