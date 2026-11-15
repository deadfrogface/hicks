extends "res://scripts/enemies/enemy_base.gd"
## Poltergeist (Modell spook()): schwebt heran, blinzelt (Warnung), dann BUUH-Rammstoss.
enum S { FLOAT, WINDUP, DASH, RECOVER }
var state := S.FLOAT
var timer := 1.5
var dash_dir := Vector3.FORWARD
var eyes: Array[MeshInstance3D] = []
var nose: MeshInstance3D

func _init() -> void:
	max_hp = 3.0
	speed = 3.4
	radius = 0.6
	color = Color(0.88, 0.92, 1.0, 0.85)
	score = 12
	hover = 1.1

func _ready() -> void:
	super()
	collision_mask = 0

func build_visual() -> void:
	if use_model("build_ghost"): return
	part(sphere(radius), Vector3(0, radius, 0), color)
	var cone := CylinderMesh.new()
	cone.top_radius = radius
	cone.bottom_radius = radius * 0.2
	cone.height = 0.8
	part(cone, Vector3(0, 0.15, 0), color)
	eyes.append(part(sphere(0.1), Vector3(-0.22, radius + 0.15, radius * 0.85), Color.BLACK))
	eyes.append(part(sphere(0.1), Vector3(0.22, radius + 0.15, radius * 0.85), Color.BLACK))
	nose = part(sphere(0.1), Vector3(0, radius - 0.05, radius * 0.95), Color(1, 0.6, 0.7))

func think(delta: float) -> Vector3:
	var p := nearest_player()
	timer -= delta
	match state:
		S.FLOAT:
			if p == null: return Vector3.ZERO
			var to := to_player(p)
			if timer <= 0 and to.length() < 11.0:
				state = S.WINDUP
				timer = 0.7
				dash_dir = to.normalized()
			return to.normalized() * speed
		S.WINDUP:
			if p: dash_dir = dash_dir.lerp(to_player(p).normalized(), 0.1).normalized()
			if timer <= 0:
				state = S.DASH
				timer = 0.35
				sfx("burp")
				fx_burst(Color(0.9, 0.95, 1.0), 8)
				contact_damage = 2.0
			return -dash_dir * 0.6
		S.DASH:
			if timer <= 0:
				state = S.RECOVER
				timer = 0.9
				contact_damage = 1.0
			return dash_dir * 18.0
		S.RECOVER:
			if timer <= 0:
				state = S.FLOAT
				timer = randf_range(1.2, 2.4)
			return Vector3.ZERO
	return Vector3.ZERO

func animate(_delta: float) -> void:
	if model:
		fx_anim("animate_ghost", [(1.0 - timer / 0.7) if state == S.WINDUP else 0.0, state == S.DASH])
		if state == S.DASH or state == S.WINDUP: visual.rotation.y = face_angle(dash_dir)
		return
	var blink := state == S.WINDUP and int(t * 14) % 2 == 0
	for e in eyes: e.scale = Vector3(1.3, 0.15 if blink else 1.0, 1.0)
	nose.scale = Vector3.ONE * (2.0 + sin(t * 30.0) * 0.3 if state == S.WINDUP else 1.0)
	visual.scale = Vector3(0.8, 1.3, 0.8) if state == S.DASH else Vector3.ONE
	if state == S.DASH or state == S.WINDUP:
		visual.rotation.y = face_angle(dash_dir)
