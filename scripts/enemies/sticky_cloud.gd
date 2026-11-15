extends Node3D
## Zuckerwatte-Zausel: Klebe-Wolke. Wer drin steht wird gebremst: player.sticky(0.35) (Core), sonst frost(0.35).
## Hooks: Fx.build_sticky_cloud(r) / Sfx loop "zw_cloud"
const EB := preload("res://scripts/enemies/enemy_base.gd")
var r := 2.4
var life := 5.0
var t := 0.0
var _pop := {}
var _mat: StandardMaterial3D
var _v: Node3D

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", r + 0.2)
	var f := EB.al("Fx")
	var v = f.build_sticky_cloud(r) if f and f.has_method("build_sticky_cloud") else null
	if v is Node3D:
		_v = v
		add_child(v)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 0.8; sm.radial_segments = 16; sm.rings = 6
		if not FxModels._HL: mi.mesh = sm
		mi.position.y = 0.3
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(1.0, 0.7, 0.9, 0.4)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	EB.call_al("Sfx", "loop_start", ["zw_cloud", self, life + 1.0])

func _exit_tree() -> void:
	EB.call_al("Sfx", "loop_stop", [self])

func _physics_process(delta: float) -> void:
	t += delta
	var fade := clampf((life - t) / 1.0, 0.0, 1.0)
	if _mat: _mat.albedo_color.a = 0.4 * fade
	if _v: _v.scale = Vector3.ONE * maxf(0.05, fade)
	if t > life:
		queue_free()
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("dead") == true or p.is_in_group("downed"): continue
		if EB.flat(p.global_position - global_position).length() > r: continue
		if p.has_method("sticky"): p.sticky(0.35)
		elif p.has_method("frost"): p.frost(0.35)
		var k := p.get_instance_id()
		if t - float(_pop.get(k, -9.0)) > 1.2:
			_pop[k] = t
			EB.call_al("Fx", "pop_text", [p.global_position + Vector3.UP * 2.0, "KLEBT!", Color(1, 0.6, 0.85)])
