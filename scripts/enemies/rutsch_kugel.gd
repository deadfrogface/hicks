extends "res://scripts/enemies/enemy_base.gd"
## Rutsch-Kugel (Eisdiele-Standard): Eiskugel, kullert langsam heran. Alle 3-4 s: 0,7 s Andrehen (Ansage),
## dann ROLLT sie 1,1 s geradeaus (9 m/s) aufs Ziel, prallt 1x von der Wand ab und zieht eine
## Rutschspur (kleine Eisflaechen, schmelzen nach 3,5 s). Tod: zerplatzt in eine Eisflaeche.
## Hooks: Fx.build_rutsch_kugel(), Fx.animate_rutsch_kugel(model, 0 kullern|1 tell|2 rollen, spin)
## Sfx: rk_spawn, rk_tell, rk_roll, rk_bounce, rk_hit, rk_die
const PATCH := preload("res://scripts/enemies/ice_patch.gd")
const TRAIL_MAX := 30
enum S { WALK, TELL, ROLL }
var state := S.WALK
var timer := 2.0
var dir := Vector3.FORWARD
var spin := 0.0
var _bounced := false
var _last_drop := Vector3.INF
var body: Node3D

func _init() -> void:
	max_hp = 5.0
	speed = 2.3
	radius = 0.6
	color = Color(0.7, 0.9, 1.0)
	contact_damage = 0.8
	score = 12

func _ready() -> void:
	super()
	timer = randf_range(1.5, 3.0)
	sfx("rk_spawn")

func build_visual() -> void:
	body = Node3D.new()
	body.position.y = 0.6
	visual.add_child(body)
	if use_model("build_rutsch_kugel"):
		model.reparent(body)
		model.position.y -= 0.6
		return
	part(sphere(0.6), Vector3.ZERO, color, Vector3.ONE, body)
	part(sphere(0.22), Vector3(0.25, 0.4, 0.2), Color(1, 1, 1), Vector3.ONE, body)
	for x in [-0.18, 0.18]:
		part(sphere(0.08), Vector3(x, 0.12, -0.55), Color(0.1, 0.15, 0.3), Vector3.ONE, body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	if state == S.ROLL: source = null   # rollt stur weiter
	super.take_damage(amount, source)
	if not dead: sfx("rk_hit")

func can_elite_move() -> bool:
	return state == S.WALK

func think(delta: float) -> Vector3:
	timer -= delta
	var p := nearest_player()
	match state:
		S.TELL:
			spin += delta * 30.0
			if fmod(timer, 0.14) < delta: flash = 0.05
			if p: dir = flat(to_player(p)).normalized()
			if timer <= 0.0:
				state = S.ROLL
				timer = 1.1
				_bounced = false
				_last_drop = Vector3.INF
				sfx("rk_roll")
			return Vector3.ZERO
		S.ROLL:
			spin += delta * 18.0
			_trail()
			var a := arena.grow(-radius - 0.15)
			var gp := global_position
			if not _bounced and (gp.x <= a.position.x or gp.x >= a.end.x or gp.z <= a.position.y or gp.z >= a.end.y):
				_bounced = true
				if gp.x <= a.position.x or gp.x >= a.end.x: dir.x = -dir.x
				if gp.z <= a.position.y or gp.z >= a.end.y: dir.z = -dir.z
				call_al("Sfx", "play", ["rk_bounce", global_position, 9]); fx_shake(0.15)
			if timer <= 0.0:
				state = S.WALK
				timer = randf_range(3.0, 4.0) * rage_k()
			return dir * 9.0
	if p == null: return Vector3.ZERO
	spin += delta * 3.0
	var to := to_player(p)
	if timer <= 0.0 and to.length() < 12.0:
		state = S.TELL
		timer = 0.7
		sfx("rk_tell")
		return Vector3.ZERO
	return to.normalized() * speed

func _trail() -> void:
	if not is_inside_tree(): return
	var gp := Vector3(global_position.x, 0.0, global_position.z)
	if _last_drop != Vector3.INF and gp.distance_to(_last_drop) < 1.1: return
	_last_drop = gp
	var tr := get_tree().get_nodes_in_group("rk_trail")
	if tr.size() >= TRAIL_MAX: tr[0].queue_free()
	_patch(gp, 1.3, 3.5)

func _patch(at: Vector3, s: float, life: float) -> void:
	var pt: Node3D = PATCH.new()
	pt.size = Vector2(s, s)
	pt.life = life
	pt.grip = 0.2
	pt.position = at
	pt.add_to_group("rk_trail")
	get_parent().add_child(pt)

func sfx(n: String) -> void:
	super.sfx("rk_die" if n == "enemy_die" or n == "elite_die" else n)

func die() -> void:
	if dead: return
	if is_inside_tree():
		_patch(Vector3(global_position.x, 0.0, global_position.z), 2.6, 4.0)
		fx_burst(Color(0.85, 0.95, 1.0), 14)
	super()

func animate(_delta: float) -> void:
	if not model and body: body.rotation.x = -spin
	fx_anim("animate_rutsch_kugel", [1 if state == S.TELL else (2 if state == S.ROLL else 0), spin])
