extends "res://scripts/enemies/enemy_base.gd"
## Spuck-Lama (ab Welle 4): Fernkaempfer. Haelt 9-13 m Abstand, legt den Kopf
## zurueck (0,5 s Ansage) und spuckt einen Batzen im Bogen auf die Stelle,
## an der der Spieler gleich sein wird. Platsch-Schaden + Pfuetze.
const Glob := preload("res://scripts/enemies/spit_glob.gd")
enum S { WALK, AIM, RECOVER }
var state := S.WALK
var timer := 2.0
var target_pos := Vector3.ZERO
var strafe := 1.0
var neck: Node3D
var head: Node3D

func _init() -> void:
	max_hp = 6.0
	speed = 3.0
	radius = 0.8
	color = Color(0.95, 0.88, 0.72)
	contact_damage = 0.5
	score = 25

func build_visual() -> void:
	var f := al("Fx")
	if f and f.has_method("build_llama"):
		if use_model("build_llama"): return
	var wool := color
	part(sphere(0.75), Vector3(0, 1.2, 0.15), wool, Vector3(0.9, 0.8, 1.4))
	for x in [-0.35, 0.35]:
		for z in [-0.45, 0.65]:
			part(CylinderMesh.new(), Vector3(x, 0.45, z), wool.darkened(0.25), Vector3(0.18, 0.45, 0.18))
	neck = Node3D.new()
	neck.position = Vector3(0, 1.6, -0.5)
	visual.add_child(neck)
	part(CylinderMesh.new(), Vector3(0, 0.55, 0), wool, Vector3(0.3, 0.6, 0.3), neck)
	head = Node3D.new()
	head.position = Vector3(0, 1.15, -0.1)
	neck.add_child(head)
	part(sphere(0.3), Vector3.ZERO, wool.lightened(0.05), Vector3(0.9, 0.9, 1.3), head)
	part(sphere(0.12), Vector3(0, -0.08, -0.38), Color(0.4, 0.3, 0.25), Vector3.ONE, head)
	part(sphere(0.07), Vector3(-0.16, 0.1, -0.22), Color.BLACK, Vector3.ONE, head)
	part(sphere(0.07), Vector3(0.16, 0.1, -0.22), Color.BLACK, Vector3.ONE, head)
	part(sphere(0.08), Vector3(-0.14, 0.32, 0.05), wool.darkened(0.2), Vector3(0.6, 1.8, 0.6), head)
	part(sphere(0.08), Vector3(0.14, 0.32, 0.05), wool.darkened(0.2), Vector3(0.6, 1.8, 0.6), head)

func think(delta: float) -> Vector3:
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	timer -= delta
	var to := to_player(p)
	var d := to.length()
	match state:
		S.WALK:
			if timer <= 0.0 and d < 16.0:
				state = S.AIM
				timer = 0.5
				var lead: Vector3 = Vector3.ZERO
				if p is CharacterBody3D: lead = flat(p.velocity) * 0.6
				target_pos = flat(p.global_position) + lead
				flash = 0.1
				return Vector3.ZERO
			var dir := to.normalized()
			if d < 9.0: dir = -dir
			elif d < 13.0:
				if randf() < delta * 0.4: strafe = -strafe
				dir = dir.cross(Vector3.UP) * strafe
			return dir * speed
		S.AIM:
			if timer <= 0.0:
				_spit()
				state = S.RECOVER
				timer = 0.6
			return Vector3.ZERO
		S.RECOVER:
			if timer <= 0.0:
				state = S.WALK
				timer = randf_range(1.8, 3.0)
			return to.normalized() * -speed * 0.3
	return Vector3.ZERO

func _spit() -> void:
	# Elite-Lama (ab W7 als Elite): Faecher aus 3 Batzen
	var targets := [target_pos]
	if has_meta("elite"):
		var side := flat(target_pos - global_position).normalized().cross(Vector3.UP) * 2.5
		targets += [target_pos + side, target_pos - side]
	for tp in targets:
		var g := Glob.new()
		g.from = global_position + Vector3.UP * 2.6
		g.to = tp
		g.flight = clampf(flat(tp - global_position).length() / 14.0, 0.6, 1.1)
		g.damage = 1.0 * contact_damage / 0.5
		get_parent().add_child(g)
	sfx("llama_spit")

func animate(_delta: float) -> void:
	var back := 0.0
	if state == S.AIM: back = 1.0 - clampf(timer / 0.5, 0.0, 1.0)
	elif state == S.RECOVER: back = -clampf(timer / 0.6, 0.0, 1.0)
	if neck == null:
		fx_anim("animate_llama", [back])
		return
	neck.rotation.x = lerpf(neck.rotation.x, back * 0.6, 0.3)
