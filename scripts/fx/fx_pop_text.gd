class_name FxPopText
extends Node2D
## Comic-Wort, das hochploppt und verschwindet

var _text := ""
var _color := Color.WHITE
var _t := 0.0
const LIFE := 0.7

func setup(pos: Vector2, text: String, color: Color) -> void:
	position = pos + Vector2(randf_range(-8, 8), -30)
	rotation = randf_range(-0.25, 0.25)
	_text = text
	_color = color
	z_index = 60

func _process(delta: float) -> void:
	_t += delta
	position.y -= 40.0 * delta
	if _t >= LIFE:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var k := _t / LIFE
	var s := 1.0 + 0.6 * maxf(0.0, 1.0 - k * 6.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	var font := ThemeDB.fallback_font
	var fs := 22
	var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var c := _color
	c.a = 1.0 - maxf(0.0, k - 0.6) / 0.4
	var o := Color(0.06, 0.03, 0.08, c.a)
	draw_string_outline(font, Vector2(-w / 2, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, o)
	draw_string(font, Vector2(-w / 2, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
