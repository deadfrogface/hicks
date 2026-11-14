extends "res://scripts/enemies/enemy_base.gd"
## Grillmeister (Mini-Boss Nachtmarkt, W13 / W23 ...): stellt sich an eine Grillplatte,
## wirft Wurstsalven (Bogen, Bodenmarker). Alle ~8 s "FLAMBIER!": alle Grills lodern
## (0,8 s Ansage), wer naeher als 3,5 m dran ist: 1.0 Schaden + 30 Hitze.
## Wechselt zwischendurch den Grill. Ohne Grills: jagt und wirft nur.
## Hooks: Fx.build_grillmeister(), Fx.animate_grillmeister(model, 0 idle|1 tell|2 wurf, rage) /
## Sfx gm_spawn, gm_throw, gm_flambe_tell, gm_flambe, gm_die
const Sausage := preload("res://scripts/enemies/sausage.gd")
const FLAMBE_R := 3.5
enum S { WALK, GRILL, TELL, FLAMBE }
var state := S.WALK
var timer := 1.0
var throw_t := 1.5
var flambe_t := 6.0
var grill: Node3D = null
var dmg_mult := 1.0
var bar: Label3D
var tell_label: Label3D
var body: Node3D
var arm: MeshInstance3D
var throw_anim := 0.0

func _init() -> void:
	max_hp = 32.0
	speed = 2.6
	radius = 0.9
	color = Color(0.95, 0.95, 0.95)
	contact_damage = 1.0
	score = 300

func _ready() -> void:
	add_to_group("minibosses")
	knock_mult = 0.2
	super()
	bar = Label3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.position = Vector3(0, 3.2, 0)
	bar.font_size = 48
	bar.pixel_size = 0.01
	bar.modulate = Color(1, 0.55, 0.2)
	bar.outline_size = 10
	add_child(bar)
	sfx("gm_spawn")
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 3.5, "GRILLMEISTER!", Color(1, 0.55, 0.2)])

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_grillmeister"):
		model.reparent(body)
		return
	part(sphere(0.8), Vector3(0, 0.9, 0), Color(0.95, 0.95, 0.95), Vector3(1.0, 1.1, 0.9), body)  # schuerze
	part(sphere(0.45), Vector3(0, 2.0, 0), Color(1.0, 0.8, 0.65), Vector3.ONE, body)
	var hat := CylinderMesh.new(); hat.top_radius = 0.4; hat.bottom_radius = 0.3; hat.height = 0.6
	part(hat, Vector3(0, 2.6, 0), Color.WHITE, Vector3.ONE, body)
	for x in [-0.15, 0.15]:
		part(sphere(0.06), Vector3(x, 2.1, -0.4), Color.BLACK, Vector3.ONE, body)
	part(sphere(0.12), Vector3(0, 1.9, -0.45), Color(0.3, 0.2, 0.1), Vector3(2.2, 0.5, 1), body)  # schnurrbart
	var tong := BoxMesh.new(); tong.size = Vector3(0.08, 0.08, 0.9)
	arm = part(tong, Vector3(0.7, 1.3, -0.4), Color(0.6, 0.6, 0.65), Vector3.ONE, body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead: sfx("gm_hit")

func _grills() -> Array:
	var out := []
	for h in get_tree().get_nodes_in_group("market_hazards"):
		if h.get("heat_rate") != null: out.append(h)
	return out

func _pick_grill() -> void:
	var gs := _grills()
	grill = null
	if gs.is_empty(): return
	var p := nearest_player()
	gs.sort_custom(func(a, b): return (a.global_position.distance_to(p.global_position) if p else 0.0) < (b.global_position.distance_to(p.global_position) if p else 0.0))
	grill = gs[0] if randf() < 0.7 else gs.pick_random()

func think(delta: float) -> Vector3:
	timer -= delta
	throw_t -= delta
	flambe_t -= delta
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	if state in [S.WALK, S.GRILL] and flambe_t <= 0.0 and not _grills().is_empty():
		state = S.TELL
		timer = 0.8
		_tell("FLAMBIER!")
		sfx("gm_flambe_tell")
		for g in _grills():
			call_al("Fx", "ring", [g.global_position + Vector3.UP * 0.1, Color(1, 0.4, 0.1), FLAMBE_R])
		return Vector3.ZERO
	match state:
		S.WALK:
			if not is_instance_valid(grill): _pick_grill()
			if grill == null:
				if throw_t <= 0.0: _throw()
				return to_player(p).normalized() * speed if to_player(p).length() > 6.0 else Vector3.ZERO
			# hinter den Grill (vom Spieler aus gesehen)
			var away := flat(grill.global_position - p.global_position).normalized()
			var spot := flat(grill.global_position) + away * 2.2
			var to := flat(spot - global_position)
			if to.length() < 0.6:
				state = S.GRILL
				timer = randf_range(5.0, 8.0)
				return Vector3.ZERO
			if throw_t <= 0.0: _throw()
			return to.normalized() * speed
		S.GRILL:
			if throw_t <= 0.0: _throw()
			if timer <= 0.0 or not is_instance_valid(grill):
				state = S.WALK
				_pick_grill()
			return to_player(p).normalized() * 0.01   # nur drehen
		S.TELL:
			if fmod(timer, 0.15) < delta: flash = 0.06
			if timer <= 0.0: _flambe()
			return Vector3.ZERO
		S.FLAMBE:
			if timer <= 0.0:
				state = S.WALK
				if tell_label: tell_label.visible = false
			return Vector3.ZERO
	return Vector3.ZERO

func _throw() -> void:
	var ps := alive_players()
	if ps.is_empty(): return
	throw_t = randf_range(2.2, 3.0) * rage_k()
	throw_anim = 0.4
	sfx("gm_throw")
	var n := 2 + (1 if hp < max_hp * 0.5 else 0)
	for i in n:
		var pl: Node3D = ps[i % ps.size()]
		var tp := flat(pl.global_position)
		if pl is CharacterBody3D: tp += flat(pl.velocity) * 0.6
		tp += Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * (0.0 if i == 0 else randf_range(1.0, 2.5))
		var a := arena.grow(-1.0)
		tp.x = clampf(tp.x, a.position.x, a.end.x)
		tp.z = clampf(tp.z, a.position.y, a.end.y)
		var s := Sausage.new()
		s.from = global_position + Vector3.UP * 1.8
		s.to = tp
		s.flight = clampf(flat(tp - global_position).length() / 11.0, 0.6, 1.2) + i * 0.12
		s.damage = 0.8 * dmg_mult
		get_parent().add_child(s)

func _flambe() -> void:
	state = S.FLAMBE
	timer = 0.6
	flambe_t = randf_range(9.0, 11.0) * rage_k()
	sfx("gm_flambe")
	fx_shake(10.0)
	for g in _grills():
		call_al("Fx", "explosion", [g.global_position + Vector3.UP * 0.3, 2.0])
		for pl in alive_players():
			if flat(pl.global_position - g.global_position).length() < FLAMBE_R:
				hurt_player(pl, 1.0 * dmg_mult, self)
				if pl.get("heat") != null: pl.heat = minf(100.0, pl.heat + 30.0)

func _tell(txt: String) -> void:
	if tell_label == null:
		tell_label = Label3D.new()
		tell_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tell_label.position = Vector3(0, 3.8, 0)
		tell_label.font_size = 72
		tell_label.pixel_size = 0.012
		tell_label.outline_size = 14
		tell_label.no_depth_test = true
		tell_label.modulate = Color(1, 0.45, 0.1)
		add_child(tell_label)
	tell_label.text = txt
	tell_label.visible = true

func sfx(n: String) -> void:
	super.sfx("gm_die" if n == "enemy_die" or n == "elite_die" else n)

func die() -> void:
	if dead: return
	fx_shake(14.0)
	for i in 2: fx_burst(Color(1, 0.5, 0.2), 24)
	call_al("Fx", "explosion", [global_position, 3.0])
	super()

func animate(delta: float) -> void:
	throw_anim = maxf(0.0, throw_anim - delta)
	if arm and not model:
		arm.rotation.x = sin(t * 8.0) * 0.5 if state == S.GRILL else (-0.9 if state == S.TELL else 0.0)
	body.position.y = absf(sin(t * 6.0)) * 0.08 if state == S.WALK else 0.0
	fx_anim("animate_grillmeister", [1 if state == S.TELL else (2 if throw_anim > 0.0 else 0), clampf(1.0 - hp / max_hp, 0.0, 1.0)])
	if bar:
		var n := int(12.0 * hp / max_hp)
		bar.text = "|".repeat(n) + ".".repeat(12 - n)
