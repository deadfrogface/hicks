extends "res://scripts/enemies/enemy_base.gd"
## Eiskoenig (Mini-Boss Eisdiele, W14 / W29 ...): gleitet auf Abstand (~7 m), alle 6-8 s FROST-KREISE
## (1 s Ansage, je Spieler ein Kreis, +1 ab halber HP) -> eingefroren + Eisflaeche.
## Alle 7-9 s wirft er einen Kugel-Kumpel (ab halber HP groesser). Max 6 Kugeln gleichzeitig.
## Hooks: Fx.build_eiskoenig(), Fx.animate_eiskoenig(model, 0 idle|1 tell|2 wurf, rage 0..1), Fx.build_freeze_circle(r)
## Sfx: ek_spawn, ek_frost_tell, ek_frost, ek_throw, ek_hit, ek_die
const CIRCLE := preload("res://scripts/enemies/frost_circle.gd")
const TOSS := preload("res://scripts/enemies/scoop_toss.gd")
enum S { GLIDE, TELL }
var state := S.GLIDE
var timer := 0.0
var frost_t := 3.0
var throw_t := 4.5
var dmg_mult := 1.0
var spawner: Node = null
var vel := Vector3.ZERO
var throw_anim := 0.0
var bar: Label3D
var tell_label: Label3D
var body: Node3D

func _init() -> void:
	max_hp = 36.0
	speed = 2.4
	radius = 1.0
	color = Color(0.75, 0.9, 1.0)
	contact_damage = 1.0
	score = 350

func _ready() -> void:
	add_to_group("minibosses")
	knock_mult = 0.2
	super()
	bar = Label3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.position = Vector3(0, 3.4, 0)
	bar.font_size = 48
	bar.pixel_size = 0.01
	bar.modulate = Color(0.6, 0.9, 1.0)
	bar.outline_size = 10
	add_child(bar)
	sfx("ek_spawn")
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 3.7, "EISKOENIG!", Color(0.6, 0.9, 1.0)])

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_eiskoenig"):
		model.reparent(body)
		return
	var cone := CylinderMesh.new(); cone.top_radius = 0.8; cone.bottom_radius = 0.15; cone.height = 1.6
	part(cone, Vector3(0, 0.8, 0), Color(0.85, 0.65, 0.4), Vector3.ONE, body)   # waffel
	part(sphere(0.85), Vector3(0, 1.9, 0), Color(0.8, 0.92, 1.0), Vector3.ONE, body)   # kugel
	part(sphere(0.55), Vector3(0, 2.6, 0), Color(1.0, 0.8, 0.88), Vector3.ONE, body)
	for i in 5:
		var spike := CylinderMesh.new(); spike.top_radius = 0.0; spike.bottom_radius = 0.1; spike.height = 0.4
		var a := i * TAU / 5.0
		part(spike, Vector3(cos(a) * 0.35, 3.15, sin(a) * 0.35), Color(1.0, 0.85, 0.2), Vector3.ONE, body)
	for x in [-0.25, 0.25]:
		part(sphere(0.09), Vector3(x, 2.0, -0.8), Color.BLACK, Vector3.ONE, body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead: sfx("ek_hit")

func _rage() -> float:
	return clampf(1.0 - hp / max_hp, 0.0, 1.0)

func think(delta: float) -> Vector3:
	timer -= delta
	frost_t -= delta
	throw_t -= delta
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	match state:
		S.GLIDE:
			if frost_t <= 0.0:
				state = S.TELL
				timer = 1.0
				_tell("FROST!")
				sfx("ek_frost_tell")
				_frost_circles()
				return Vector3.ZERO
			if throw_t <= 0.0: _throw()
			var to := to_player(p)
			var want := to.normalized() * (to.length() - 7.0)
			want += Vector3(-to.z, 0, to.x).normalized() * 2.0   # seitlich kreisen
			vel = vel.lerp(want.limit_length(speed), clampf(delta * 1.5, 0.0, 1.0))   # gleitet
			return vel
		S.TELL:
			vel = vel.move_toward(Vector3.ZERO, 6.0 * delta)
			if fmod(timer, 0.15) < delta: flash = 0.06
			if timer <= 0.0:
				state = S.GLIDE
				frost_t = randf_range(6.0, 8.0) * rage_k()
				if tell_label: tell_label.visible = false
			return vel
	return Vector3.ZERO

func _frost_circles() -> void:
	var ps := alive_players()
	if ps.is_empty(): return
	var n := ps.size() + (1 if hp < max_hp * 0.5 else 0)
	for i in n:
		var pl: Node3D = ps[i % ps.size()]
		var at := flat(pl.global_position)
		if i >= ps.size(): at += Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(2.0, 3.5)
		elif pl is CharacterBody3D: at += flat(pl.velocity) * 0.3
		var a := arena.grow(-1.0)
		at.x = clampf(at.x, a.position.x, a.end.x)
		at.z = clampf(at.z, a.position.y, a.end.y)
		var c: Node3D = CIRCLE.new()
		c.damage = 0.6 * dmg_mult
		c.position = at
		get_parent().add_child(c)

func _throw() -> void:
	throw_t = randf_range(7.0, 9.0) * rage_k()
	var scoops := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("tier") != null: scoops += 1
	if scoops >= 6: return
	var ps := alive_players()
	if ps.is_empty(): return
	var pl: Node3D = ps.pick_random()
	var tp := flat(pl.global_position) + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(2.0, 3.0)
	var a := arena.grow(-1.0)
	tp.x = clampf(tp.x, a.position.x, a.end.x)
	tp.z = clampf(tp.z, a.position.y, a.end.y)
	var s: Node3D = TOSS.new()
	s.from = global_position + Vector3.UP * 2.6
	s.to = tp
	s.flight = clampf(flat(tp - global_position).length() / 10.0, 0.7, 1.3)
	s.damage = 0.5 * dmg_mult
	s.tier = 3 if hp < max_hp * 0.5 else 2
	s.spawner = spawner
	get_parent().add_child(s)
	throw_anim = 0.4
	sfx("ek_throw")

func _tell(txt: String) -> void:
	if tell_label == null:
		tell_label = Label3D.new()
		tell_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tell_label.position = Vector3(0, 4.0, 0)
		tell_label.font_size = 72
		tell_label.pixel_size = 0.012
		tell_label.outline_size = 14
		tell_label.no_depth_test = true
		tell_label.modulate = Color(0.6, 0.9, 1.0)
		add_child(tell_label)
	tell_label.text = txt
	tell_label.visible = true

func sfx(n: String) -> void:
	super.sfx("ek_die" if n == "enemy_die" or n == "elite_die" else n)

func die() -> void:
	if dead: return
	fx_shake(14.0)
	for i in 2: fx_burst(Color(0.7, 0.9, 1.0), 24)
	call_al("Fx", "explosion", [global_position, 3.0])
	super()

func animate(delta: float) -> void:
	throw_anim = maxf(0.0, throw_anim - delta)
	body.position.y = sin(t * 2.5) * 0.08
	if not model: body.rotation.z = sin(t * 1.7) * 0.06
	fx_anim("animate_eiskoenig", [1 if state == S.TELL else (2 if throw_anim > 0.0 else 0), _rage()])
	if bar:
		var n := int(12.0 * hp / max_hp)
		bar.text = "|".repeat(n) + ".".repeat(12 - n)
