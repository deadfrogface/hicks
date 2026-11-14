extends "res://scripts/enemies/enemy_base.gd"
## Suppenkasper (Mini-Boss Kueche, W4 / W19 ...): stapft mit Kessel auf ~6 m ran.
## Alle 3,5-4,5 s KESSEL-WURF (1 Schwall, ab halber HP 2) -> Schaden + Dampf-Zone 4 s (+18 Hitze/s).
## Alle 10-12 s DAMPF!: 0,9 s Ansage (Ring r 3.2), dann Dampfstoss um ihn: 0.8 Schaden + 20 Hitze.
## Hooks: Fx.build_suppenkasper(), Fx.animate_suppenkasper(model, 0 idle|1 tell|2 wurf, rage 0..1),
##        Fx.build_soup_blob(), Fx.build_steam_zone(r)
## Sfx: sk_spawn, sk_throw, sk_splash, sk_steam_tell, sk_steam, sk_hit, sk_die, loop steam_hiss
const BLOB := preload("res://scripts/enemies/soup_blob.gd")
const STEAM_R := 3.2
enum S { WALK, TELL, STEAM }
var state := S.WALK
var timer := 0.0
var throw_t := 2.5
var steam_t := 8.0
var dmg_mult := 1.0
var throw_anim := 0.0
var bar: Label3D
var tell_label: Label3D
var body: Node3D

func _init() -> void:
	max_hp = 22.0
	speed = 2.2
	radius = 0.9
	color = Color(0.95, 0.85, 0.7)
	contact_damage = 0.8
	score = 200

func _ready() -> void:
	add_to_group("minibosses")
	knock_mult = 0.25
	super()
	bar = Label3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.position = Vector3(0, 3.0, 0)
	bar.font_size = 48
	bar.pixel_size = 0.01
	bar.modulate = Color(1, 0.65, 0.3)
	bar.outline_size = 10
	add_child(bar)
	sfx("sk_spawn")
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 3.3, "SUPPENKASPER!", Color(1, 0.65, 0.3)])

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_suppenkasper"):
		model.reparent(body)
		return
	part(sphere(0.75), Vector3(0, 0.9, 0), Color(0.95, 0.95, 0.95), Vector3(1.0, 1.15, 0.9), body)
	part(sphere(0.45), Vector3(0, 1.95, 0), Color(1.0, 0.8, 0.65), Vector3.ONE, body)
	var hat := CylinderMesh.new(); hat.top_radius = 0.42; hat.bottom_radius = 0.3; hat.height = 0.55
	part(hat, Vector3(0, 2.55, 0), Color.WHITE, Vector3.ONE, body)
	for x in [-0.15, 0.15]:
		part(sphere(0.06), Vector3(x, 2.05, -0.4), Color.BLACK, Vector3.ONE, body)
	var pot := CylinderMesh.new(); pot.top_radius = 0.45; pot.bottom_radius = 0.38; pot.height = 0.5
	part(pot, Vector3(0, 1.0, -0.8), Color(0.35, 0.35, 0.4), Vector3.ONE, body)
	part(sphere(0.4), Vector3(0, 1.22, -0.8), Color(0.95, 0.55, 0.2), Vector3(1, 0.2, 1), body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead: sfx("sk_hit")

func think(delta: float) -> Vector3:
	timer -= delta
	throw_t -= delta
	steam_t -= delta
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	match state:
		S.WALK:
			if steam_t <= 0.0 and to_player(p).length() < STEAM_R + 3.0:
				state = S.TELL
				timer = 0.9
				_tell("DAMPF!")
				sfx("sk_steam_tell")
				call_al("Fx", "ring", [global_position + Vector3.UP * 0.1, Color(1, 0.9, 0.8), STEAM_R])
				return Vector3.ZERO
			if throw_t <= 0.0: _throw()
			var to := to_player(p)
			if to.length() > 6.0: return to.normalized() * speed
			if to.length() < 3.0 and steam_t > 3.0: return -to.normalized() * speed * 0.5
			return to.normalized() * 0.01
		S.TELL:
			if fmod(timer, 0.15) < delta: flash = 0.06
			if timer <= 0.0: _steam()
			return Vector3.ZERO
		S.STEAM:
			if timer <= 0.0:
				state = S.WALK
				if tell_label: tell_label.visible = false
			return Vector3.ZERO
	return Vector3.ZERO

func _throw() -> void:
	var ps := alive_players()
	if ps.is_empty(): return
	throw_t = randf_range(3.5, 4.5) * rage_k()
	throw_anim = 0.4
	sfx("sk_throw")
	var n := 1 + (1 if hp < max_hp * 0.5 else 0) + (1 if is_raging else 0)
	for i in n:
		var pl: Node3D = ps.pick_random() if i > 0 else nearest_player()
		var tp := flat(pl.global_position)
		if pl is CharacterBody3D: tp += flat(pl.velocity) * 0.5
		if i > 0: tp += Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(1.0, 2.5)
		var a := arena.grow(-1.0)
		tp.x = clampf(tp.x, a.position.x, a.end.x)
		tp.z = clampf(tp.z, a.position.y, a.end.y)
		var b: Node3D = BLOB.new()
		b.from = global_position + Vector3.UP * 1.4
		b.to = tp
		b.flight = clampf(flat(tp - global_position).length() / 10.0, 0.6, 1.1) + i * 0.15
		b.damage = 0.6 * dmg_mult
		get_parent().add_child(b)

func _steam() -> void:
	state = S.STEAM
	timer = 0.6
	steam_t = randf_range(10.0, 12.0) * rage_k()
	sfx("sk_steam")
	fx_shake(8.0)
	for i in 3: fx_burst(Color(1, 1, 1, 0.7), 16)
	for pl in alive_players():
		if flat(pl.global_position - global_position).length() < STEAM_R:
			hurt_player(pl, 0.8 * dmg_mult, self)
			if pl.get("heat") != null: pl.heat = minf(100.0, pl.heat + 20.0)

func _tell(txt: String) -> void:
	if tell_label == null:
		tell_label = Label3D.new()
		tell_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tell_label.position = Vector3(0, 3.6, 0)
		tell_label.font_size = 72
		tell_label.pixel_size = 0.012
		tell_label.outline_size = 14
		tell_label.no_depth_test = true
		tell_label.modulate = Color(1, 0.9, 0.8)
		add_child(tell_label)
	tell_label.text = txt
	tell_label.visible = true

func sfx(n: String) -> void:
	super.sfx("sk_die" if n == "enemy_die" or n == "elite_die" else n)

func die() -> void:
	if dead: return
	fx_shake(12.0)
	for i in 2: fx_burst(Color(0.95, 0.55, 0.2), 20)
	call_al("Fx", "explosion", [global_position, 2.5])
	super()

func animate(delta: float) -> void:
	throw_anim = maxf(0.0, throw_anim - delta)
	body.position.y = absf(sin(t * 5.0)) * 0.08 if state == S.WALK else 0.0
	if not model and state == S.TELL: body.rotation.y = sin(t * 30.0) * 0.1
	fx_anim("animate_suppenkasper", [1 if state == S.TELL else (2 if throw_anim > 0.0 else 0), clampf(1.0 - hp / max_hp, 0.0, 1.0)])
	if bar:
		var n := int(12.0 * hp / max_hp)
		bar.text = "|".repeat(n) + ".".repeat(12 - n)
