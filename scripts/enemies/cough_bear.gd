extends "res://scripts/enemies/enemy_base.gd"
## Hustenbaer: haelt Abstand, hustet Wolken in Richtung Spieler.
const Cloud := preload("res://scripts/enemies/cough_cloud.gd")
var cd := 2.0
var cough_anim := 0.0

func _init() -> void:
	max_hp = 5.0
	speed = 60.0
	radius = 20.0
	color = Color(0.55, 0.38, 0.22)
	score = 15

func think(delta: float) -> Vector2:
	var p := nearest_player()
	if p == null: return Vector2.ZERO
	cd -= delta
	cough_anim = maxf(cough_anim - delta, 0.0)
	var to := p.global_position - global_position
	var d := to.length()
	if cd <= 0 and d < 420:
		cough(to.normalized())
		cd = randf_range(1.8, 3.2)
	var dir := to.normalized()
	if d < 160: dir = -dir
	elif d < 240: dir = dir.orthogonal() * (1 if int(t) % 4 < 2 else -1)
	return dir * speed * (0.3 if cough_anim > 0 else 1.0)

func cough(dir: Vector2) -> void:
	cough_anim = 0.4
	knockback -= dir * 120.0
	sfx("hit")
	for i in 3:
		var c := Cloud.new()
		c.global_position = global_position + dir * radius
		c.vel = dir.rotated(randf_range(-0.35, 0.35)) * randf_range(140, 210)
		get_parent().add_child(c)

func _draw() -> void:
	var f := al("Fx")
	if f and f.has_method("draw_bear"):
		f.draw_bear(self, cough_anim / 0.4, _facing())
		return
	_draw_fallback()

func _draw_fallback() -> void:
	var c := body_color()
	var sq := 1.0 + (0.25 if cough_anim > 0 else 0.0)
	draw_circle(Vector2(-12, -16), 7, c.darkened(0.2))
	draw_circle(Vector2(12, -16), 7, c.darkened(0.2))
	draw_set_transform(Vector2.ZERO, 0, Vector2(sq, 1.0 / sq))
	draw_circle(Vector2.ZERO, radius, c)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(0, 6), 8, c.lightened(0.3))
	draw_circle(Vector2(-7, -4), 3, Color.BLACK)
	draw_circle(Vector2(7, -4), 3, Color.BLACK)
	if cough_anim > 0:
		draw_circle(Vector2(0, 8), 5, Color(0.3, 0.05, 0.05))

func _facing() -> Vector2:
	var p := nearest_player()
	return global_position.direction_to(p.global_position) if p else Vector2.RIGHT
