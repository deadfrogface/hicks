extends Control
## Pause: Options/Esc toggelt. Auswahl WEITER / TITEL mit Stick/Steuerkreuz, X bestätigt.

const TITLE_SCENE := "res://scenes/ui/title.tscn"
var t := 0.0
var sel := 0
var latch := {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _process(delta: float) -> void:
	t += delta
	var over := get_parent().get_node_or_null("GameOver")
	if over and over.visible:
		return
	if UiUtil.any_pressed("pause"):
		_toggle(not visible)
		return
	if not visible:
		return
	_nav()
	if UiUtil.any_pressed("confirm"):
		if sel == 0:
			_toggle(false)
		else:
			get_tree().paused = false
			var s := UiUtil.autoload("Sfx")
			if s and s.has_method("music"): s.music(false)
			get_tree().change_scene_to_file(TITLE_SCENE)
	queue_redraw()

func _toggle(on: bool) -> void:
	visible = on
	sel = 0
	get_tree().paused = on
	UiUtil.sfx("burp" if on else "hicks")

func _nav() -> void:
	var d := 0
	if Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("ui_left"): d = -1
	if Input.is_action_just_pressed("ui_down") or Input.is_action_just_pressed("ui_right"): d = 1
	for dev in Input.get_connected_joypads():
		var y := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		var on := absf(y) > 0.6
		if on and not latch.get(dev, false):
			d = 1 if y > 0 else -1
		latch[dev] = on
	if d != 0:
		sel = clampi(sel + d, 0, 1)

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.6))
	var c := Vector2(sz.x / 2, sz.y * 0.32)
	var s := 1.0 + 0.05 * sin(t * 4)
	draw_rect(Rect2(c + Vector2(-40, -50) * s, Vector2(28, 100) * s), Color.WHITE)
	draw_rect(Rect2(c + Vector2(12, -50) * s, Vector2(28, 100) * s), Color.WHITE)
	var items := ["WEITER", "TITEL"]
	for i in 2:
		var p := Vector2(sz.x / 2, sz.y * 0.58 + i * 70)
		var on := i == sel
		var w := font.get_string_size(items[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		if on:
			draw_rect(Rect2(p - Vector2(w / 2 + 24, 34), Vector2(w + 48, 50)), Color(1, 1, 1, 0.15))
			draw_rect(Rect2(p - Vector2(w / 2 + 24, 34), Vector2(w + 48, 50)), Color.WHITE, false, 3.0)
		draw_string(font, p - Vector2(w / 2, 0), items[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1, 1.0 if on else 0.5))
