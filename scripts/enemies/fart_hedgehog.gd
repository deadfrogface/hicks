extends "res://scripts/enemies/enemy_base.gd"
## Pups-Igel: rollt sich zur Kugel, prallt wie ein Flipper an den Banden ab
## und laesst eine Spur aus braunen Pupswolken liegen. Ab und zu bleibt er stehen und schnauft.
const Cloud := preload("res://scripts/enemies/cough_cloud.gd")
var dir := Vector3.FORWARD
var rolling := true
var timer := 3.0
var trail_cd := 0.0
var ball: Node3D

func _init() -> void:
	max_hp = 4.0
	speed = 7.5
	radius = 0.6
	color = Color(0.45, 0.32, 0.25)
	score = 18
	contact_damage = 1.0

func build_visual() -> void:
	if use_model("build_hedgehog"): return
	ball = Node3D.new()
	ball.position.y = radius
	visual.add_child(ball)
	part(sphere(radius), Vector3.ZERO, color, Vector3.ONE, ball)
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.12
	spike.height = 0.45
	for i in 14:
		var d := Vector3.UP.rotated(Vector3.RIGHT, randf() * PI).rotated(Vector3.UP, randf() * TAU)
		if d.z > 0.6: continue  # Gesicht frei lassen
		var sp := part(spike, d * radius, color.darkened(0.4), Vector3.ONE, ball)
		sp.look_at_from_position(d * radius, d * radius * 2.0, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
		sp.rotate_object_local(Vector3.RIGHT, -PI / 2)
	part(sphere(0.18), Vector3(0, -0.05, radius * 0.95), Color(0.95, 0.75, 0.6), Vector3.ONE, ball)
	part(sphere(0.07), Vector3(-0.18, 0.15, radius * 0.88), Color.BLACK, Vector3.ONE, ball)
	part(sphere(0.07), Vector3(0.18, 0.15, radius * 0.88), Color.BLACK, Vector3.ONE, ball)

func _ready() -> void:
	super()
	dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)

func think(delta: float) -> Vector3:
	timer -= delta
	trail_cd -= delta
	if rolling:
		var a := arena.grow(-radius - 0.3)
		if global_position.x <= a.position.x or global_position.x >= a.end.x: dir.x = -dir.x
		if global_position.z <= a.position.y or global_position.z >= a.end.y: dir.z = -dir.z
		if get_slide_collision_count() > 0:
			var n := get_slide_collision(0).get_normal()
			n.y = 0
			if n.length() > 0.1: dir = dir.bounce(n.normalized())
		if trail_cd <= 0:
			trail_cd = 0.35
			_fart()
		if timer <= 0:
			rolling = false
			timer = 1.2
		return dir * speed
	if timer <= 0:
		rolling = true
		timer = randf_range(2.5, 4.0)
		var p := nearest_player()
		if p: dir = to_player(p).normalized().rotated(Vector3.UP, randf_range(-0.4, 0.4))
		sfx("igel_roll")
	return Vector3.ZERO

func _fart() -> void:
	if randf() < 0.35: sfx("igel_fart")
	var c := Cloud.new()
	c.use_art = false
	c.tint = Color(0.55, 0.45, 0.2)
	c.life = 4.0
	c.r = 0.3
	c.max_r = 1.0
	c.damage = 0.5
	c.vel = Vector3.ZERO
	get_parent().add_child(c)
	c.global_position = global_position + Vector3.UP * 0.3 - dir * radius

func animate(delta: float) -> void:
	if model:
		fx_anim("animate_hedgehog", [rolling])
		return
	if rolling:
		ball.rotate_object_local(Vector3.RIGHT, speed / radius * delta)
	else:
		ball.rotation.x = lerp_angle(ball.rotation.x, 0.0, 8.0 * delta)
		ball.scale = Vector3.ONE * (1.0 + sin(t * 20.0) * 0.06)
	if rolling: visual.rotation.y = face_angle(dir)
