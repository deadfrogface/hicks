extends Node3D
## Haengt an jedem Bullet-Modell. Ist der Eltern-Bullet `mega`, wird er zum MEGA-HICKS aufgeruestet:
## Halo-Ringe, Glut-Kern, Funkenschweif. Sonst sofort inaktiv.
var _halo: Node3D
var _t := 0.0

func _ready() -> void:
	var b := get_parent()
	if b == null or not ("mega" in b) or not bool(b.get("mega")):
		_add_trail(b)
		return
	var col: Color = b.get("color") if b.get("color") is Color else Color.WHITE
	var ball := get_node_or_null("Ball") as Node3D
	var y := ball.position.y if ball else 0.5
	var hot := FxModels.mat(Color(1, 0.95, 0.8), 0.2, 4.0)
	var core := FxModels.sphere(self, "Core", 0.08, Vector3(0, y, 0), hot)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo = Node3D.new()
	_halo.position = Vector3(0, y, 0)
	add_child(_halo)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(col.lightened(0.4), 0.8)
	for k in 2:
		var r := MeshInstance3D.new()
		if DisplayServer.get_name() != "headless":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.2
			tm.outer_radius = 0.25
			tm.rings = 16
			tm.ring_segments = 6
			if not FxModels._HL: r.mesh = tm
		r.material_override = rm
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.rotation = Vector3(PI / 2, 0, 0) if k == 0 else Vector3(PI / 2, PI / 2, 0)
		_halo.add_child(r)
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.position = Vector3(0, y, 0)
	p.amount = 24
	p.lifetime = 0.35
	p.local_coords = false
	p.direction = Vector3(0, 0, 1)
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3.ZERO
	var m := SphereMesh.new()
	m.radius = 0.06
	m.height = 0.12
	m.radial_segments = 6
	m.rings = 3
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not FxModels._HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 0.9, 1))
	g.add_point(0.3, col.lightened(0.3))
	g.set_color(g.get_point_count() - 1, Color(col, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1.0))
	cv.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = cv
	add_child(p)

## Schweif fuer normale Kugeln: 1 gestreckter Kegel nach hinten, Material pro Farbe geteilt
static var _trail_mats := {}
static var _trail_mesh: CylinderMesh
var _trail: MeshInstance3D
var _ty := 0.5
func _add_trail(b: Node) -> void:
	if b == null or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var col: Color = b.get("color") if b.get("color") is Color else Color.WHITE
	var key := col.to_html()
	if not _trail_mats.has(key):
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.albedo_color = Color(col.lightened(0.2), 0.4)
		_trail_mats[key] = mt
	if _trail_mesh == null:
		_trail_mesh = CylinderMesh.new()
		_trail_mesh.top_radius = 0.11; _trail_mesh.bottom_radius = 0.0; _trail_mesh.height = 1.0
		_trail_mesh.radial_segments = 6; _trail_mesh.rings = 1
	_trail = MeshInstance3D.new()
	if not FxModels._HL: _trail.mesh = _trail_mesh
	_trail.material_override = _trail_mats[key]
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ball := get_node_or_null("Ball") as Node3D
	_ty = ball.position.y if ball else 0.5
	_trail.position = Vector3(0, _ty, 0)
	_trail.scale = Vector3(1, 0.01, 1)
	add_child(_trail)

func _process(d: float) -> void:
	_t += d
	if _trail:
		var b := get_parent()
		var vv = b.get("vel") if b else null
		var v3: Vector3 = vv if vv is Vector3 else Vector3.ZERO
		if v3.length_squared() > 0.01:
			var dir := v3.normalized()
			var ln := minf(_t * 12.0, 1.0)
			var bx := dir.cross(Vector3.UP).normalized()
			if bx == Vector3.ZERO:
				bx = Vector3.RIGHT
			_trail.global_basis = Basis(bx, dir * ln, bx.cross(dir))
			_trail.global_position = global_position + Vector3(0, _ty, 0) - dir * ln * 0.5
		return
	if _halo:
		_halo.rotation.z = _t * 14.0
		var s := 1.0 + sin(_t * 30.0) * 0.12
		_halo.scale = Vector3(s, s, s)
