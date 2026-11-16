extends "res://scripts/enemies/enemy_base.gd"
## Knoedel-Hopser (alle Arenen ab W3): springt in hohen Boegen auf Spieler, auch auf Plattformen.
## Ablauf: WALK (schlurft) -> CROUCH 0,55 s (Landezone am Boden blinkt, Ziel steht fest) -> AIR -> LAND 0,6 s.
## Landung: Stampfring r 1,8 m, nur wer auf aehnlicher Hoehe steht (Springen weicht aus).
## Hooks: Fx.build_knoedel() -> Node3D, Fx.animate_knoedel(model, 0 gehen|1 ducken|2 flug|3 landen, k 0..1)
##        Fx.build_boss_target(r)/animate_boss_target(m, k) werden fuer die Landezone mitbenutzt.
## Sfx: kn_crouch, kn_jump, kn_land
enum S { WALK, CROUCH, AIR, LAND }
const JUMP_V := 10.5
const STOMP_R := 1.8
const MAX_HOP := 8.0
var state := S.WALK
var timer := 1.5
var hop_to := Vector3.ZERO
var hop_vel := Vector3.ZERO
var air_t := 0.0
var dmg_mult := 1.0
var body: Node3D
var _mark: Node3D = null
var _mark_mat: StandardMaterial3D = null

func _init() -> void:
	max_hp = 5.0
	speed = 1.6
	radius = 0.65
	color = Color(0.93, 0.82, 0.55)
	contact_damage = 0.5
	score = 16

func _ready() -> void:
	super()
	timer = randf_range(1.0, 2.0)

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_knoedel"):
		model.reparent(body)
		return
	part(sphere(0.65), Vector3(0, 0.65, 0), color, Vector3(1.0, 0.95, 1.0), body)
	for i in 5:
		var a := i * TAU / 5.0
		part(sphere(0.12), Vector3(cos(a) * 0.45, 0.95, sin(a) * 0.45), color.darkened(0.25), Vector3.ONE, body)
	for x in [-0.2, 0.2]:
		part(sphere(0.09), Vector3(x, 0.85, -0.58), Color(0.15, 0.1, 0.05), Vector3.ONE, body)

## Waehrend Sprung/Landung keine Rampen-Umlenkung
func _route_platform(v: Vector3) -> Vector3:
	return super(v) if state == S.WALK else v

func think(delta: float) -> Vector3:
	timer -= delta
	var p := nearest_player()
	match state:
		S.WALK:
			if p == null: return Vector3.ZERO
			if timer <= 0.0 and is_on_floor(): _crouch(p)
			return to_player(p).normalized() * speed
		S.CROUCH:
			_update_mark(1.0 - clampf(timer / 0.55, 0.0, 1.0) * 0.65)
			if timer <= 0.0: _jump()
			return Vector3.ZERO
		S.AIR:
			air_t += delta
			_update_mark(0.35 + 0.65 * clampf(air_t / 1.0, 0.0, 1.0))
			if air_t > 0.15 and is_on_floor(): _land()
			elif air_t > 2.5: _land()
			return hop_vel
		S.LAND:
			if timer <= 0.0:
				state = S.WALK
				timer = randf_range(1.2, 2.0)
			return Vector3.ZERO
	return Vector3.ZERO

func _crouch(p: Node3D) -> void:
	state = S.CROUCH
	timer = 0.55
	var pv: Vector3 = p.get("velocity") if p.get("velocity") is Vector3 else Vector3.ZERO
	var tgt := p.global_position + flat(pv) * 0.35
	var d := flat(tgt - global_position)
	if d.length() > MAX_HOP: d = d.normalized() * MAX_HOP
	hop_to = global_position + d
	var a := arena.grow(-radius)
	hop_to.x = clampf(hop_to.x, a.position.x, a.end.x)
	hop_to.z = clampf(hop_to.z, a.position.y, a.end.y)
	hop_to.y = ground_at(Vector3(hop_to.x, minf(p.global_position.y + 0.3, 2.3), hop_to.z), true)   # nie auf 2. Etage
	if hop_to.y - global_position.y > JUMP_V * JUMP_V / (2.0 * gravity) - 0.3:   # zu hoch (2. Etage vom Boden): unten landen
		hop_to.y = ground_at(Vector3(hop_to.x, global_position.y + 0.3, hop_to.z), true)
	sfx("kn_crouch")
	_make_mark()

func _jump() -> void:
	state = S.AIR
	air_t = 0.0
	var h := hop_to.y - global_position.y
	var disc := JUMP_V * JUMP_V - 2.0 * gravity * h
	var tf := (JUMP_V + sqrt(maxf(disc, 0.0))) / gravity
	var d := flat(hop_to - global_position)
	hop_vel = d / maxf(tf, 0.2)
	if hop_vel.length() > 11.0: hop_vel = hop_vel.normalized() * 11.0
	velocity.y = JUMP_V
	sfx("kn_jump")

func _land() -> void:
	state = S.LAND
	timer = 0.6
	_clear_mark()
	sfx("kn_land")
	fx_shake(3.0)
	call_al("Fx", "ring", [global_position + Vector3.UP * 0.1, color, STOMP_R])
	for pl in alive_players():
		if to_player(pl).length() < STOMP_R and absf(pl.global_position.y - global_position.y) < 1.2:
			hurt_player(pl, 0.8 * dmg_mult, self)
			if pl is CharacterBody3D:
				pl.velocity += flat(pl.global_position - global_position).normalized() * 6.0

func _make_mark() -> void:
	_clear_mark()
	var f := al("Fx")
	if f and f.has_method("build_boss_target"):
		var v = f.build_boss_target(STOMP_R)
		if v is Node3D: _mark = v
	if _mark == null:
		var mi := MeshInstance3D.new()
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.albedo_color = Color(1, 0.6, 0.2, 0.3)
		_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if not FxModels._HL:
			var cm := CylinderMesh.new(); cm.top_radius = STOMP_R; cm.bottom_radius = STOMP_R; cm.height = 0.02; cm.radial_segments = 24
			mi.mesh = cm
			mi.material_override = _mark_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark = mi
	_mark.top_level = true
	add_child(_mark)
	_mark.global_position = hop_to + Vector3.UP * 0.05

func _update_mark(k: float) -> void:
	if _mark == null or not is_instance_valid(_mark): return
	var sc := 0.3 + 0.7 * k
	_mark.scale = Vector3(sc, 1.0, sc)
	if _mark_mat: _mark_mat.albedo_color.a = 0.2 + 0.4 * absf(sin(t * (6.0 + 14.0 * k)))
	else:
		var f := al("Fx")
		if f and f.has_method("animate_boss_target"): f.animate_boss_target(_mark, k)

func _clear_mark() -> void:
	if _mark and is_instance_valid(_mark): _mark.queue_free()
	_mark = null
	_mark_mat = null

func die() -> void:
	_clear_mark()
	super()

func animate(_delta: float) -> void:
	if body == null: return
	var st := 0
	var k := 0.0
	match state:
		S.CROUCH:
			st = 1
			k = 1.0 - clampf(timer / 0.55, 0.0, 1.0)
			body.scale = Vector3(1.0 + 0.25 * k, 1.0 - 0.35 * k, 1.0 + 0.25 * k)
		S.AIR:
			st = 2
			k = clampf(air_t, 0.0, 1.0)
			body.scale = Vector3(0.9, 1.2, 0.9)
		S.LAND:
			st = 3
			k = 1.0 - clampf(timer / 0.6, 0.0, 1.0)
			body.scale = Vector3(1.0 + 0.3 * (1.0 - k), 1.0 - 0.3 * (1.0 - k), 1.0 + 0.3 * (1.0 - k))
		_:
			body.scale = Vector3.ONE * (1.0 + sin(t * 8.0) * 0.04)
	if model: fx_anim("animate_knoedel", [st, k])
