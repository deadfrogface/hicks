extends "res://scripts/enemies/enemy_base.gd"
## Boss "Das Zwerchfell": riesige pulsierende Membran.
## Phasen: KRAMPF (Schockwellen-Ringe), EINATMEN (saugt Spieler an), AUSATMEN (Wolkenfaecher), Minions.
const Cloud := preload("res://scripts/enemies/cough_cloud.gd")
enum P { IDLE, SPASM, INHALE, EXHALE, SPAWN }
var phase := P.IDLE
var ptimer := 2.0
var rings: Array = []  # [radius, hit_set]
var pulse := 0.0
var level := 1
var spawner: Node = null

func _init() -> void:
	max_hp = 60.0
	speed = 40.0
	radius = 70.0
	contact_damage = 2.0
	color = Color(0.85, 0.3, 0.4)
	score = 500

func _ready() -> void:
	knock_mult = 0.1
	max_hp = 60.0 + 40.0 * (level - 1)
	super()
	collision_mask = 0
	sfx("boss")
	fx_shake(12.0)

func think(delta: float) -> Vector2:
	ptimer -= delta
	pulse = maxf(pulse - delta * 3.0, 0.0)
	_update_rings(delta)
	var p := nearest_player()
	var move := Vector2.ZERO
	if p: move = global_position.direction_to(p.global_position) * speed
	match phase:
		P.IDLE:
			if ptimer <= 0: _next_phase()
			return move
		P.SPASM:
			if ptimer <= 0:
				_next_phase()
			elif fmod(ptimer, 0.6) < delta:
				rings.append([radius, {}])
				pulse = 1.0
				sfx("hicks")
				fx_shake(6.0)
			return Vector2.ZERO
		P.INHALE:
			for pl in alive_players():
				var to: Vector2 = global_position - pl.global_position
				if pl is CharacterBody2D:
					pl.velocity += to.normalized() * 260.0 * delta * 10.0
				else:
					pl.global_position += to.normalized() * 120.0 * delta
			if ptimer <= 0:
				phase = P.EXHALE
				ptimer = 0.6
				sfx("burp")
				fx_shake(10.0)
				for i in 16:
					var c := Cloud.new()
					var d := Vector2.RIGHT.rotated(i * TAU / 16.0 + t)
					c.global_position = global_position + d * radius
					c.vel = d * 260.0
					c.life = 2.5
					get_parent().add_child(c)
			return Vector2.ZERO
		P.EXHALE:
			if ptimer <= 0: _next_phase()
			return Vector2.ZERO
		P.SPAWN:
			if ptimer <= 0: _next_phase()
			return move * 0.5
	return move

func _next_phase() -> void:
	var opts := [P.SPASM, P.INHALE, P.SPAWN]
	if hp < max_hp * 0.5: opts.append(P.SPASM)
	phase = opts.pick_random()
	match phase:
		P.SPASM: ptimer = 2.4
		P.INHALE: ptimer = 1.8
		P.SPAWN:
			ptimer = 1.2
			if spawner and spawner.has_method("spawn_minions"):
				spawner.spawn_minions(global_position, 2 + level)

func _update_rings(delta: float) -> void:
	for r in rings:
		r[0] += 300.0 * delta
		for pl in alive_players():
			if r[1].has(pl): continue
			var d := global_position.distance_to(pl.global_position)
			if absf(d - r[0]) < 12.0:
				r[1][pl] = true
				hurt_player(pl, 1.0, self)
	rings = rings.filter(func(r): return r[0] < 900.0)


func die() -> void:
	fx_shake(25.0)
	for i in 4: fx_burst(Color(1, 0.4, 0.5), 30)
	sfx("explode")
	super()

func _draw() -> void:
	var f := al("Fx")
	if f and f.has_method("draw_diaphragm"):
		f.draw_diaphragm(self, hp / max_hp, pulse + (0.5 if hp < max_hp * 0.5 else 0.0), radius)
		for r in rings:
			draw_arc(Vector2.ZERO, r[0], 0, TAU, 64, Color(1, 0.5, 0.6, clampf(1.0 - r[0] / 900.0, 0, 1)), 6)
		return
	_draw_fallback()

func _draw_fallback() -> void:
	var c := body_color()
	var s := 1.0 + pulse * 0.25 + sin(t * 3.0) * 0.05
	if phase == P.INHALE: s += 0.3 * (1.0 - ptimer / 1.8)
	draw_set_transform(Vector2.ZERO, 0, Vector2(s * 1.4, s * 0.7))
	draw_circle(Vector2.ZERO, radius, c.darkened(0.3))
	draw_circle(Vector2.ZERO, radius * 0.85, c)
	draw_set_transform(Vector2.ZERO)
	for i in 7:
		var x := -radius * 1.1 + i * radius * 2.2 / 6.0
		draw_line(Vector2(x, -radius * 0.5 * s), Vector2(x * 0.8, radius * 0.5 * s), c.lightened(0.25), 3)
	draw_circle(Vector2(-25, -10), 10, Color.WHITE)
	draw_circle(Vector2(25, -10), 10, Color.WHITE)
	var p := nearest_player()
	var look := global_position.direction_to(p.global_position) * 4.0 if p else Vector2.ZERO
	draw_circle(Vector2(-25, -10) + look, 5, Color.BLACK)
	draw_circle(Vector2(25, -10) + look, 5, Color.BLACK)
	var mouth := 6.0 + (16.0 if phase in [P.INHALE, P.EXHALE] else 0.0)
	draw_circle(Vector2(0, 20), mouth, Color(0.25, 0.02, 0.05))
	for r in rings:
		draw_arc(Vector2.ZERO, r[0], 0, TAU, 64, Color(1, 0.5, 0.6, clampf(1.0 - r[0] / 900.0, 0, 1)), 6)
	# HP-Balken
	var w := radius * 2.4
	draw_rect(Rect2(-w / 2, -radius - 24, w, 8), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-w / 2, -radius - 24, w * hp / max_hp, 8), Color(1, 0.3, 0.4))
