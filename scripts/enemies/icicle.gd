extends Node3D
## Eiszapfen (Zapfen-Moewe / Versus-Hazard): Ansage-Ring tell s am Boden, Zapfen faellt sichtbar von oben,
## Einschlag: Schaden in r (Herzen, schiebt weg vom Zentrum), danach kleine Eisflaeche (patch_life s, 0 = keine).
## Hooks: Fx.build_eiszapfen() (Spitze nach unten), Fx.zapfen_impact(pos, r) / Sfx "ez_tell", "ez_impact"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const PATCH := preload("res://scripts/enemies/ice_patch.gd")
const DROP_H := 7.0
var r := 1.1
var tell := 1.0
var damage := 0.7
var patch_life := 3.0
var source: Node = null
var t := 0.0
var _ring: MeshInstance3D
var _mat: StandardMaterial3D
var _zap: Node3D

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", r + 0.3)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.6, 0.9, 1.0, 0.35)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.02; cm.radial_segments = 20
	_ring = MeshInstance3D.new()
	if not FxModels._HL: _ring.mesh = cm
	_ring.material_override = _mat
	_ring.position.y = 0.03
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var f := EB.al("Fx")
	if f and f.has_method("build_eiszapfen"):
		var v = f.build_eiszapfen()
		if v is Node3D: _zap = v
	if not (_zap is Node3D):
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new(); c.top_radius = 0.22; c.bottom_radius = 0.0; c.height = 1.1
		if not FxModels._HL: mi.mesh = c
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.8, 0.95, 1.0); m.metallic = 0.3; m.roughness = 0.1
		m.emission_enabled = true; m.emission = Color(0.5, 0.8, 1.0); m.emission_energy_multiplier = 0.4
		mi.material_override = m
		_zap = mi
	add_child(_zap)
	_zap.position.y = DROP_H
	EB.call_al("Sfx", "play", ["ez_tell", global_position])

func _physics_process(delta: float) -> void:
	t += delta
	var k := clampf(t / tell, 0.0, 1.0)
	_ring.scale = Vector3(0.3 + 0.7 * k, 1.0, 0.3 + 0.7 * k)
	_mat.albedo_color.a = 0.25 + 0.35 * absf(sin(t * (8.0 + 10.0 * k)))
	# erst haengen, im letzten Drittel fallen
	var fk := clampf((k - 0.65) / 0.35, 0.0, 1.0)
	_zap.position.y = 0.55 + (DROP_H - 0.55) * (1.0 - fk * fk)
	if t < tell: return
	_impact()

func _impact() -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	var c := global_position
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("alive") == false: continue
		if EB.flat(p.global_position - c).length() < r + 0.35:
			EB.hurt_player(p, damage, c)
	EB.call_al("Sfx", "play", ["ez_impact", c])
	var f := EB.al("Fx")
	if f and f.has_method("zapfen_impact"): f.zapfen_impact(c, r)
	else: EB.call_al("Fx", "burst", [c + Vector3.UP * 0.3, Color(0.8, 0.95, 1.0), 10])
	if patch_life > 0.0 and get_parent():
		var pt: Node3D = PATCH.new()
		pt.size = Vector2(r * 1.6, r * 1.6)
		pt.life = patch_life
		pt.grip = 0.25
		pt.position = Vector3(c.x, 0.0, c.z)
		get_parent().add_child(pt)
	queue_free()
