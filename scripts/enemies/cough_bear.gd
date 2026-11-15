extends "res://scripts/enemies/enemy_base.gd"
## Kotz-Zombie (Modell zombie(1)): haelt Abstand, kotzt Wolken in Richtung Spieler.
const Cloud := preload("res://scripts/enemies/cough_cloud.gd")
var cd := 2.0
var cough_anim := 0.0
var body: MeshInstance3D

func _init() -> void:
	max_hp = 5.0
	speed = 2.4
	radius = 0.9
	color = Color(0.55, 0.75, 0.35)
	score = 15

func build_visual() -> void:
	if use_model("build_bear"): return
	body = part(sphere(radius), Vector3(0, radius, 0), color)
	var head := part(sphere(0.55), Vector3(0, radius * 2.0 + 0.2, 0.15), color.lightened(0.05))
	part(sphere(0.2), Vector3(-0.4, 0.45, 0), color.darkened(0.2), Vector3.ONE, head)
	part(sphere(0.2), Vector3(0.4, 0.45, 0), color.darkened(0.2), Vector3.ONE, head)
	part(sphere(0.25), Vector3(0, -0.1, 0.45), color.lightened(0.35), Vector3(1, 0.8, 1), head)
	part(sphere(0.08), Vector3(-0.2, 0.15, 0.5), Color.BLACK, Vector3.ONE, head)
	part(sphere(0.08), Vector3(0.2, 0.15, 0.5), Color.BLACK, Vector3.ONE, head)

func think(delta: float) -> Vector3:
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	cd -= delta
	cough_anim = maxf(cough_anim - delta, 0.0)
	var to := to_player(p)
	var d := to.length()
	var dir := to.normalized()
	if cd <= 0 and d < 14.0:
		cough(dir)
		cd = randf_range(1.8, 3.2)
	if d < 5.0: dir = -dir
	elif d < 8.0: dir = dir.cross(Vector3.UP) * (1.0 if int(t) % 4 < 2 else -1.0)
	return dir * speed * (0.3 if cough_anim > 0 else 1.0)

func cough(dir: Vector3) -> void:
	cough_anim = 0.4
	knockback -= dir * 4.0
	sfx("hit")
	for i in 3:
		var c := Cloud.new()
		c.vel = dir.rotated(Vector3.UP, randf_range(-0.35, 0.35)) * randf_range(4.5, 7.0)
		get_parent().add_child(c)
		c.global_position = global_position + dir * radius + Vector3.UP * 1.4

func animate(_delta: float) -> void:
	if model:
		fx_anim("animate_bear", [cough_anim / 0.4])
		return
	var s := 1.0 + (0.25 if cough_anim > 0 else 0.0) + sin(t * 6.0) * 0.03
	body.scale = Vector3(s, 1.0 / s, s)
