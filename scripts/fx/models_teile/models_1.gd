extends RefCounted
## Teil 1 von res://scripts/fx/models.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/models.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

const OUTLINE := Color(0.06, 0.03, 0.08)
## Outline-Standard (Inverted Hull): eine Tinte, wenige Breiten. Fx.build_* nutzt nur diese.
const INK := Color(0.08, 0.04, 0.1)        # dunkles Lila-Navy fuer alles
const INK_ICE := Color(0.05, 0.08, 0.22)   # Eisdiele-Gegner (kaltes Navy)
const OL_CHAR := 0.035    # Spieler, Gegner, Minibosse
const OL_PICK := 0.03     # Pickups, Geschosse, Kleinkram
const OL_PROP := 0.035    # Arena-Props, Deckung, Buden
const OL_BOSS := 0.055    # Bosse (Mesh-Skalierung > 2)
const TIER2 := Color(0.32, 0.92, 1.0)  # Ebene-2-Marker, themenunabhaengig lesbar

static func mat(c: Color, rough := 0.6, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

## Gesichts-Details (Augen, Pupillen, Mund, Zaehne, Wunden, Leucht-Augen): toon-los und OHNE Outline,
## sonst frisst die Hull winzige Kugeln (Pupille r 0.02 + 0.035 Outline = schwarzer Klecks).
static func detail(c: Color, rough := 0.5, emit := 0.0) -> StandardMaterial3D:
	var m := mat(c, rough, emit)
	m.set_meta("no_ol", true)
	return m

## Toon ohne Outline (Nase/Brauen auf dem Gesicht: Hull wuerde Ringe quer uebers Gesicht ziehen)
static func toon_detail(c: Color) -> StandardMaterial3D:
	var m := toon(c)
	m.set_meta("no_ol", true)
	return m

static func toon(c: Color) -> StandardMaterial3D:
	var m := mat(c, 0.9)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = 0.4
	return m

## Perf: statische Mesh-Kinder (ohne eigene Kinder) zu einem Mesh mit 1 Surface pro Material-Look verschmelzen
const MERGE_SKIP := ["Stripes", "Leaf", "Ball", "Dome", "Glob", "Mouth", "Jaw", "Nose", "Gun", "Muzzle", "Flame", "Steam", "Spin", "Slime", "Lamp", "Stars", "Face", "Shirt", "Belly"]

static func _mat_key(m: Material) -> String:
	var b := m as BaseMaterial3D
	if b == null or b.albedo_texture != null or b.vertex_color_use_as_albedo:
		return ""
	return str(b.transparency) + ("|D" if b.has_meta("no_ol") else "") + "|%d|%s|%.2f|%.1f|%.1f|%d|%d|%d|%d" % [int(b.emission_enabled), b.emission.to_html(), b.emission_energy_multiplier, b.roughness, b.metallic, b.diffuse_mode, b.specular_mode, b.shading_mode, int(b.rim_enabled)]

## Farbe wandert in Vertex-Colors -> 1 Surface pro Material-Klasse statt pro Farbe
static func merge_static(node: Node3D, skip: Array = []) -> MeshInstance3D:
	if DisplayServer.get_name() == "headless":
		return null  # Dummy-Renderer hat keine Mesh-Daten
	var groups := {}
	var order: Array[String] = []
	var victims: Array[MeshInstance3D] = []
	var items: Array = []
	for ch in node.get_children():
		_collect_static(ch, Transform3D.IDENTITY, skip, items)
	for it: Array in items:
		var mi: MeshInstance3D = it[0]
		# Outline (next_pass) bleibt erhalten -> auch schon umrandete Deko laesst sich mergen (aus v1.3.0-perf-Branch)
		var np: Material = (mi.material_override as BaseMaterial3D).next_pass
		var k := _mat_key(mi.material_override) + "|np%d" % (np.get_instance_id() if np else 0)
		if not groups.has(k):
			var mm := (mi.material_override as BaseMaterial3D).duplicate() as BaseMaterial3D
			mm.vertex_color_use_as_albedo = true
			mm.albedo_color = Color.WHITE
			mm.next_pass = np
			if mi.material_override.has_meta("no_ol"):
				mm.set_meta("no_ol", true)
			groups[k] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "m": mm}
			order.append(k)
		var g: Dictionary = groups[k]
		var arr := mi.mesh.surface_get_arrays(0)
		var xf: Transform3D = it[1]
		var nb := xf.basis.inverse().transposed()
		var col := (mi.material_override as BaseMaterial3D).albedo_color
		var base := (g["v"] as PackedVector3Array).size()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for j in vs.size():
			g["v"].append(xf * vs[j])
			g["n"].append((nb * ns[j]).normalized() if j < ns.size() else Vector3.UP)
			g["c"].append(col)
		var ids = arr[Mesh.ARRAY_INDEX]
		if ids == null or (ids as PackedInt32Array).is_empty():
			for j in vs.size():
				g["i"].append(base + j)
		else:
			for j: int in (ids as PackedInt32Array):
				g["i"].append(base + j)
	for ch in node.get_children():
		if ch is MeshInstance3D and _static_ok(ch, skip):
			victims.append(ch as MeshInstance3D)
	if items.size() < 2:
		return null
	var am := ArrayMesh.new()
	for k: String in order:
		var g: Dictionary = groups[k]
		var out_arr := []
		out_arr.resize(Mesh.ARRAY_MAX)
		out_arr[Mesh.ARRAY_VERTEX] = g["v"]
		out_arr[Mesh.ARRAY_NORMAL] = g["n"]
		out_arr[Mesh.ARRAY_COLOR] = g["c"]
		out_arr[Mesh.ARRAY_INDEX] = g["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
		am.surface_set_material(am.get_surface_count() - 1, g["m"])
	for v: MeshInstance3D in victims:
		node.remove_child(v)
		v.free()
	var out := MeshInstance3D.new()
	out.name = "Merged"
	out.mesh = am
	node.add_child(out)
	return out

## Statischer Teilbaum: nur sichtbare MeshInstances mit Material, keine Animationsnamen
static func _static_ok(n: Node, skip: Array) -> bool:
	var mi := n as MeshInstance3D
	if mi == null or not mi.visible or mi.mesh == null or mi.material_override == null or _mat_key(mi.material_override) == "":
		return false
	var nm := String(mi.name)
	if skip.has(nm) or MERGE_SKIP.has(nm) or nm.begins_with("EyeBulb") or nm.findn("shadow") >= 0:
		return false
	for c in mi.get_children():
		if not _static_ok(c, skip):
			return false
	return true

static func _collect_static(n: Node, parent_xf: Transform3D, skip: Array, items: Array) -> void:
	if not _static_ok(n, skip):
		return
	var mi := n as MeshInstance3D
	var xf := parent_xf * mi.transform
	items.append([mi, xf])
	for c in mi.get_children():
		_collect_static(c, xf, skip, items)

## Ganzer Baum: jede Ebene einzeln (Animations-Pivots bleiben erhalten)
static func merge_tree(root: Node3D) -> Node3D:
	if DisplayServer.get_name() == "headless":
		return root
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "Node3D", true, false))
	for n in nodes:
		if is_instance_valid(n) and not (n is MeshInstance3D and (n as MeshInstance3D).get_child_count() == 0) and not (n is CPUParticles3D):
			merge_static(n as Node3D)
	# Kleinteile werfen keinen Schatten (spart Shadow-Draws pro View)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh and String(mi.name) != "Merged" and mi.mesh.get_aabb().size.length() * mi.scale.length() < 0.6:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## Toon-Outline (Inverted Hull) fuer alle opaken Meshes eines Modells
static var _outline_mats := {}
## 4P-Perf: Scenery-Outlines (Props, Plattformen, Rampen, Treppen, Bruecken, Arena-Deko, Marker) ab 3 Views aus.
## Registry: [WeakRef(Basis-Material), Outline-Material]; Fx._perf_tick schaltet per set_scenery_outlines.
static var _scen: Array = []
static var _scen_lite := false

static func set_scenery_outlines(lite: bool) -> void:
	if lite == _scen_lite:
		return
	_scen_lite = lite
	var keep: Array = []
	for row in _scen:
		var m = (row[0] as WeakRef).get_ref()
		if m == null or not (m is Material):
			continue
		(m as Material).next_pass = null if lite else (row[1] as Material)
		keep.append(row)
	_scen = keep

## Restart-Leak: tote Registry-Zeilen (Material mit alter Szene freigegeben) entfernen
static func prune_scenery() -> void:
	var keep: Array = []
	for row in _scen:
		var m = (row[0] as WeakRef).get_ref()
		if m != null and m is Material:
			keep.append(row)
	_scen = keep

static func _ol_set(m: Material, om: Material, scen: bool) -> void:
	if scen:
		_scen.append([weakref(m), om])
		m.next_pass = null if _scen_lite else om
	else:
		m.next_pass = om

## scen = Scenery (ab 3 Views ohne Outline), Figuren/Gegner/Pickups/Boss immer mit
static func outline(root: Node3D, w: float = OL_CHAR, c: Color = INK, force := false, scen := false) -> Node3D:
	var key := "%.3f%s" % [w, c.to_html()]
	if not _outline_mats.has(key):
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = c
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = w
		_outline_mats[key] = o
	var om: Material = _outline_mats[key]
	if not force:
		merge_tree(root)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if String(mi.name).findn("shadow") >= 0:
			continue
		if mi.material_override == null and mi.mesh is ArrayMesh:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si) as BaseMaterial3D
				if sm and not sm.has_meta("no_ol") and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and sm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and (sm.next_pass == null or force):
					_ol_set(sm, om, scen)
			continue
		var m := mi.material_override as BaseMaterial3D
		if m == null or m.has_meta("no_ol") or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		if m.next_pass == null or force:
			_ol_set(m, om, scen)
	return root

static var _HL := DisplayServer.get_name() == "headless"

## Figuren (geskinnt = 1 Draw) duerfen feiner tesselliert sein: humanoid() setzt _fine waehrend des Baus.
static var _fine := false
static func sphere(parent: Node3D, name: String, r: float, pos: Vector3, m: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	# Perf: 16x8 statt 24x12 (halbe Vertices; mit Toon-Outline doppelt relevant)
	s.radial_segments = 20 if _fine else (16 if r > 0.25 else 10)
	s.rings = 10 if _fine else (8 if r > 0.25 else 5)
	if not _HL:
		mi.mesh = s  # Dummy-Renderer spammt sonst mesh_get_surface_count
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, name: String, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var b := BoxMesh.new()
	b.size = size
	if not _HL:
		mi.mesh = b  # Dummy-Renderer spammt sonst mesh_get_surface_count
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func cyl(parent: Node3D, name: String, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 18 if _fine else (16 if maxf(r_top, r_bot) > 0.25 else 10)
	c.rings = 1
	if not _HL:
		mi.mesh = c  # Dummy-Renderer spammt sonst mesh_get_surface_count
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _eyes(parent: Node3D, y: float, z: float, spread: float, r: float) -> void:
	var white := mat(Color.WHITE, 0.3)
	var black := mat(OUTLINE, 0.2)
	for side: float in [-1.0, 1.0]:
		var e := sphere(parent, "Eye%d" % int(side), r, Vector3(side * spread, y, z), white)
		sphere(e, "Pupil", r * 0.5, Vector3(0, 0, -r * 0.7), black)

static func _shadow(parent: Node3D, r: float) -> void:
	var mi := contact_quad("Shadow", r * 1.1)
	mi.position.y = 0.02
	parent.add_child(mi)

## ---- X-Ray-Silhouette (Spieler hinter Turm/Deck/Tier-2): 1 Billboard-Quad pro Spieler, Mesh geteilt,
## Material pro Spielerfarbe gecacht. Sichtbar nur, wo Szenen-Tiefe deutlich vor dem Spieler liegt (Shader).
static var _xr_mesh: QuadMesh = null
static var _xr_mats := {}
static func xray_silhouette(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "FxXray"
	if _xr_mesh == null:
		_xr_mesh = QuadMesh.new()
		_xr_mesh.size = Vector2(1.1, 2.0)
	if not _HL:
		mi.mesh = _xr_mesh
	var key := col.to_html()
	if not _xr_mats.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/xray_silhouette.gdshader")
		sm.set_shader_parameter("col", col)
		sm.set_shader_parameter("half_size", Vector2(0.55, 1.0))
		sm.render_priority = 6
		_xr_mats[key] = sm
	mi.material_override = _xr_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	mi.position.y = 0.95
	return mi

## ---- Kontaktschatten: 1 Quad-Mesh + 1 Material geteilt (shaders/contact_shadow.gdshader) ----
## Pickups: Material pro Ringfarbe gecacht (Schatten + Bodenring in einem Quad). Hoehe -> contact_air().
static var _cs_mesh: QuadMesh = null
static var _cs_shader: Shader = null
static var _cs_mats := {}
static func _cs_mat(ring: Color, core: float, shade: float) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f" % [ring.to_html(), core, shade]
	if _cs_mats.has(key):
		return _cs_mats[key]
	if _cs_shader == null:
		_cs_shader = load("res://shaders/contact_shadow.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = _cs_shader
	sm.set_shader_parameter("ring_col", ring)
	sm.set_shader_parameter("core", core)
	sm.set_shader_parameter("shade", shade)
	sm.render_priority = 1   # ueber Rampen-Pfeilen, unter Beam/Warnmarken
	_cs_mats[key] = sm
	return sm

static func contact_quad(nm: String, r: float, ring := Color(1, 1, 1, 0), core := 0.9, shade := 0.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	if _cs_mesh == null:
		_cs_mesh = QuadMesh.new()
		_cs_mesh.size = Vector2(2.0, 2.0)
		_cs_mesh.orientation = PlaneMesh.FACE_Y
	if not _HL:
		mi.mesh = _cs_mesh
	mi.material_override = _cs_mat(ring, core, shade)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("cs_r", r)
	mi.scale = Vector3(r, r, r)
	return mi

## Radius r, Hoehe ueber Flaeche air (m) -> nur Skalierung (Rotation/Neigung bleibt).
static func contact_air(mi: Node3D, air: float) -> void:
	var r := float(mi.get_meta("cs_r")) if mi.has_meta("cs_r") else 1.0
	mi.scale = Vector3(r, r * (1.0 + clampf(air, 0.0, 3.0)), r)

## Spieler: runder Kerl mit Knarre. Kinder: Body (squash), Gun
static func player(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "PlayerModel"
	_shadow(root, 0.5)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.5
	root.add_child(body)
	var bm := toon(color)
	sphere(body, "Ball", 0.5, Vector3.ZERO, bm)
	sphere(body, "Cheek", 0.12, Vector3(0.3, -0.1, -0.38), mat(color.lerp(Color(1, 0.4, 0.4), 0.5), 0.8))
	_eyes(body, 0.12, -0.4, 0.17, 0.12)
	var mouth := sphere(body, "Mouth", 0.08, Vector3(0, -0.15, -0.46), mat(OUTLINE), Vector3(1.4, 0.5, 0.5))
	mouth.name = "Mouth"
	var gun := Node3D.new()
	gun.name = "Gun"
	gun.position = Vector3(0.45, 0.42, -0.1)
	root.add_child(gun)
	var metal := mat(Color(0.55, 0.55, 0.65), 0.3)
	metal.metallic = 0.6
	var barrel := cyl(gun, "Barrel", 0.08, 0.1, 0.7, Vector3(0, 0, -0.3), metal)
	barrel.rotation.x = PI / 2
	box(gun, "Grip", Vector3(0.12, 0.25, 0.15), Vector3(0, -0.15, 0.0), mat(OUTLINE))
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0, -0.7)
	gun.add_child(muzzle)
	return root

static func _heat_steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Steam"
	p.position = Vector3(0, 0.8, 0)
	p.amount = 16
	p.lifetime = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = PackedVector3Array([Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0)])
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, 2.2, 0)
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.6
	p.damping_min = 0.5
	p.damping_max = 1.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := SphereMesh.new()
	m.radius = 0.1
	m.height = 0.2
	m.radial_segments = 6
	m.rings = 3
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not _HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.97, 0.94, 0.5))
	g.set_color(g.get_point_count() - 1, Color(0.85, 0.85, 0.9, 0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.45))
	cv.add_point(Vector2(1, 1.7))
	p.scale_amount_curve = cv
	return p

## Hustenbaer. Kind "Body" zum Aufblasen (scale) beim Husten
static func bear() -> Node3D:
	var root := Node3D.new()
	root.name = "BearModel"
	_shadow(root, 0.7)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.7
	root.add_child(body)
	var fur := toon(Color(0.55, 0.35, 0.2))
	sphere(body, "Ball", 0.7, Vector3.ZERO, fur)
	sphere(body, "EarL", 0.22, Vector3(-0.45, 0.55, 0), fur)
	sphere(body, "EarR", 0.22, Vector3(0.45, 0.55, 0), fur)
	sphere(body, "Snout", 0.28, Vector3(0, -0.15, -0.55), toon(Color(0.85, 0.7, 0.5)))
	sphere(body, "Nose", 0.09, Vector3(0, -0.05, -0.82), mat(OUTLINE, 0.2))
	var sick := mat(Color(0.6, 0.8, 0.3), 0.9)
	sphere(body, "CheekL", 0.13, Vector3(-0.38, -0.1, -0.5), sick)
	sphere(body, "CheekR", 0.13, Vector3(0.38, -0.1, -0.5), sick)
	_eyes(body, 0.18, -0.58, 0.22, 0.1)
	for side: float in [-1.0, 1.0]:
		var lid := box(body, "Lid%d" % int(side), Vector3(0.24, 0.06, 0.1), Vector3(side * 0.22, 0.27, -0.62), mat(OUTLINE))
		lid.rotation.z = -side * 0.25
	sphere(body, "Mouth", 0.1, Vector3(0, -0.35, -0.6), mat(OUTLINE))
	return root

## Hustenwolke (Projektil/Flaeche)
static func cough_cloud(radius := 0.6) -> Node3D:
	var root := Node3D.new()
	root.name = "CoughCloud"
	var m := mat(Color(0.6, 0.75, 0.35, 0.55), 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 6:
		var a := i * TAU / 6.0
		sphere(root, "Puff%d" % i, radius * 0.55, Vector3(cos(a), 0.3 + (i % 2) * 0.2, sin(a)) * Vector3(radius * 0.5, 1, radius * 0.5), m)
	sphere(root, "Core", radius * 0.6, Vector3(0, 0.45, 0), m)
	return root

## Niesgespenst. Kinder: Body, Nose (waechst beim Laden)
static func ghost() -> Node3D:
	var root := Node3D.new()
	root.name = "GhostModel"
	_shadow(root, 0.5)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.9
	root.add_child(body)
	var m := toon(Color(0.92, 0.95, 1.0, 0.85))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere(body, "Head", 0.5, Vector3.ZERO, m)
	cyl(body, "Sheet", 0.5, 0.6, 0.6, Vector3(0, -0.3, 0), m)
	for i in 8:
		var a := i * TAU / 8.0
		sphere(body, "Tail%d" % i, 0.14, Vector3(cos(a) * 0.5, -0.62, sin(a) * 0.5), m)
	_eyes(body, 0.1, -0.42, 0.17, 0.09)
	sphere(body, "Nose", 0.1, Vector3(0, -0.08, -0.5), mat(Color(1.0, 0.35, 0.4), 0.5))
	return root

## Boss W15: Wasabi-Wal (gruener Wal, Wasabi-Tupfer auf dem Kopf, Klappmaul, Blasloch-Dampf, Sog)
static func wasabi_whale(r: float = 3.0) -> Node3D:
	var root := Node3D.new()
	root.name = "WasabiWhaleModel"
	root.set_meta("r", r)
	_shadow(root, r * 0.95)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = r * 0.62
	root.add_child(body)
	var g := toon(Color(0.42, 0.78, 0.22))
	var gd := toon(Color(0.25, 0.55, 0.15))
	var belly := toon(Color(0.86, 0.95, 0.62))
	sphere(body, "Hull", r, Vector3.ZERO, g, Vector3(1.0, 0.62, 1.25))
	sphere(body, "Belly", r * 0.92, Vector3(0, -r * 0.12, -r * 0.08), belly, Vector3(0.9, 0.5, 1.15))
	for i in 5:
		var gr := box(body, "Groove%d" % i, Vector3(r * 0.05, r * 0.04, r * 1.3), Vector3(-r * 0.4 + i * r * 0.2, -r * 0.42, -r * 0.25), gd)
		gr.rotation.x = 0.12
	# Wasabi-Tupfer (gedrehte Spitze)
	var dol := Node3D.new()
	dol.name = "Dollop"
	dol.position = Vector3(0, r * 0.58, -r * 0.1)
	body.add_child(dol)
	var wz := toon(Color(0.55, 0.9, 0.3))
	for k in 3:
		var rr := r * (0.36 - k * 0.1)
		sphere(dol, "D%d" % k, rr, Vector3(0, k * r * 0.17, 0), wz, Vector3(1, 0.55, 1))
	cyl(dol, "Tip", r * 0.08, 0.0, r * 0.22, Vector3(0.04 * r, r * 0.5, 0), wz)
	# Maul: Oberlippe fest, Unterkiefer klappt (Pivot hinten)
	var mo := toon(Color(0.35, 0.05, 0.12))
	sphere(body, "MouthIn", r * 0.55, Vector3(0, -r * 0.18, -r * 0.95), mo, Vector3(1.1, 0.5, 0.6))
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	jaw.position = Vector3(0, -r * 0.2, -r * 0.35)
	body.add_child(jaw)
	sphere(jaw, "Lower", r * 0.62, Vector3(0, -r * 0.1, -r * 0.6), belly, Vector3(1.1, 0.32, 1.0))
	var tooth := toon(Color(1, 1, 0.95))
	for i in 6:
		var tx := -r * 0.45 + i * r * 0.18
		var th := cyl(jaw, "Tooth%d" % i, r * 0.05, 0.0, r * 0.14, Vector3(tx, r * 0.06, -r * 1.05 + absf(tx) * 0.35), tooth)
		th.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tongue := toon(Color(1, 0.45, 0.5))
	sphere(jaw, "Tongue", r * 0.3, Vector3(0, r * 0.0, -r * 0.7), tongue, Vector3(1.2, 0.3, 1.0))
	_eyes(body, r * 0.12, -r * 0.92, r * 0.42, r * 0.16)
	var brow := toon(Color(0.15, 0.3, 0.08))
	for sd: float in [-1.0, 1.0]:
		var b := box(body, "Brow%d" % int(sd), Vector3(r * 0.3, r * 0.06, r * 0.08), Vector3(sd * r * 0.42, r * 0.34, -r * 0.92), brow)
		b.rotation.z = sd * 0.35
	# Flossen + Schwanz
	for sd: float in [-1.0, 1.0]:
		var fin := Node3D.new()
		fin.name = "FinL" if sd < 0 else "FinR"
		fin.position = Vector3(sd * r * 0.9, -r * 0.2, -r * 0.15)
		body.add_child(fin)
		sphere(fin, "F", r * 0.4, Vector3(sd * r * 0.3, 0, 0), gd, Vector3(1.0, 0.15, 0.55))
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, r * 0.05, r * 1.1)
	body.add_child(tail)
	sphere(tail, "Stem", r * 0.38, Vector3(0, 0, r * 0.35), g, Vector3(0.8, 0.6, 1.2))
	for sd: float in [-1.0, 1.0]:
		var fl := sphere(tail, "Fluke%d" % int(sd), r * 0.45, Vector3(sd * r * 0.42, r * 0.12, r * 0.8), gd, Vector3(1.1, 0.13, 0.55))
		fl.rotation.y = sd * 0.5
	# Blasloch (Dampf) + Sog-Streifen vor dem Maul
	var bh := Node3D.new()
	bh.name = "Blowhole"
	bh.position = Vector3(0, r * 0.62, r * 0.35)
	body.add_child(bh)
	cyl(bh, "Hole", r * 0.1, r * 0.12, r * 0.06, Vector3.ZERO, toon(Color(0.1, 0.2, 0.05)))
	if not _HL:
		var st := CPUParticles3D.new()
		st.name = "Steam"
		st.emitting = false
		st.amount = 24
		st.lifetime = 1.1
		st.local_coords = false
		st.direction = Vector3.UP
		st.spread = 14.0
		st.initial_velocity_min = r * 2.2
		st.initial_velocity_max = r * 3.2
		st.gravity = Vector3(0, -r * 1.2, 0)
		st.damping_min = 1.0
		st.damping_max = 2.0
		st.scale_amount_min = 0.6
		st.scale_amount_max = 1.4
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.4))
		sc.add_point(Vector2(0.5, 1.0))
		sc.add_point(Vector2(1, 1.6))
		st.scale_amount_curve = sc
		var sg := Gradient.new()
		sg.set_color(0, Color(0.85, 1, 0.75, 0.9))
		sg.set_color(1, Color(0.6, 0.95, 0.5, 0.0))
		st.color_ramp = sg
		var sm := SphereMesh.new()
		sm.radius = r * 0.12
		sm.height = r * 0.24
		sm.radial_segments = 6
		sm.rings = 3
		var spm := StandardMaterial3D.new()
		spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spm.vertex_color_use_as_albedo = true
		sm.material = spm
		if not _HL: st.mesh = sm
		bh.add_child(st)
		var su := CPUParticles3D.new()
		su.name = "Suck"
		su.emitting = false
		su.amount = 40
		su.lifetime = 0.7
		su.local_coords = true
		su.position = Vector3(0, -r * 0.25, -r * 1.2)
		su.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		su.emission_ring_axis = Vector3(0, 0, 1)
		su.emission_ring_radius = r * 1.1
		su.emission_ring_inner_radius = r * 0.4
		su.emission_ring_height = 0.1
		su.position.z -= r * 1.0
		su.direction = Vector3(0, 0, 1)
		su.spread = 0.0
		su.initial_velocity_min = r * 1.0
		su.initial_velocity_max = r * 1.6
		su.gravity = Vector3.ZERO
		su.radial_accel_min = -r * 5.0
		su.radial_accel_max = -r * 3.5
		su.tangential_accel_min = r * 1.5
		su.tangential_accel_max = r * 2.5
		su.particle_flag_align_y = true
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.6, 0.05) * (r / 3.0)
		var bmm := StandardMaterial3D.new()
		bmm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmm.vertex_color_use_as_albedo = true
		bm.material = bmm
		if not _HL: su.mesh = bm
		var ug := Gradient.new()
		ug.set_color(0, Color(0.8, 1, 0.7, 0.0))
		ug.add_point(0.3, Color(0.9, 1, 0.8, 0.8))
		ug.set_color(ug.get_point_count() - 1, Color(0.6, 1, 0.4, 0.0))
		su.color_ramp = ug
		body.add_child(su)
	return root

static func animate_wasabi_whale(model: Node3D, suck: float, steam: float, t: float, boss_phase: int = 1) -> void:
	var body := model.get_node_or_null("Body") as Node3D
	if body == null:
		return
	var r: float = model.get_meta("r", 3.0)
	body.position.y = r * 0.62 + sin(t * 1.6) * r * 0.05
	var puff := suck * 0.08
	var sq := sin(t * 3.2) * 0.02
	body.scale = Vector3(1.0 + sq + puff, 1.0 - sq + puff * 0.5, 1.0 + sq + puff)
	body.rotation.z = sin(t * 1.1) * 0.04
	var jaw := body.get_node_or_null("Jaw") as Node3D
	if jaw:
		jaw.rotation.x = -(0.05 + (boss_phase - 1) * 0.04 + suck * 0.55 + sin(t * 2.0) * 0.03) + suck * sin(t * 30.0) * 0.03
	for nm: String in ["FinL", "FinR"]:
		var f := body.get_node_or_null(nm) as Node3D
		if f:
			f.rotation.z = sin(t * 2.4) * (0.35 if nm == "FinL" else -0.35)
	var tl := body.get_node_or_null("Tail") as Node3D
	if tl:
		tl.rotation.x = sin(t * 2.0) * 0.25
		tl.rotation.y = sin(t * 1.3) * 0.12
	var dl := body.get_node_or_null("Dollop") as Node3D
	if dl:
		dl.rotation.y = t * 0.8
		dl.scale = Vector3.ONE * (1.0 + steam * 0.15 * sin(t * 18.0) + (boss_phase - 1) * 0.12)
	var st := body.get_node_or_null("Blowhole/Steam") as CPUParticles3D
	if st:
		st.emitting = steam > 0.05
	var su := body.get_node_or_null("Suck") as CPUParticles3D
	if su:
		su.emitting = suck > 0.1

static func animate_mint_ghost(model: Node3D, t: float) -> void:
	var body := model.get_node_or_null("Body") as Node3D
	if body == null:
		return
	body.position.y = 0.9 + sin(t * 3.0) * 0.12
	var sq := sin(t * 6.0) * 0.04
	body.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
	var st := body.get_node_or_null("Stripes") as Node3D
	if st:
		st.rotation.y = t * 1.5
	var lf := body.get_node_or_null("Leaf") as Node3D
	if lf:
		lf.rotation.z = sin(t * 5.0) * 0.25

## charge 0..1 (blinzelt, Nase schwillt), dashing = gestreckt
static func animate_ghost(model: Node3D, charge: float, dashing: bool, t: float) -> void:
	var body := model.get_node_or_null("Body") as Node3D
	if body == null:
		return
	body.position.y = 0.9 + sin(t * 4.0) * 0.1
	body.scale = Vector3(0.8, 0.8, 1.6) if dashing else Vector3(1.0 - charge * 0.15, 1.0 + charge * 0.25, 1.0 - charge * 0.15)
	var nose := body.get_node_or_null("Nose") as Node3D
	if nose:
		nose.scale = Vector3.ONE * (1.0 + charge * 1.5)
	var blink := charge > 0.3 and sin(t * (8.0 + charge * 30.0)) > 0.3
	for n in ["Eye-1", "Eye1"]:
		var e := body.get_node_or_null(n) as Node3D
		if e:
			e.scale.y = 0.15 if (blink or charge > 0.95) else 1.0

## Boss "Das Zwerchfell": Fleischkuppel mit Auge. Kinder: Dome, Eye
static func diaphragm(radius := 3.0) -> Node3D:
	var root := Node3D.new()
	root.name = "DiaphragmModel"
	_shadow(root, radius)
	var flesh := toon(Color(0.85, 0.35, 0.4))
	var dome := sphere(root, "Dome", radius, Vector3(0, 0, 0), flesh, Vector3(1, 0.6, 1))
	for i in 10:
		var a := i * TAU / 10.0
		var rib := box(dome, "Rib%d" % i, Vector3(0.15, radius * 1.1, 0.15), Vector3(cos(a), 0.0, sin(a)) * radius * 0.92, toon(Color(0.65, 0.2, 0.28)))
		rib.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	var eye := Node3D.new()
	eye.name = "Eye"
	eye.position = Vector3(0, radius * 0.45, -radius * 0.75)
	root.add_child(eye)
	sphere(eye, "White", radius * 0.25, Vector3.ZERO, mat(Color.WHITE, 0.2))
	sphere(eye, "Pupil", radius * 0.12, Vector3(0, 0, -radius * 0.18), mat(OUTLINE, 0.1))
	for side: float in [-1.0, 1.0]:
		var brow := box(eye, "Brow%d" % int(side), Vector3(radius * 0.35, 0.15, 0.15), Vector3(side * radius * 0.18, radius * 0.3, -radius * 0.15), mat(OUTLINE))
		brow.rotation.z = side * 0.35
	return root

static func animate_diaphragm(model: Node3D, rage: float, t: float) -> void:
	var pulse := 1.0 + sin(t * (3.0 + rage * 8.0)) * (0.05 + rage * 0.07)
	var dome := model.get_node_or_null("Dome") as MeshInstance3D
	if dome:
		dome.scale = Vector3(pulse, 0.6 / pulse, pulse)
		if dome.material_override is StandardMaterial3D:
			(dome.material_override as StandardMaterial3D).albedo_color = Color(0.85, 0.35, 0.4).lerp(Color(1, 0.1, 0.15), rage)

static func chili() -> Node3D:
	var root := Node3D.new()
	root.name = "ChiliModel"
	_shadow(root, 0.5)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 0.75
	root.add_child(spin)
	var red := mat(Color(1.0, 0.12, 0.04), 0.2, 2.6)
	var c := cyl(spin, "Pod", 0.28, 0.05, 1.05, Vector3.ZERO, red)
	c.rotation.z = 0.4
	var tip := sphere(spin, "Tip", 0.06, Vector3(-0.22, -0.42, 0), mat(Color(1.0, 0.45, 0.08), 0.2, 3.0))
	tip.scale = Vector3(0.8, 1.2, 0.8)
	cyl(spin, "Stem", 0.045, 0.055, 0.26, Vector3(0.2, 0.55, 0), mat(Color(0.25, 0.85, 0.18), 0.45, 0.5))
	var leaf := box(spin, "Leaf", Vector3(0.28, 0.045, 0.14), Vector3(0.26, 0.6, 0.06), mat(Color(0.2, 0.8, 0.15), 0.45, 0.4))
	leaf.rotation = Vector3(0.25, 0.5, 0.55)
	_pickup_glow(root, Color(1.0, 0.22, 0.04), 1.05)
	return root

static func water() -> Node3D:
	var root := Node3D.new()
	root.name = "WaterModel"
	_shadow(root, 0.5)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 0.75
	root.add_child(spin)
	cyl(spin, "Glass", 0.34, 0.28, 0.88, Vector3.ZERO, mat(Color(0.75, 0.92, 1.0, 0.28), 0.05, 0.5))
	cyl(spin, "Water", 0.3, 0.25, 0.58, Vector3(0, -0.08, 0), mat(Color(0.1, 0.6, 1.0, 0.92), 0.05, 2.5))
	cyl(spin, "Lid", 0.22, 0.22, 0.07, Vector3(0, 0.48, 0), mat(Color(0.85, 0.95, 1.0), 0.25, 0.8))
	var rip := torus(spin, "Ripple", 0.12, 0.22, Vector3(0, 0.2, 0), mat(Color(0.55, 0.9, 1.0, 0.75), 0.1, 1.8))
	rip.rotation.x = PI / 2.0
	_pickup_glow(root, Color(0.15, 0.6, 1.0), 1.05)
	return root

## Boden-Leuchtring + Lichtsaeule + OmniLight (Chili/Wasser gut sichtbar). Unshaded -> keine Outline.
static func _pickup_glow(root: Node3D, col: Color, s: float = 1.0, light := true) -> void:
	# Bodenring + Kontaktschatten in einem Quad (ersetzt Ring-Zylinder + separaten Shadow -> 1 Draw weniger)
	var old = root.get_node_or_null("Shadow")
	if is_instance_valid(old):
		root.remove_child(old)
		(old as Node).free()
	var glow := contact_quad("Glow", 1.0 * s, Color(col.r, col.g, col.b, 0.8), 0.5, 0.55)
	glow.position.y = 0.03
	root.add_child(glow)
	root.add_child(pickup_beam(col, s))
	if light and not _HL:
		var l := OmniLight3D.new()
		l.name = "PickLight"
		l.light_color = col
		l.light_energy = 2.4
		l.omni_range = 6.0
		l.position.y = 1.15
		l.shadow_enabled = false
		root.add_child(l)

## Drop-Beam: 1 Surface, Shader animiert (Streifen/Puls/Kopf-Ring), ohne Tiefentest -> ueber Ebenen sichtbar.
## Mesh + Material pro Farbe gecacht (kein neues Material pro Drop).
const BEAM_H := 6.0
static var _beam_mesh: CylinderMesh = null
static var _beam_mats := {}
static func pickup_beam(col: Color, s: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Beam"
	if _beam_mesh == null:
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = 0.2
		_beam_mesh.bottom_radius = 0.4
		_beam_mesh.height = BEAM_H
		_beam_mesh.radial_segments = 10
		_beam_mesh.rings = 1
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
	if not _HL:
		mi.mesh = _beam_mesh
	var key := col.to_html()
	if not _beam_mats.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/pickup_beam.gdshader")
		sm.set_shader_parameter("col", col)
		sm.set_shader_parameter("height", BEAM_H)
		sm.render_priority = 2
		_beam_mats[key] = sm
	mi.material_override = _beam_mats[key]
	mi.scale = Vector3(s, 1.0, s)
	mi.position.y = BEAM_H * 0.5 + 0.05
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	return mi

static func torus(parent: Node3D, name: String, r_in: float, r_out: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 16
	t.ring_segments = 8
	if not _HL:
		mi.mesh = t
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

## Brezel-Bande: Laugenbrezel mit Salz, rotem Bandana, Glubschaugen, Brauen (Wut)
static func pretzel() -> Node3D:
	var root := Node3D.new()
	root.name = "PretzelModel"
	_shadow(root, 0.55)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.62
	root.add_child(body)
	var dough := toon(Color(0.62, 0.33, 0.12))
	var crust := toon(Color(0.45, 0.22, 0.08))
	for sd: float in [-1.0, 1.0]:
		var lp := torus(body, "Loop%d" % int(sd), 0.19, 0.29, Vector3(sd * 0.22, 0.1, 0), dough)
		lp.rotation.x = PI / 2
	var bot := torus(body, "Arc", 0.25, 0.34, Vector3(0, -0.14, 0), dough)
	bot.rotation.x = PI / 2
	bot.scale = Vector3(1.35, 0.8, 1.0)
	var knot := sphere(body, "Knot", 0.14, Vector3(0, 0.02, -0.06), crust, Vector3(1.3, 1.0, 0.8))
	knot.rotation.z = 0.6
	var salt := toon(Color(1, 1, 0.97))
	for i in 9:
		var a := i * 2.4
		var sx := box(body, "Salt%d" % i, Vector3(0.045, 0.045, 0.045), Vector3(cos(a) * (0.25 + (i % 3) * 0.1), sin(a) * 0.22 + 0.0, -0.13), salt)
		sx.rotation = Vector3(a, a * 0.7, 0)
	# Bandana (die "Bande")
	var red := toon(Color(0.9, 0.12, 0.12))
	var band := box(body, "Band", Vector3(0.95, 0.09, 0.08), Vector3(0, 0.3, -0.13), red)
	band.rotation.z = -0.08
	var tail := Node3D.new()
	tail.name = "Knotband"
	tail.position = Vector3(0.48, 0.3, -0.1)
	body.add_child(tail)
	for k in 2:
		var tb := box(tail, "T%d" % k, Vector3(0.2, 0.06, 0.04), Vector3(0.09, -0.05 - k * 0.06, 0), red)
		tb.rotation.z = -0.5 - k * 0.4
	var face := Node3D.new()
	face.name = "Mouth"
	face.position = Vector3(0, 0.12, -0.22)
	body.add_child(face)
	var white := mat(Color.WHITE, 0.3)
	var black := mat(OUTLINE, 0.2)
	for sd: float in [-1.0, 1.0]:
		var e := sphere(face, "Eye%d" % int(sd), 0.09, Vector3(sd * 0.14, 0.04, 0), white)
		sphere(e, "Pupil", 0.045, Vector3(0, 0, -0.06), black)
		var br := box(face, "Brow%d" % int(sd), Vector3(0.15, 0.035, 0.03), Vector3(sd * 0.14, 0.15, -0.02), black)
		br.rotation.z = sd * 0.2
	var mo := box(face, "Grin", Vector3(0.16, 0.035, 0.03), Vector3(0, -0.1, -0.02), black)
	mo.rotation.z = 0.1
	for sd: float in [-1.0, 1.0]:
		var ch := sphere(face, "Cheek%d" % int(sd), 0.05, Vector3(sd * 0.25, -0.06, 0.02), mat(Color(1, 0.35, 0.3, 0.0)), Vector3(1.2, 0.7, 0.4))
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## state: 0 ORBIT, 1 TELL, 2 DASH, 3 RECOVER; rage 0..2 (Brauen, rote Backen, Bandana flattert)
static func animate_pretzel(model: Node3D, state: int, rage: int, t: float) -> void:
	var face := model.get_node_or_null("Body/Mouth") as Node3D
	if face == null:
		return
	var r := clampf(float(rage) / 2.0, 0.0, 1.0)
	var tell := 1.0 if state == 1 else 0.0
	for sd: float in [-1.0, 1.0]:
		var br := face.get_node_or_null("Brow%d" % int(sd)) as Node3D
		if br:
			br.rotation.z = sd * (0.2 - 0.7 * maxf(r, tell * 0.8))
			br.position.y = 0.15 - 0.04 * maxf(r, tell)
		var e := face.get_node_or_null("Eye%d" % int(sd)) as Node3D
		if e:
			var sq := 1.0 - 0.55 * tell
			e.scale = Vector3(1.0, sq, 1.0) * (1.0 + 0.15 * float(state == 2))
		var ch := face.get_node_or_null("Cheek%d" % int(sd)) as MeshInstance3D
		if ch:
			var cm := ch.material_override as StandardMaterial3D
			if cm:
				cm.albedo_color.a = 0.8 * r
	var g := face.get_node_or_null("Grin") as Node3D
	if g:
		g.scale = Vector3(1.0 - 0.4 * tell, 1.0 + 1.6 * tell, 1.0)
	var kb := model.get_node_or_null("Body/Knotband") as Node3D
	if kb:
		kb.rotation.z = sin(t * (8.0 + 10.0 * r + 14.0 * float(state == 2))) * (0.25 + 0.3 * float(state == 2))

## Gurkenglas-Pickup: Glas mit 3 Gurken, Deckel, Etikett
static func gurke() -> Node3D:
	var root := Node3D.new()
	root.name = "GurkeModel"
	_shadow(root, 0.32)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 0.5
	root.add_child(spin)
	var pk := toon(Color(0.3, 0.6, 0.15))
	for i in 3:
		var a := i * TAU / 3.0
		var c := cyl(spin, "Pickle%d" % i, 0.07, 0.07, 0.36, Vector3(cos(a) * 0.08, -0.02, sin(a) * 0.08), pk)
		c.rotation.z = 0.15 * cos(a)
	cyl(spin, "Brine", 0.2, 0.2, 0.34, Vector3(0, -0.04, 0), mat(Color(0.75, 0.9, 0.35, 0.35), 0.05, 0.2))
	cyl(spin, "Glass", 0.22, 0.22, 0.46, Vector3.ZERO, mat(Color(0.85, 1.0, 0.85, 0.22), 0.05))
	cyl(spin, "Lid", 0.23, 0.23, 0.08, Vector3(0, 0.26, 0), toon(Color(0.95, 0.75, 0.15)))
	var lab := cyl(spin, "Label", 0.225, 0.225, 0.14, Vector3(0, 0.0, 0), toon(Color(1.0, 0.95, 0.8)))
	lab.scale = Vector3(1, 1, 1)
	return root

## Pickups drehen/huepfen lassen
static func animate_pickup(model: Node3D, t: float) -> void:
	if not is_instance_valid(model):
		return
	var lit := model.get_node_or_null("Glow") != null
	var s = model.get_node_or_null("Spin")
	if is_instance_valid(s):
		s.rotation.y = t * (3.0 if lit else 2.0)
		var base_y := 0.75 if lit else 0.5
		s.position.y = base_y + sin(t * (4.4 if lit else 4.0)) * (0.2 if lit else 0.1)
	if not lit:
		return
	var pulse := 0.82 + 0.18 * sin(t * 5.2)
	var g = model.get_node_or_null("Glow")
	if is_instance_valid(g) and is_instance_valid(s) and g is Node3D:
		# Ring-Puls im Shader; hier nur Bob-Abstand -> Schattengroesse/-alpha
		contact_air(g as Node3D, maxf((s as Node3D).position.y - 0.55, 0.0))
	var l = model.get_node_or_null("PickLight")
	if is_instance_valid(l):
		l.light_energy = 1.7 + 1.0 * pulse

## Perf: Mesh + Material pro Farbe teilen (4P x 7-10 Schrot pro Hicks -> sonst je Kugel neues Mesh/Material)
static var _bullet_res := {}
static func bullet(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "BulletModel"
	var key := color.to_html()
	if not _bullet_res.has(key):
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.3
		sm.radial_segments = 10
		sm.rings = 5
		_bullet_res[key] = [sm, mat(color.lightened(0.3), 0.2, 2.0)]
	var res: Array = _bullet_res[key]
	var mi := MeshInstance3D.new()
	mi.name = "Ball"
	if not _HL: mi.mesh = res[0]
	mi.material_override = res[1]
	mi.position = Vector3(0, 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root

## Kipp-Stand (Gegner-Hazard market_stall.gd): 1,8 m breit, ~3,6 m hoch, kippt Richtung -z
static func stall(k: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "StallModel"
	var wood := toon(Color(0.5, 0.3, 0.16))
	var awn := [[Color(0.9, 0.15, 0.15), Color(1, 0.95, 0.85)], [Color(0.15, 0.45, 0.9), Color(1, 0.95, 0.85)], [Color(0.95, 0.7, 0.1), Color(0.9, 0.2, 0.1)]]
	var ac: Array = awn[k % awn.size()]
	box(root, "Counter", Vector3(1.8, 1.0, 0.9), Vector3(0, 0.5, 0), wood)
	box(root, "CounterTop", Vector3(1.95, 0.1, 1.05), Vector3(0, 1.05, 0), toon(Color(0.7, 0.45, 0.25)))
	for px: float in [-0.85, 0.85]:
		box(root, "Post%d" % int(px * 10), Vector3(0.12, 2.6, 0.12), Vector3(px, 1.3, 0.35), wood)
	for j in 4:
		var sb := box(root, "Awn%d" % j, Vector3(0.48, 0.07, 1.3), Vector3(-0.72 + j * 0.48, 2.6, -0.15), toon(ac[j % 2]))
		sb.rotation.x = 0.3
	var goods := [Color(0.85, 0.2, 0.1), Color(0.95, 0.8, 0.3), Color(0.4, 0.75, 0.25)]
	for j in 3:
		sphere(root, "Good%d" % j, 0.2, Vector3(-0.55 + j * 0.55, 1.25, -0.1), toon(goods[(j + k) % 3]), Vector3(1.2, 0.8, 1.0))
	var lp := sphere(root, "Lamp", 0.22, Vector3(0.6, 2.25, -0.55), mat(Color(1, 0.55, 0.15), 0.4, 2.2), Vector3(1, 1.25, 1))
	lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## 3. Arena "Eisdiele" (ab W21): Theke mit Eisvitrine (Nord), 3 Softeis-Maschinen, Riesen-Waffeln,
## Sonnenschirme an den Seiten, Eiszapfen an den Banden, kuehle Lichter, Schneeflocken. Deko ausserhalb rect.
static func eisdiele(rect: Rect2) -> Node3D:
	var root := Node3D.new()
	root.name = "Eisdiele"
	var c := rect.get_center()
	var size := rect.size
	var flavors := [Color(1, 0.75, 0.82), Color(0.55, 0.35, 0.2), Color(0.98, 0.96, 0.85), Color(0.6, 0.9, 0.55), Color(1, 0.85, 0.35), Color(0.65, 0.5, 0.9)]
	var white := toon(Color(0.96, 0.97, 0.98))
	var mint := toon(Color(0.55, 0.88, 0.8))
	var pink := toon(Color(1, 0.6, 0.72))
	var waffle := toon(Color(0.86, 0.6, 0.3))
	# Theke Nord
	var th := Node3D.new(); th.name = "Theke"; th.position = Vector3(c.x, 0, rect.position.y - 3.0); root.add_child(th)
	box(th, "Base", Vector3(size.x * 0.7, 1.1, 1.6), Vector3(0, 0.55, 0), mint)
	box(th, "Stripe", Vector3(size.x * 0.7 + 0.02, 0.2, 1.62), Vector3(0, 0.8, 0), pink)
	box(th, "Top", Vector3(size.x * 0.72, 0.1, 1.8), Vector3(0, 1.15, 0), white)
	var glass := mat(Color(0.8, 0.95, 1.0, 0.25), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gl := box(th, "Glass", Vector3(size.x * 0.66, 0.7, 0.06), Vector3(0, 1.55, 0.55), glass)
	gl.rotation.x = -0.35
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tubs := int(size.x * 0.66 / 1.1)
	for i in tubs:
		var x := -size.x * 0.33 + 0.55 + i * 1.1
		box(th, "Tub%d" % i, Vector3(0.9, 0.12, 0.8), Vector3(x, 1.22, 0), toon(Color(0.75, 0.8, 0.85)))
		sphere(th, "Scoop%d" % i, 0.38, Vector3(x, 1.32, 0), toon(flavors[i % flavors.size()]), Vector3(1.1, 0.55, 0.9))
	# Softeis-Maschinen (mit drehendem Softeis-Swirl oben)
	for k in 3:
		var m := Node3D.new(); m.name = "SoftMachine%d" % k
		m.position = Vector3(c.x - size.x * 0.25 + k * size.x * 0.25, 0, rect.position.y - 5.2)
		root.add_child(m)
		box(m, "Body", Vector3(1.4, 2.4, 1.2), Vector3(0, 1.2, 0), white)
		box(m, "Panel", Vector3(1.0, 0.5, 0.04), Vector3(0, 1.7, 0.62), toon(flavors[k * 2 % flavors.size()]))
		cyl(m, "Nozzle", 0.1, 0.18, 0.35, Vector3(0, 0.95, 0.7), mat(Color(0.75, 0.78, 0.82), 0.25))
		var sp := Node3D.new(); sp.name = "Spin%d" % k; sp.position = Vector3(0, 2.4, 0); m.add_child(sp)
		var sc := cyl(sp, "Cone", 0.35, 0.05, 0.9, Vector3(0, 0.45, 0), waffle)
		sc.rotation.x = PI
		for j in 3:
			sphere(sp, "Swirl%d" % j, 0.42 - j * 0.11, Vector3(0.05 * (j % 2), 1.0 + j * 0.26, 0), toon(flavors[(k + j) % flavors.size()]), Vector3(1, 0.6, 1))
	# Riesen-Waffeln in den Ecken
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var w := Node3D.new(); w.name = "BigCone"
		w.position = Vector3(c.x + corner.x * (size.x * 0.5 + 2.6), 0, c.y + corner.y * (size.y * 0.5 + 2.6))
		root.add_child(w)
		cyl(w, "Cone", 0.9, 0.1, 2.6, Vector3(0, 1.3, 0), waffle)
		sphere(w, "Ball", 1.0, Vector3(0, 2.9, 0), toon(flavors[int(corner.x + 1 + (corner.y + 1) * 2) % flavors.size()]))
		sphere(w, "Cherry", 0.25, Vector3(0.2, 3.95, 0), toon(Color(0.9, 0.1, 0.15)))
	# Sonnenschirme Ost/West
	for i in 3:
		for side: float in [-1.0, 1.0]:
			var u := Node3D.new(); u.name = "Parasol"
			u.position = Vector3(c.x + side * (size.x * 0.5 + 3.2), 0, c.y - size.y * 0.3 + i * size.y * 0.3)
			root.add_child(u)
			cyl(u, "Pole", 0.06, 0.06, 2.8, Vector3(0, 1.4, 0), white)
			cyl(u, "Shade", 0.05, 1.6, 0.5, Vector3(0, 2.8, 0), pink if (i + int(side)) % 2 == 0 else mint)
			cyl(u, "Table", 0.7, 0.7, 0.08, Vector3(0, 0.75, 0), white)
			cyl(u, "Leg", 0.08, 0.12, 0.75, Vector3(0, 0.37, 0), white)
	# Eiszapfen an den Banden (Nord + Sued)
	var ice := mat(Color(0.8, 0.95, 1.0), 0.1, 0.3)
	for zs: float in [rect.position.y - 0.3, rect.end.y + 0.3]:
		var n := int(size.x / 1.3)
		for i in n:
			var h := 0.35 + fmod(float(i) * 0.37, 0.4)
			var z := cyl(root, "Icicle", 0.12, 0.01, h, Vector3(rect.position.x + 0.6 + i * 1.3, 1.1 - h * 0.5, zs), ice)
			z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Kuehle Lichter
	for i in 4:
		var l := OmniLight3D.new()
		l.name = "Glow%d" % i  # Fx-Licht-Budget (4P)
		l.light_color = [Color(0.6, 0.85, 1.0), Color(1, 0.7, 0.85)][i % 2]
		l.light_energy = 1.4
		l.omni_range = 12.0
		l.position = Vector3(c.x - size.x * 0.375 + i * size.x * 0.25, 4.0, rect.position.y - 1.5 if i % 2 == 0 else rect.end.y + 1.5)
		root.add_child(l)
	var sg := Label3D.new()
	sg.text = "EISDIELE"
	sg.font_size = 160
	sg.outline_size = 24
	sg.modulate = Color(1, 0.55, 0.75)
	sg.outline_modulate = Color(0.1, 0.05, 0.2)
	sg.position = Vector3(c.x, 4.2, rect.position.y - 5.9)
	root.add_child(sg)
	if not _HL:
		var snow := CPUParticles3D.new()
		snow.name = "Snow"
		snow.amount = 60
		snow.lifetime = 6.0
		snow.preprocess = 6.0
		snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		snow.emission_box_extents = Vector3(size.x * 0.6, 0.2, size.y * 0.6)
		snow.position = Vector3(c.x, 8.0, c.y)
		snow.direction = Vector3.DOWN
		snow.spread = 15.0
		snow.gravity = Vector3(0.3, -0.5, 0)
		snow.initial_velocity_min = 0.6
		snow.initial_velocity_max = 1.2
		snow.scale_amount_min = 0.5
		snow.scale_amount_max = 1.0
		var qm := QuadMesh.new(); qm.size = Vector2(0.09, 0.09)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smat.albedo_color = Color(1, 1, 1, 0.85)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qm.material = smat
		if not _HL: snow.mesh = qm
		root.add_child(snow)
	outline(root, OL_PROP, INK, false, true)   # merged + Outline wie alle Props
	return root

## Kugel-Kumpel (Gegner): rollende Eiskugel mit Gesicht, flavor 0..5, teilt sich (r = Radius)
static func kugel_kumpel(r: float = 0.6, flavor: int = 0, tint: Color = Color(0, 0, 0, 0)) -> Node3D:
	var flavors := [Color(1, 0.75, 0.82), Color(0.55, 0.35, 0.2), Color(0.98, 0.96, 0.85), Color(0.6, 0.9, 0.55), Color(1, 0.85, 0.35), Color(0.65, 0.5, 0.9)]
	var root := Node3D.new()
	root.name = "KugelKumpel"
	root.set_meta("r", r)
	var roll := Node3D.new(); roll.name = "Roll"; roll.position.y = r; root.add_child(roll)
	var col: Color = flavors[flavor % flavors.size()]
	if tint.a > 0.0: col = tint
	sphere(roll, "Ball", r, Vector3.ZERO, toon(col))
	for i in 7:
		var a := float(i) * 2.4
		var v := Vector3(cos(a) * sin(1.0 + i * 0.3), cos(1.0 + i * 0.3), sin(a) * sin(1.0 + i * 0.3)).normalized()
		var spr := box(roll, "Sprinkle%d" % i, Vector3(r * 0.22, r * 0.06, r * 0.06), v * r * 0.98, toon([Color(1, 0.2, 0.3), Color(0.2, 0.6, 1), Color(1, 0.9, 0.2)][i % 3]))
		spr.basis = Basis.looking_at(v, Vector3.UP if absf(v.y) < 0.9 else Vector3.RIGHT)
	# Gesicht bleibt aufrecht (nicht im Roll-Pivot)
	var face := Node3D.new(); face.name = "Mouth"; face.position = Vector3(0, r, 0); root.add_child(face)
	for ex: float in [-0.3, 0.3]:
		sphere(face, "Eye%d" % int(ex * 10), r * 0.2, Vector3(ex * r, r * 0.25, -r * 0.88), toon(Color(1, 1, 1)))
		sphere(face, "Pupil%d" % int(ex * 10), r * 0.1, Vector3(ex * r, r * 0.25, -r * 1.02), toon(Color(0.05, 0.05, 0.1)))
	sphere(face, "Grin", r * 0.22, Vector3(0, -r * 0.15, -r * 0.92), toon(Color(0.3, 0.05, 0.1)), Vector3(1.6, 0.6, 0.5))
	sphere(face, "Cheek", r * 0.14, Vector3(r * 0.55, 0, -r * 0.8), toon(col.darkened(0.2)))
	return root

## roll_speed in m/s (Rollwinkel), split 0..1 = Quetschen/Wackeln vor dem Teilen
static func animate_kugel_kumpel(model: Node3D, roll_speed: float, split: float, t: float, dt: float) -> void:
	if not is_instance_valid(model): return
	var r: float = model.get_meta("r", 0.6)
	var roll := model.get_node_or_null("Roll") as Node3D
	if roll:
		roll.rotation.x -= roll_speed / maxf(r, 0.05) * dt
		var sq := 1.0 + sin(t * 30.0) * 0.12 * split
		roll.scale = Vector3(sq + 0.15 * split, 1.0 / sq, sq + 0.15 * split)
	var face := model.get_node_or_null("Mouth") as Node3D
	if face:
		face.position.y = r + absf(sin(t * 8.0)) * r * 0.08
		face.position.x = sin(t * 30.0) * 0.05 * split

## Softeis-Kanone (Gegner-Hazard): Maschine auf Sockel, drehbarer Kopf "Spin" mit Rohr "Gun" (zielt -z)
static func softeis_kanone() -> Node3D:
	var root := Node3D.new()
	root.name = "SofteisKanone"
	var white := toon(Color(0.96, 0.97, 0.98))
	cyl(root, "Base", 0.7, 0.8, 0.4, Vector3(0, 0.2, 0), toon(Color(0.55, 0.88, 0.8)))
	box(root, "Body", Vector3(1.0, 1.1, 1.0), Vector3(0, 0.95, 0), white)
	box(root, "Band", Vector3(1.02, 0.18, 1.02), Vector3(0, 0.75, 0), toon(Color(1, 0.6, 0.72)))
	var head := Node3D.new(); head.name = "Spin"; head.position = Vector3(0, 1.6, 0); root.add_child(head)
	sphere(head, "Dome", 0.5, Vector3.ZERO, white, Vector3(1, 0.8, 1))
	var gun := cyl(head, "Gun", 0.16, 0.22, 0.9, Vector3(0, 0, -0.55), mat(Color(0.75, 0.78, 0.82), 0.25))
	gun.rotation.x = PI / 2
	var mz := cyl(head, "Muzzle", 0.26, 0.2, 0.12, Vector3(0, 0, -1.0), toon(Color(1, 0.6, 0.72)))
	mz.rotation.x = PI / 2
	for j in 3:
		sphere(head, "Swirl%d" % j, 0.3 - j * 0.08, Vector3(0, 0.4 + j * 0.18, 0), toon(Color(0.98, 0.96, 0.85)), Vector3(1, 0.6, 1))
	return root

## Softeis-Kanone: Ladung 0..1 (Kopf blaeht sich, Muendung zittert/leuchtet)
static func animate_softeis_cannon(model: Node3D, charge: float, t: float) -> void:
	if not is_instance_valid(model): return
	var head := model.find_child("Spin", true, false) as Node3D
	if head == null: return
	var sw := 1.0 + charge * 0.18 + sin(t * 40.0) * 0.03 * charge
	head.scale = Vector3(sw, 1.0 / sqrt(sw), sw)
	head.position.x = sin(t * 55.0) * 0.04 * charge
	var mz := head.get_node_or_null("Muzzle") as Node3D
	if mz: mz.scale = Vector3.ONE * (1.0 + charge * 0.5)

## Softeis-Klecks (Projektil): weisse Spirale mit Waffel-Splitter
static func softeis_blob() -> Node3D:
	var root := Node3D.new()
	root.name = "SofteisBlob"
	var white := toon(Color(0.98, 0.96, 0.9))
	for j in 3:
		sphere(root, "Swirl%d" % j, 0.3 - j * 0.08, Vector3(0, -0.1 + j * 0.15, 0), white, Vector3(1, 0.65, 1))
	sphere(root, "Tip", 0.07, Vector3(0, 0.35, 0), white)
	sphere(root, "Cherry", 0.08, Vector3(0.12, 0.2, -0.1), toon(Color(0.95, 0.15, 0.25)))
	return root

## Eisflaeche (Gegner-Hazard): flache, glaenzende Scheibe r, mit Funkeln
static func ice_patch(r: float = 2.0) -> Node3D:
	var root := Node3D.new()
	root.name = "IcePatch"
	var m := mat(Color(0.75, 0.92, 1.0, 0.7), 0.05, 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	var d := cyl(root, "Ice", r, r, 0.04, Vector3(0, 0.03, 0), m)
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hl := mat(Color(1, 1, 1, 0.6), 0.0, 0.6)
	hl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 3:
		var s := box(root, "Shine%d" % i, Vector3(r * (0.9 - i * 0.2), 0.01, 0.08), Vector3(-r * 0.2 + i * 0.25, 0.06, -r * 0.2 + i * r * 0.18), hl)
		s.rotation.y = 0.7
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func _nm_place(parent: Node3D, p: Node3D, pos: Vector3, rot: float) -> void:
	p.position = pos
	p.rotation.y = rot
	parent.add_child(p)

## Kleiner Spiess-Kiosk: Tresen, Markise (rot/creme), leuchtende Menue-Tafel, Spiess
static func _nm_kiosk(mt: Dictionary) -> Node3D:
	var r := Node3D.new()
	r.name = "Kiosk"
	box(r, "Base", Vector3(1.8, 1.0, 1.0), Vector3(0, 0.5, 0), mt["wood"])
	box(r, "Top", Vector3(1.95, 0.08, 1.1), Vector3(0, 1.04, 0), mt["cream"])
	box(r, "Back", Vector3(1.8, 1.6, 0.12), Vector3(0, 1.85, 0.44), mt["wood_d"])
	for px: float in [-0.85, 0.85]:
		box(r, "Post", Vector3(0.09, 1.7, 0.09), Vector3(px, 1.9, -0.4), mt["wood_d"])
	for j in 5:
		var a := box(r, "Awn", Vector3(0.4, 0.06, 1.2), Vector3(-0.8 + j * 0.4, 2.75, 0.0), mt["red"] if j % 2 == 0 else mt["cream"])
		a.rotation.x = -0.3
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bd := box(r, "Board", Vector3(1.1, 0.55, 0.04), Vector3(0, 1.9, 0.37), mt["board"])
	bd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 3:
		box(r, "Line%d" % k, Vector3(0.8 - k * 0.15, 0.05, 0.02), Vector3(-0.05 * k, 2.05 - k * 0.14, 0.34), mt["wood_d"])
	cyl(r, "Spit", 0.14, 0.2, 0.55, Vector3(0.55, 1.38, 0.05), mt["wood"])
	cyl(r, "Rod", 0.02, 0.02, 0.8, Vector3(0.55, 1.45, 0.05), mt["metal"])
	return r

## Kistenstapel mit Gemuese (levels 1..3)
static func _nm_crates(mt: Dictionary, levels: int) -> Node3D:
	var r := Node3D.new()
	r.name = "Crates"
	var spots := [Vector3(-0.33, 0.25, 0), Vector3(0.33, 0.25, 0.05), Vector3(0.0, 0.75, 0.02)]
	var cnt := 1 if levels <= 1 else (2 if levels == 2 else 3)
	for i in cnt:
		var b := box(r, "Crate%d" % i, Vector3(0.6, 0.5, 0.5), spots[i], mt["crate"])
		b.rotation.y = 0.12 * (i - 1)
		box(r, "Slat%d" % i, Vector3(0.62, 0.06, 0.52), spots[i] + Vector3(0, 0.12, 0), mt["wood_d"])
	var top: Vector3 = spots[cnt - 1] + Vector3(0, 0.27, 0)
	for k in 3:
		var v := sphere(r, "Veg%d" % k, 0.11, top + Vector3(-0.16 + k * 0.16, 0.04, 0.02 * k), mt["veg%d" % k])
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r

## Lampion-Traube am Pfahl (3 Papierlampions, leuchtend)
static func _nm_lanterns(mt: Dictionary) -> Node3D:
	var r := Node3D.new()
	r.name = "Lanterns"
	cyl(r, "Pole", 0.05, 0.07, 2.6, Vector3(0, 1.3, 0), mt["wood_d"])
	box(r, "Bar", Vector3(1.2, 0.06, 0.06), Vector3(0, 2.55, 0), mt["wood_d"])
	cyl(r, "Foot", 0.3, 0.35, 0.12, Vector3(0, 0.06, 0), mt["metal"])
	var lp := [Vector3(-0.5, 2.2, 0), Vector3(0.5, 2.25, 0), Vector3(0.0, 1.95, 0.12)]
	for i in lp.size():
		var l := sphere(r, "Lantern%d" % i, 0.22, lp[i], mt["lam%d" % i], Vector3(1, 1.25, 1))
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cyl(r, "Cap%d" % i, 0.09, 0.12, 0.06, lp[i] + Vector3(0, 0.29, 0), mt["wood_d"])
	return r

## Tisch + Bank, dampfender Topf
static func _nm_table(mt: Dictionary) -> Node3D:
	var r := Node3D.new()
	r.name = "Table"
	box(r, "TTop", Vector3(1.5, 0.07, 0.7), Vector3(0, 0.75, 0), mt["wood"])
	for px: float in [-0.65, 0.65]:
		box(r, "TLeg", Vector3(0.07, 0.72, 0.6), Vector3(px, 0.36, 0), mt["wood_d"])
	box(r, "Bench", Vector3(1.5, 0.06, 0.32), Vector3(0, 0.44, 0.6), mt["wood"])
	for px: float in [-0.6, 0.6]:
		box(r, "BLeg", Vector3(0.06, 0.42, 0.28), Vector3(px, 0.21, 0.6), mt["wood_d"])
	cyl(r, "Pot", 0.22, 0.2, 0.26, Vector3(0.2, 0.92, 0), mt["pot"])
	cyl(r, "Soup", 0.2, 0.2, 0.02, Vector3(0.2, 1.05, 0), mt["veg0"])
	sphere(r, "Bowl", 0.11, Vector3(-0.35, 0.8, 0.1), mt["cream"], Vector3(1, 0.5, 1))
	if not _HL:
		var st := CPUParticles3D.new()
		st.name = "Steam"
		st.position = Vector3(0.2, 1.1, 0)
		st.amount = 6
		st.lifetime = 1.6
		st.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		st.emission_sphere_radius = 0.12
		st.direction = Vector3.UP
		st.spread = 10.0
		st.gravity = Vector3(0, 0.4, 0)
		st.initial_velocity_min = 0.3
		st.initial_velocity_max = 0.5
		var sm := SphereMesh.new()
		sm.radius = 0.1
		sm.height = 0.2
		sm.radial_segments = 6
		sm.rings = 3
		var smt := StandardMaterial3D.new()
		smt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smt.vertex_color_use_as_albedo = true
		smt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.material = smt
		st.mesh = sm
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.4))
		g.set_color(1, Color(1, 1, 1, 0.0))
		st.color_ramp = g
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.6))
		cv.add_point(Vector2(1, 1.8))
		st.scale_amount_curve = cv
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(st)
	return r
