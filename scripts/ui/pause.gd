extends Control
## Pause: Options/Start/Esc toggelt. X = weiter.

var t := 0.0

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
	if UiUtil.any_pressed("pause") or (visible and UiUtil.any_pressed("confirm")):
		visible = not visible
		get_tree().paused = visible
	if visible:
		queue_redraw()

func _draw() -> void:
	var sz := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.6))
	var c := sz / 2
	var s := 1.0 + 0.05 * sin(t * 4)
	draw_rect(Rect2(c + Vector2(-50, -60) * s, Vector2(35, 120) * s), Color.WHITE)
	draw_rect(Rect2(c + Vector2(15, -60) * s, Vector2(35, 120) * s), Color.WHITE)
