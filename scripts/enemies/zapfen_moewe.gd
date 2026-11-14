extends "res://scripts/enemies/enemy_base.gd"
## Zapfen-Moewe (Eisdiele): fliegt (hover 2.2) im Kreis um ihr Ziel (~7 m), alle 3,5-4,5 s laesst sie
## einen Eiszapfen fallen (Ansage-Ring 1 s, zielt auf die Laufrichtung vor). Unter halber HP 2 Zapfen.
## Hooks: Fx.build_zapfen_moewe(), Fx.animate_zapfen_moewe(model, 0 fliegen|1 tell, flap 0..1),
##        Fx.build_eiszapfen(), Fx.zapfen_impact(pos, r)
## Sfx: zm_spawn, zm_tell, zm_hit, zm_die, ez_tell, ez_impact
const ICICLE := preload("res://scripts/enemies/icicle.gd")
const ORBIT := 7.0
var dmg_mult := 1.0
var timer := 2.5
var tell_t := 0.0
var orbit_dir := 1.0
var body: Node3D
var _wings: Array[Node3D] = []

func _init() -> void:
	max_hp = 5.0
	speed = 4.2
	radius = 0.6
	hover = 2.2
	color = Color(0.92, 0.95, 1.0)
	contact_damage = 0.0
	score = 14

func _ready() -> void:
	super()
	orbit_dir = 1.0 if randf() < 0.5 else -1.0
	timer = randf_range(2.0, 3.5)
	sfx("zm_spawn")

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_zapfen_moewe"):
		model.reparent(body)
		return
	part(sphere(0.4), Vector3.ZERO, color, Vector3(1, 0.8, 1.4), body)
	part(sphere(0.25), Vector3(0, 0.2, -0.5), color, Vector3.ONE, body)
	part(sphere(0.1), Vector3(0, 0.15, -0.78), Color(1.0, 0.7, 0.2), Vector3(1, 0.6, 1.6), body)
	for x in [-0.1, 0.1]:
		part(sphere(0.05), Vector3(x, 0.28, -0.68), Color.BLACK, Vector3.ONE, body)
	for sx in [-1.0, 1.0]:
		var w := Node3D.new(); w.position = Vector3(sx * 0.3, 0.1, 0); body.add_child(w)
		var bm := BoxMesh.new(); bm.size = Vector3(0.9, 0.06, 0.45)
		part(bm, Vector3(sx * 0.45, 0, 0), Color(0.75, 0.85, 1.0), Vector3.ONE, w)
		_wings.append(w)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead: sfx("zm_hit")

func can_elite_move() -> bool:
	return false

func think(delta: float) -> Vector3:
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	var to := flat(to_player(p))
	var d := to.length()
	if tell_t > 0.0:
		tell_t -= delta
		if fmod(tell_t, 0.12) < delta: flash = 0.04
		if tell_t <= 0.0: _drop(p)
		return Vector3.ZERO
	timer -= delta
	if timer <= 0.0 and d < 14.0:
		tell_t = 0.45
		timer = randf_range(3.5, 4.5) * rage_k()
		sfx("zm_tell")
		return Vector3.ZERO
	var n := to / maxf(d, 0.01)
	var tang := Vector3(-n.z, 0, n.x) * orbit_dir
	var radial := n * clampf((d - ORBIT) * 0.6, -1.0, 1.0)
	return (tang + radial).normalized() * speed

func _drop(p: Node3D) -> void:
	if not is_inside_tree(): return
	var n := 2 if hp < max_hp * 0.5 else 1
	var lead := Vector3.ZERO
	var v = p.get("velocity")
	if v is Vector3: lead = flat(v) * 0.6
	for i in n:
		var z: Node3D = ICICLE.new()
		z.damage = 0.7 * dmg_mult
		z.source = self
		var off := Vector3.ZERO if i == 0 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 2.2
		var at := flat(p.global_position) + lead + off
		var a := arena.grow(-0.8)
		at.x = clampf(at.x, a.position.x, a.end.x); at.z = clampf(at.z, a.position.y, a.end.y)
		z.position = at
		get_parent().add_child(z)

func sfx(n: String) -> void:
	super.sfx("zm_die" if n == "enemy_die" or n == "elite_die" else n)

func animate(_delta: float) -> void:
	var flap := 0.5 + 0.5 * sin(t * (22.0 if tell_t > 0.0 else 9.0))
	if not model:
		for i in _wings.size():
			_wings[i].rotation.z = (flap - 0.5) * 0.9 * (1.0 if i == 0 else -1.0)
	fx_anim("animate_zapfen_moewe", [1 if tell_t > 0.0 else 0, flap])
