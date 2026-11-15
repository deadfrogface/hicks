extends Node3D
## Eisdiele: Eisflaeche. Wer drauf steht rutscht (player.slip), Bots meiden sie leicht.
## life < 0 = bleibt; sonst schmilzt sie nach life s weg (Softeis-Pfuetze).
## Hooks: Fx.build_ice_patch(r) (rund, wird auf size skaliert) / Sfx "ice_slip"
const EB := preload("res://scripts/enemies/enemy_base.gd")
var size := Vector2(3.6, 2.4)
var life := -1.0
var grip := 0.12
var t := 0.0
var _pop := {}
var _m: StandardMaterial3D
var _vis: Node3D

func _ready() -> void:
	add_to_group("hazards")
	add_to_group("ice_hazards")
	if life < 0.0: add_to_group("eis_hazards")
	set_meta("hazard_r", minf(size.x, size.y) * 0.4)
	var f := EB.al("Fx")
	if f and f.has_method("build_ice_patch"):
		_vis = f.build_ice_patch(0.5)
		if _vis is Node3D: _vis.scale = Vector3(size.x, 1.0, size.y)
	if not (_vis is Node3D):
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.5; cm.bottom_radius = 0.5; cm.height = 0.02; cm.radial_segments = 24
		if not FxModels._HL: mi.mesh = cm
		mi.scale = Vector3(size.x, 1.0, size.y)
		_m = StandardMaterial3D.new()
		_m.albedo_color = Color(0.75, 0.92, 1.0, 0.55)
		_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_m.metallic = 0.3; _m.roughness = 0.05
		_m.emission_enabled = true; _m.emission = Color(0.5, 0.8, 1.0); _m.emission_energy_multiplier = 0.3
		mi.material_override = _m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vis = mi
	_vis.position.y = 0.02
	add_child(_vis)

func on(p: Node3D) -> bool:
	var l := to_local(p.global_position)
	var nx := l.x / (size.x * 0.5); var nz := l.z / (size.y * 0.5)
	return nx * nx + nz * nz < 1.0

func _physics_process(delta: float) -> void:
	t += delta
	if _m: _m.emission_energy_multiplier = 0.3 + 0.15 * sin(t * 2.0)
	if life >= 0.0 and t > life:
		scale = scale.move_toward(Vector3.ONE * 0.05, delta * 2.0)
		if scale.x <= 0.06: queue_free()
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("dead") == true: continue
		if not on(p): continue
		if p.has_method("slip"): p.slip(0.3, grip)
		var k := p.get_instance_id()
		if t - float(_pop.get(k, -9.0)) > 2.0 and p.get("velocity") is Vector3 and EB.flat(p.velocity).length() > 2.0:
			_pop[k] = t
			EB.call_al("Sfx", "play", ["ice_slip", p.global_position])
