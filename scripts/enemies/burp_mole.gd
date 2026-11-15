extends "res://scripts/enemies/enemy_base.gd"
## Ruelps-Maulwurf (ab Welle 5): graebt sich ein (unverwundbar, Erdhuegel-Spur),
## schleicht unter den Spieler, roter Ring warnt 0,8 s, dann bricht er mit einem
## Ruelps-Schockring hoch. Danach 1,8 s benommen an der Oberflaeche = Trefferfenster.
enum S { DIG, WARN, POP, DAZED }
var state := S.DAZED
var timer := 1.0
var target := Vector3.ZERO
var marker: MeshInstance3D
var mound: MeshInstance3D
var body: Node3D
var depth := 0.0   # 0 = oben, 1 = unter der Erde
var blast_r := 1.7

func _init() -> void:
	max_hp = 5.0
	speed = 6.5
	radius = 0.7
	color = Color(0.45, 0.55, 0.3)
	contact_damage = 1.0
	score = 30

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if not use_model("build_mole"):
		var fur := color
		part(sphere(0.7), Vector3(0, 0.6, 0), fur, Vector3(1.0, 0.85, 1.25), body)
		part(sphere(0.18), Vector3(0, 0.65, -0.85), Color(1.0, 0.55, 0.65), Vector3.ONE, body)
		for x in [-0.22, 0.22]:
			part(sphere(0.06), Vector3(x, 0.9, -0.7), Color.BLACK, Vector3.ONE, body)
			part(sphere(0.2), Vector3(x * 2.4, 0.3, -0.55), Color(0.95, 0.85, 0.75), Vector3(1.2, 0.4, 0.9), body)
	else:
		model.reparent(body)
	mound = MeshInstance3D.new()
	var mm := SphereMesh.new(); mm.radius = 0.7; mm.height = 0.7
	if not FxModels._HL: mound.mesh = mm
	mound.material_override = mat(Color(0.35, 0.25, 0.18))
	mound.scale = Vector3(1.0, 0.5, 1.0)
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mound)
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = blast_r; cm.bottom_radius = blast_r; cm.height = 0.04
	if not FxModels._HL: marker.mesh = cm
	marker.material_override = mat(Color(1, 0.2, 0.15, 0.4), true)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visible = false
	marker.top_level = true
	add_child(marker)

func _ready() -> void:
	super._ready()
	sfx("mole_emerge")

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	if depth > 0.5: return   # unter der Erde: Treffer prallen ab
	if state == S.DAZED: amount *= 1.5
	super.take_damage(amount, source)

func think(delta: float) -> Vector3:
	timer -= delta
	var p := nearest_player()
	match state:
		S.DIG:
			contact_damage = 0.0
			if p == null: return Vector3.ZERO
			var to := to_player(p)
			if timer <= 0.0 or to.length() < 0.8:
				state = S.WARN
				timer = 0.8
				target = flat(global_position)
				marker.global_position = target + Vector3.UP * 0.03
				blast_r = 2.4 if has_meta("elite") else 1.7
				marker.scale = Vector3(blast_r / 1.7, 1, blast_r / 1.7)
				marker.visible = true
				sfx("mole_warn")
				return Vector3.ZERO
			return to.normalized() * speed
		S.WARN:
			marker.visible = fmod(timer, 0.16) > 0.06
			if timer <= 0.0: _pop()
			return Vector3.ZERO
		S.POP:
			if timer <= 0.0:
				state = S.DAZED
				timer = 1.8
				call_al("Sfx", "loop_start", ["mole_dazed", self, 1.8])
			return Vector3.ZERO
		S.DAZED:
			contact_damage = 0.0
			if timer <= 0.0:
				state = S.DIG
				timer = randf_range(2.2, 3.4)
				sfx("mole_dig")
				call_al("Sfx", "loop_stop", [self])
			return Vector3.ZERO
	return Vector3.ZERO

func _pop() -> void:
	state = S.POP
	timer = 0.35
	marker.visible = false
	contact_damage = 1.0
	var dmg := 1.5 * (1.5 if has_meta("elite") else 1.0)
	for pl in alive_players():
		var d := flat(pl.global_position - global_position)
		if d.length() < blast_r + 0.4:
			hurt_player(pl, dmg, self)
			call_al("Inputs", "rumble_event", [pl.get("pid") if pl.get("pid") != null else 0, "spit_hit"])
	call_al("Fx", "ring", [global_position + Vector3.UP * 0.1, Color(0.6, 0.45, 0.3), blast_r * 40.0])
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 2.0, "GRAAH!", Color(0.7, 0.9, 0.4)])
	fx_burst(Color(0.4, 0.3, 0.2), 10)
	fx_shake(0.15)
	sfx("mole_burp")

func animate(delta: float) -> void:
	var want := 1.0 if state in [S.DIG, S.WARN] else 0.0
	depth = move_toward(depth, want, delta * (6.0 if want < depth else 3.0))
	body.position.y = -1.4 * depth + (0.3 if state == S.POP else 0.0)
	body.visible = depth < 0.95
	mound.visible = depth > 0.3
	var k := 0.6 + 0.4 * depth
	mound.scale = Vector3(k, k * (0.5 + sin(t * 18.0) * 0.08), k)
	if state == S.DAZED:
		body.rotation.z = sin(t * 9.0) * 0.25
	else:
		body.rotation.z = 0.0

func die() -> void:
	call_al("Sfx", "loop_stop", [self])
	super.die()

func can_elite_move() -> bool:
	return state == S.DAZED
