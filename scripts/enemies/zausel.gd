extends "res://scripts/enemies/enemy_base.gd"
## Zuckerwatte-Zausel (Mini-Boss Nachtmarkt, W8 / W23 ...): schwebende Zuckerwatte, haelt ~5 m Abstand.
## Alle 5-6,5 s KLEBE-WOLKE: 0,8 s Ansage (Ring am Ziel), dann Klebewolke r2.4 5 s (bremst). Ab halber HP 2 Wolken.
## Tod: zerfaellt in 3 Flocken (tier 1: klein, flink, kleine Wolke beim Tod).
## Hooks: Fx.build_zausel(tier), Fx.animate_zausel(model, 0 idle|1 tell|2 puff, rage 0..1),
##        Fx.build_sticky_cloud(r)
## Sfx: zw_spawn, zw_tell, zw_puff, zw_hit, zw_split, zw_die, flock_die, loop zw_cloud (Wolke)
const CLOUD := preload("res://scripts/enemies/sticky_cloud.gd")
const CLOUD_R := 2.4
enum S { WALK, TELL }
var tier := 2
var spawner: Node = null
var dmg_mult := 1.0
var state := S.WALK
var timer := 0.0
var puff_t := 3.0
var puff_anim := 0.0
var targets: Array[Vector3] = []
var bar: Label3D
var body: Node3D
var _scaled := false

func _init() -> void:
	max_hp = 26.0
	speed = 2.6
	radius = 0.95
	hover = 0.4
	color = Color(1.0, 0.6, 0.85)
	contact_damage = 0.7
	score = 220

## Flocke (vor add_child).
func set_flock(hp_base: float) -> void:
	tier = 1
	_scaled = true
	max_hp = maxf(2.0, hp_base * 0.12)
	speed = 4.2
	radius = 0.45
	hover = 0.3
	contact_damage = 0.4
	score = 15
	color = [Color(1.0, 0.6, 0.85), Color(0.6, 0.8, 1.0), Color(1.0, 0.85, 0.95)].pick_random()

func _ready() -> void:
	if tier == 2:
		add_to_group("minibosses")
		knock_mult = 0.25
	super()
	if tier == 2:
		bar = Label3D.new()
		bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bar.position = Vector3(0, 3.0, 0)
		bar.font_size = 48
		bar.pixel_size = 0.01
		bar.modulate = Color(1, 0.6, 0.85)
		bar.outline_size = 10
		add_child(bar)
		sfx("zw_spawn")
		call_al("Fx", "pop_text", [global_position + Vector3.UP * 3.3, "ZUCKERWATTE-ZAUSEL!", Color(1, 0.6, 0.85)])

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_zausel", [tier]):
		model.reparent(body)
		return
	var s := 1.0 if tier == 2 else 0.45
	for o in [Vector3(0, 0.9, 0), Vector3(0.45, 1.2, 0.1), Vector3(-0.45, 1.15, -0.1), Vector3(0, 1.5, 0.15)]:
		part(sphere(0.55 * s), o * s, color, Vector3.ONE, body)
	if tier == 2:
		var stick := CylinderMesh.new(); stick.top_radius = 0.05; stick.bottom_radius = 0.05; stick.height = 0.9
		part(stick, Vector3(0, 0.2, 0), Color(0.9, 0.85, 0.7), Vector3.ONE, body)
	for x in [-0.18, 0.18]:
		part(sphere(0.08 * s), Vector3(x, 1.2, -0.5) * s, Color.BLACK, Vector3.ONE, body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead and tier == 2: sfx("zw_hit")

func think(delta: float) -> Vector3:
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	var to := to_player(p)
	if tier == 1:
		var side := Vector3(-to.z, 0, to.x).normalized() * sin(t * 6.0 + get_instance_id()) * 0.6
		return (to.normalized() + side).normalized() * speed
	timer -= delta
	puff_t -= delta
	match state:
		S.WALK:
			if puff_t <= 0.0:
				_tell_targets()
				return Vector3.ZERO
			if to.length() > 6.0: return to.normalized() * speed
			if to.length() < 3.5: return -to.normalized() * speed * 0.6
			return Vector3(-to.z, 0, to.x).normalized() * speed * 0.4
		S.TELL:
			if fmod(timer, 0.15) < delta: flash = 0.06
			if timer <= 0.0: _puff()
			return Vector3.ZERO
	return Vector3.ZERO

func _tell_targets() -> void:
	var ps := alive_players()
	if ps.is_empty(): return
	state = S.TELL
	timer = 0.8
	targets.clear()
	sfx("zw_tell")
	var n := 1 + (1 if hp < max_hp * 0.5 else 0) + (1 if is_raging else 0)
	for i in n:
		var pl: Node3D = nearest_player() if i == 0 else ps.pick_random()
		var tp := flat(pl.global_position)
		if pl is CharacterBody3D: tp += flat(pl.velocity) * 0.4
		if i > 0: tp += Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(1.5, 3.0)
		var a := arena.grow(-1.0)
		tp.x = clampf(tp.x, a.position.x, a.end.x)
		tp.z = clampf(tp.z, a.position.y, a.end.y)
		targets.append(tp)
		call_al("Fx", "ring", [tp + Vector3.UP * 0.1, Color(1, 0.6, 0.85), CLOUD_R])

func _puff() -> void:
	state = S.WALK
	puff_t = randf_range(5.0, 6.5) * rage_k()
	puff_anim = 0.5
	sfx("zw_puff")
	fx_burst(Color(1, 0.75, 0.9), 16)
	for tp in targets:
		var c: Node3D = CLOUD.new()
		c.r = CLOUD_R
		c.life = 5.0
		c.position = tp
		get_parent().add_child(c)
		for pl in alive_players():
			if flat(pl.global_position - tp).length() < CLOUD_R: hurt_player(pl, 0.3 * dmg_mult, self)
	targets.clear()

func sfx(n: String) -> void:
	if n == "enemy_die" or n == "elite_die": n = "zw_die" if tier == 2 else "flock_die"
	super.sfx(n)

func die() -> void:
	if dead: return
	if tier == 2 and is_inside_tree():
		sfx("zw_split")
		fx_shake(10.0)
		for i in 2: fx_burst(Color(1, 0.7, 0.9), 20)
		for i in 3:
			var c = load("res://scenes/enemies/zausel.tscn").instantiate()
			c.set_flock(max_hp)
			c.arena = arena
			c.spawner = spawner
			c.position = global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0) * 1.2
			c.position.y = 0.0
			c.knockback = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0) * 6.0
			if spawner and spawner.has_method("adopt"): spawner.adopt(c)
			else: get_parent().add_child(c)
	elif tier == 1 and is_inside_tree():
		var cl: Node3D = CLOUD.new()
		cl.r = 1.2
		cl.life = 2.5
		cl.position = flat(global_position)
		get_parent().add_child(cl)
	super()

func animate(delta: float) -> void:
	puff_anim = maxf(0.0, puff_anim - delta)
	if not model:
		body.scale = Vector3.ONE * (1.0 + sin(t * 4.0) * 0.05 + (0.15 if state == S.TELL else 0.0))
	fx_anim("animate_zausel", [1 if state == S.TELL else (2 if puff_anim > 0.0 else 0), clampf(1.0 - hp / max_hp, 0.0, 1.0) if tier == 2 else 0.0])
	if bar:
		var n := int(12.0 * hp / max_hp)
		bar.text = "|".repeat(n) + ".".repeat(12 - n)
