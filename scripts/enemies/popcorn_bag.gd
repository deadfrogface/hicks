extends "res://scripts/enemies/enemy_base.gd"
## Popcorn-Tuete (Nachtmarkt-Standard): watschelt heran. Unter 3,5 m: 0,9 s Ruetteln (Ansage),
## dann POPP! - 6 Koerner sternfoermig (Lucke zum Ausweichen), danach 3,5-4,5 s nachladen.
## Tod: platzt mit 8 Koernern -> lieber aus der Distanz erledigen.
## Hooks: Fx.build_popcorn_tuete(), Fx.animate_popcorn_tuete(model, 0 walk|1 tell|2 pop, fill 0..1),
##        Fx.build_popcorn_korn()
## Sfx: pc_spawn, pc_tell, pc_pop, pc_hit, pc_die
const KERNEL := preload("res://scripts/enemies/popcorn_kernel.gd")
const COL := Color(1.0, 0.95, 0.75)
enum S { WALK, TELL, RELOAD }
var state := S.WALK
var timer := 0.0
var pop_anim := 0.0
var body: Node3D

func _init() -> void:
	max_hp = 4.0
	speed = 2.9
	radius = 0.6
	color = Color(0.95, 0.25, 0.25)
	contact_damage = 0.7
	score = 12

func _ready() -> void:
	super()
	sfx("pc_spawn")

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_popcorn_tuete"):
		model.reparent(body)
		return
	var bag := CylinderMesh.new(); bag.top_radius = 0.5; bag.bottom_radius = 0.38; bag.height = 1.0
	part(bag, Vector3(0, 0.55, 0), color, Vector3.ONE, body)
	for i in 6:
		part(sphere(0.16), Vector3(cos(i * 1.05) * 0.28, 1.12 + (i % 2) * 0.08, sin(i * 1.05) * 0.28), COL, Vector3.ONE, body)
	for x in [-0.15, 0.15]:
		part(sphere(0.07), Vector3(x, 0.7, -0.42), Color.BLACK, Vector3.ONE, body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead and hit_once(): sfx("pc_hit")

func think(delta: float) -> Vector3:
	timer -= delta
	var p := nearest_player()
	match state:
		S.TELL:
			if not model and body: body.rotation.z = sin(t * 40.0) * 0.12
			if fmod(timer, 0.15) < delta: flash = 0.05
			if timer <= 0.0:
				_pop(6, 0.55)
				state = S.RELOAD
				timer = randf_range(3.5, 4.5)
			return Vector3.ZERO
		S.RELOAD:
			if timer <= 0.0: state = S.WALK
			if p == null: return Vector3.ZERO
			return to_player(p).normalized() * speed * 0.6
	if p == null: return Vector3.ZERO
	var to := to_player(p)
	if to.length() < 3.5:
		state = S.TELL
		timer = 0.9
		sfx("pc_tell")
		return Vector3.ZERO
	return to.normalized() * speed

func _pop(n: int, dmg: float) -> void:
	if not is_inside_tree(): return
	pop_anim = 0.3
	sfx("pc_pop")
	fx_burst(COL, 12)
	var base := randf() * TAU
	for i in n:
		var k: Node3D = KERNEL.new()
		var a := base + TAU * i / n
		k.dir = Vector3(cos(a), 0, sin(a))
		k.damage = dmg
		k.position = global_position + Vector3.UP * 0.9 + k.dir * 0.5
		get_parent().add_child(k)

func sfx(n: String) -> void:
	super.sfx("pc_die" if n == "enemy_die" or n == "elite_die" else n)

func die() -> void:
	if dead: return
	_pop(8, 0.4)
	super()

func animate(delta: float) -> void:
	pop_anim = maxf(0.0, pop_anim - delta)
	if not model and body and state != S.TELL:
		body.rotation.z = sin(t * 8.0) * 0.06
	var fill := clampf(1.0 - timer / 4.0, 0.0, 1.0) if state == S.RELOAD else 1.0
	fx_anim("animate_popcorn_tuete", [1 if state == S.TELL else (2 if pop_anim > 0.0 else 0), fill])
