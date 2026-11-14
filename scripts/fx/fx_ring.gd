class_name FxRing
extends Node2D
## Schockwellen-Ring

var radius := 100.0
var life := 0.4
var _t := 0.0
var _color := Color.WHITE

func setup(pos: Vector2, color: Color, r: float) -> void:
	position = pos
	_color = color
	radius = r
	z_index = 49

func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var k := clampf(_t / life, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var c := _color
	c.a = 1.0 - k
	if k < 0.2:
		draw_circle(Vector2.ZERO, radius * e * 0.8, Color(1, 1, 1, (0.2 - k) * 4.0))
	draw_arc(Vector2.ZERO, radius * e, 0.0, TAU, 48, c, maxf(12.0 * (1.0 - k), 1.0))
