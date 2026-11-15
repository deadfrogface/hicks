extends Node3D
## Eiskoenig: Frost-Kreis am Boden. tell s Ansage (Ring waechst), dann: wer drin ist -> frost + Schaden,
## danach bleibt eine Eisflaeche (life s).
## Hooks: Fx.build_freeze_circle(r), animate_freeze_circle(m, charge, frozen), freeze_burst(pos, r) / Sfx "ek_frost"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const PATCH := preload("res://scripts/enemies/ice_patch.gd")
var r := 1.8
var tell := 1.0
var damage := 0.6
var freeze := 1.5
var life := 6.0
var t := 0.0
var _ring: MeshInstance3D
var _fill: MeshInstance3D
var _mat: StandardMaterial3D
var _model: Node3D

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", r + 0.3)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.55, 0.85, 1.0, 0.35)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.02; cm.radial_segments = 24
	_ring = MeshInstance3D.new()
	if not FxModels._HL: _ring.mesh = cm
	_ring.material_override = _mat
	_ring.position.y = 0.03
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var f := EB.al("Fx")
	if f and f.has_method("build_freeze_circle"):
		var v = f.build_freeze_circle(r)
		if v is Node3D:
			_model = v
			add_child(v)

func _physics_process(delta: float) -> void:
	t += delta
	var k := clampf(t / tell, 0.0, 1.0)
	_ring.scale = Vector3(0.3 + 0.7 * k, 1.0, 0.3 + 0.7 * k)
	_mat.albedo_color.a = 0.25 + 0.35 * absf(sin(t * (8.0 + 10.0 * k)))
	if _model: EB.call_al("Fx", "animate_freeze_circle", [_model, k, false])
	if k < 1.0: return
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p) and p.get("dead") != true and not p.is_in_group("downed"):
			if EB.flat(p.global_position - global_position).length() < r + 0.3:
				EB.hurt_player(p, damage, self)
				if p.has_method("frost"): p.frost(freeze)
	var pt: Node3D = PATCH.new()
	pt.size = Vector2(r * 2.0, r * 2.0)
	pt.life = life
	pt.position = Vector3(global_position.x, 0.0, global_position.z)
	get_parent().add_child(pt)
	EB.call_al("Sfx", "play", ["ek_frost", global_position])
	var f := EB.al("Fx")
	if f and f.has_method("freeze_burst"): f.freeze_burst(global_position, r)
	else: EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, Color(0.7, 0.9, 1.0), 14])
	queue_free()
