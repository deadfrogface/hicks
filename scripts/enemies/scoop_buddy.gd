extends "res://scripts/enemies/enemy_base.gd"
## Kugel-Kumpel (Eisdiele): Eiskugel, rollt mit Schwung auf Spieler zu (schiesst ueber das Ziel hinaus).
## tier 3 -> stirbt -> 2x tier 2 -> 2x tier 1 (klein, flink). Geschmack = Farbe.
## Hooks: Fx.build_kugel_kumpel(r, flavor), Fx.animate_kugel_kumpel(m, roll_speed, split 0..1)
## Sfx: scoop_spawn / scoop_split / scoop_die / scoop_hit
const FLAVORS := [Color(1.0, 0.75, 0.82), Color(0.55, 0.35, 0.22), Color(0.6, 0.95, 0.7), Color(1.0, 0.95, 0.75)]
var tier := 3
var flavor := -1
var _split := 0.0
var spawner: Node = null
var vel := Vector3.ZERO
var roll := 0.0
var ball: Node3D
var _scaled := false

func _init() -> void:
	max_hp = 6.0
	speed = 3.4
	radius = 0.8
	contact_damage = 0.8
	score = 10
	color = FLAVORS.pick_random()

## Werte fuer kleinere Stufe setzen (vor add_child).
func set_tier(n: int, hp_base: float, spd_base: float, dmg_base: float) -> void:
	tier = n
	_scaled = true
	radius = [0.38, 0.55, 0.8][n - 1]
	max_hp = hp_base * 0.45
	speed = spd_base * 1.25
	contact_damage = dmg_base * 0.75
	score = [4, 6, 10][n - 1]

func _ready() -> void:
	if not _scaled: radius = [0.38, 0.55, 0.8][tier - 1]
	super._ready()
	if tier == 3: sfx("scoop_spawn")
	if tier >= 2: call_al("Sfx", "loop_start", ["scoop_roll", self, 9999.0])

func _exit_tree() -> void:
	if tier >= 2: call_al("Sfx", "loop_stop", [self])

func build_visual() -> void:
	ball = Node3D.new()
	ball.position.y = radius
	visual.add_child(ball)
	if flavor < 0: flavor = randi() % 6
	if use_model("build_kugel_kumpel", [radius, flavor]):
		return
	part(sphere(radius), Vector3.ZERO, color, Vector3.ONE, ball)
	for i in 5:
		var a := i * TAU / 5.0
		part(sphere(radius * 0.09), Vector3(cos(a), 0.6, sin(a)) * radius * 0.85, Color(1, 0.3, 0.3) if i % 2 else Color(0.3, 0.7, 1.0), Vector3.ONE, ball)
	for x in [-0.3, 0.3]:
		part(sphere(radius * 0.13), Vector3(x * radius, radius * 0.25, -radius * 0.9), Color.BLACK, Vector3.ONE, visual).position.y += radius

func think(delta: float) -> Vector3:
	var p := nearest_player()
	if p == null:
		vel = vel.move_toward(Vector3.ZERO, 6.0 * delta)
		return vel
	var dir := to_player(p).normalized()
	# Schwung: langsame Beschleunigung, kaum Lenkung -> rollt ueber das Ziel hinaus
	var acc := speed * (1.6 + 0.4 * (3 - tier))
	vel += dir * acc * delta
	var mx := speed * 1.5
	if vel.length() > mx: vel = vel.normalized() * mx
	vel = vel.move_toward(Vector3.ZERO, 0.6 * delta)
	# an der Wand abprallen
	var a := arena.grow(-radius - 0.05)
	if (global_position.x <= a.position.x and vel.x < 0) or (global_position.x >= a.end.x and vel.x > 0): vel.x *= -0.7
	if (global_position.z <= a.position.y and vel.z < 0) or (global_position.z >= a.end.y and vel.z > 0): vel.z *= -0.7
	return vel

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead: sfx("scoop_hit")

func die() -> void:
	if dead: return
	if tier > 1 and is_inside_tree():
		sfx("scoop_split")
		call_al("Fx", "burst", [global_position + Vector3.UP * radius, color, 10])
		var side := Vector3(-vel.z, 0, vel.x).normalized()
		if side.length() < 0.1: side = Vector3.RIGHT
		for s in [-1.0, 1.0]:
			var c = load("res://scenes/enemies/scoop_buddy.tscn").instantiate()
			c.set_tier(tier - 1, max_hp, speed, contact_damage)
			c.color = color
			c.flavor = flavor
			c.arena = arena
			c.spawner = spawner
			c.position = global_position + side * s * radius
			c.position.y = 0.0
			c.vel = side * s * 5.0 + vel * 0.5
			if has_meta("elite"):
				c.set_meta("elite", true)
				c.add_to_group("elites")
			if spawner and spawner.has_method("adopt"): spawner.adopt(c)
			else: get_parent().add_child(c)
	super()

func sfx(n: String) -> void:
	super.sfx("scoop_die" if n == "enemy_die" or n == "elite_die" else n)

func animate(delta: float) -> void:
	var sp := flat(vel).length()
	_split = clampf(1.0 - hp / maxf(0.01, max_hp), 0.0, 1.0) if tier > 1 else 0.0
	if model:
		fx_anim("animate_kugel_kumpel", [sp, clampf(_split, 0.0, 1.0)])
		return
	roll += sp / maxf(0.1, radius) * delta
	ball.rotation.x = -roll
	var sq := 1.0 - minf(0.12, sp * 0.015)
	ball.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
