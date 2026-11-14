extends "res://scripts/enemies/enemy_base.gd"
## Niesgespenst: schwebt heran, blinzelt (Warnung), dann HATSCHI-Rammstoss.
enum S { FLOAT, WINDUP, DASH, RECOVER }
var state := S.FLOAT
var timer := 1.5
var dash_dir := Vector2.ZERO

func _init() -> void:
	max_hp = 3.0
	speed = 95.0
	radius = 16.0
	contact_damage = 1.0
	color = Color(0.85, 0.9, 1.0)
	score = 12

func _ready() -> void:
	super()
	collision_mask = 0  # Gespenster fliegen durch alles

func think(delta: float) -> Vector2:
	var p := nearest_player()
	timer -= delta
	match state:
		S.FLOAT:
			if p == null: return Vector2.ZERO
			var to := p.global_position - global_position
			if timer <= 0 and to.length() < 320:
				state = S.WINDUP
				timer = 0.7
				dash_dir = to.normalized()
			return to.normalized() * speed + Vector2(0, sin(t * 4.0) * 30.0)
		S.WINDUP:
			if p: dash_dir = dash_dir.lerp(global_position.direction_to(p.global_position), 0.1).normalized()
			if timer <= 0:
				state = S.DASH
				timer = 0.35
				sfx("burp")
				fx_burst(Color(0.9, 0.95, 1.0), 8)
				contact_damage = 2.0
			return -dash_dir * 20.0
		S.DASH:
			if timer <= 0:
				state = S.RECOVER
				timer = 0.9
				contact_damage = 1.0
			return dash_dir * 620.0
		S.RECOVER:
			if timer <= 0:
				state = S.FLOAT
				timer = randf_range(1.2, 2.4)
			return Vector2.ZERO
	return Vector2.ZERO

func _draw() -> void:
	var f := al("Fx")
	if f and f.has_method("draw_ghost"):
		f.draw_ghost(self, (1.0 - timer / 0.7) if state == S.WINDUP else 0.0, state == S.DASH, dash_dir if dash_dir != Vector2.ZERO else Vector2.RIGHT)
		return
	_draw_fallback()

func _draw_fallback() -> void:
	var c := body_color()
	c.a = 0.85
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + i * PI / 12.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	for i in 7:
		var x := radius - i * radius * 2.0 / 6.0
		pts.append(Vector2(x, radius + (6.0 if i % 2 == 0 else 0.0) + sin(t * 8 + i) * 2))
	draw_colored_polygon(pts, c)
	var blink := state == S.WINDUP and int(t * 14) % 2 == 0
	if blink:
		draw_line(Vector2(-9, -3), Vector2(-3, -3), Color.BLACK, 2)
		draw_line(Vector2(3, -3), Vector2(9, -3), Color.BLACK, 2)
	else:
		draw_circle(Vector2(-6, -3), 3.5, Color.BLACK)
		draw_circle(Vector2(6, -3), 3.5, Color.BLACK)
	var nose := Color(1, 0.5, 0.6) if state == S.WINDUP else Color(1, 0.75, 0.8)
	draw_circle(Vector2(0, 3), 3.0 + (2.0 if state == S.WINDUP else 0.0), nose)
	if state == S.DASH:
		draw_line(Vector2.ZERO, -dash_dir * 40, Color(1, 1, 1, 0.5), 6)
