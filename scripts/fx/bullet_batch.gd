class_name FxBulletBatch
extends Node3D
## Perf: zeichnet ALLE normalen Schrotkugeln (Kugel + Leuchtschweif) per MultiMesh – je Farbe 2 Draws pro
## Ansicht statt 2 Draws pro Kugel (4P: 4 x 7-10 Schrot pro Hicks x 4 Ansichten).
## Kugeln selbst tragen nur einen leeren Platzhalter (bullet_proxy.gd), der sich hier an-/abmeldet.
## Optik wie bullet_mega.gd/_add_trail: Kugel r 0.15 bei +0.5 m, Schweif-Kegel waechst in ~0.08 s auf 1 m.

static var _inst: FxBulletBatch = null
var _items: Array = []   # untyped: Platzhalter koennen frei werden
var _sets := {}          # Farbe(html) -> [MultiMeshInstance3D Kugeln, MultiMeshInstance3D Schweife]
static var _ball_mesh: SphereMesh
static var _trail_mesh: CylinderMesh

static func register(p: Node3D) -> void:
	if not is_instance_valid(_inst) or _inst.is_queued_for_deletion():
		_inst = FxBulletBatch.new()
		_inst.name = "FxBulletBatch"
		var host := p.get_parent().get_parent() if p.get_parent() else null
		if host == null:
			return
		host.add_child.call_deferred(_inst)
	_inst._items.append(p)

static func unregister(p: Node3D) -> void:
	if is_instance_valid(_inst):
		_inst._items.erase(p)

func _set_for(col: Color) -> Array:
	var key := col.to_html()
	if _sets.has(key):
		return _sets[key]
	if _ball_mesh == null:
		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = 0.15
		_ball_mesh.height = 0.3
		_ball_mesh.radial_segments = 10
		_ball_mesh.rings = 5
		_trail_mesh = CylinderMesh.new()
		_trail_mesh.top_radius = 0.11
		_trail_mesh.bottom_radius = 0.0
		_trail_mesh.height = 1.0
		_trail_mesh.radial_segments = 6
		_trail_mesh.rings = 1
	var bm := FxModels.mat(col.lightened(0.3), 0.2, 2.0)
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.albedo_color = Color(col.lightened(0.2), 0.4)
	var out := []
	for k in 2:
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _ball_mesh if k == 0 else _trail_mesh
		mm.instance_count = 32
		mm.visible_instance_count = 0
		mmi.multimesh = mm
		mmi.material_override = bm if k == 0 else tm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 100, 400))   # nie wegcullen
		add_child(mmi)
		out.append(mmi)
	_sets[key] = out
	return out

func _process(_d: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var groups := {}
	var alive: Array = []
	for p in _items:
		if not is_instance_valid(p) or not (p as Node3D).is_inside_tree():
			continue
		alive.append(p)
		var key: String = p.get("color_key")
		if not groups.has(key):
			groups[key] = []
		groups[key].append(p)
	_items = alive
	for key in _sets:
		if not groups.has(key):
			for mmi in _sets[key]:
				(mmi as MultiMeshInstance3D).multimesh.visible_instance_count = 0
	for key in groups:
		var arr: Array = groups[key]
		var pair := _set_for(Color.html(key))
		var mb: MultiMesh = (pair[0] as MultiMeshInstance3D).multimesh
		var mt: MultiMesh = (pair[1] as MultiMeshInstance3D).multimesh
		if mb.instance_count < arr.size():
			var cap := maxi(arr.size(), mb.instance_count * 2)
			mb.instance_count = cap
			mt.instance_count = cap
		var nt := 0
		for i in arr.size():
			var p := arr[i] as Node3D
			var c := p.global_position + Vector3(0, 0.5, 0)
			mb.set_instance_transform(i, Transform3D(Basis(), c))
			var b := p.get_parent()
			var vv = b.get("vel") if b else null
			var v3: Vector3 = vv if vv is Vector3 else Vector3.ZERO
			if v3.length_squared() > 0.01:
				var dir := v3.normalized()
				var ln := minf((now - float(p.get("born"))) * 12.0, 1.0)
				var bx := dir.cross(Vector3.UP).normalized()
				if bx == Vector3.ZERO:
					bx = Vector3.RIGHT
				mt.set_instance_transform(nt, Transform3D(Basis(bx, dir * ln, bx.cross(dir)), c - dir * ln * 0.5))
				nt += 1
		mb.visible_instance_count = arr.size()
		mt.visible_instance_count = nt
