extends "res://scripts/enemies/enemy_base.gd"
## Grabscher (Kueche-Standard, Kriech-Zombie): schlurft heran. Bei 4-9 m Abstand alle 4-5 s:
## buddelt sich ein (0,4 s), kriecht unterirdisch zur VORHERGESAGTEN Spielerposition,
## dort Erdriss-Ring als Ansage (0,8 s, Ziel steht fest), dann bricht er raus.
## Spieler im Radius 1,5 m wird 1,0 s festgehalten (rutscht kaum, wird zum Zombie gezogen,
## 0,35 Herzen/0,5 s). Treffer auf den Grabscher (>= 1,2 Schaden) oder Tod lassen los.
## Unter der Erde unverwundbar, kein Kontaktschaden.
## Hooks: Fx.build_grabscher(), Fx.animate_grabscher(model, 0 gehen|1 eingraben|2 unten|3 auftauchen|4 halten, k)
##        Fx.grab_crack(pos, r) optional (Erdriss am Ziel). Sfx: gr_dig, gr_crack, gr_burst, gr_grab, gr_release, gr_die
enum S { WALK, DIG, UNDER, CRACK, EMERGE, HOLD }
const GRAB_R := 1.5
var state := S.WALK
var timer := 2.0
var target := Vector3.ZERO
var victim: Node3D = null
var _hold_dmg := 0.0
var _hold_hit := 0.0
var _tick := 0.0
var _base_contact := 0.6
var body: Node3D
var _crack: MeshInstance3D
var dmg_mult := 1.0

func _init() -> void:
	max_hp = 6.0
	speed = 2.6
	radius = 0.6
	color = Color(0.5, 0.65, 0.4)
	contact_damage = 0.6
	score = 14

func _ready() -> void:
	super()
	_base_contact = contact_damage
	timer = randf_range(2.0, 3.5)
	sfx("gr_spawn")

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_grabscher"):
		model.reparent(body)
		return
	part(sphere(0.5), Vector3(0, 0.55, 0), color, Vector3(1.0, 1.1, 0.9), body)
	part(sphere(0.32), Vector3(0, 1.2, -0.1), color.lightened(0.15), Vector3.ONE, body)
	for x in [-0.12, 0.12]:
		part(sphere(0.06), Vector3(x, 1.25, -0.38), Color(0.9, 0.95, 0.3), Vector3.ONE, body)
	for x in [-0.4, 0.4]:
		part(sphere(0.13), Vector3(x, 0.8, -0.45), color.darkened(0.2), Vector3(0.8, 0.8, 1.8), body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	if state in [S.DIG, S.UNDER, S.CRACK]: return
	if state == S.HOLD:
		_hold_dmg += amount
		source = null
	super.take_damage(amount, source)
	if not dead and state == S.HOLD and _hold_dmg >= 1.2: _release()

func can_elite_move() -> bool:
	return state == S.WALK

func think(delta: float) -> Vector3:
	timer -= delta
	match state:
		S.DIG:
			if timer <= 0.0:
				state = S.UNDER
				contact_damage = 0.0
				timer = 1.6
			return Vector3.ZERO
		S.UNDER:
			var d := flat(target - global_position)
			if d.length() < 0.3 or timer <= 0.0:
				state = S.CRACK
				timer = 0.8
				_show_crack()
				sfx("gr_crack")
				return Vector3.ZERO
			return d.normalized() * minf(7.0, d.length() / maxf(delta, 0.001))
		S.CRACK:
			if fmod(timer, 0.16) < delta: call_al("Fx", "burst", [global_position + Vector3.UP * 0.1, Color(0.4, 0.3, 0.2), 3])
			if timer <= 0.0: _emerge()
			return Vector3.ZERO
		S.EMERGE:
			if timer <= 0.0:
				state = S.WALK
				timer = randf_range(4.0, 5.0)
			return Vector3.ZERO
		S.HOLD:
			if not is_instance_valid(victim) or victim.get("alive") == false or timer <= 0.0:
				_release()
				return Vector3.ZERO
			var to := flat(global_position - victim.global_position)
			if victim.has_method("slip"): victim.slip(0.12, 0.06)
			if victim is CharacterBody3D and to.length() > 0.4:
				victim.velocity += to.normalized() * 30.0 * delta
			_tick -= delta
			if _tick <= 0.0:
				_tick = 0.5
				hurt_player(victim, 0.35 * dmg_mult, null)
			return Vector3.ZERO
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	var tp := to_player(p)
	var dist := flat(tp).length()
	if timer <= 0.0 and dist > 4.0 and dist < 9.0:
		var pred := flat(p.global_position)
		if p is CharacterBody3D: pred += flat(p.velocity) * 0.9
		var a := arena.grow(-1.0)
		pred.x = clampf(pred.x, a.position.x, a.end.x)
		pred.z = clampf(pred.z, a.position.y, a.end.y)
		target = pred
		state = S.DIG
		timer = 0.4
		sfx("gr_dig")
		fx_burst(Color(0.4, 0.3, 0.2), 10)
		return Vector3.ZERO
	if timer <= 0.0: timer = 0.5
	return tp.normalized() * speed

func _show_crack() -> void:
	call_al("Fx", "grab_crack", [Vector3(global_position.x, 0.05, global_position.z), GRAB_R])
	call_al("Fx", "ring", [Vector3(global_position.x, 0.05, global_position.z), Color(0.55, 0.35, 0.2), GRAB_R])
	_crack = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = GRAB_R; cm.bottom_radius = GRAB_R; cm.height = 0.02; cm.radial_segments = 20
	if not FxModels._HL: _crack.mesh = cm
	_crack.material_override = mat(Color(0.35, 0.22, 0.1, 0.55), true)
	_crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crack.top_level = true
	add_child(_crack)
	_crack.global_position = Vector3(global_position.x, 0.03, global_position.z)

func _clear_crack() -> void:
	if _crack and is_instance_valid(_crack): _crack.queue_free()
	_crack = null

func _emerge() -> void:
	_clear_crack()
	contact_damage = _base_contact
	sfx("gr_burst")
	fx_burst(Color(0.4, 0.3, 0.2), 16)
	fx_shake(0.2)
	var best: Node3D = null
	var bd := GRAB_R
	for pl in alive_players():
		var d := flat(pl.global_position - global_position).length()
		if d < bd:
			bd = d
			best = pl
	if best and not best.is_in_group("grabbed"):
		victim = best
		victim.add_to_group("grabbed")
		victim.set_meta("grabbed_by", self)
		_struggle = 0.0
		state = S.HOLD
		timer = 1.0
		_tick = 0.0
		_hold_dmg = 0.0
		sfx("gr_grab")
		call_al("Fx", "pop_text", [victim.global_position + Vector3.UP * 2.0, "GEPACKT!", Color(0.6, 0.9, 0.4)])
		call_al("Inputs", "rumble_event", [victim.get("pid") if victim.get("pid") != null else 0, "spit_hit"])
	else:
		state = S.EMERGE
		timer = 0.6

## Losreissen (Input): Spieler mit meta "grabbed_by" ruft grabbed_by.struggle(x) auf, z.B. 0.25 pro X-Druck/Stick-Schuettler.
## Bei >= 1.0 laesst der Grabscher los ("LOSGERISSEN!"). Sfx gr_break.
var _struggle := 0.0
func struggle(amount: float) -> void:
	if state != S.HOLD or dead: return
	_struggle += amount
	if _struggle >= 1.0:
		sfx("gr_break")
		if is_instance_valid(victim):
			call_al("Fx", "pop_text", [victim.global_position + Vector3.UP * 2.0, "LOSGERISSEN!", Color(1, 0.9, 0.4)])
			knockback += flat(global_position - victim.global_position).normalized() * 5.0
		_release()

func _unhook() -> void:
	if is_instance_valid(victim):
		victim.remove_from_group("grabbed")
		if victim.has_meta("grabbed_by"): victim.remove_meta("grabbed_by")

func _release() -> void:
	_unhook()
	victim = null
	if state == S.HOLD: sfx("gr_release")
	state = S.EMERGE
	timer = 0.8

func sfx(n: String) -> void:
	super.sfx("gr_die" if n == "enemy_die" or n == "elite_die" else n)

func die() -> void:
	if dead: return
	_unhook()
	victim = null
	_clear_crack()
	super()

func _exit_tree() -> void:
	_unhook()

func animate(_delta: float) -> void:
	var st := 0
	var k := 0.0
	match state:
		S.DIG: st = 1; k = 1.0 - clampf(timer / 0.4, 0.0, 1.0)
		S.UNDER, S.CRACK: st = 2; k = 1.0
		S.EMERGE: st = 3; k = 1.0 - clampf(timer / 0.8, 0.0, 1.0)
		S.HOLD: st = 4; k = 1.0 - clampf(timer, 0.0, 1.0)
	if body:
		var y := 0.0
		if st == 1: y = -1.4 * k
		elif st == 2: y = -1.6
		elif st == 3: y = -1.4 * (1.0 - minf(k * 3.0, 1.0))
		body.position.y = y
		body.visible = st != 2
		if st == 4: body.rotation.x = -0.4 + 0.1 * sin(t * 25.0)
		elif not model: body.rotation.x = 0.15 * sin(t * 4.0)
	if _crack and is_instance_valid(_crack):
		var s := 0.5 + 0.5 * (1.0 - clampf(timer / 0.8, 0.0, 1.0))
		_crack.scale = Vector3(s, 1.0, s)
	fx_anim("animate_grabscher", [st, k])
