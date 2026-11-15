extends Node3D
## Hustenwolke: 3D-Volumen, treibt, waechst, schadet Spielern bei Kontakt.
const EB := preload("res://scripts/enemies/enemy_base.gd")
var vel := Vector3.ZERO
var life := 3.0
var max_life := 3.0
var r := 0.4
var max_r := 1.6
var damage := 1.0
var _hit := {}
var _t := 0.0
var _blobs: Array[MeshInstance3D] = []
var _mat: StandardMaterial3D
var _model: Node3D = null
var tint := Color(0.6, 0.85, 0.35)
var use_art := true
var drift_damp := 2.5

func _ready() -> void:
	add_to_group("enemy_projectiles")
	max_life = life
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(tint, 0.6)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var f := EB.al("Fx")
	if use_art and f and f.has_method("build_cough_cloud"):
		_model = f.build_cough_cloud(1.0)
		add_child(_model)
		return
	for i in 5:
		var mi := MeshInstance3D.new()
		if DisplayServer.get_name() != "headless": mi.mesh = EB.sphere(1.0)   # Dummy-Renderer: "m is null"
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_blobs.append(mi)

func _physics_process(delta: float) -> void:
	_t += delta
	position += vel * delta
	vel = vel.move_toward(Vector3.ZERO, drift_damp * delta)
	r = minf(r + 0.6 * delta, max_r)
	life -= delta
	if life <= 0:
		queue_free()
		return
	if _model:
		_model.scale = Vector3.ONE * r * clampf(life * 2.0, 0.2, 1.0)
		_model.rotation.y += delta
	else:
		_mat.albedo_color.a = clampf(life, 0.0, 1.0) * 0.6
	for i in _blobs.size():
		var ang := _t * 1.5 + i * TAU / 5.0
		var b := _blobs[i]
		b.position = Vector3(cos(ang), 0.3 * sin(ang * 2.0), sin(ang)) * r * 0.45
		b.scale = Vector3.ONE * r * (0.55 + 0.1 * sin(_t * 4.0 + i))
	for p in get_tree().get_nodes_in_group("players"):
		if _hit.has(p) or not (p is Node3D) or p.is_in_group("downed"): continue
		var d: Vector3 = p.global_position - global_position
		d.y = 0
		if d.length() < r + 0.4:
			_hit[p] = true
			EB.hurt_player(p, damage, self)
