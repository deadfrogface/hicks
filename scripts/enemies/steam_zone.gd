extends Node3D
## Suppenkasper: Dampf-Zone (Suppenpfuetze). Wer drin steht: +heat_rate Hitze/s. Verdampft nach life s.
## Hooks: Fx.build_steam_zone(r) / Sfx loop "steam_hiss"
const EB := preload("res://scripts/enemies/enemy_base.gd")
var r := 1.8
var life := 4.0
var heat_rate := 18.0
var t := 0.0
var _pop := {}
var _mat: StandardMaterial3D

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", r + 0.2)
	var f := EB.al("Fx")
	var v = f.build_steam_zone(r) if f and f.has_method("build_steam_zone") else null
	if v is Node3D:
		add_child(v)
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.03; cm.radial_segments = 20
		if not FxModels._HL: mi.mesh = cm
		mi.position.y = 0.03
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.95, 0.6, 0.25, 0.5)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	EB.call_al("Sfx", "loop_start", ["steam_hiss", self, life + 1.0])

func _exit_tree() -> void:
	EB.call_al("Sfx", "loop_stop", [self])

func _physics_process(delta: float) -> void:
	t += delta
	if _mat: _mat.albedo_color.a = 0.5 * clampf((life - t) / 1.0, 0.0, 1.0)
	if fmod(t, 0.4) < delta: EB.call_al("Fx", "burst", [global_position + Vector3(randf_range(-r, r) * 0.6, 0.2, randf_range(-r, r) * 0.6), Color(1, 1, 1, 0.6), 2])
	if t > life:
		queue_free()
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("dead") == true or p.is_in_group("downed"): continue
		if EB.flat(p.global_position - global_position).length() > r: continue
		if p.get("heat") != null: p.heat = minf(100.0, p.heat + heat_rate * delta)
		var k := p.get_instance_id()
		if t - float(_pop.get(k, -9.0)) > 1.2:
			_pop[k] = t
			EB.call_al("Fx", "pop_text", [p.global_position + Vector3.UP * 2.0, "HEISS!", Color(1, 0.6, 0.2)])
