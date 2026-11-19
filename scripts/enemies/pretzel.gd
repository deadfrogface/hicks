extends "res://scripts/enemies/enemy_base.gd"
## Brezel-Bande (ab W6): 3er-Trupp, umkreist den naechsten Spieler im Dreieck,
## reihum setzt einer zum Brezel-Sprint quer durch die Mitte an (0,45 s Blinken).
## Stirbt ein Kumpel, werden die anderen wuetend (schneller, oefter).
## Hooks: Fx.build_pretzel(), Fx.animate_pretzel(model, state, rage)
## Sfx: pretzel_spawn / pretzel_tell / pretzel_dash / pretzel_rage / pretzel_die
enum S { ORBIT, TELL, DASH, RECOVER }
var state := S.ORBIT
var timer := 2.0
var squad: Array = []        # geteilt von allen dreien
var rage := 0
var orbit_r := 5.5
var dash_dir := Vector3.ZERO
var body: Node3D

func _init() -> void:
	max_hp = 3.5
	speed = 4.2
	radius = 0.55
	color = Color(0.72, 0.45, 0.2)
	contact_damage = 0.7
	score = 15

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_pretzel"):
		model.reparent(body)
		return
	var tm := TorusMesh.new(); tm.inner_radius = 0.18; tm.outer_radius = 0.38
	for x in [-0.25, 0.25]:
		var r := part(tm, Vector3(x, 0.6, 0), color, Vector3.ONE, body)
		r.rotation.x = PI / 2
	var bar := CylinderMesh.new(); bar.top_radius = 0.1; bar.bottom_radius = 0.1; bar.height = 0.9
	var b := part(bar, Vector3(0, 0.35, 0), color.darkened(0.1), Vector3.ONE, body)
	b.rotation.z = PI / 2
	for i in 6:
		part(sphere(0.05), Vector3(randf_range(-0.5, 0.5), randf_range(0.4, 0.9), -0.2), Color(1, 1, 1), Vector3.ONE, body)
	for x in [-0.15, 0.15]:
		part(sphere(0.07), Vector3(x, 0.75, -0.22), Color.BLACK, Vector3.ONE, body)

func _ready() -> void:
	super._ready()
	if squad.is_empty(): squad = [self]
	if squad[0] == self: sfx("pretzel_spawn")
	timer = 1.5 + squad.find(self) * 1.1

func _mates() -> Array:
	var out := []
	for m in squad:
		if is_instance_valid(m) and not m.dead: out.append(m)
	return out

func _target() -> Node3D:
	# ganzer Trupp jagt denselben Spieler: den naechsten zum Trupp-Mittelpunkt
	var ms := _mates()
	var c := Vector3.ZERO
	for m in ms: c += m.global_position
	c /= maxf(1.0, ms.size())
	var best: Node3D = null
	var bd := INF
	for p in alive_players():
		var d := flat(p.global_position - c).length()
		if d < bd:
			bd = d
			best = p
	return best

func think(delta: float) -> Vector3:
	timer -= delta
	var p := _target()
	if p == null: return Vector3.ZERO
	var spd := speed * (1.0 + 0.25 * rage)
	match state:
		S.ORBIT:
			var ms := _mates()
			var slot := maxi(0, ms.find(self))
			var ang := Time.get_ticks_msec() * 0.0008 * (1.0 + 0.3 * rage) + slot * TAU / maxf(1.0, ms.size())
			var want := flat(p.global_position) + Vector3(cos(ang), 0, sin(ang)) * orbit_r
			var to := flat(want - global_position)
			if timer <= 0.0 and to.length() < 3.0:
				state = S.TELL
				timer = 0.45
				sfx("pretzel_tell")
				return Vector3.ZERO
			return to.normalized() * minf(spd * 1.3, to.length() * 3.0)
		S.TELL:
			if fmod(timer, 0.12) < delta: flash = 0.06
			dash_dir = flat(p.global_position - global_position).normalized()
			if timer <= 0.0:
				state = S.DASH
				timer = 0.5
				sfx("pretzel_dash")
			return Vector3.ZERO
		S.DASH:
			if timer <= 0.0:
				state = S.RECOVER
				timer = 0.5
			return dash_dir * 13.0
		S.RECOVER:
			if timer <= 0.0:
				state = S.ORBIT
				timer = (2.2 + 1.0 * _mates().size()) / (1.0 + 0.4 * rage)
			return Vector3.ZERO
	return Vector3.ZERO

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	super.take_damage(amount, source)
	if not dead and hit_once(): sfx("pretzel_hit")

func die() -> void:
	if dead: return
	for m in _mates():
		if m != self and m.has_method("enrage"): m.enrage()
	super()

func enrage() -> void:
	rage += 1
	flash = 0.2
	sfx("pretzel_rage")
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 1.6, "WUT!", Color(1, 0.5, 0.2)])

func sfx(n: String) -> void:
	super.sfx("pretzel_die" if n == "enemy_die" or n == "elite_die" else n)

func animate(delta: float) -> void:
	var spin := 0.0
	if state == S.DASH: spin = 18.0
	body.rotation.z += spin * delta
	if state != S.DASH: body.rotation.z = lerp_angle(body.rotation.z, 0.0, 10.0 * delta)
	body.position.y = absf(sin(t * 9.0)) * 0.15 if state == S.ORBIT else 0.0
	var sq := 1.0 - (0.25 * (1.0 - timer / 0.45) if state == S.TELL else 0.0)
	body.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
	fx_anim("animate_pretzel", [state, rage])
