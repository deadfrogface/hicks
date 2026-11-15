extends "res://scripts/enemies/enemy_base.gd"
## Pfefferminz-Geist (ab Welle 8): kuehle Minz-Aura (3 m) zieht Spielern Hitze ab,
## Beruehrung = Kaelteschock (-35 Hitze). Frost-Panzer: Schuesse unter 50 % Hitze
## machen nur 35 % Schaden, heisse Schuesse 130 % -> Chili essen!
const AURA_R := 3.0
var aura: MeshInstance3D
var orbit := 1.0
var _pop_cd := 0.0

func _init() -> void:
	max_hp = 7.0
	speed = 2.6
	radius = 0.7
	color = Color(0.55, 1.0, 0.8, 0.9)
	contact_damage = 0.5
	score = 35
	hover = 1.3

func _ready() -> void:
	super()
	collision_mask = 0
	sfx("mint_spawn")
	orbit = 1.0 if randf() < 0.5 else -1.0

func build_visual() -> void:
	if not use_model("build_mint_ghost"):
		part(sphere(radius), Vector3(0, radius, 0), color)
		var cone := CylinderMesh.new()
		cone.top_radius = radius
		cone.bottom_radius = radius * 0.15
		cone.height = 0.9
		part(cone, Vector3(0, 0.1, 0), color)
		for x in [-0.22, 0.22]:
			part(sphere(0.1), Vector3(x, radius + 0.15, -radius * 0.85), Color(0.1, 0.3, 0.25))
		# Minzblatt auf dem Kopf
		part(sphere(0.25), Vector3(0.15, radius * 2.0 + 0.05, 0), Color(0.2, 0.75, 0.35), Vector3(1.4, 0.25, 0.7))
	aura = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = AURA_R; cm.bottom_radius = AURA_R; cm.height = 0.03
	if not FxModels._HL: aura.mesh = cm
	aura.material_override = mat(Color(0.5, 1.0, 0.85, 0.18), true)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.top_level = true
	add_child(aura)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	var h = source.get("heat") if typeof(source) == TYPE_OBJECT and is_instance_valid(source) else null
	if h != null:
		if float(h) < 50.0:
			amount *= 0.35
			if _pop_cd <= 0.0:
				_pop_cd = 1.2
				call_al("Fx", "pop_text", [global_position + Vector3.UP * 2.2, "ZU KALT! CHILI!", Color(0.6, 1, 0.9)])
		else:
			amount *= 1.3
	super.take_damage(amount, source)

func think(delta: float) -> Vector3:
	_pop_cd -= delta
	var p := nearest_player()
	if p == null: return Vector3.ZERO
	for pl in alive_players():
		if to_player(pl).length() < AURA_R and pl.get("heat") != null:
			pl.heat = maxf(0.0, pl.heat - 12.0 * delta)
			call_al("Sfx", "set_frost", [pl.get("pid") if pl.get("pid") != null else 0, 0.5, pl])
	var to := to_player(p)
	var d := to.length()
	var dir := to.normalized()
	if d < 2.0:
		return dir * speed * 1.4   # rein fuer den Kaelteschock
	if d < 5.0:
		return (dir.cross(Vector3.UP) * orbit + dir * 1.2).normalized() * speed
	return dir * speed

func _physics_process(delta: float) -> void:
	var cd := _contact_cd
	super._physics_process(delta)
	if dead: return
	if cd <= 0.0 and _contact_cd > 0.0:
		# hat gerade beruehrt -> Kaelteschock
		for pl in alive_players():
			if to_player(pl).length() < radius + 0.8 and pl.get("heat") != null:
				pl.heat = maxf(0.0, pl.heat - 35.0)
				if pl.has_method("frost"): pl.frost(1.5)
				call_al("Fx", "pop_text", [pl.global_position + Vector3.UP * 2.0, "BRRR!", Color(0.6, 1, 0.9)])
				call_al("Fx", "burst", [pl.global_position + Vector3.UP, Color(0.7, 1, 0.9), 10])
				sfx("mint_frost_hit")

func animate(_delta: float) -> void:
	if aura:
		aura.global_position = Vector3(global_position.x, 0.04, global_position.z)
		var s := 1.0 + sin(t * 2.5) * 0.06
		aura.scale = Vector3(s, 1, s)

func sfx(n: String) -> void:
	super.sfx("mint_die" if n == "enemy_die" or n == "elite_die" else n)
