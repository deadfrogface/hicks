class_name FxBurst
extends Node2D
## Leichtgewichtiges Partikel-System per _draw (laeuft auch headless).

var _p: Array = []  # [pos, vel, life, max_life, size]
var _color := Color.WHITE
var _smoke := false

func setup(pos: Vector2, color: Color, n: int, power: float = 1.0, smoke: bool = false) -> void:
	position = pos
	_color = color
	_smoke = smoke
	z_index = 50
	for i in maxi(n, 1):
		var ang := randf() * TAU
		var spd := randf_range(80.0, 320.0) * power * (0.4 if smoke else 1.0)
		var life := randf_range(0.3, 0.7) * (2.0 if smoke else 1.0)
		_p.append([Vector2.ZERO, Vector2(cos(ang), sin(ang)) * spd, life, life, randf_range(2.0, 5.0) * (2.5 if smoke else 1.0) * sqrt(power)])

func _process(delta: float) -> void:
	var alive := false
	for q in _p:
		if q[2] <= 0.0:
			continue
		alive = true
		q[2] -= delta
		q[0] += q[1] * delta
		q[1] *= pow(0.02 if not _smoke else 0.2, delta)
		if _smoke:
			q[0] = q[0] + Vector2(0, -30.0 * delta)
	if not alive:
		queue_free()
	queue_redraw()

func _draw() -> void:
	for q in _p:
		if q[2] <= 0.0:
			continue
		var k: float = q[2] / q[3]
		var c := _color
		c.a *= k
		if _smoke:
			draw_circle(q[0], q[4] * (2.0 - k), c)
		else:
			draw_line(q[0], q[0] - q[1] * 0.03, c, q[4] * k + 1.0)
			draw_circle(q[0], q[4] * k, c.lightened(0.3))
