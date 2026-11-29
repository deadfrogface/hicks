class_name FxModels
extends RefCounted
## 3D-Modelle, nur aus Primitiv-Meshes per Code. Ueber Fx.build_*() aufrufen.
## Einheit: 1 = 1 m. Figuren stehen auf y=0, schauen nach -Z.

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

## Pro Frame aufrufen. heat 0..100 oder 0..1, squash 0..1 (1 direkt nach Hicks)
static func animate_player(model: Node3D, base: Color, heat: float, squash: float, alive: bool, t: float) -> void:
	if model == null:
		return
	var h := heat / 100.0 if heat > 1.0 else heat
	var body := model.get_node_or_null("Body") as Node3D
	if body:
		var sq := 1.0 + squash * 0.35
		var wob := sin(t * 8.0) * 0.03
		body.scale = Vector3(sq + wob, 1.0 / sq - wob, sq + wob)
		body.position.y = 0.5 + squash * 0.25
		var ball := body.get_node_or_null("Ball") as MeshInstance3D
		if ball and ball.material_override is StandardMaterial3D:
			var m := ball.material_override as StandardMaterial3D
			var c := base.lerp(Color(1, 0.15, 0.05), clampf(h, 0.0, 1.0) * 0.8)
			if h > 0.8:
				c = c.lerp(Color.WHITE, (sin(t * 30.0) * 0.5 + 0.5) * (h - 0.8) * 2.5)
			if not alive:
				c = Color(0.3, 0.3, 0.3)
			m.albedo_color = c
			m.emission_enabled = h > 0.5
			m.emission = Color(1, 0.3, 0.05)
			m.emission_energy_multiplier = maxf(h - 0.5, 0.0) * 3.0
		var mouth := body.get_node_or_null("Mouth") as Node3D
		if mouth:
			mouth.scale = Vector3(1.4, 0.5 + squash * 1.5, 0.5)
	var gun := model.get_node_or_null("Gun") as Node3D
	if gun:
		gun.position.z = -0.1 + squash * 0.2
	# Flammen auf dem Kopf ab 60 % Hitze
	var flame := model.get_node_or_null("Flame") as CPUParticles3D
	if flame == null and h > 0.6 and DisplayServer.get_name() != "headless":
		flame = _flame()
		model.add_child(flame)
	if flame:
		flame.emitting = alive and h > 0.6
	# Dampf aus den Ohren ab 30 % Hitze
	var steam := model.get_node_or_null("Steam") as CPUParticles3D
	if steam == null and h > 0.3 and DisplayServer.get_name() != "headless":
		steam = _heat_steam()
		model.add_child(steam)
	if steam:
		steam.emitting = alive and h > 0.3
	model.rotation.z = 0.0 if alive else PI / 2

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

## Pfefferminz-Geist: Minz-Geist mit weissen Bonbon-Streifen, Minzblaettern und Eiszapfen. Kinder: Body, Stripes, Leaf
static func mint_ghost() -> Node3D:
	var root := Node3D.new()
	root.name = "MintGhostModel"
	_shadow(root, 0.55)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.9
	root.add_child(body)
	# Laken mit Geister-Shader (Minz-Toenung, eisblauer Rand) statt Kugel+Zylinder+Zipfelkugeln
	var sheet := ghost_sheet(body, "Sheet", Color(0.55, 0.98, 0.82), Vector3(0, -0.02, 0), Vector3(1.22, 1.08, 1.22), Color(0.7, 0.95, 1.0))
	var smm := (sheet.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	smm.set_shader_parameter("stripes", 1.0)
	sheet.material_override = smm
	var wm := toon(Color(1, 1, 1))
	# Bonbon-Streifen jetzt im Geister-Shader (Spiralbaender auf dem Laken, drehen sich)
	var ice := mat(Color(0.8, 0.97, 1.0), 0.1, 0.6)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		var ic := cyl(body, "Icicle%d" % i, 0.05, 0.0, 0.28, Vector3(cos(a) * 0.66, -0.92, sin(a) * 0.66), ice)
		ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	leaf.position = Vector3(0.05, 0.55, 0)
	body.add_child(leaf)
	var lg := toon(Color(0.15, 0.7, 0.3))
	for k in 2:
		var l := sphere(leaf, "L%d" % k, 0.22, Vector3(-0.15 + k * 0.3, 0.06, 0), lg, Vector3(1.3, 0.18, 0.6))
		l.rotation.z = 0.5 if k == 0 else -0.5
	cyl(leaf, "Stalk", 0.03, 0.03, 0.15, Vector3(0, -0.02, 0), lg)
	_eyes(body, 0.12, -0.46, 0.18, 0.1)
	# frostige Augenbrauen
	for x: float in [-0.18, 0.18]:
		var br := box(body, "Brow%d" % int(x * 10), Vector3(0.2, 0.05, 0.05), Vector3(x, 0.3, -0.5), wm)
		br.rotation.z = -0.3 * signf(x)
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
	# Ansage vor dem Rammstoss: Augen kneifen sich gleichmaessig zusammen (frueher Blinzeln bis ~6 Hz)
	for n in ["Eye-1", "Eye1"]:
		var e := body.get_node_or_null(n) as Node3D
		if e:
			e.scale.y = lerpf(1.0, 0.25, smoothstep(0.3, 0.95, charge))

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

## Arena: Schachbrett-Boden, Wand-Bande, Licht, Environment. size in Metern (x, z), zentriert um 0
static func arena(size: Vector2) -> Node3D:
	var root := Node3D.new()
	root.name = "Arena"
	root.add_child(cantine(Rect2(-size / 2.0, size)))
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-20, -150, 0)
	fill.light_energy = 0.28
	fill.light_color = Color(0.55, 0.62, 0.9)
	fill.shadow_enabled = false
	root.add_child(fill)
	var we := WorldEnvironment.new()
	we.name = "Env"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.02, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.45, 0.7)
	env.ambient_light_energy = 0.35
	# Weicheres Licht: Umgebungslicht teils aus einem prozeduralen Himmel (oben warm-hell, Horizont/unten kuehler)
	# statt nur einer Einheitsfarbe -> Figuren/Plattformen bekommen sanfte Verlaeufe. Hintergrund bleibt Farbe;
	# arena_theme.gd setzt weiterhin ambient_light_color/energy je Theme (wird mit dem Himmel gemischt).
	if Gfx.level() >= 1:
		var sky_m := ProceduralSkyMaterial.new()
		sky_m.sky_top_color = Color(0.6, 0.55, 0.48)
		sky_m.sky_horizon_color = Color(0.38, 0.36, 0.46)
		sky_m.ground_horizon_color = Color(0.26, 0.24, 0.32)
		sky_m.ground_bottom_color = Color(0.12, 0.11, 0.17)
		sky_m.sun_angle_max = 0.0
		var sky := Sky.new()
		sky.sky_material = sky_m
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.14, 0.1, 0.12)
	env.fog_density = 0.008
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 1.0
	env.fog_sun_scatter = 0.15
	we.environment = env
	root.add_child(we)
	root.set_script(load("res://scripts/fx/arena_theme.gd"))
	root.set("rect", Rect2(-size / 2.0, size))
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

## Heisse Grillplatte (Gegner-Hazard grill_plate.gd), size = x/z in m: Gussplatte, gluehende Roststaebe, Wuerstchen, Rauch
static func grill(size: Vector2) -> Node3D:
	var root := Node3D.new()
	root.name = "GrillModel"
	box(root, "Plate", Vector3(size.x, 0.12, size.y), Vector3(0, 0.06, 0), mat(Color(0.18, 0.16, 0.16), 0.5))
	box(root, "Rim", Vector3(size.x + 0.16, 0.05, size.y + 0.16), Vector3(0, 0.02, 0), mat(Color(0.35, 0.33, 0.33), 0.3))
	var hot := mat(Color(1.0, 0.35, 0.08), 0.4, 2.5)
	var bars := maxi(3, int(size.y / 0.3))
	for i in bars:
		var b := box(root, "Bar%d" % i, Vector3(size.x * 0.92, 0.03, 0.06), Vector3(0, 0.135, -size.y * 0.42 + i * size.y * 0.84 / (bars - 1)), hot)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wurst := toon(Color(0.75, 0.35, 0.2))
	for i in 3:
		var w := cyl(root, "Wurst%d" % i, 0.08, 0.08, 0.5, Vector3(-size.x * 0.3 + i * size.x * 0.3, 0.22, size.y * (0.15 if i % 2 == 0 else -0.2)), wurst)
		w.rotation.z = PI / 2
		w.rotation.y = 0.3 * (i - 1)
	var sm := _steam(Vector3(0, 0.3, 0))
	root.add_child(sm)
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

## 2. Arena "Nachtmarkt" (ab W11): Buden mit Streifen-Markisen aussen, Lampion-Ketten ueber den Banden,
## warme Omni-Lichter (ohne Schatten). Nur Deko ausserhalb des Felds; Boden/Banden tauscht arena_theme.gd.
static func nachtmarkt(rect: Rect2) -> Node3D:
	var root := Node3D.new()
	root.name = "Nachtmarkt"
	var c := rect.get_center()
	var size := rect.size
	var wood := toon(Color(0.5, 0.3, 0.16))
	var awn := [[Color(0.9, 0.15, 0.15), Color(1, 0.95, 0.85)], [Color(0.15, 0.45, 0.9), Color(1, 0.95, 0.85)], [Color(0.95, 0.7, 0.1), Color(0.9, 0.2, 0.1)], [Color(0.2, 0.7, 0.35), Color(1, 0.95, 0.85)]]
	var goods := [Color(0.85, 0.2, 0.1), Color(0.95, 0.8, 0.3), Color(0.6, 0.35, 0.15), Color(0.4, 0.75, 0.25), Color(1, 0.6, 0.75)]
	var signs := ["BREZELN", "WASABI", "CHILI", "GURKEN", "ZUCKERWATTE", "SUSHI", "GRILL", "LIMO"]
	var stalls: Array = []
	for i in 5:   # Nordseite (hinten)
		stalls.append([Vector3(c.x - size.x * 0.4 + i * size.x * 0.2, 0, rect.position.y - 3.2), 0.0])
	for i in 3:   # Seiten
		stalls.append([Vector3(rect.position.x - 3.4, 0, c.y - size.y * 0.3 + i * size.y * 0.3), PI / 2])
		stalls.append([Vector3(rect.end.x + 3.4, 0, c.y - size.y * 0.3 + i * size.y * 0.3), -PI / 2])
	for k in stalls.size():
		var st := Node3D.new()
		st.name = "Stall%d" % k
		st.position = stalls[k][0]
		st.rotation.y = stalls[k][1]
		root.add_child(st)
		var ac: Array = awn[k % awn.size()]
		box(st, "Counter", Vector3(4.2, 1.0, 1.4), Vector3(0, 0.5, 0), wood)
		box(st, "CounterTop", Vector3(4.4, 0.1, 1.6), Vector3(0, 1.05, 0), toon(Color(0.7, 0.45, 0.25)))
		for px: float in [-2.0, 2.0]:
			box(st, "Post%d" % int(px), Vector3(0.15, 3.0, 0.15), Vector3(px, 1.5, -0.6), wood)
		for j in 6:
			var sb := box(st, "Awn%d" % j, Vector3(0.72, 0.08, 2.0), Vector3(-1.8 + j * 0.72, 3.0, 0.1), toon(ac[j % 2]))
			sb.rotation.x = -0.35
			sb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for j in 5:
			var g := sphere(st, "Good%d" % j, 0.22, Vector3(-1.6 + j * 0.8, 1.25, 0.1), toon(goods[(j + k) % goods.size()]), Vector3(1.2, 0.8, 1.0))
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lb := Label3D.new()
		lb.name = "Sign"
		lb.text = signs[k % signs.size()]
		lb.font_size = 72
		lb.pixel_size = 0.01
		lb.outline_size = 12
		lb.modulate = Color(1, 0.9, 0.6)
		lb.position = Vector3(0, 3.6, 0.6)
		lb.rotation.x = -0.6
		st.add_child(lb)
	# Lampion-Ketten ueber den 4 Banden (Feld bleibt frei, Kamera sieht durch)
	var lam := [Color(1, 0.3, 0.15), Color(1, 0.65, 0.15), Color(1, 0.85, 0.3)]
	var lam_m: Array = []
	for col: Color in lam:
		lam_m.append(mat(col, 0.4, 2.2))
	var cord := mat(Color(0.08, 0.06, 0.06))
	# Keine Kette an der Vorderbande (rect.end.y): die haengt zwischen Kamera und Feld und verdeckt den unteren Bildrand
	var runs := [[Vector3(c.x, 3.4, rect.position.y - 0.4), size.x, 0.0], [Vector3(rect.position.x - 0.4, 3.4, c.y), size.y, PI / 2], [Vector3(rect.end.x + 0.4, 3.4, c.y), size.y, PI / 2]]
	for r in runs.size():
		var ls := Node3D.new()
		ls.name = "LString%d" % r
		ls.position = runs[r][0]
		ls.rotation.y = runs[r][2]
		root.add_child(ls)
		var ln: float = runs[r][1]
		var cb := box(ls, "Cord", Vector3(ln, 0.03, 0.03), Vector3.ZERO, cord)
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var n := int(ln / 2.2)
		for i in n:
			var x := -ln / 2.0 + (i + 0.5) * ln / n
			var sag := -0.35 * (1.0 - pow((x / (ln / 2.0)), 2.0))
			var lp := sphere(ls, "Lamp%d" % i, 0.32, Vector3(x, sag - 0.35, 0), lam_m[(i + r) % lam_m.size()], Vector3(1, 1.25, 1))
			lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Warme Lichter: 6 Omnis, keine Schatten
	var lpos := [Vector3(rect.position.x + size.x * 0.2, 4.0, rect.position.y), Vector3(rect.end.x - size.x * 0.2, 4.0, rect.position.y),
		Vector3(rect.position.x + size.x * 0.2, 4.0, rect.end.y), Vector3(rect.end.x - size.x * 0.2, 4.0, rect.end.y),
		Vector3(rect.position.x, 4.0, c.y), Vector3(rect.end.x, 4.0, c.y)]
	for i in lpos.size():
		var ol := OmniLight3D.new()
		ol.name = "Glow%d" % i
		ol.position = lpos[i]
		ol.light_color = Color(1.0, 0.6, 0.3)
		ol.light_energy = 2.4
		ol.omni_range = 13.0
		ol.omni_attenuation = 1.2
		ol.shadow_enabled = false
		root.add_child(ol)
	# Grill-Glut an der Grill-Bude (Funken)
	var grill: Node3D = root.get_node("Stall6")
	root.add_child(_steam(grill.position + Vector3(0, 1.4, 0)))
	_nm_props(root, rect)
	outline(root, OL_PROP, INK, false, true)   # merged + Outline wie alle Props
	return root

## Nachtmarkt-Prop-Set (nur ausserhalb des Felds, gemeinsame Materialien, je Prop 1 Node -> merge_tree):
## Spiess-Kiosk mit Markise + Leuchttafel (Ecken hinten), Kistenstapel, Lampion-Traube, Tisch+Bank mit dampfendem Topf,
## Muelltonne mit Neon-Pfeil. Vorne (Kameraseite) nur niedrige Props (< 1 m), damit nichts das Feld verdeckt.
static func _nm_props(root: Node3D, rect: Rect2) -> void:
	var props := Node3D.new()
	props.name = "NmProps"
	root.add_child(props)
	var c := rect.get_center()
	var sz := rect.size
	var n := rect.position.y
	var s := rect.end.y
	var w := rect.position.x
	var e := rect.end.x
	var mt := {
		"wood": toon(Color(0.52, 0.32, 0.17)), "wood_d": toon(Color(0.36, 0.21, 0.11)), "crate": toon(Color(0.72, 0.52, 0.28)),
		"red": toon(Color(0.88, 0.18, 0.15)), "cream": toon(Color(1, 0.94, 0.82)), "metal": toon(Color(0.45, 0.48, 0.55)),
		"bin": toon(Color(0.2, 0.42, 0.32)), "pot": toon(Color(0.25, 0.25, 0.3)),
		"board": mat(Color(1.0, 0.85, 0.45), 0.4, 1.6), "neon": mat(Color(0.3, 1.0, 0.85), 0.3, 2.6), "neon2": mat(Color(1.0, 0.3, 0.6), 0.3, 2.6),
		"lam0": mat(Color(1, 0.35, 0.15), 0.4, 2.0), "lam1": mat(Color(1, 0.75, 0.25), 0.4, 2.0), "lam2": mat(Color(1, 0.5, 0.7), 0.4, 2.0),
		"veg0": toon(Color(0.9, 0.2, 0.1)), "veg1": toon(Color(0.4, 0.75, 0.25)), "veg2": toon(Color(1, 0.8, 0.2)),
	}
	# Hinten: Kiosk in beiden Ecken, dazwischen in den Buden-Luecken die Kleinprops
	_nm_place(props, _nm_kiosk(mt), Vector3(w - 2.6, 0, n - 2.6), -PI * 0.75)   # Front (-Z) zur Feldmitte
	_nm_place(props, _nm_kiosk(mt), Vector3(e + 2.6, 0, n - 2.6), PI * 0.75)
	var gx := [-0.3, -0.1, 0.1, 0.3]
	var row := [_nm_crates(mt, 3), _nm_lanterns(mt), _nm_table(mt), _nm_bin(mt)]
	for i in row.size():
		var pr: Node3D = row[i]
		pr.scale = Vector3.ONE * 1.3   # neben den 4-m-Buden sonst zu klein
		_nm_place(props, pr, Vector3(c.x + gx[i] * sz.x, 0, n - 2.9), PI + (0.2 if i == 0 else 0.0))
	# Seiten: niedrige Kisten an den Banden zwischen den Buden
	for side: float in [-1.0, 1.0]:
		var x := (w - 1.5) if side < 0.0 else (e + 1.5)
		_nm_place(props, _nm_crates(mt, 2), Vector3(x, 0, c.y - sz.y * 0.15), side * 0.4)
		_nm_place(props, _nm_bin(mt, false), Vector3(x, 0, c.y + sz.y * 0.15), 0.0)
	# Vorne (Kameraseite): nur flach, in den Ecken
	_nm_place(props, _nm_crates(mt, 1), Vector3(w - 1.8, 0, s + 1.6), 0.5)
	_nm_place(props, _nm_crates(mt, 1), Vector3(e + 1.8, 0, s + 1.6), -0.3)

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

## Muelltonne mit Neon-Pfeil (sign=false: nur Tonne, niedrig)
static func _nm_bin(mt: Dictionary, with_sign := true) -> Node3D:
	var r := Node3D.new()
	r.name = "Bin"
	cyl(r, "Body", 0.3, 0.26, 0.8, Vector3(0, 0.4, 0), mt["bin"])
	cyl(r, "Lid", 0.33, 0.33, 0.06, Vector3(0, 0.83, 0), mt["metal"])
	sphere(r, "Trash", 0.1, Vector3(0.12, 0.9, 0.05), mt["cream"], Vector3(1.2, 0.8, 1))
	if with_sign:
		cyl(r, "SPole", 0.035, 0.035, 2.0, Vector3(0.45, 1.0, 0.1), mt["metal"])
		var nm := Node3D.new()
		nm.name = "NeonSign"
		nm.position = Vector3(0.45, 1.9, 0.1)
		r.add_child(nm)
		var b0 := box(nm, "NBar", Vector3(0.7, 0.07, 0.05), Vector3(0, 0, 0), mt["neon"])
		var b1 := box(nm, "NTip1", Vector3(0.3, 0.07, 0.05), Vector3(-0.28, 0.09, 0), mt["neon"])
		b1.rotation.z = -0.7
		var b2 := box(nm, "NTip2", Vector3(0.3, 0.07, 0.05), Vector3(-0.28, -0.09, 0), mt["neon"])
		b2.rotation.z = 0.7
		var b3 := box(nm, "NRing", Vector3(0.12, 0.12, 0.05), Vector3(0.38, 0.25, 0), mt["neon2"])
		b3.rotation.z = PI / 4
		for b: MeshInstance3D in [b0, b1, b2, b3]:
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r

## Alberne Kantine um/auf ein Rect2 (x/z, Meter). Ohne Licht/Env (macht Core).
## Deko steht ausserhalb der Banden, im Feld nur flache Flecken (keine Kollision noetig).
static func cantine(rect: Rect2) -> Node3D:
	var root := Node3D.new()
	root.name = "Cantine"
	var c := rect.get_center()
	var size := rect.size
	# Boden
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "Floor"
	var pm := PlaneMesh.new()
	pm.size = size
	if not _HL: floor_mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/arena_floor.gdshader")
	# ruhiger Boden (wenig Kontrast/Saettigung), damit Figuren und Gegner sich abheben
	sm.set_shader_parameter("tiles", size / 2.0)
	sm.set_shader_parameter("col_a", Color(0.56, 0.54, 0.5))
	sm.set_shader_parameter("col_b", Color(0.43, 0.52, 0.5))
	floor_mi.material_override = sm
	floor_mi.position = Vector3(c.x, 0, c.y)
	root.add_child(floor_mi)
	# Aussenboden (dunkler)
	var outer := box(root, "OuterFloor", Vector3(size.x + 24, 0.1, size.y + 24), Vector3(c.x, -0.06, c.y), toon(Color(0.35, 0.25, 0.3)))
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Banden: Tabletts-Rueckgabe-Band in Kantinen-Orange
	var wall := toon(Color(0.95, 0.55, 0.3))
	var trim := mat(Color(0.95, 0.95, 0.9), 0.3)
	var h := 1.2
	var t := 0.5
	var specs := [
		[Vector3(size.x + t * 2, h, t), Vector3(c.x, h / 2, rect.position.y - t / 2)],
		[Vector3(size.x + t * 2, h, t), Vector3(c.x, h / 2, rect.end.y + t / 2)],
		[Vector3(t, h, size.y), Vector3(rect.position.x - t / 2, h / 2, c.y)],
		[Vector3(t, h, size.y), Vector3(rect.end.x + t / 2, h / 2, c.y)],
	]
	for i in specs.size():
		var w := box(root, "Wall%d" % i, specs[i][0], specs[i][1], wall)
		box(w, "Trim", Vector3(specs[i][0].x + 0.04, 0.12, specs[i][0].z + 0.04), Vector3(0, h / 2, 0), trim)
	# Essensflecken im Feld
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var stains := [Color(0.7, 0.25, 0.1, 0.45), Color(0.8, 0.65, 0.2, 0.45), Color(0.35, 0.5, 0.2, 0.4)]
	for i in 14:
		var s := cyl(root, "Stain%d" % i, 1.0, 1.0, 0.01, Vector3(rng.randf_range(rect.position.x + 2, rect.end.x - 2), 0.015, rng.randf_range(rect.position.y + 2, rect.end.y - 2)), mat(stains[i % 3], 0.2))
		var r := rng.randf_range(0.4, 1.3)
		s.scale = Vector3(r, 1, r * rng.randf_range(0.6, 1.0))
		s.rotation.y = rng.randf() * TAU
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Essensausgabe hinten (Nordseite)
	var counter_z := rect.position.y - 3.0
	var steel := mat(Color(0.75, 0.78, 0.82), 0.25)
	steel.metallic = 0.7
	box(root, "Counter", Vector3(size.x * 0.6, 1.1, 1.4), Vector3(c.x, 0.55, counter_z), steel)
	box(root, "SneezeGuard", Vector3(size.x * 0.6, 0.05, 1.0), Vector3(c.x, 1.7, counter_z + 0.2), mat(Color(0.8, 0.95, 1.0, 0.35), 0.05))
	var foods := [Color(0.85, 0.25, 0.1), Color(0.95, 0.85, 0.3), Color(0.45, 0.65, 0.2), Color(0.6, 0.4, 0.25), Color(0.95, 0.95, 0.85)]
	for i in 8:
		var x := c.x - size.x * 0.27 + i * size.x * 0.54 / 7.0
		box(root, "Tray%d" % i, Vector3(1.4, 0.15, 0.9), Vector3(x, 1.15, counter_z), steel)
		sphere(root, "Food%d" % i, 0.45, Vector3(x, 1.2, counter_z), mat(foods[i % foods.size()], 0.7), Vector3(1.4, 0.35, 0.9))
	# Riesiger Chili-Topf mit Dampf
	var pot_pos := Vector3(c.x + size.x * 0.38, 0, counter_z - 0.5)
	cyl(root, "Pot", 1.6, 1.4, 2.4, pot_pos + Vector3(0, 1.2, 0), mat(Color(0.25, 0.25, 0.3), 0.3))
	cyl(root, "Chili", 1.5, 1.5, 0.1, pot_pos + Vector3(0, 2.35, 0), mat(Color(0.85, 0.15, 0.05), 0.4, 0.8))
	var ladle := cyl(root, "Ladle", 0.06, 0.06, 2.4, pot_pos + Vector3(0.5, 2.8, 0), steel)
	ladle.rotation.z = 0.5
	root.add_child(_steam(pot_pos + Vector3(0, 2.5, 0)))
	# Menue-Tafel
	var board_pos := Vector3(c.x - size.x * 0.38, 0, counter_z - 0.3)
	box(root, "Board", Vector3(5.0, 2.8, 0.2), board_pos + Vector3(0, 3.0, 0), mat(Color(0.12, 0.2, 0.15), 0.9))
	for side: float in [-1.0, 1.0]:
		box(root, "Leg%d" % int(side), Vector3(0.2, 3.0, 0.2), board_pos + Vector3(side * 2.2, 1.5, 0), toon(Color(0.5, 0.3, 0.15)))
	var menu := Label3D.new()
	menu.name = "Menu"
	menu.text = "HEUTE:\nCHILI SIN CARNE\nmit Extra-Schluckauf\n\nWasser: gratis"
	menu.font_size = 64
	menu.outline_size = 0
	menu.pixel_size = 0.008
	menu.modulate = Color(0.95, 0.95, 0.9)
	menu.position = board_pos + Vector3(0, 3.0, 0.12)
	root.add_child(menu)
	# Tische + Baenke links und rechts aussen
	var wood := toon(Color(0.7, 0.45, 0.25))
	var tray_cols := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.2), Color(0.4, 0.8, 0.4)]
	for side: float in [-1.0, 1.0]:
		var x := (rect.end.x + 3.5) if side > 0 else (rect.position.x - 3.5)
		for j in 3:
			var z := c.y - size.y * 0.3 + j * size.y * 0.3
			var tbl := Node3D.new()
			tbl.name = "Table%d_%d" % [int(side), j]
			tbl.position = Vector3(x, 0, z)
			root.add_child(tbl)
			box(tbl, "Top", Vector3(2.2, 0.12, 4.0), Vector3(0, 0.9, 0), wood)
			for lx: float in [-0.9, 0.9]:
				for lz: float in [-1.7, 1.7]:
					box(tbl, "Leg", Vector3(0.12, 0.9, 0.12), Vector3(lx, 0.45, lz), wood)
			for bx: float in [-1.5, 1.5]:
				box(tbl, "Bench", Vector3(0.5, 0.1, 4.0), Vector3(bx, 0.5, 0), wood)
			box(tbl, "Tray", Vector3(0.8, 0.06, 0.6), Vector3(0.3, 0.99, rng.randf_range(-1.2, 1.2)), mat(tray_cols[(j + int(side)) % 4], 0.5))
			sphere(tbl, "Bowl", 0.22, Vector3(-0.4, 1.05, rng.randf_range(-1.2, 1.2)), mat(Color.WHITE, 0.3), Vector3(1, 0.5, 1))
	_floor_props(root, rect, rng, steel, foods, tray_cols)
	# Haengelampen
	for i in 6:
		var lx := (rect.end.x + 3.5) if i % 2 == 0 else (rect.position.x - 3.5)
		var lp := Vector3(lx, 4.0, c.y - size.y * 0.3 + int(i / 2) * size.y * 0.3)
		cyl(root, "Cord%d" % i, 0.02, 0.02, 3.0, lp + Vector3(0, 1.5, 0), mat(Color(0.1, 0.1, 0.1)))
		cyl(root, "Shade%d" % i, 0.3, 0.9, 0.6, lp, toon(Color(0.95, 0.8, 0.3)))
		sphere(root, "Bulb%d" % i, 0.2, lp + Vector3(0, -0.3, 0), mat(Color(1, 0.95, 0.7), 0.2, 3.0))
	_decor(root, rect, steel)
	_props(root, rect)
	merge_scenery(root, ["Floor", "OuterFloor", "Wall0", "Wall1", "Wall2", "Wall3"])
	return root

## Perf (4P-Splitscreen): statische Arena-Deko verschmelzen (Kantine ~250 Einzel-Meshes -> wenige Draws pro View).
## Knoten mit Skript (zerstoerbare Props) samt Teilbaum bleiben unangetastet; keep = Top-Level-Meshes, die
## arena_theme einzeln braucht (Floor-Shader, Wall0-3 umfaerben, OuterFloor bleibt in allen Themes sichtbar).
static func merge_scenery(root: Node3D, keep: Array = []) -> void:
	if _HL:
		return
	var nodes: Array[Node] = [root]
	var i := 0
	while i < nodes.size():
		var n := nodes[i]
		i += 1
		for c in n.get_children():
			if c is Node3D and c.get_script() == null and not (c is CPUParticles3D) and not (c is MeshInstance3D and c.get_child_count() == 0):
				nodes.append(c)
	for n in nodes:
		if is_instance_valid(n) and n != root and not (n is MeshInstance3D):
			merge_static(n as Node3D)
	if not keep.is_empty():
		merge_static(root, keep)

## Zerstoerbare Props im Feld: 2 Chili-Kisten, 1 Wasserfass (Logik in prop.gd)
static func _props(root: Node3D, rect: Rect2) -> void:
	var c := rect.get_center()
	var spots := [[Vector2(-0.33, 0.3), "crate"], [Vector2(0.35, -0.28), "crate"], [Vector2(-0.05, -0.33), "barrel"]]
	var ps: Script = load("res://scripts/fx/prop.gd")
	for sp in spots:
		var v: Vector2 = sp[0]
		var kind: String = sp[1]
		var holder := Node3D.new()
		holder.name = "Prop_" + kind
		holder.position = Vector3(c.x + v.x * rect.size.x, 0, c.y + v.y * rect.size.y)
		holder.rotation.y = randf() * TAU
		var m := chili_crate() if kind == "crate" else water_barrel()
		holder.add_child(outline(m, OL_PROP, INK, false, true))
		holder.set_script(ps)
		holder.set("kind", kind)
		root.add_child(holder)

static func chili_crate() -> Node3D:
	var r := Node3D.new()
	r.name = "Crate"
	var wood := toon(Color(0.72, 0.5, 0.28))
	var wood_d := toon(Color(0.52, 0.34, 0.18))
	box(r, "Box", Vector3(1.2, 0.7, 0.9), Vector3(0, 0.35, 0), wood)
	for k in 2:
		box(r, "Slat%d" % k, Vector3(1.25, 0.1, 0.95), Vector3(0, 0.2 + k * 0.32, 0), wood_d)
	for x: float in [-0.55, 0.55]:
		box(r, "Post%d" % int(x * 10), Vector3(0.12, 0.72, 0.95), Vector3(x, 0.36, 0), wood_d)
	var red := toon(Color(0.9, 0.12, 0.08))
	var grn := toon(Color(0.2, 0.65, 0.2))
	for i in 5:
		var px := -0.4 + i * 0.2
		var ch := sphere(r, "Chili%d" % i, 0.12, Vector3(px, 0.74, randf_range(-0.2, 0.2)), red, Vector3(1, 1, 2.2))
		ch.rotation.y = randf_range(-0.8, 0.8)
		sphere(r, "Stem%d" % i, 0.04, ch.position + Vector3(0, 0.08, 0), grn)
	var lbl := Label3D.new()
	lbl.text = "SCHARF!"
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.outline_size = 10
	lbl.modulate = Color(1, 0.9, 0.2)
	lbl.position = Vector3(0, 0.38, 0.48)
	r.add_child(lbl)
	return r

static func water_barrel() -> Node3D:
	var r := Node3D.new()
	r.name = "Barrel"
	var blue := toon(Color(0.25, 0.5, 0.85))
	var steel := toon(Color(0.7, 0.72, 0.75))
	cyl(r, "Body", 0.5, 0.5, 1.1, Vector3(0, 0.55, 0), blue)
	for k in 2:
		cyl(r, "Hoop%d" % k, 0.53, 0.53, 0.08, Vector3(0, 0.25 + k * 0.6, 0), steel)
	cyl(r, "Lid", 0.46, 0.46, 0.04, Vector3(0, 1.11, 0), steel)
	var drop := sphere(r, "Drop", 0.16, Vector3(0, 0.6, 0.5), toon(Color(0.95, 0.98, 1.0)), Vector3(1, 1.3, 0.4))
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r

## Rand-Deko ausserhalb des Feldes: Kachelwand, Uhr, Automat, Muelleimer, Pflanzen + Ambient-Staub
static func _decor(root: Node3D, rect: Rect2, steel: Material) -> void:
	var d := Node3D.new()
	d.name = "Decor"
	root.add_child(d)
	var c := rect.get_center()
	var size := rect.size
	# Kachelwand hinter der Ausgabe
	var wz := rect.position.y - 5.0
	var tile_a := toon(Color(0.92, 0.92, 0.86))
	var tile_b := toon(Color(0.3, 0.62, 0.6))
	box(d, "BackWall", Vector3(size.x + 14, 6.0, 0.4), Vector3(c.x, 3.0, wz), tile_a)
	box(d, "TileBand", Vector3(size.x + 14, 0.6, 0.45), Vector3(c.x, 1.6, wz), tile_b)
	box(d, "TileBand2", Vector3(size.x + 14, 0.25, 0.45), Vector3(c.x, 4.6, wz), tile_b)
	var sgn := Label3D.new()
	sgn.name = "Sign"
	sgn.text = "KANTINE"
	sgn.font_size = 160
	sgn.pixel_size = 0.012
	sgn.outline_size = 24
	sgn.modulate = Color(0.95, 0.4, 0.2)
	sgn.outline_modulate = Color(0.08, 0.04, 0.1)
	sgn.position = Vector3(c.x, 5.0, wz + 0.25)
	d.add_child(sgn)
	# Wanduhr (Zeiger auf kurz vor Mittag)
	var clock := Node3D.new()
	clock.name = "Clock"
	clock.position = Vector3(c.x + size.x * 0.18, 4.4, wz + 0.25)
	d.add_child(clock)
	var face := cyl(clock, "Face", 0.7, 0.7, 0.1, Vector3.ZERO, toon(Color(0.98, 0.98, 0.95)))
	face.rotation.x = PI / 2
	var rim := cyl(clock, "Rim", 0.78, 0.78, 0.08, Vector3(0, 0, -0.02), toon(Color(0.85, 0.2, 0.15)))
	rim.rotation.x = PI / 2
	var dark := toon(Color(0.1, 0.08, 0.1))
	var hh := box(clock, "Hour", Vector3(0.07, 0.4, 0.03), Vector3(-0.05, 0.17, 0.07), dark)
	hh.rotation.z = 0.25
	box(clock, "Minute", Vector3(0.05, 0.6, 0.03), Vector3(0, 0.28, 0.08), dark)
	# Getraenkeautomat + Muelleimer links/rechts hinten
	for side: float in [-1.0, 1.0]:
		var vx := (rect.end.x + 4.0) if side > 0 else (rect.position.x - 4.0)
		var vz := rect.position.y - 1.5
		var vm := Node3D.new()
		vm.name = "Vending%d" % int(side)
		vm.position = Vector3(vx, 0, vz)
		d.add_child(vm)
		box(vm, "Body", Vector3(1.6, 2.6, 1.0), Vector3(0, 1.3, 0), toon(Color(0.85, 0.15, 0.2) if side > 0 else Color(0.2, 0.4, 0.85)))
		box(vm, "Glass", Vector3(1.0, 1.6, 0.05), Vector3(-0.15, 1.6, 0.52), mat(Color(0.7, 0.9, 1.0), 0.1, 0.6))
		for r in 3:
			for k in 3:
				box(vm, "Can", Vector3(0.18, 0.3, 0.05), Vector3(-0.45 + k * 0.3, 1.05 + r * 0.5, 0.56), mat([Color(1, 0.8, 0.1), Color(0.3, 0.9, 0.4), Color(1, 0.4, 0.7)][(r + k) % 3], 0.4, 0.4))
		box(vm, "Slot", Vector3(0.12, 0.3, 0.05), Vector3(0.6, 1.5, 0.52), dark)
		var bin := Node3D.new()
		bin.name = "Bin%d" % int(side)
		bin.position = Vector3(vx, 0, rect.end.y + 2.0)
		d.add_child(bin)
		cyl(bin, "Can", 0.5, 0.42, 1.1, Vector3(0, 0.55, 0), toon(Color(0.35, 0.45, 0.35)))
		var lid := cyl(bin, "Lid", 0.55, 0.55, 0.08, Vector3(0.2, 1.15, 0), steel)
		lid.rotation.z = 0.35
		sphere(bin, "Trash", 0.3, Vector3(-0.1, 1.1, 0.05), toon(Color(0.9, 0.85, 0.7)))
		bin.add_child(_flies(Vector3(0, 1.5, 0)))
		# Topfpflanze
		var pl := Node3D.new()
		pl.name = "Plant%d" % int(side)
		pl.position = Vector3(vx, 0, c.y)
		d.add_child(pl)
		cyl(pl, "Pot", 0.45, 0.35, 0.7, Vector3(0, 0.35, 0), toon(Color(0.8, 0.45, 0.25)))
		var leaf := toon(Color(0.3, 0.7, 0.3))
		for k in 5:
			var a := k * TAU / 5.0
			var lf := sphere(pl, "Leaf%d" % k, 0.35, Vector3(cos(a) * 0.3, 1.1 + (k % 2) * 0.25, sin(a) * 0.3), leaf, Vector3(0.6, 1.4, 0.6))
			lf.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	d.add_child(_dust_motes(rect))

## Ein Emitter fuer schwebenden Staub im Lampenlicht (billig)
static func _dust_motes(rect: Rect2) -> Node3D:
	if DisplayServer.get_name() == "headless":
		return Node3D.new()
	var p := CPUParticles3D.new()
	p.name = "DustMotes"
	var c := rect.get_center()
	p.position = Vector3(c.x, 2.5, c.y)
	p.amount = 48
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(rect.size.x * 0.5, 1.5, rect.size.y * 0.5)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, 0.05, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	var m := SphereMesh.new()
	m.radius = 0.04
	m.height = 0.08
	m.radial_segments = 4
	m.rings = 2
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not _HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.75, 0.0))
	g.add_point(0.5, Color(1, 0.95, 0.75, 0.6))
	g.set_color(g.get_point_count() - 1, Color(1, 0.95, 0.75, 0.0))
	p.color_ramp = g
	return p

## Kleine Fliegen-Wolke ueber dem Muell
static func _flies(pos: Vector3) -> Node3D:
	if DisplayServer.get_name() == "headless":
		var n := Node3D.new()
		n.position = pos
		return n
	var p := CPUParticles3D.new()
	p.name = "Flies"
	p.position = pos
	p.amount = 6
	p.lifetime = 1.2
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.radial_accel_min = -4.0
	p.radial_accel_max = -2.5
	p.tangential_accel_min = 2.0
	p.tangential_accel_max = 3.0
	var m := SphereMesh.new()
	m.radius = 0.04
	m.height = 0.08
	m.radial_segments = 4
	m.rings = 2
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(0.05, 0.05, 0.05)
	m.material = mt
	if not _HL: p.mesh = m
	return p

## Deko im Spielfeld (flach, ohne Kollision): Pfuetzen, verlorene Tabletts, Toepfe an der Bande
static func _floor_props(root: Node3D, rect: Rect2, rng: RandomNumberGenerator, steel: Material, foods: Array, tray_cols: Array) -> void:
	var props := Node3D.new()
	props.name = "FloorProps"
	root.add_child(props)
	var inner := rect.grow(-2.5)
	# Wasserpfuetzen (glaenzend)
	var water := mat(Color(0.45, 0.7, 0.95, 0.55), 0.02)
	water.metallic_specular = 1.0
	water.rim_enabled = true
	for i in 6:
		var pos := Vector3(rng.randf_range(inner.position.x, inner.end.x), 0.02, rng.randf_range(inner.position.y, inner.end.y))
		for k in 3:
			var blob := cyl(props, "Puddle%d_%d" % [i, k], 1.0, 1.0, 0.01, pos + Vector3(rng.randf_range(-0.6, 0.6), k * 0.002, rng.randf_range(-0.4, 0.4)), water)
			var r := rng.randf_range(0.35, 0.9)
			blob.scale = Vector3(r, 1, r * rng.randf_range(0.6, 1.0))
			blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Verlorene Tabletts mit verschuettetem Essen
	for i in 7:
		var tr := Node3D.new()
		tr.name = "LostTray%d" % i
		tr.position = Vector3(rng.randf_range(inner.position.x, inner.end.x), 0, rng.randf_range(inner.position.y, inner.end.y))
		tr.rotation.y = rng.randf() * TAU
		props.add_child(tr)
		var tm := box(tr, "Tray", Vector3(0.9, 0.05, 0.65), Vector3(0, 0.03, 0), toon(tray_cols[i % tray_cols.size()]))
		tm.rotation.z = rng.randf_range(-0.08, 0.08)
		var fc: Color = foods[i % foods.size()]
		var spill := cyl(tr, "Spill", 1.0, 1.0, 0.01, Vector3(rng.randf_range(0.5, 0.9), 0.012, rng.randf_range(-0.3, 0.3)), mat(Color(fc.r, fc.g, fc.b, 0.7), 0.4))
		spill.scale = Vector3(0.45, 1, 0.3)
		spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i % 2 == 0:
			var bowl := sphere(tr, "Bowl", 0.18, Vector3(0.2, 0.1, 0.05), toon(Color(0.95, 0.95, 0.92)), Vector3(1, 0.5, 1))
			bowl.rotation.x = 1.2
		if i % 3 == 0:
			var spoon := box(tr, "Spoon", Vector3(0.05, 0.02, 0.45), Vector3(-0.55, 0.02, 0.1), steel)
			spoon.rotation.y = 0.7
	# Toepfe und Becher an der Bande
	var pot_cols := [Color(0.25, 0.25, 0.3), Color(0.7, 0.2, 0.15), Color(0.2, 0.35, 0.6)]
	for i in 10:
		var along := rng.randf()
		var side := i % 4
		var pos: Vector3
		match side:
			0: pos = Vector3(lerpf(rect.position.x + 1, rect.end.x - 1, along), 0, rect.position.y + 0.6)
			1: pos = Vector3(lerpf(rect.position.x + 1, rect.end.x - 1, along), 0, rect.end.y - 0.6)
			2: pos = Vector3(rect.position.x + 0.6, 0, lerpf(rect.position.y + 1, rect.end.y - 1, along))
			_: pos = Vector3(rect.end.x - 0.6, 0, lerpf(rect.position.y + 1, rect.end.y - 1, along))
		var pot := Node3D.new()
		pot.name = "WallPot%d" % i
		pot.position = pos
		pot.rotation.y = rng.randf() * TAU
		props.add_child(pot)
		if i % 3 == 2:
			# umgekippter Becher
			var cup := cyl(pot, "Cup", 0.14, 0.11, 0.3, Vector3(0, 0.14, 0), toon(Color(0.95, 0.9, 0.8)))
			cup.rotation.x = PI / 2
			var drip := cyl(pot, "Drip", 1.0, 1.0, 0.01, Vector3(0, 0.012, 0.35), water)
			drip.scale = Vector3(0.3, 1, 0.4)
		else:
			cyl(pot, "Pot", 0.32, 0.28, 0.45, Vector3(0, 0.225, 0), toon(pot_cols[i % pot_cols.size()]))
			cyl(pot, "Rim", 0.35, 0.35, 0.05, Vector3(0, 0.46, 0), steel)
			for hx: float in [-0.38, 0.38]:
				box(pot, "Handle", Vector3(0.1, 0.05, 0.12), Vector3(hx, 0.38, 0), steel)
			if i % 2 == 0:
				cyl(pot, "Soup", 0.3, 0.3, 0.02, Vector3(0, 0.43, 0), mat(foods[i % foods.size()], 0.5))

static func _steam(pos: Vector3) -> Node3D:
	if DisplayServer.get_name() == "headless":
		var n := Node3D.new()
		n.position = pos
		return n
	var p := CPUParticles3D.new()
	p.name = "Steam"
	p.position = pos
	p.amount = 16
	p.lifetime = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.2
	var m := SphereMesh.new()
	m.radius = 0.35
	m.height = 0.7
	m.radial_segments = 8
	m.rings = 4
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not _HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.35))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.5))
	cv.add_point(Vector2(1, 2.0))
	p.scale_amount_curve = cv
	return p

## Pups-Igel (r 0.6). Kinder: Roll (dreht beim Rollen), Face
static func hedgehog() -> Node3D:
	var root := Node3D.new()
	root.name = "HedgehogModel"
	_shadow(root, 0.6)
	var roll := Node3D.new()
	roll.name = "Roll"
	roll.position.y = 0.6
	root.add_child(roll)
	var body := toon(Color(0.55, 0.42, 0.3))
	sphere(roll, "Ball", 0.55, Vector3.ZERO, body)
	var spike_m := toon(Color(0.3, 0.2, 0.15))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.1
	cone.height = 0.4
	cone.radial_segments = 6
	var n := 40
	for i in n:
		# Fibonacci-Kugel, vorne (-Z) frei fuers Gesicht
		var y := 1.0 - (i + 0.5) / n * 2.0
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		if d.z < -0.55 and d.y < 0.5:
			continue
		var mi := MeshInstance3D.new()
		if not _HL:
			mi.mesh = cone
		mi.material_override = spike_m
		roll.add_child(mi)
		var b := Basis(Quaternion(Vector3.UP, d))
		mi.transform = Transform3D(b, d * 0.6)
	merge_static(roll)
	var face := Node3D.new()
	face.name = "Face"
	face.position.y = 0.6
	root.add_child(face)
	sphere(face, "Snout", 0.2, Vector3(0, -0.1, -0.5), toon(Color(0.95, 0.78, 0.62)), Vector3(1, 0.8, 1.3))
	sphere(face, "Nose", 0.07, Vector3(0, -0.05, -0.75), mat(OUTLINE, 0.2))
	_eyes(face, 0.12, -0.45, 0.16, 0.08)
	# Pupsklappe hinten
	sphere(face, "Butt", 0.12, Vector3(0, -0.2, 0.55), toon(Color(0.95, 0.6, 0.6)))
	return root

static func animate_hedgehog(model: Node3D, rolling: bool, t: float) -> void:
	var roll := model.get_node_or_null("Roll") as Node3D
	var face := model.get_node_or_null("Face") as Node3D
	if roll:
		if rolling:
			roll.rotation.x = -t * 12.0
			roll.scale = Vector3(1.05, 0.95, 1.05)
		else:
			roll.rotation.x = lerp_angle(roll.rotation.x, 0.0, 0.2)
			roll.scale = Vector3.ONE * (1.0 + sin(t * 6.0) * 0.03)
	if face:
		face.visible = not rolling

## Gaehn-Frosch. Kinder: Body, Jaw (klappt auf), Mouth
static func frog() -> Node3D:
	var root := Node3D.new()
	root.name = "FrogModel"
	_shadow(root, 0.7)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.45
	root.add_child(body)
	var green := toon(Color(0.4, 0.75, 0.3))
	var belly := toon(Color(0.85, 0.9, 0.55))
	sphere(body, "Ball", 0.6, Vector3.ZERO, green, Vector3(1.1, 0.75, 1.0))
	sphere(body, "Belly", 0.45, Vector3(0, -0.12, -0.2), belly, Vector3(1.0, 0.6, 0.9))
	for side: float in [-1.0, 1.0]:
		sphere(body, "Leg%d" % int(side), 0.25, Vector3(side * 0.55, -0.3, 0.2), green, Vector3(0.9, 0.6, 1.4))
		var bulb := sphere(body, "EyeBulb%d" % int(side), 0.2, Vector3(side * 0.28, 0.42, -0.25), green)
		var w := sphere(bulb, "Eye", 0.15, Vector3(0, 0.05, -0.08), mat(Color.WHITE, 0.3))
		sphere(w, "Pupil", 0.07, Vector3(0, 0, -0.12), mat(OUTLINE, 0.2), Vector3(1.4, 0.6, 1))
	# Maul: Innenraum + Unterkiefer
	var mouth := sphere(body, "Mouth", 0.42, Vector3(0, -0.05, -0.38), mat(Color(0.7, 0.15, 0.25), 0.6), Vector3(1.0, 0.05, 0.6))
	mouth.name = "Mouth"
	sphere(mouth, "Tongue", 0.22, Vector3(0, -0.2, 0.05), mat(Color(1.0, 0.45, 0.55), 0.5), Vector3(1, 0.5, 1.2))
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	jaw.position = Vector3(0, -0.08, -0.05)
	body.add_child(jaw)
	sphere(jaw, "Chin", 0.45, Vector3(0, -0.05, -0.32), green, Vector3(1.05, 0.35, 0.8))
	return root

## open 0..1: Maul auf (Gaehnen/Schnappen)
static func animate_frog(model: Node3D, open: float, t: float) -> void:
	var o := clampf(open, 0.0, 1.0)
	var body := model.get_node_or_null("Body") as Node3D
	if body == null:
		return
	body.scale = Vector3(1.0 - o * 0.05, 1.0 + o * 0.15 + sin(t * 3.0) * 0.02, 1.0)
	var jaw := body.get_node_or_null("Jaw") as Node3D
	if jaw:
		jaw.rotation.x = -o * 0.9
	var mouth := body.get_node_or_null("Mouth") as Node3D
	if mouth:
		mouth.scale = Vector3(1.0, 0.05 + o * 1.0, 0.6)
	for side in [-1, 1]:
		var bulb := body.get_node_or_null("EyeBulb%d" % side) as Node3D
		if bulb:
			bulb.scale.y = 1.0 - o * 0.7  # Augen zu beim Gaehnen

static func _flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flame"
	p.position = Vector3(0, 1.0, 0)
	p.amount = 20
	p.lifetime = 0.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0, 3.0, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	var m := SphereMesh.new()
	m.radius = 0.12
	m.height = 0.24
	m.radial_segments = 6
	m.rings = 3
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not _HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.4, 1))
	g.add_point(0.4, Color(1, 0.4, 0.05, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.3, 0.1, 0.1, 0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1.0))
	cv.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = cv
	return p

## Spuck-Lama (r 0.8, Front -Z). Kind "Neck" (rotation.x: + = Kopf zurueck), darin "Head"
static func llama() -> Node3D:
	var root := Node3D.new()
	root.name = "LlamaModel"
	_shadow(root, 0.8)
	var wool := toon(Color(0.96, 0.9, 0.76))
	var wool_d := toon(Color(0.85, 0.76, 0.6))
	var hoof := toon(Color(0.3, 0.22, 0.18))
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 1.2, 0.15)
	root.add_child(body)
	sphere(body, "Torso", 0.7, Vector3.ZERO, wool, Vector3(0.95, 0.8, 1.35))
	# Wollbueschel
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 9:
		var a := rng.randf() * TAU
		sphere(body, "Fluff%d" % i, rng.randf_range(0.22, 0.32), Vector3(cos(a) * 0.6, rng.randf_range(-0.15, 0.2), sin(a) * 0.8), wool)
	# Bunte Decke
	box(body, "Blanket", Vector3(1.2, 0.08, 0.8), Vector3(0, 0.6, 0.05), toon(Color(0.85, 0.2, 0.35)))
	for k in 3:
		box(body, "Stripe%d" % k, Vector3(1.22, 0.09, 0.08), Vector3(0, 0.61, -0.25 + k * 0.25), toon([Color(1, 0.8, 0.2), Color(0.2, 0.7, 0.8), Color(0.4, 0.8, 0.3)][k]))
	sphere(body, "Tail", 0.18, Vector3(0, 0.25, 0.92), wool)
	for x: float in [-0.35, 0.35]:
		for z: float in [-0.45, 0.6]:
			cyl(root, "Leg", 0.1, 0.12, 0.9, Vector3(x, 0.45, z + 0.15), wool_d)
			cyl(root, "Hoof", 0.13, 0.13, 0.1, Vector3(x, 0.05, z + 0.15), hoof)
	var neck := Node3D.new()
	neck.name = "Neck"
	neck.position = Vector3(0, 1.55, -0.45)
	root.add_child(neck)
	cyl(neck, "NeckMesh", 0.2, 0.26, 1.1, Vector3(0, 0.5, 0), wool)
	sphere(neck, "NeckFluff", 0.28, Vector3(0, 0.15, 0), wool)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.1, -0.05)
	neck.add_child(head)
	sphere(head, "Skull", 0.3, Vector3.ZERO, wool, Vector3(0.9, 0.85, 1.0))
	sphere(head, "Snout", 0.2, Vector3(0, -0.08, -0.3), toon(Color(0.9, 0.82, 0.68)), Vector3(1.0, 0.8, 1.2))
	sphere(head, "Lips", 0.12, Vector3(0, -0.15, -0.48), toon(Color(0.55, 0.4, 0.35)), Vector3(1.3, 0.6, 0.6))
	box(head, "Teeth", Vector3(0.12, 0.08, 0.04), Vector3(0, -0.22, -0.52), mat(Color.WHITE, 0.3))
	sphere(head, "Fringe", 0.16, Vector3(0, 0.25, -0.05), wool_d, Vector3(1.4, 0.7, 1.0))
	_eyes(head, 0.07, -0.22, 0.14, 0.08)
	for side: float in [-1.0, 1.0]:
		var ear := sphere(head, "Ear", 0.08, Vector3(side * 0.16, 0.34, 0.06), wool_d, Vector3(0.6, 2.0, 0.6))
		ear.rotation.z = -side * 0.35
	# Spuckbatzen im Mund (wird beim Zielen sichtbar)
	var glob := sphere(head, "Glob", 0.1, Vector3(0, -0.12, -0.55), mat(Color(0.6, 0.85, 0.4), 0.1, 0.4))
	glob.visible = false
	merge_static(body)
	merge_static(root)
	merge_static(neck)
	merge_static(head, ["Glob"])
	return root

## back: 0..1 Kopf zurueck (Zielen), <0 nach vorne (Spuck-Rueckstoss)
static func animate_llama(model: Node3D, back: float, t: float) -> void:
	if model == null:
		return
	var neck := model.get_node_or_null("Neck") as Node3D
	if neck:
		neck.rotation.x = lerpf(neck.rotation.x, back * 0.6, 0.3)
		var glob := neck.get_node_or_null("Head/Glob") as Node3D
		if glob:
			glob.visible = back > 0.3
			glob.scale = Vector3.ONE * (0.8 + sin(t * 25.0) * 0.2)
	var body := model.get_node_or_null("Body") as Node3D
	if body:
		body.position.y = 1.2 + abs(sin(t * 6.0)) * 0.05

## Ruelps-Maulwurf (r 0.7) mit Bauhelm + Stirnlampe. Kind "Stars" (Benommen-Sterne), "Lamp"
static func mole() -> Node3D:
	var root := Node3D.new()
	root.name = "MoleModel"
	var fur := toon(Color(0.42, 0.3, 0.24))
	var belly := toon(Color(0.62, 0.48, 0.38))
	var pink := toon(Color(1.0, 0.58, 0.66))
	var claw := toon(Color(0.95, 0.92, 0.85))
	sphere(root, "Body", 0.68, Vector3(0, 0.62, 0), fur, Vector3(1.0, 0.92, 1.15))
	sphere(root, "Belly", 0.5, Vector3(0, 0.5, -0.35), belly, Vector3(1.0, 0.95, 0.7))
	# Sternnase
	var nose_c := Vector3(0, 0.62, -0.82)
	sphere(root, "Snout", 0.17, nose_c, pink, Vector3(1.0, 0.9, 1.0))
	for k in 8:
		var a := k * TAU / 8.0
		sphere(root, "Tent%d" % k, 0.07, nose_c + Vector3(cos(a) * 0.16, sin(a) * 0.16, -0.06), pink, Vector3(1, 1, 1.6))
	# Hasenzaehne
	for x: float in [-0.05, 0.05]:
		box(root, "Tooth", Vector3(0.07, 0.12, 0.03), Vector3(x, 0.4, -0.78), claw)
	# Knopfaugen (fast blind)
	for x: float in [-0.2, 0.2]:
		sphere(root, "Eye", 0.045, Vector3(x, 0.86, -0.66), mat(OUTLINE, 0.2))
	# Grabeschaufeln
	for side: float in [-1.0, 1.0]:
		var paw := sphere(root, "Paw", 0.22, Vector3(side * 0.62, 0.32, -0.5), pink, Vector3(1.3, 0.45, 1.1))
		paw.rotation.z = side * 0.3
		for c in 3:
			var cl := box(root, "Claw", Vector3(0.05, 0.04, 0.2), Vector3(side * (0.52 + c * 0.1), 0.3, -0.75), claw)
			cl.rotation.y = side * (0.1 - c * 0.12)
	# Bauhelm + Stirnlampe
	var hard := toon(Color(1.0, 0.82, 0.15))
	sphere(root, "Helmet", 0.42, Vector3(0, 1.08, -0.05), hard, Vector3(1.0, 0.62, 1.05))
	cyl(root, "Brim", 0.5, 0.5, 0.05, Vector3(0, 0.98, -0.08), hard)
	var lamp := cyl(root, "Lamp", 0.1, 0.12, 0.12, Vector3(0, 1.08, -0.47), mat(Color(1, 0.95, 0.6), 0.2, 2.5))
	lamp.rotation.x = PI / 2
	sphere(root, "Tail", 0.1, Vector3(0, 0.45, 0.78), pink)
	_shadow(root, 0.7)
	# Benommen-Sterne
	var stars := Node3D.new()
	stars.name = "Stars"
	stars.position = Vector3(0, 1.55, 0)
	stars.visible = false
	root.add_child(stars)
	var star_m := mat(Color(1, 0.9, 0.2), 0.3, 1.5)
	for k in 3:
		var a := k * TAU / 3.0
		var st := box(stars, "Star%d" % k, Vector3(0.16, 0.16, 0.05), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), star_m)
		st.rotation.z = PI / 4
		var x2 := box(st, "X", Vector3(0.16, 0.16, 0.05), Vector3.ZERO, star_m)
		x2.rotation.z = PI / 4
	return root

static func animate_mole(model: Node3D, dazed: bool, t: float) -> void:
	var stars := model.get_node_or_null("Stars") as Node3D
	if stars:
		stars.visible = dazed
		if dazed:
			stars.rotation.y = t * 5.0
			stars.position.y = 1.55 + sin(t * 7.0) * 0.05
	var lamp := model.get_node_or_null("Lamp") as Node3D
	if lamp:
		lamp.scale = Vector3.ONE * (1.0 + (sin(t * 23.0) * 0.15 if dazed else 0.0))

## Mini-Boss Nachtmarkt "Grillmeister": dicker Koch mit Kochmuetze, Schuerze, Schnurrbart, Zange (R) + Wurst (L)
static func grillmeister() -> Node3D:
	var root := Node3D.new()
	root.name = "Grillmeister"
	var skin := toon(Color(0.95, 0.68, 0.52))
	var white := toon(Color(0.97, 0.96, 0.92))
	var body := Node3D.new(); body.name = "Body"; root.add_child(body)
	sphere(body, "Belly", 0.85, Vector3(0, 1.0, 0), toon(Color(0.85, 0.2, 0.15)), Vector3(1.1, 1.0, 1.0))
	box(body, "Apron", Vector3(0.8, 0.85, 0.08), Vector3(0, 0.9, -0.8), white)
	box(body, "ApronFlame", Vector3(0.4, 0.3, 0.02), Vector3(0, 0.95, -0.85), mat(Color(1, 0.5, 0.1), 0.5, 0.8))
	for lx: float in [-0.35, 0.35]:
		cyl(body, "Leg%d" % int(lx * 10), 0.2, 0.22, 0.5, Vector3(lx, 0.25, 0), toon(Color(0.2, 0.2, 0.25)))
	var head := Node3D.new(); head.name = "Head"; head.position = Vector3(0, 2.05, 0); body.add_child(head)
	sphere(head, "Face", 0.45, Vector3.ZERO, skin)
	sphere(head, "Nose", 0.12, Vector3(0, -0.02, -0.43), toon(Color(0.95, 0.45, 0.4)))
	for ex: float in [-0.16, 0.16]:
		sphere(head, "Eye%d" % int(ex * 100), 0.07, Vector3(ex, 0.12, -0.39), toon(Color(0.08, 0.05, 0.08)))
		var br := box(head, "Brow%d" % int(ex * 100), Vector3(0.18, 0.05, 0.05), Vector3(ex, 0.24, -0.4), toon(Color(0.25, 0.15, 0.1)))
		br.rotation.z = -0.35 * signf(ex)
		var ms := sphere(head, "Stache%d" % int(ex * 100), 0.12, Vector3(ex * 1.1, -0.13, -0.38), toon(Color(0.25, 0.15, 0.1)), Vector3(1.6, 0.6, 0.7))
		ms.rotation.z = 0.4 * signf(ex)
	cyl(head, "HatBand", 0.36, 0.36, 0.2, Vector3(0, 0.42, 0), white)
	sphere(head, "HatTop", 0.42, Vector3(0, 0.75, 0), white, Vector3(1.1, 0.8, 1.1))
	for side: int in [-1, 1]:
		var arm := Node3D.new(); arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.9 * side, 1.5, 0); body.add_child(arm)
		var up := cyl(arm, "Upper", 0.16, 0.18, 0.8, Vector3(0.15 * side, -0.35, 0), skin)
		up.rotation.z = 0.3 * side
		sphere(arm, "Hand", 0.17, Vector3(0.3 * side, -0.75, -0.1), skin)
		if side > 0:
			for tz: float in [-0.04, 0.04]:
				box(arm, "Tong%d" % int(tz * 100), Vector3(0.04, 0.04, 0.7), Vector3(0.3, -0.75 + tz, -0.45), mat(Color(0.75, 0.75, 0.8), 0.25))
		else:
			var w := cyl(arm, "Wurst", 0.09, 0.09, 0.55, Vector3(-0.3, -0.75, -0.35), toon(Color(0.75, 0.35, 0.2)))
			w.rotation.x = PI / 2
	return root

## state 0 idle, 1 tell (Wurst hoch, Brauen runter), 2 wurf; rage 0..1 faerbt Gesicht rot
static func animate_grillmeister(model: Node3D, state: int, rage: float, t: float) -> void:
	var b := model.get_node_or_null("Body") as Node3D
	if b == null: return
	b.position.y = absf(sin(t * 6.0)) * 0.08
	b.rotation.z = sin(t * 3.0) * 0.05
	var al := b.get_node_or_null("ArmL") as Node3D
	var ar := b.get_node_or_null("ArmR") as Node3D
	var tgt_l := 0.3 * sin(t * 3.0)
	if state == 1: tgt_l = -2.6
	elif state == 2: tgt_l = 1.2
	if al: al.rotation.x = lerpf(al.rotation.x, tgt_l, 0.25)
	if ar: ar.rotation.x = sin(t * 9.0) * 0.25 - 0.4
	var face := b.get_node_or_null("Head/Face") as MeshInstance3D
	if face and face.material_override is StandardMaterial3D:
		(face.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.68, 0.52).lerp(Color(1, 0.3, 0.25), clampf(rage, 0, 1))


## Eiskoenig (Eisdiele-Miniboss): Waffel-Robe, 3 Kugeln, Eiszapfen-Krone, Umhang, Zepter (Eis am Stiel) rechts
static func eiskoenig() -> Node3D:
	var root := Node3D.new()
	root.name = "Eiskoenig"
	root.scale = Vector3.ONE * 1.25
	var body := Node3D.new(); body.name = "Body"; root.add_child(body)
	var waffle := toon(Color(0.86, 0.6, 0.32))
	var robe := cyl(body, "Robe", 0.35, 1.0, 1.2, Vector3(0, 0.6, 0), waffle)
	robe.name = "Robe"
	for i in 4:
		var st := box(body, "Grid%d" % i, Vector3(0.05, 1.2, 0.05), Vector3(0, 0.6, 0), toon(Color(0.66, 0.42, 0.2)))
		st.basis = Basis(Vector3.UP, i * PI / 4.0) * Basis(Vector3.RIGHT, 0.0)
		st.position = Vector3(sin(i * PI / 2.0), 0, cos(i * PI / 2.0)) * 0.7 + Vector3(0, 0.6, 0)
		st.rotation = Vector3(cos(i * PI / 2.0) * 0.45, 0, -sin(i * PI / 2.0) * 0.45)
	var cape := cyl(body, "Cape", 0.55, 1.05, 1.4, Vector3(0, 1.0, 0.18), toon(Color(0.35, 0.55, 0.95)))
	cape.scale = Vector3(1.0, 1.0, 0.6)
	sphere(body, "Scoop1", 0.62, Vector3(0, 1.45, 0), toon(Color(0.6, 0.9, 0.55)))
	sphere(body, "Scoop2", 0.55, Vector3(0, 2.0, 0), toon(Color(1, 0.75, 0.82)))
	torus(body, "Collar", 0.45, 0.6, Vector3(0, 1.75, 0), toon(Color(0.98, 0.98, 1.0)))
	var head := Node3D.new(); head.name = "Head"; head.position = Vector3(0, 2.6, 0); body.add_child(head)
	sphere(head, "Face", 0.5, Vector3.ZERO, toon(Color(0.98, 0.96, 0.88)))
	for ex: float in [-0.17, 0.17]:
		sphere(head, "Eye%d" % int(ex * 100), 0.08, Vector3(ex, 0.08, -0.44), toon(Color(0.1, 0.2, 0.45)))
		var br := box(head, "Brow%d" % int(ex * 100), Vector3(0.2, 0.05, 0.05), Vector3(ex, 0.22, -0.45), toon(Color(0.7, 0.85, 1.0)))
		br.rotation.z = -0.4 * signf(ex)
	sphere(head, "Beard", 0.3, Vector3(0, -0.28, -0.3), toon(Color(0.92, 0.97, 1.0)), Vector3(1.3, 0.9, 0.7))
	var ice := mat(Color(0.7, 0.92, 1.0), 0.1, 0.6)
	var crown := Node3D.new(); crown.name = "Crown"; crown.position = Vector3(0, 0.42, 0); head.add_child(crown)
	cyl(crown, "Band", 0.34, 0.36, 0.12, Vector3.ZERO, mat(Color(1, 0.85, 0.3), 0.3, 0.3))
	for i in 6:
		var a := i * TAU / 6.0
		var sp := cyl(crown, "Spike%d" % i, 0.0, 0.08, 0.35, Vector3(cos(a) * 0.3, 0.22, sin(a) * 0.3), ice)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sphere(crown, "Cherry", 0.09, Vector3(0, 0.12, 0), toon(Color(0.95, 0.15, 0.25)))
	for side: int in [-1, 1]:
		var arm := Node3D.new(); arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.62 * side, 2.0, 0); body.add_child(arm)
		var up := cyl(arm, "Upper", 0.13, 0.15, 0.7, Vector3(0.12 * side, -0.3, 0), toon(Color(0.35, 0.55, 0.95)))
		up.rotation.z = 0.3 * side
		sphere(arm, "Hand", 0.15, Vector3(0.24 * side, -0.65, -0.1), toon(Color(0.98, 0.96, 0.88)))
		if side > 0:
			box(arm, "Stick", Vector3(0.06, 0.7, 0.04), Vector3(0.24, -0.4, -0.12), toon(Color(0.9, 0.78, 0.55)))
			var pop := box(arm, "Glob", Vector3(0.32, 0.5, 0.14), Vector3(0.24, 0.05, -0.12), mat(Color(0.45, 0.85, 1.0), 0.2, 0.9))
			pop.name = "Glob"
		else:
			sphere(arm, "Ball", 0.22, Vector3(-0.24, -0.62, -0.25), toon(Color(1, 0.75, 0.82)))
	return root

## state 0 idle, 1 tell (Zepter hoch, glueht), 2 wurf/zauber; rage 0..1 = schmilzt (Kopf sackt, Robe wackelt)
static func animate_eiskoenig(model: Node3D, state: int, rage: float, t: float) -> void:
	if not is_instance_valid(model): return
	var b := model.get_node_or_null("Body") as Node3D
	if b == null: return
	var rg := clampf(rage, 0.0, 1.0)
	b.position.y = absf(sin(t * 4.0)) * 0.06
	b.rotation.y = sin(t * 2.0) * 0.08
	b.scale = Vector3(1.0 + rg * 0.06, 1.0 - rg * 0.08, 1.0 + rg * 0.06)
	var ar := b.get_node_or_null("ArmR") as Node3D
	var al := b.get_node_or_null("ArmL") as Node3D
	var tr := sin(t * 2.5) * 0.2
	var tl := sin(t * 2.5 + 1.0) * 0.2
	if state == 1:
		tr = -2.8
	elif state == 2:
		tr = 0.9
		tl = -1.6
	if ar: ar.rotation.x = lerpf(ar.rotation.x, tr, 0.25)
	if al: al.rotation.x = lerpf(al.rotation.x, tl, 0.25)
	var glob := b.get_node_or_null("ArmR/Glob") as MeshInstance3D
	if glob and glob.material_override is StandardMaterial3D:
		(glob.material_override as StandardMaterial3D).emission_energy_multiplier = 0.9 + (3.0 + sin(t * 5.0) * 0.6 if state == 1 else 0.0)
	var cr := b.get_node_or_null("Head/Crown") as Node3D
	if cr: cr.rotation.y += 0.02 + (0.2 if state == 1 else 0.0)

## Frost-Kreis (Bodenzauber): Rand "Rim", Fuellung "Fill" (charge), Eisspitzen "Shards" (frozen)
static func freeze_circle(r: float) -> Node3D:
	var root := Node3D.new()
	root.name = "FreezeCircle"
	root.set_meta("r", r)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = Color(0.2, 0.5, 1.0, 0.38)
	var fill := cyl(root, "Fill", r, r, 0.02, Vector3(0, 0.04, 0), fm)
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.scale = Vector3(0.01, 1, 0.01)
	var rm := fm.duplicate() as StandardMaterial3D
	rm.albedo_color = Color(0.15, 0.35, 0.95, 0.95)
	var rim := torus(root, "Rim", r - 0.08, r, Vector3(0, 0.05, 0), rm)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Node3D.new(); sh.name = "Shards"; sh.visible = false; root.add_child(sh)
	var ice := mat(Color(0.35, 0.7, 1.0), 0.1, 0.5)
	var n := clampi(int(r * 5.0), 5, 14)
	for i in n:
		var a := i * TAU / n + 0.3 * sin(i * 7.0)
		var d := r * (0.35 + 0.55 * fmod(i * 0.618, 1.0))
		var s := cyl(sh, "S%d" % i, 0.0, 0.14, 0.4 + 0.3 * fmod(i * 0.37, 1.0), Vector3(cos(a) * d, 0.2, sin(a) * d), ice)
		s.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
	return root

static func animate_freeze_circle(model: Node3D, charge: float, frozen: bool, t: float) -> void:
	if not is_instance_valid(model): return
	var c := clampf(charge, 0.0, 1.0)
	var fill := model.get_node_or_null("Fill") as Node3D
	if fill:
		var k := 1.0 if frozen else maxf(0.01, c)
		fill.scale = Vector3(k, 1, k)
	var rim := model.get_node_or_null("Rim") as Node3D
	if rim:
		var p := 1.0 + (0.0 if frozen else sin(t * (8.0 + c * 20.0)) * 0.03)
		rim.scale = Vector3(p, 1, p)
	var sh := model.get_node_or_null("Shards") as Node3D
	if sh: sh.visible = frozen


static func _alpha(c: Color, unshaded := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

## Suppenkasper (Kueche-Miniboss): Kessel-Bauch mit Suppe, Kochmuetze, Kelle rechts, Deckel links
static func suppenkasper() -> Node3D:
	var root := Node3D.new()
	root.name = "Suppenkasper"
	root.scale = Vector3.ONE * 1.2
	var body := Node3D.new(); body.name = "Body"; root.add_child(body)
	var iron := toon(Color(0.3, 0.32, 0.38))
	var skin := toon(Color(1.0, 0.8, 0.65))
	for lx: float in [-0.35, 0.35]:
		cyl(body, "Leg%d" % int(lx * 10), 0.14, 0.16, 0.45, Vector3(lx, 0.22, 0), iron)
	cyl(body, "Pot", 0.85, 0.7, 1.1, Vector3(0, 1.0, 0), iron)
	torus(body, "Rim", 0.75, 0.92, Vector3(0, 1.55, 0), toon(Color(0.5, 0.52, 0.58)))
	for hx: float in [-1.0, 1.0]:
		var _n1 := torus(body, "Handle%d" % int(hx), 0.1, 0.16, Vector3(hx * 0.92, 1.25, 0), iron)
		_n1.rotation.z = PI / 2
	var soup := cyl(body, "Slime", 0.78, 0.78, 0.04, Vector3(0, 1.5, 0), mat(Color(1.0, 0.55, 0.15), 0.4, 0.6))
	soup.name = "Slime"
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var _n2 := box(body, "Noodle%d" % i, Vector3(0.4, 0.03, 0.05), Vector3(cos(a) * 0.4, 1.53, sin(a) * 0.4), toon(Color(1, 0.9, 0.55)))
		_n2.rotation.y = a
	sphere(body, "Carrot", 0.07, Vector3(-0.2, 1.54, 0.3), toon(Color(1, 0.45, 0.1)))
	var head := Node3D.new(); head.name = "Head"; head.position = Vector3(0, 2.05, 0.05); body.add_child(head)
	sphere(head, "Face", 0.42, Vector3.ZERO, skin)
	for ex: float in [-0.15, 0.15]:
		sphere(head, "Eye%d" % int(ex * 100), 0.07, Vector3(ex, 0.08, -0.37), toon(Color(0.08, 0.05, 0.08)))
		var br := box(head, "Brow%d" % int(ex * 100), Vector3(0.16, 0.05, 0.05), Vector3(ex, 0.2, -0.38), toon(Color(0.35, 0.2, 0.1)))
		br.rotation.z = 0.4 * signf(ex)
	sphere(head, "Mouth", 0.13, Vector3(0, -0.15, -0.36), toon(Color(0.4, 0.05, 0.08)), Vector3(1.4, 0.5, 0.6))
	cyl(head, "HatBand", 0.33, 0.33, 0.2, Vector3(0, 0.38, 0), toon(Color(0.97, 0.96, 0.92)))
	sphere(head, "HatTop", 0.4, Vector3(0, 0.7, 0), toon(Color(0.97, 0.96, 0.92)), Vector3(1.1, 0.8, 1.1))
	for side: int in [-1, 1]:
		var arm := Node3D.new(); arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.95 * side, 1.5, 0); body.add_child(arm)
		var _n3 := cyl(arm, "Upper", 0.12, 0.14, 0.7, Vector3(0.1 * side, -0.3, 0), skin)
		_n3.rotation.z = 0.3 * side
		sphere(arm, "Hand", 0.15, Vector3(0.22 * side, -0.62, -0.1), skin)
		if side > 0:
			box(arm, "Stick", Vector3(0.06, 0.06, 0.8), Vector3(0.22, -0.62, -0.5), mat(Color(0.75, 0.75, 0.8), 0.25))
			sphere(arm, "Ball", 0.18, Vector3(0.22, -0.6, -0.92), mat(Color(0.75, 0.75, 0.8), 0.25), Vector3(1, 0.6, 1))
		else:
			var _n4 := cyl(arm, "Lid", 0.4, 0.4, 0.06, Vector3(-0.3, -0.62, -0.15), iron)
			_n4.rotation.z = PI / 2
	return root

## state 0 idle, 1 wurf, 2 dampf; rage 0..1 Suppe glueht roter
static func animate_suppenkasper(model: Node3D, state: int, rage: float, t: float) -> void:
	if not is_instance_valid(model): return
	var b := model.get_node_or_null("Body") as Node3D
	if b == null: return
	b.position.y = absf(sin(t * 5.0)) * 0.07
	b.rotation.z = sin(t * 2.5) * 0.05
	var ar := b.get_node_or_null("ArmR") as Node3D
	var al := b.get_node_or_null("ArmL") as Node3D
	var tr := sin(t * 4.0) * 0.3 - 0.3
	var tl := sin(t * 3.0) * 0.2
	if state == 1: tr = -2.6
	elif state == 2:
		tl = -2.2
		tr = -1.0
	if ar: ar.rotation.x = lerpf(ar.rotation.x, tr, 0.25)
	if al: al.rotation.x = lerpf(al.rotation.x, tl, 0.25)
	var sp := b.get_node_or_null("Slime") as MeshInstance3D
	if sp:
		sp.position.y = 1.5 + sin(t * 9.0) * 0.03 + (0.06 if state == 2 else 0.0)
		if sp.material_override is StandardMaterial3D:
			var sm := sp.material_override as StandardMaterial3D
			sm.albedo_color = Color(1.0, 0.55, 0.15).lerp(Color(1.0, 0.2, 0.1), clampf(rage, 0, 1))
			sm.emission = sm.albedo_color
			sm.emission_energy_multiplier = 0.6 + (1.5 + sin(t * 5.0) * 0.3 if state == 2 else 0.0)

## Suppen-Klecks (Projektil)
static func soup_blob() -> Node3D:
	var root := Node3D.new()
	root.name = "SoupBlob"
	sphere(root, "Ball", 0.3, Vector3.ZERO, mat(Color(1.0, 0.55, 0.15), 0.4, 0.5))
	var _n5 := box(root, "Noodle", Vector3(0.45, 0.04, 0.05), Vector3(0, 0.18, 0), toon(Color(1, 0.9, 0.55)))
	_n5.rotation.y = 0.6
	sphere(root, "Carrot", 0.08, Vector3(0.15, 0.1, -0.15), toon(Color(1, 0.45, 0.1)))
	return root

## Dampf-Zone: Suppenpfuetze + aufsteigender Dampf (Partikel nur gerendert)
static func steam_zone(r: float) -> Node3D:
	var root := Node3D.new()
	root.name = "SteamZone"
	var d := cyl(root, "Puddle", r, r, 0.03, Vector3(0, 0.03, 0), _alpha(Color(1.0, 0.55, 0.2, 0.55)))
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := torus(root, "Rim", r - 0.07, r, Vector3(0, 0.05, 0), _alpha(Color(1.0, 0.85, 0.5, 0.8)))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _HL:
		var p := CPUParticles3D.new()
		p.name = "Steam"
		p.amount = int(clampf(r * 10.0, 8, 24))
		p.lifetime = 1.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = r * 0.8
		p.direction = Vector3.UP
		p.spread = 15.0
		p.gravity = Vector3(0, 0.6, 0)
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 0.9
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		var sm := SphereMesh.new(); sm.radius = 0.25; sm.height = 0.5; sm.radial_segments = 8; sm.rings = 4
		if not _HL: p.mesh = sm
		p.material_override = _alpha(Color(1, 1, 1, 0.35))
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0)); g.add_point(0.2, Color(1, 1, 1, 0.5)); g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
		p.color_ramp = g
		p.position.y = 0.2
		root.add_child(p)
	return root

## Zuckerwatte-Zausel: tier 2 Miniboss (gross, Stab + Krone), tier 1 Flocke (klein). Puffs in "Spin"
static func zausel(tier: int = 2) -> Node3D:
	var root := Node3D.new()
	root.name = "Zausel"
	var s := 1.0 if tier >= 2 else 0.45
	root.scale = Vector3.ONE * s
	var body := Node3D.new(); body.name = "Body"; root.add_child(body)
	if tier >= 2:
		cyl(body, "Stick", 0.07, 0.07, 1.0, Vector3(0, 0.5, 0), toon(Color(0.95, 0.9, 0.75)))
	var puff := Node3D.new(); puff.name = "Spin"; puff.position.y = 1.25; body.add_child(puff)
	var pink := toon(Color(1.0, 0.62, 0.86))
	var blue := toon(Color(0.62, 0.82, 1.0))
	var offs := [Vector3(0, 0, 0), Vector3(0.48, 0.2, 0.1), Vector3(-0.48, 0.15, -0.1), Vector3(0.1, 0.5, 0.15), Vector3(-0.2, 0.35, -0.35), Vector3(0.25, 0.1, 0.4)]
	for i in offs.size():
		sphere(puff, "Puff%d" % i, 0.55 - (i % 3) * 0.08, offs[i], pink if i % 2 == 0 else blue)
	var face := Node3D.new(); face.name = "Head"; face.position = Vector3(0, 0.05, -0.5); puff.add_child(face)
	for ex: float in [-0.16, 0.16]:
		sphere(face, "Eye%d" % int(ex * 100), 0.09, Vector3(ex, 0.08, 0), toon(Color(1, 1, 1)))
		sphere(face, "Pupil%d" % int(ex * 100), 0.05, Vector3(ex, 0.08, -0.06), toon(Color(0.1, 0.05, 0.15)))
	sphere(face, "Mouth", 0.09, Vector3(0, -0.12, 0), toon(Color(0.5, 0.1, 0.25)), Vector3(1.5, 0.6, 0.5))
	if tier >= 2:
		var cr := cyl(puff, "Crown", 0.18, 0.24, 0.2, Vector3(0, 0.95, 0), mat(Color(1, 0.85, 0.3), 0.3, 0.3))
		cr.name = "Crown"
	return root

## state 0 idle, 1 tell (blaeht sich), 2 puff; rage 0..1 zerzaust/zittert
static func animate_zausel(model: Node3D, state: int, rage: float, t: float) -> void:
	if not is_instance_valid(model): return
	var b := model.get_node_or_null("Body") as Node3D
	if b == null: return
	b.position.y = sin(t * 3.0) * 0.12
	var puff := b.get_node_or_null("Spin") as Node3D
	if puff == null: return
	var k := 1.0
	if state == 1: k = 1.25 + sin(t * 30.0) * 0.04
	elif state == 2: k = 0.8
	var cur := puff.scale.x
	var nk := lerpf(cur, k, 0.2)
	puff.scale = Vector3(nk, 1.0 / sqrt(nk) * (1.0 + sin(t * 4.0) * 0.04), nk)
	puff.rotation.y = sin(t * 1.3) * 0.3
	puff.position.x = sin(t * 40.0) * 0.04 * clampf(rage, 0, 1)

## Klebe-Wolke: rosa Zuckerwatte-Schwaden + Faeden am Boden
static func sticky_cloud(r: float) -> Node3D:
	var root := Node3D.new()
	root.name = "StickyCloud"
	var g := cyl(root, "Ground", r, r, 0.02, Vector3(0, 0.03, 0), _alpha(Color(1.0, 0.55, 0.85, 0.35)))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cl := Node3D.new(); cl.name = "Spin"; root.add_child(cl)
	var m := _alpha(Color(1.0, 0.75, 0.92, 0.45), false)
	var n := clampi(int(r * 3.0), 5, 10)
	for i in n:
		var a := i * TAU / n
		var d := r * (0.35 + 0.4 * fmod(i * 0.618, 1.0))
		var sp := sphere(cl, "Glob%d" % i, r * 0.32, Vector3(cos(a) * d, 0.35 + 0.2 * fmod(i * 0.37, 1.0), sin(a) * d), m, Vector3(1, 0.6, 1))
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fm := _alpha(Color(1, 0.85, 0.95, 0.7))
	for i in 5:
		var a := i * 1.3
		var f := box(root, "Thread%d" % i, Vector3(r * 1.4, 0.01, 0.03), Vector3(0, 0.05, 0), fm)
		f.rotation.y = a
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Laternen-Geist (Nachtmarkt): rote Papierlaterne mit Rippen, gluehender Kern ("Glow"), Gesicht, Quaste, Geisterschweif
static func laternen_geist() -> Node3D:
	var root := Node3D.new()
	root.name = "LaternenGeist"
	var body := Node3D.new(); body.name = "Body"; body.position.y = 0.6; root.add_child(body)
	var paper := mat(Color(0.95, 0.3, 0.18), 0.7, 0.6)
	paper.resource_name = "Paper"
	var lamp := sphere(body, "Lamp", 0.5, Vector3.ZERO, paper, Vector3(1, 1.15, 1))
	lamp.name = "Lamp"
	var rib := toon(Color(0.35, 0.08, 0.06))
	for i in 3:
		var _r := torus(body, "Rib%d" % i, 0.46 - absf(i - 1) * 0.1, 0.5 - absf(i - 1) * 0.1, Vector3(0, (i - 1) * 0.28, 0), rib)
	var capm := toon(Color(0.15, 0.08, 0.06))
	cyl(body, "CapT", 0.22, 0.28, 0.12, Vector3(0, 0.6, 0), capm)
	cyl(body, "CapB", 0.28, 0.22, 0.1, Vector3(0, -0.6, 0), capm)
	cyl(body, "Hook", 0.03, 0.03, 0.2, Vector3(0, 0.75, 0), capm)
	var glow := mat(Color(1, 0.85, 0.4), 0.2, 3.0)
	glow.resource_name = "Glow"
	sphere(body, "Glow", 0.2, Vector3(0, 0, 0.12), glow)
	var face := Node3D.new(); face.name = "Head"; face.position = Vector3(0, 0.05, -0.5); body.add_child(face)
	var dark := toon(Color(0.12, 0.03, 0.05))
	for ex: float in [-0.17, 0.17]:
		sphere(face, "Eye%d" % int(ex * 100), 0.08, Vector3(ex, 0.08, 0), dark, Vector3(1, 1.3, 0.5))
		sphere(face, "Shine%d" % int(ex * 100), 0.025, Vector3(ex + 0.03, 0.13, -0.04), toon(Color(1, 1, 0.9)))
	sphere(face, "Mouth", 0.08, Vector3(0, -0.14, 0.02), dark, Vector3(1.6, 0.7, 0.5))
	var tas := toon(Color(1, 0.8, 0.2))
	cyl(body, "Tassel", 0.02, 0.06, 0.35, Vector3(0, -0.82, 0), tas)
	var tail := Node3D.new(); tail.name = "Tail"; tail.position = Vector3(0, -0.7, 0.15); body.add_child(tail)
	# Geister-Schweif: kleines Laken mit Geister-Shader in Laternen-Glut
	var wisp := ghost_sheet(tail, "Wisp", Color(1.0, 0.78, 0.5), Vector3(0, -0.05, 0.05), Vector3(0.5, 0.55, 0.5), Color(1.0, 0.55, 0.2))
	wisp.rotation.x = 0.5
	return root

## state 0 idle (schaukelt), 1 tell (blaeht, flackert), 2 blink (duenn gestaucht); glow 0..1 Kernleuchten
static func animate_laternen_geist(model: Node3D, state: int, glow: float, t: float) -> void:
	if not is_instance_valid(model): return
	var b := model.get_node_or_null("Body") as Node3D
	if b == null: return
	b.position.y = 0.6 + sin(t * 2.4) * 0.12
	b.rotation.z = sin(t * 1.7) * 0.12
	b.rotation.x = sin(t * 2.1) * 0.06
	var k := Vector3.ONE
	if state == 1: k = Vector3.ONE * (1.15 + sin(t * 40.0) * 0.04)
	elif state == 2: k = Vector3(0.35, 1.6, 0.35)
	b.scale = b.scale.lerp(k, 0.3)
	var tl := b.get_node_or_null("Tail") as Node3D
	if tl: tl.rotation.x = sin(t * 5.0) * 0.3
	var g := b.get_node_or_null("Glow") as MeshInstance3D
	if g and g.material_override is StandardMaterial3D:
		var gm := g.material_override as StandardMaterial3D
		var fl := 0.92 + 0.08 * sin(t * 4.0)   # ruhiges Gluehen (frueher zitterndes Flackern)
		gm.emission_energy_multiplier = (2.0 + glow * 6.0 + (3.0 if state == 1 else 0.0)) * fl
	var l := b.get_node_or_null("Lamp") as MeshInstance3D
	if l and l.material_override is StandardMaterial3D:
		(l.material_override as StandardMaterial3D).emission_energy_multiplier = 0.4 + glow * 1.6 + (1.0 if state == 1 else 0.0)

## Irrlicht: gluehender Kern + Halo + 2 Funken ("Spin")
static func irrlicht() -> Node3D:
	var root := Node3D.new()
	root.name = "Irrlicht"
	var core := sphere(root, "Core", 0.14, Vector3(0, 0, 0), mat(Color(1, 0.9, 0.55), 0.2, 5.0))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := sphere(root, "Halo", 0.3, Vector3.ZERO, _alpha(Color(1, 0.6, 0.2, 0.35)))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := Node3D.new(); sp.name = "Spin"; root.add_child(sp)
	for i in 2:
		var f := sphere(sp, "Spark%d" % i, 0.05, Vector3(0.32 if i == 0 else -0.32, 0, 0), mat(Color(1, 0.75, 0.3), 0.2, 4.0))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Popcorn-Tuete (Nachtmarkt): rot-weiss gestreifte Tuete, Popcorn-Haufen "Corn" (fill), Gesicht, Fuesse
static func popcorn_tuete() -> Node3D:
	var root := Node3D.new()
	root.name = "PopcornTuete"
	var body := Node3D.new(); body.name = "Body"; root.add_child(body)
	var red := toon(Color(0.92, 0.18, 0.2))
	var white := toon(Color(1, 0.97, 0.92))
	cyl(body, "Bag", 0.5, 0.38, 1.0, Vector3(0, 0.6, 0), red)
	for i in 6:
		var a := i * TAU / 6.0
		var st := box(body, "Stripe%d" % i, Vector3(0.14, 1.0, 0.04), Vector3(sin(a) * 0.45, 0.6, cos(a) * 0.45), white)
		st.rotation = Vector3(0.12, a, 0)
	var _rim := torus(body, "Rim", 0.46, 0.54, Vector3(0, 1.1, 0), white)
	var corn := Node3D.new(); corn.name = "Corn"; corn.position.y = 1.1; body.add_child(corn)
	var pc := toon(Color(1, 0.96, 0.8))
	var butter := toon(Color(1, 0.85, 0.4))
	var offs := [Vector3(0, 0.12, 0), Vector3(0.25, 0.05, 0.1), Vector3(-0.22, 0.06, -0.12), Vector3(0.05, 0.08, 0.28), Vector3(-0.1, 0.1, -0.28), Vector3(0.2, 0.18, -0.15), Vector3(-0.2, 0.2, 0.15), Vector3(0, 0.3, 0)]
	for i in offs.size():
		sphere(corn, "K%d" % i, 0.14 + (i % 3) * 0.02, offs[i], butter if i % 3 == 0 else pc, Vector3(1, 0.85, 1.1))
	var face := Node3D.new(); face.name = "Head"; face.position = Vector3(0, 0.7, -0.47); body.add_child(face)
	var plate := box(face, "Label", Vector3(0.5, 0.36, 0.03), Vector3(0, 0, 0), white)
	plate.name = "Label"
	var dark := toon(Color(0.12, 0.03, 0.05))
	for ex: float in [-0.12, 0.12]:
		sphere(face, "Eye%d" % int(ex * 100), 0.06, Vector3(ex, 0.05, -0.03), dark, Vector3(1, 1.2, 0.5))
	sphere(face, "Mouth", 0.07, Vector3(0, -0.09, -0.03), toon(Color(0.6, 0.1, 0.15)), Vector3(1.6, 0.8, 0.5))
	for fx: float in [-0.18, 0.18]:
		var ft := Node3D.new(); ft.name = "Foot%d" % (0 if fx < 0 else 1); ft.position = Vector3(fx, 0.08, 0); root.add_child(ft)
		sphere(ft, "Shoe", 0.11, Vector3(0, 0, -0.04), dark, Vector3(1, 0.6, 1.4))
	return root

## state 0 walk (watscheln), 1 tell (ruetteln, Koerner huepfen), 2 pop (Stauchung); fill 0..1 Popcorn-Haufen
static func animate_popcorn_tuete(model: Node3D, state: int, fill: float, t: float) -> void:
	if not is_instance_valid(model): return
	var b := model.get_node_or_null("Body") as Node3D
	if b == null: return
	var f0 := model.get_node_or_null("Foot0") as Node3D
	var f1 := model.get_node_or_null("Foot1") as Node3D
	var k := Vector3.ONE
	if state == 0:
		b.rotation.z = sin(t * 9.0) * 0.12
		b.position = Vector3(0, absf(sin(t * 9.0)) * 0.06, 0)
		if f0: f0.position.z = sin(t * 9.0) * 0.12
		if f1: f1.position.z = -sin(t * 9.0) * 0.12
	elif state == 1:
		b.rotation.z = sin(t * 55.0) * 0.08
		b.position = Vector3(sin(t * 70.0) * 0.04, 0, 0)
		k = Vector3(1.06, 0.94, 1.06)
	else:
		b.rotation.z = 0.0
		k = Vector3(1.25, 0.75, 1.25)
	b.scale = b.scale.lerp(k, 0.35)
	var c := b.get_node_or_null("Corn") as Node3D
	if c:
		var fl := clampf(fill, 0.0, 1.0)
		c.scale = Vector3.ONE * (0.4 + 0.6 * fl)
		c.position.y = 1.0 + 0.1 * fl + (absf(sin(t * 30.0)) * 0.08 if state == 1 else 0.0)

## Popcorn-Korn (Projektil): 3 Klumpen, butterig
static func popcorn_korn() -> Node3D:
	var root := Node3D.new()
	root.name = "PopcornKorn"
	var sp := Node3D.new(); sp.name = "Spin"; root.add_child(sp)
	var pc := toon(Color(1, 0.97, 0.82))
	sphere(sp, "A", 0.13, Vector3.ZERO, pc)
	sphere(sp, "B", 0.1, Vector3(0.1, 0.06, 0), pc)
	sphere(sp, "C", 0.09, Vector3(-0.05, 0.08, 0.08), toon(Color(1, 0.82, 0.35)))
	return root


## Rutsch-Kugel (Eisdiele): Eiskugel "Ball" (rollt um x), Frostringe + Schneekappe drehen mit, Gesicht bleibt vorn, Tempo-Schlieren "Streak"
static func rutsch_kugel() -> Node3D:
	var root := Node3D.new()
	root.name = "RutschKugel"
	var ball := Node3D.new(); ball.name = "Ball"; ball.position.y = 0.6; root.add_child(ball)
	var ice := mat(Color(0.28, 0.5, 0.95), 0.15, 0.35)
	sphere(ball, "Ice", 0.58, Vector3.ZERO, ice)
	var frost := toon(Color(0.92, 0.97, 1.0))
	var _r0 := torus(ball, "Band0", 0.55, 0.61, Vector3.ZERO, frost)
	var _r1 := torus(ball, "Band1", 0.55, 0.61, Vector3.ZERO, frost)
	_r1.rotation.z = PI / 2
	sphere(ball, "Snow", 0.3, Vector3(0, 0.42, 0), frost, Vector3(1.2, 0.5, 1.2))
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		sphere(ball, "Chip%d" % i, 0.08, Vector3(sin(a) * 0.5, cos(a) * 0.5, 0.25), frost)
	var face := Node3D.new(); face.name = "Head"; face.position = Vector3(0, 0.62, -0.55); root.add_child(face)
	var dark := toon(Color(0.08, 0.1, 0.25))
	for ex: float in [-0.17, 0.17]:
		sphere(face, "Eye%d" % int(ex * 100), 0.09, Vector3(ex, 0.08, 0), toon(Color(1, 1, 1)), Vector3(1, 1.2, 0.5))
		sphere(face, "Pupil%d" % int(ex * 100), 0.05, Vector3(ex, 0.07, -0.05), dark)
	var brow := box(face, "Brow", Vector3(0.5, 0.05, 0.04), Vector3(0, 0.22, -0.02), dark)
	brow.name = "Brow"
	sphere(face, "Mouth", 0.07, Vector3(0, -0.12, 0), toon(Color(0.2, 0.35, 0.6)), Vector3(1.8, 0.6, 0.5))
	var st := cyl(root, "Streak", 0.5, 0.05, 1.6, Vector3(0, 0.6, 1.2), _alpha(Color(0.8, 0.95, 1.0, 0.3)))
	st.rotation.x = -PI / 2
	st.visible = false
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## state 0 kullern, 1 tell (staucht + zittert, boese Brauen), 2 rollen (gestreckt, Schlieren); spin = Rollwinkel
static func animate_rutsch_kugel(model: Node3D, state: int, spin: float, t: float) -> void:
	if not is_instance_valid(model): return
	var b := model.get_node_or_null("Ball") as Node3D
	if b == null: return
	b.rotation.x = -spin
	var k := Vector3.ONE
	var off := Vector3.ZERO
	if state == 1:
		k = Vector3(1.12, 0.88, 1.12)
		off = Vector3(sin(t * 60.0) * 0.04, 0, 0)
	elif state == 2:
		k = Vector3(0.94, 0.94, 1.1)
	b.scale = b.scale.lerp(k, 0.3)
	b.position = Vector3(0, 0.6 * b.scale.y, 0) + off
	var h := model.get_node_or_null("Head") as Node3D
	if h:
		h.position = Vector3(off.x, 0.62 * b.scale.y + (0.0 if state == 2 else absf(sin(spin)) * 0.03), -0.55 * b.scale.z)
		var br := h.get_node_or_null("Brow") as Node3D
		if br: br.rotation.z = 0.0 if state == 0 else sin(t * 2.0) * 0.05
		if br: br.position.y = 0.22 if state == 0 else 0.16
	var st := model.get_node_or_null("Streak") as Node3D
	if st: st.visible = state == 2

## Zapfen-Moewe (Eisdiele): weisse Moewe, graue Fluegel-Pivots "WingL"/"WingR", gelber Schnabel (Unterkiefer "BeakLow"),
## traegt einen Eiszapfen "Zapfen" in den Fuessen, "Glint" blitzt beim Tell. Schaut nach -Z, Ursprung = Koerpermitte.
static func zapfen_moewe() -> Node3D:
	var root := Node3D.new()
	root.name = "ZapfenMoewe"
	var white := toon(Color(0.97, 0.97, 1.0))
	var grey := toon(Color(0.62, 0.68, 0.78))
	var tip := toon(Color(0.14, 0.15, 0.2))
	var yellow := toon(Color(1.0, 0.8, 0.15))
	var orange := toon(Color(1.0, 0.55, 0.15))
	sphere(root, "Body", 0.4, Vector3.ZERO, white, Vector3(1, 0.8, 1.35))
	sphere(root, "Back", 0.3, Vector3(0, 0.16, 0.12), grey, Vector3(1.05, 0.5, 1.4))
	var tail := box(root, "Tail", Vector3(0.36, 0.05, 0.3), Vector3(0, 0.08, 0.62), grey)
	tail.rotation.x = -0.25
	box(root, "TailTip", Vector3(0.36, 0.05, 0.08), Vector3(0, 0.12, 0.78), tip)
	var head := Node3D.new(); head.name = "Head"; head.position = Vector3(0, 0.28, -0.48); root.add_child(head)
	sphere(head, "Skull", 0.27, Vector3.ZERO, white)
	_eyes(head, 0.06, -0.2, 0.11, 0.075)
	var dark := toon(Color(0.12, 0.1, 0.15))
	for s: float in [-1.0, 1.0]:
		var br := box(head, "Brow%d" % int(s), Vector3(0.14, 0.035, 0.04), Vector3(s * 0.11, 0.16, -0.23), dark)
		br.rotation.z = -s * 0.35
	var beak := cyl(head, "Beak", 0.0, 0.085, 0.3, Vector3(0, -0.02, -0.36), yellow)
	beak.rotation.x = -PI / 2
	sphere(head, "BeakDot", 0.03, Vector3(0, -0.06, -0.42), toon(Color(0.9, 0.2, 0.15)))
	var low := Node3D.new(); low.name = "BeakLow"; low.position = Vector3(0, -0.07, -0.22); head.add_child(low)
	var lb := cyl(low, "Jaw", 0.0, 0.06, 0.22, Vector3(0, 0, -0.11), yellow)
	lb.rotation.x = -PI / 2
	for s: float in [-1.0, 1.0]:
		var w := Node3D.new(); w.name = "WingL" if s < 0 else "WingR"; w.position = Vector3(s * 0.3, 0.14, 0.02); root.add_child(w)
		sphere(w, "Arm", 0.3, Vector3(s * 0.3, 0, 0.02), grey, Vector3(1.15, 0.22, 1.0))
		sphere(w, "Hand", 0.26, Vector3(s * 0.72, 0, 0.1), grey, Vector3(1.15, 0.18, 0.85))
		sphere(w, "Tip", 0.17, Vector3(s * 0.98, 0, 0.18), tip, Vector3(1.2, 0.15, 0.7))
		sphere(root, "Foot%d" % int(s), 0.07, Vector3(s * 0.1, -0.33, 0.0), orange, Vector3(1, 0.6, 1.3))
	var z := Node3D.new(); z.name = "Zapfen"; z.position = Vector3(0, -0.5, 0); root.add_child(z)
	_icicle(z, 0.7)
	var gl := Node3D.new(); gl.name = "Glint"; gl.position = Vector3(0.05, -0.05, -0.14); gl.visible = false; z.add_child(gl)
	var gm := mat(Color(1, 1, 1), 0.2, 3.0)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var g0 := box(gl, "G0", Vector3(0.36, 0.05, 0.02), Vector3.ZERO, gm)
	g0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g1 := box(gl, "G1", Vector3(0.05, 0.36, 0.02), Vector3.ZERO, gm)
	g1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## Eiszapfen-Geometrie: opaker Eiskern (Spitze nach unten), Frost-Kragen oben, transluzente Huelle; Ursprung = Mitte
static func _icicle(parent: Node3D, h: float) -> void:
	var core := mat(Color(0.62, 0.84, 1.0), 0.15, 0.25)
	core.metallic = 0.2
	var frost := toon(Color(0.93, 0.98, 1.0))
	cyl(parent, "Core", h * 0.2, 0.0, h, Vector3.ZERO, core)
	cyl(parent, "Spur", h * 0.09, 0.0, h * 0.45, Vector3(h * 0.13, h * 0.12, 0.02), core)
	sphere(parent, "Cap", h * 0.24, Vector3(0, h * 0.5, 0), frost, Vector3(1.1, 0.45, 1.1))
	var shell := cyl(parent, "Shell", h * 0.27, 0.0, h * 1.12, Vector3(0, -h * 0.02, 0), _alpha(Color(0.8, 0.95, 1.0, 0.28), false))
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hl := box(parent, "Shine", Vector3(h * 0.04, h * 0.6, h * 0.02), Vector3(-h * 0.05, h * 0.12, -h * 0.13), _alpha(Color(1, 1, 1, 0.7)))
	hl.rotation.z = -0.17
	hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Fallender Eiszapfen (icicle.gd / Versus-Hazard): ~1.1 m, Spitze bei y=-0.55
static func eiszapfen() -> Node3D:
	var root := Node3D.new()
	root.name = "Eiszapfen"
	_icicle(root, 1.1)
	return root

## state 0 fliegen (Fluegelschlag nach flap 0..1), 1 tell (wackeln, Schnabel auf, Zapfen zittert + blitzt).
## Nach dem Tell waechst der getragene Zapfen in ~1 s nach.
static func animate_zapfen_moewe(model: Node3D, state: int, flap: float, t: float) -> void:
	if not is_instance_valid(model): return
	var f := clampf(flap, 0.0, 1.0)
	var tell := state == 1
	var amp := 1.25 if tell else 1.0
	var wl := model.get_node_or_null("WingL") as Node3D
	var wr := model.get_node_or_null("WingR") as Node3D
	var a := (f - 0.45) * amp
	if wl: wl.rotation.z = -a
	if wr: wr.rotation.z = a
	var body := model.get_node_or_null("Body") as Node3D
	var bob := (0.5 - f) * 0.08
	model.rotation.x = 0.12 if tell else 0.0
	model.rotation.z = sin(t * 38.0) * 0.12 if tell else sin(t * 2.3) * 0.06
	if body: body.position.y = bob * 0.3
	var h := model.get_node_or_null("Head") as Node3D
	if h:
		h.position.y = 0.28 + bob * 0.5
		h.rotation.x = -0.25 if tell else 0.0
		var low := h.get_node_or_null("BeakLow") as Node3D
		if low: low.rotation.x = lerpf(low.rotation.x, 0.55 if tell else 0.0, 0.4)
	var z := model.get_node_or_null("Zapfen") as Node3D
	if z == null: return
	var prev: int = model.get_meta("zm_state", 0)
	var lt: float = model.get_meta("zm_t", t)
	var dt := clampf(t - lt, 0.0, 0.1)
	var grow: float = model.get_meta("zm_grow", 1.0)
	if prev == 1 and not tell: grow = 0.0  # Zapfen ist gefallen
	grow = minf(grow + dt * 1.1, 1.0)
	model.set_meta("zm_state", state)
	model.set_meta("zm_t", t)
	model.set_meta("zm_grow", grow)
	var gk := grow * grow * (3.0 - 2.0 * grow)
	z.scale = Vector3.ONE * maxf(gk, 0.01)
	z.visible = gk > 0.02
	z.position = Vector3(sin(t * 70.0) * 0.03 if tell else 0.0, -0.5 + bob * 0.4, 0)
	z.rotation.z = sin(t * 3.1) * 0.08 if not tell else sin(t * 55.0) * 0.1
	var gl := z.get_node_or_null("Glint") as Node3D
	if gl:
		gl.visible = tell and fmod(t, 0.16) < 0.1
		gl.rotation.z = t * 6.0
		gl.scale = Vector3.ONE * (0.7 + 0.5 * absf(sin(t * 20.0)))

## --- Versus-Arena: Kirmes-Zaun, Deckungs-Kisten, Power-ups ---
static func vs_fence(size: Vector2) -> Node3D:
	var root := Node3D.new()
	root.name = "VsFence"
	var hx := size.x * 0.5 + 0.15
	var hz := size.y * 0.5 + 0.15
	var red := mat(Color(0.92, 0.18, 0.25), 0.5)
	var wht := mat(Color(0.98, 0.95, 0.9), 0.5)
	var gold := mat(Color(1.0, 0.8, 0.2), 0.3, 0.3)
	# Boden-Markierung: dunkler Rand + Mittellinie + Mittelkreis
	var line := mat(Color(1, 1, 1, 0.35), 0.9)
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box(root, "LineC", Vector3(0.18, 0.01, size.y - 0.4), Vector3(0, 0.03, 0), line)
	var ring := torus(root, "LineRing", 2.3, 2.5, Vector3(0, 0.03, 0), line)
	ring.scale = Vector3(1, 0.02, 1)
	for s in [-1.0, 1.0]:
		box(root, "LineB", Vector3(size.x - 0.4, 0.01, 0.12), Vector3(0, 0.03, s * (hz - 0.45)), line)
		box(root, "LineS", Vector3(0.12, 0.01, size.y - 0.8), Vector3(s * (hx - 0.45), 0.03, 0), line)
	# Rails (rot/weiss)
	for s in [-1.0, 1.0]:
		box(root, "RailT", Vector3(size.x + 0.6, 0.12, 0.14), Vector3(0, 0.62, s * hz), red)
		box(root, "RailB", Vector3(size.x + 0.6, 0.08, 0.1), Vector3(0, 0.25, s * hz), wht)
		box(root, "RailT", Vector3(0.14, 0.12, size.y + 0.6), Vector3(s * hx, 0.62, 0), red)
		box(root, "RailB", Vector3(0.1, 0.08, size.y + 0.6), Vector3(s * hx, 0.25, 0), wht)
	# Pfosten mit Gold-Knauf, Latten dazwischen abwechselnd
	var nx := int(size.x / 2.0)
	var nz := int(size.y / 2.0)
	for i in nx + 1:
		var x := -hx + (2.0 * hx) * float(i) / float(nx)
		for s in [-1.0, 1.0]:
			cyl(root, "Post", 0.09, 0.11, 0.85, Vector3(x, 0.42, s * hz), red if i % 2 == 0 else wht)
			sphere(root, "Knob", 0.12, Vector3(x, 0.9, s * hz), gold)
	for i in nz + 1:
		var z := -hz + (2.0 * hz) * float(i) / float(nz)
		for s in [-1.0, 1.0]:
			cyl(root, "Post", 0.09, 0.11, 0.85, Vector3(s * hx, 0.42, z), red if i % 2 == 0 else wht)
			sphere(root, "Knob", 0.12, Vector3(s * hx, 0.9, z), gold)
	# Eck-Wimpel
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			cyl(root, "FlagPole", 0.04, 0.05, 2.2, Vector3(cx * hx, 1.1, cz * hz), wht)
			var fl := cyl(root, "Flag", 0.0, 0.35, 0.6, Vector3(cx * hx, 2.0, cz * hz), red if cx * cz > 0 else gold)
			fl.rotation.z = -PI * 0.5 * cx
			fl.position.x += -0.3 * cx
	return root

static var _cover_n := 0
static func vs_cover(size: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "VsCover"
	var cols := [Color(0.45, 0.25, 0.7), Color(0.2, 0.55, 0.85), Color(0.95, 0.45, 0.2), Color(0.25, 0.7, 0.45)]
	var base: Color = cols[_cover_n % cols.size()]
	_cover_n += 1
	var body := mat(base, 0.55)
	var dark := mat(base.darkened(0.35), 0.6)
	var stripe := mat(Color(0.98, 0.95, 0.88), 0.5)
	var gold := mat(Color(1.0, 0.8, 0.2), 0.3, 0.25)
	box(root, "Plinth", Vector3(size.x + 0.12, 0.14, size.z + 0.12), Vector3(0, 0.07, 0), dark)
	box(root, "Body", Vector3(size.x, size.y - 0.3, size.z), Vector3(0, 0.14 + (size.y - 0.3) * 0.5, 0), body)
	box(root, "Band", Vector3(size.x + 0.03, 0.22, size.z + 0.03), Vector3(0, size.y * 0.55, 0), stripe)
	box(root, "Lid", Vector3(size.x + 0.16, 0.16, size.z + 0.16), Vector3(0, size.y - 0.08, 0), dark)
	box(root, "LidPanel", Vector3(size.x - 0.3, 0.04, size.z - 0.3), Vector3(0, size.y + 0.01, 0), body)
	var st := cyl(root, "LidStar", 0.42, 0.42, 0.04, Vector3(0, size.y + 0.04, 0), stripe)
	if st.mesh is CylinderMesh: (st.mesh as CylinderMesh).radial_segments = 5
	if size.x > 2.5 or size.z > 2.5:
		var st2 := cyl(root, "LidStar", 0.3, 0.3, 0.04, Vector3(-size.x * 0.3, size.y + 0.04, 0) if size.x > size.z else Vector3(0, size.y + 0.04, -size.z * 0.3), stripe)
		st2.position = st.position + (Vector3(size.x * 0.3, 0, 0) if size.x > size.z else Vector3(0, 0, size.z * 0.3))
		st.position = st.position - (Vector3(size.x * 0.3, 0, 0) if size.x > size.z else Vector3(0, 0, size.z * 0.3))
	# Stern-Nieten auf den Ecken
	for cx in [-0.5, 0.5]:
		for cz in [-0.5, 0.5]:
			sphere(root, "Rivet", 0.09, Vector3(cx * (size.x + 0.16), size.y - 0.08, cz * (size.z + 0.16)), gold)
	# Polka-Dots auf den langen Seiten
	var along_x := size.x >= size.z
	var n := int(maxf(size.x, size.z) / 0.9)
	for i in n:
		var u := (float(i) + 0.5) / float(n) - 0.5
		for s in [-1.0, 1.0]:
			var d := cyl(root, "Dot", 0.13, 0.13, 0.02, Vector3.ZERO, stripe)
			if along_x:
				d.position = Vector3(u * size.x, size.y * 0.32, s * (size.z * 0.5 + 0.01))
				d.rotation.x = PI * 0.5
			else:
				d.position = Vector3(s * (size.x * 0.5 + 0.01), size.y * 0.32, u * size.z)
				d.rotation.z = PI * 0.5
	return root

static func turbo() -> Node3D:
	var root := Node3D.new()
	root.name = "TurboModel"
	_shadow(root, 0.35)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 0.6
	root.add_child(spin)
	var y := mat(Color(1.0, 0.85, 0.15), 0.3, 1.2)
	var a := box(spin, "BoltA", Vector3(0.16, 0.42, 0.12), Vector3(0.05, 0.16, 0), y)
	a.rotation.z = -0.45
	var b := box(spin, "BoltB", Vector3(0.16, 0.42, 0.12), Vector3(-0.05, -0.16, 0), y)
	b.rotation.z = -0.45
	box(spin, "BoltM", Vector3(0.3, 0.1, 0.12), Vector3(0, 0, 0), y)
	var r := torus(spin, "Rim", 0.38, 0.44, Vector3.ZERO, mat(Color(1.0, 0.5, 0.1), 0.3, 0.8))
	r.rotation.x = PI * 0.5
	return root

static func schild() -> Node3D:
	var root := Node3D.new()
	root.name = "SchildModel"
	_shadow(root, 0.35)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 0.6
	root.add_child(spin)
	var c := mat(Color(0.45, 0.95, 1.0, 0.55), 0.1, 0.8)
	c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plate := cyl(spin, "Plate", 0.36, 0.36, 0.08, Vector3.ZERO, c)
	plate.rotation.x = PI * 0.5
	if plate.mesh is CylinderMesh: (plate.mesh as CylinderMesh).radial_segments = 6
	var rim := torus(spin, "Rim", 0.34, 0.42, Vector3.ZERO, mat(Color(0.85, 1.0, 1.0), 0.2, 0.9))
	rim.rotation.x = PI * 0.5
	var w := mat(Color(1, 1, 1), 0.2, 1.0)
	box(spin, "CrossV", Vector3(0.08, 0.36, 0.1), Vector3.ZERO, w)
	box(spin, "CrossH", Vector3(0.26, 0.08, 0.1), Vector3(0, 0.05, 0), w)
	return root

# =====================================================================
# Humanoide Figuren: Doener-Freunde (Spieler), Zombies, Zombie-Boss, Geist
# Rig: Rig/Hips/{LegL,LegR,Torso/{Neck/Head, ArmL, ArmR, Gun}}. Pivots sind Node3D,
# damit merge_tree() die Gelenke erhaelt. Front = -Z, Fuesse auf y=0.
# =====================================================================

static func cap(parent: Node3D, name: String, r: float, h: float, pos: Vector3, m: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 16 if _fine else 10
	c.rings = 4 if _fine else 2
	if not _HL:
		mi.mesh = c
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func _pivot(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n

## Ein Bein: Huefte -> Knie -> Schuh. Gibt den Huft-Pivot zurueck.
## stiff: ohne Knie-Pivot -> ganzes Bein wird zu 1 Mesh gemerged (Perf fuer Zombie-Horden)
static func _leg(hips: Node3D, name: String, x: float, s: float, pants: Material, shoe: Material, torn: bool, skin: Material, stiff := false) -> Node3D:
	var leg := _pivot(hips, name, Vector3(x * s, 0, 0))
	cap(leg, "Thigh", 0.095 * s, 0.5 * s, Vector3(0, -0.22 * s, 0), pants)
	var knee := leg if stiff else _pivot(leg, "Knee", Vector3(0, -0.44 * s, 0))
	if stiff:
		var sh := cap(leg, "Shin", 0.08 * s, 0.46 * s, Vector3(0, -0.64 * s, 0), skin if torn else pants)
		_shoe(leg, s, Vector3(0, -0.85 * s, -0.05 * s), shoe)
		return leg
	cap(knee, "Shin", 0.08 * s, 0.46 * s, Vector3(0, -0.2 * s, 0), skin if torn else pants)
	_shoe(knee, s, Vector3(0, -0.41 * s, -0.05 * s), shoe)
	return leg

## Abgerundeter Schuh (Kappe) mit heller Sohle
static func _shoe(parent: Node3D, s: float, pos: Vector3, shoe: Material) -> void:
	sphere(parent, "Shoe", 0.09 * s, pos + Vector3(0, 0.01 * s, -0.03 * s), shoe, Vector3(0.9, 0.62, 1.55))
	box(parent, "Sole", Vector3(0.15, 0.035, 0.27) * s, pos + Vector3(0, -0.045 * s, -0.02 * s), toon(Color(0.92, 0.9, 0.85)))

## Ein Arm: Schulter -> Ellbogen -> Hand.
static func _arm(torso: Node3D, name: String, x: float, s: float, sleeve: Material, skin: Material, short_sleeve: bool, stiff := false) -> Node3D:
	var arm := _pivot(torso, name, Vector3(x * s, 0.56 * s, 0))
	cap(arm, "Upper", 0.075 * s, 0.34 * s, Vector3(0, -0.14 * s, 0), sleeve)
	if stiff:
		cap(arm, "Fore", 0.065 * s, 0.3 * s, Vector3(0, -0.41 * s, 0), skin if short_sleeve else sleeve)
		sphere(arm, "Hand", 0.075 * s, Vector3(0, -0.58 * s, 0), skin)
		return arm
	var el := _pivot(arm, "Elbow", Vector3(0, -0.29 * s, 0))
	cap(el, "Fore", 0.065 * s, 0.3 * s, Vector3(0, -0.12 * s, 0), skin if short_sleeve else sleeve)
	sphere(el, "Hand", 0.075 * s, Vector3(0, -0.29 * s, 0), skin)
	return arm

## Grundfigur. o: skin, shirt, pants, shoe, hair (Color), hair_style 0..4, hat 0..3, s (Skalierung),
## zombie (bool), fat (0..1), beard (bool), short_sleeve (bool)
static func humanoid(o: Dictionary) -> Node3D:
	var s: float = o.get("s", 1.0)
	var zombie: bool = o.get("zombie", false)
	var fat: float = o.get("fat", 0.0)
	var was_fine := _fine
	_fine = Gfx.level() >= 1   # NIEDRIG: grobere Figuren (weniger Vertices)
	var root := Node3D.new()
	root.name = "HumanModel"
	root.set_meta("humanoid", true)
	root.set_meta("zombie", zombie)
	root.set_meta("hip_y", 0.92 * s)
	_shadow(root, 0.45 * s * (1.0 + fat * 0.4))
	var skin_c: Color = o.get("skin", Color(0.95, 0.76, 0.6))
	var skin := toon(skin_c)
	var shirt := toon(o.get("shirt", Color(0.8, 0.2, 0.2)))
	var pants := toon(o.get("pants", Color(0.2, 0.25, 0.4)))
	var shoe := toon(o.get("shoe", Color(0.12, 0.1, 0.12)))
	var hair := toon(o.get("hair", Color(0.2, 0.12, 0.08)))
	var rig := _pivot(root, "Rig", Vector3.ZERO)
	var hips := _pivot(rig, "Hips", Vector3(0, 0.92 * s, 0))
	var stiff: bool = o.get("stiff", false)
	_leg(hips, "LegL", -0.12 - fat * 0.04, s, pants, shoe, zombie, skin, stiff)
	_leg(hips, "LegR", 0.12 + fat * 0.04, s, pants, shoe, zombie, skin, stiff)
	var torso := _pivot(hips, "Torso", Vector3.ZERO)
	box(torso, "Belt", Vector3(0.36 + fat * 0.2, 0.12, 0.22 + fat * 0.12) * s, Vector3(0, 0.04 * s, 0), pants)
	var sh := cap(torso, "Shirt", 0.2 * s, 0.62 * s, Vector3(0, 0.34 * s, 0), shirt, Vector3(1.15 + fat * 0.6, 1.0, 0.78 + fat * 0.55))
	sh.name = "Shirt"
	# Kragen
	cyl(torso, "Collar", 0.1 * s, 0.13 * s, 0.05 * s, Vector3(0, 0.64 * s, 0), toon_detail(Color(o.get("shirt", Color(0.8, 0.2, 0.2))).darkened(0.25)))
	if fat > 0.0:
		sphere(torso, "Belly", 0.24 * s * (0.8 + fat), Vector3(0, 0.22 * s, -0.08 * s * (1.0 + fat)), shirt, Vector3(1.1, 0.95, 0.9))
	if zombie:
		# zerrissenes Hemd: Hautflecken + Rippen-Riss
		sphere(torso, "Rip", 0.09 * s, Vector3(-0.1 * s, 0.4 * s, -0.15 * s * (1.0 + fat * 0.6)), skin, Vector3(1.4, 1, 0.5))
		sphere(torso, "Wound", 0.05 * s, Vector3(0.09 * s, 0.25 * s, -0.16 * s * (1.0 + fat * 0.6)), detail(Color(0.45, 0.05, 0.08), 0.6))
	var neck := _pivot(torso, "Neck", Vector3(0, (0.67 if zombie else 0.71) * s, 0))   # Platz fuer den groesseren Kopf
	cap(torso, "NeckMesh", 0.06 * s, 0.14 * s, Vector3(0, 0.69 * s, 0), skin)
	var head := _pivot(neck, "Head", Vector3(0, 0.2 * s, 0))
	# Comic-Proportion: groesserer Kopf liest sich aus der Top-Down-Kamera viel besser
	head.scale = Vector3.ONE * (1.12 if zombie else 1.28)
	var face := sphere(head, "Face", 0.19 * s, Vector3.ZERO, skin, Vector3(0.95, 1.05, 1.0))
	face.name = "Face"
	sphere(head, "EarL", 0.05 * s, Vector3(-0.18 * s, 0, 0.01), skin, Vector3(0.5, 1, 0.8))
	sphere(head, "EarR", 0.05 * s, Vector3(0.18 * s, 0, 0.01), skin, Vector3(0.5, 1, 0.8))
	sphere(head, "NoseTip", 0.035 * s, Vector3(0, -0.01 * s, -0.19 * s), toon_detail(skin_c))
	# Augen
	if zombie:
		var glow := detail(Color(1.0, 0.95, 0.3), 0.3, 2.5)
		var sock := detail(Color(0.15, 0.12, 0.1), 0.9)
		for side: float in [-1.0, 1.0]:
			sphere(head, "Sock%d" % int(side), 0.05 * s, Vector3(side * 0.075 * s, 0.04 * s, -0.155 * s), sock)
			sphere(head, "Glow%d" % int(side), 0.028 * s, Vector3(side * 0.075 * s, 0.04 * s, -0.185 * s), glow)
	else:
		var white := detail(Color.WHITE, 0.3)
		var black := detail(OUTLINE, 0.2)
		var brow_m := toon_detail(o.get("hair", Color(0.2, 0.12, 0.08)))
		for side: float in [-1.0, 1.0]:
			var e := sphere(head, "Eye%d" % int(side), 0.046 * s, Vector3(side * 0.075 * s, 0.04 * s, -0.158 * s), white, Vector3(1, 1.15, 1))
			var pu := sphere(e, "Pupil", 0.026 * s, Vector3(0, -0.004 * s, -0.032 * s), black)
			sphere(pu, "Glint", 0.009 * s, Vector3(0.008 * s, 0.01 * s, -0.02 * s), white)   # Glanzlicht
			sphere(head, "Blush%d" % int(side), 0.035 * s, Vector3(side * 0.12 * s, -0.04 * s, -0.135 * s), toon_detail(skin_c.lerp(Color(1.0, 0.45, 0.45), 0.45)), Vector3(1.2, 0.6, 0.5))
			var brow := box(head, "Brow%d" % int(side), Vector3(0.08, 0.02, 0.02) * s, Vector3(side * 0.075 * s, 0.1 * s, -0.175 * s), brow_m)
			brow.rotation.z = side * 0.12
	var mouth := box(head, "Mouth", Vector3(0.09, 0.025, 0.02) * s, Vector3(0, -0.08 * s, -0.178 * s), detail(Color(0.25, 0.05, 0.06), 0.6))
	mouth.name = "Mouth"
	if zombie:
		box(head, "Teeth", Vector3(0.07, 0.015, 0.01) * s, Vector3(0, -0.065 * s, -0.19 * s), detail(Color(0.9, 0.88, 0.7), 0.5))
		# Naht ueber der Stirn
		var stitch := detail(Color(0.18, 0.1, 0.12), 0.8)
		var seam := box(head, "Seam", Vector3(0.012, 0.012, 0.16) * s, Vector3(0.05 * s, 0.15 * s, -0.08 * s), stitch)
		seam.rotation = Vector3(-0.9, 0.35, 0)
		for k in 4:
			var st := box(head, "Stitch%d" % k, Vector3(0.05, 0.01, 0.01) * s, Vector3(0.05 * s + 0.01 * s * k, 0.17 * s - 0.03 * s * k, -0.06 * s - 0.035 * s * k), stitch)
			st.rotation.y = 0.35
	# Haare / Kopfbedeckung
	match int(o.get("hair_style", 0)):
		0:  # kurz
			sphere(head, "Hair", 0.2 * s, Vector3(0, 0.06 * s, 0.02 * s), hair, Vector3(1.0, 0.75, 1.0))
		1:  # lang
			sphere(head, "Hair", 0.205 * s, Vector3(0, 0.05 * s, 0.03 * s), hair, Vector3(1.02, 0.8, 1.02))
			box(head, "HairBack", Vector3(0.36, 0.34, 0.12) * s, Vector3(0, -0.14 * s, 0.13 * s), hair)
		2:  # Lockenkopf
			for k in 7:
				var a := k * TAU / 7.0
				sphere(head, "Curl%d" % k, 0.09 * s, Vector3(cos(a) * 0.14 * s, 0.13 * s + sin(a * 2.0) * 0.02 * s, sin(a) * 0.13 * s + 0.02 * s), hair)
			sphere(head, "CurlTop", 0.13 * s, Vector3(0, 0.19 * s, 0.02 * s), hair)
		3:  # Glatze mit Seitenhaar
			sphere(head, "HairL", 0.07 * s, Vector3(-0.16 * s, 0.02 * s, 0.05 * s), hair)
			sphere(head, "HairR", 0.07 * s, Vector3(0.16 * s, 0.02 * s, 0.05 * s), hair)
		4:  # Irokese
			sphere(head, "Hair", 0.195 * s, Vector3(0, 0.03 * s, 0.02 * s), hair, Vector3(1.0, 0.7, 1.0))
			box(head, "Mohawk", Vector3(0.05, 0.12, 0.3) * s, Vector3(0, 0.2 * s, 0.02 * s), hair)
	match int(o.get("hat", 0)):
		1:  # Cap (Schirm nach vorn)
			var hc := toon(o.get("hat_c", Color(0.9, 0.9, 0.9)))
			sphere(head, "Cap", 0.2 * s, Vector3(0, 0.08 * s, 0.01 * s), hc, Vector3(1.03, 0.62, 1.03))
			box(head, "Visor", Vector3(0.22, 0.02, 0.14) * s, Vector3(0, 0.09 * s, -0.2 * s), hc)
		2:  # Muetze
			var bc := toon(o.get("hat_c", Color(0.2, 0.5, 0.3)))
			sphere(head, "Beanie", 0.205 * s, Vector3(0, 0.09 * s, 0.01 * s), bc, Vector3(1.02, 0.8, 1.02))
			sphere(head, "Bobble", 0.06 * s, Vector3(0, 0.28 * s, 0.01 * s), toon(Color(0.95, 0.95, 0.9)))
		3:  # Koch-/Imbiss-Muetze
			cyl(head, "ChefHat", 0.17 * s, 0.15 * s, 0.22 * s, Vector3(0, 0.22 * s, 0.01 * s), toon(Color(0.97, 0.97, 0.95)))
	if o.get("beard", false):
		sphere(head, "Beard", 0.13 * s, Vector3(0, -0.11 * s, -0.08 * s), hair, Vector3(1.2, 0.9, 0.8))
	# Arme
	var short: bool = o.get("short_sleeve", false)
	_arm(torso, "ArmL", -0.27 - fat * 0.12, s, shirt, skin, short, stiff)
	_arm(torso, "ArmR", 0.27 + fat * 0.12, s, shirt, skin, short, stiff)
	if stiff:
		# Gesicht/Hemd werden nicht eingefaerbt -> umbenennen, damit sie mitgemerged werden
		(torso.get_node("Shirt") as Node).name = "Chest"
		(head.get_node("Face") as Node).name = "Skull"
	_fine = was_fine
	return root

## Doppelflinte (Fund aus dem Doenerladen). Muzzle-Marker an der Muendung.
static func shotgun(s := 1.0) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	var metal := mat(Color(0.32, 0.33, 0.38), 0.3)
	metal.metallic = 0.7
	var wood := toon(Color(0.48, 0.27, 0.13))
	for x: float in [-0.028, 0.028]:
		var b := cyl(gun, "Barrel", 0.028 * s, 0.028 * s, 0.62 * s, Vector3(x * s, 0, -0.36 * s), metal)
		b.rotation.x = PI / 2
	box(gun, "Receiver", Vector3(0.1, 0.09, 0.16) * s, Vector3(0, -0.01 * s, -0.02 * s), metal)
	box(gun, "Pump", Vector3(0.1, 0.07, 0.18) * s, Vector3(0, -0.04 * s, -0.3 * s), wood)
	var stock := box(gun, "Stock", Vector3(0.08, 0.12, 0.3) * s, Vector3(0, -0.05 * s, 0.2 * s), wood)
	stock.rotation.x = 0.15
	# Details: Laufschiene, Messing-Korn, Abzugsbuegel, Laufband
	var dark := toon(Color(0.16, 0.16, 0.2))
	box(gun, "Rib", Vector3(0.025, 0.012, 0.58) * s, Vector3(0, 0.03 * s, -0.36 * s), dark)
	sphere(gun, "Bead", 0.012 * s, Vector3(0, 0.042 * s, -0.64 * s), detail(Color(1.0, 0.8, 0.3), 0.3, 0.6))
	box(gun, "Guard", Vector3(0.02, 0.05, 0.09) * s, Vector3(0, -0.075 * s, 0.03 * s), dark)
	var band := cyl(gun, "Band", 0.064 * s, 0.064 * s, 0.03 * s, Vector3(0, 0, -0.55 * s), dark)
	band.rotation.x = PI / 2
	band.scale = Vector3(1.0, 1.0, 0.55)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0, -0.68 * s)
	gun.add_child(muzzle)
	return gun

## Die vier Doener-Freunde (pid 0..3) mit eigener Frisur/Kleidung, Shirt in Spielerfarbe.
const FRIENDS := [
	{"skin": Color(0.96, 0.78, 0.62), "hair": Color(0.25, 0.14, 0.07), "hair_style": 0, "hat": 1, "hat_c": Color(0.15, 0.15, 0.18), "pants": Color(0.2, 0.24, 0.42)},
	{"skin": Color(0.78, 0.56, 0.4), "hair": Color(0.08, 0.06, 0.05), "hair_style": 1, "hat": 0, "pants": Color(0.18, 0.18, 0.2)},
	{"skin": Color(0.55, 0.36, 0.24), "hair": Color(0.06, 0.05, 0.04), "hair_style": 2, "hat": 0, "pants": Color(0.35, 0.3, 0.22), "short_sleeve": true},
	{"skin": Color(0.98, 0.84, 0.72), "hair": Color(0.85, 0.55, 0.2), "hair_style": 3, "hat": 2, "hat_c": Color(0.2, 0.3, 0.6), "beard": true, "pants": Color(0.3, 0.32, 0.36)},
]

static func friend(pid: int, color: Color, hat := -1) -> Node3D:
	var o: Dictionary = (FRIENDS[pid % FRIENDS.size()] as Dictionary).duplicate()
	o["shirt"] = color
	if hat < 0: hat = Unlocks.hat_of(pid)
	if hat > 0: o["hat"] = 0   # freigeschalteter Hut ersetzt die eigene Kopfbedeckung
	var root := humanoid(o)
	root.name = "PlayerModel"
	if hat > 0:
		unlock_hat(root.get_node("Rig/Hips/Torso/Neck/Head") as Node3D, hat)
	var torso := root.get_node("Rig/Hips/Torso") as Node3D
	var gun := shotgun()
	gun.position = Vector3(0.1, 0.36, -0.28)
	torso.add_child(gun)
	# Haltepose: rechter Arm am Abzug, linker am Vorderschaft
	var ar := torso.get_node("ArmR") as Node3D
	ar.rotation = Vector3(1.05, 0.25, 0)
	(ar.get_node("Elbow") as Node3D).rotation.x = 0.55
	var al := torso.get_node("ArmL") as Node3D
	al.rotation = Vector3(1.3, -0.55, 0)
	(al.get_node("Elbow") as Node3D).rotation.x = 0.2
	root.set_meta("arms_fixed", true)
	skin_humanoid(root)
	return root

## Freischaltbare Huete (Unlocks.HATS), in Kopf-Koordinaten (Kopfradius ~0.19, Oberkante ~0.21).
static func unlock_hat(head: Node3D, id: int) -> void:
	var gold := mat(Color(1.0, 0.78, 0.25), 0.25)
	gold.metallic = 0.6
	match id:
		1:  # Partyhut: Kegel mit Ringen + Bommel
			var cone := cyl(head, "PartyCone", 0.0, 0.12, 0.3, Vector3(0, 0.33, 0), toon(Color(0.95, 0.3, 0.55)))
			cone.rotation.z = 0.15
			for k in 2:
				var y := 0.25 + 0.08 * k
				var r := 0.12 * (1.0 - (y - 0.18) / 0.3)
				cyl(head, "PartyBand%d" % k, r + 0.006, r + 0.012, 0.03, Vector3(-0.15 * (y - 0.18), y, 0), toon(Color(1.0, 0.85, 0.2) if k == 0 else Color(0.3, 0.8, 1.0)))
			sphere(head, "PartyPom", 0.045, Vector3(-0.045, 0.49, 0), toon(Color(1.0, 0.95, 0.4)))
		2:  # Kochmuetze: Band + Puffwolke
			cyl(head, "ChefBand", 0.17, 0.165, 0.1, Vector3(0, 0.2, 0.01), toon(Color(0.97, 0.97, 0.95)))
			for k in 5:
				var a := k * TAU / 5.0
				sphere(head, "ChefPuff%d" % k, 0.1, Vector3(cos(a) * 0.09, 0.33, sin(a) * 0.09 + 0.01), toon(Color(0.98, 0.98, 0.96)))
			sphere(head, "ChefTop", 0.12, Vector3(0, 0.37, 0.01), toon(Color(0.98, 0.98, 0.96)))
		3:  # Doener-Spiess: Fleischkegel auf Metallspiess
			cyl(head, "Skewer", 0.012, 0.012, 0.5, Vector3(0, 0.38, 0), mat(Color(0.75, 0.76, 0.8), 0.3))
			cyl(head, "Meat", 0.07, 0.13, 0.26, Vector3(0, 0.34, 0), toon(Color(0.62, 0.36, 0.18)))
			for k in 3:
				cyl(head, "Crust%d" % k, 0.085 + 0.017 * (2 - k), 0.09 + 0.017 * (2 - k), 0.025, Vector3(0, 0.25 + 0.08 * k, 0), toon(Color(0.42, 0.22, 0.1)))
			sphere(head, "SkewerTip", 0.025, Vector3(0, 0.64, 0), gold)
		4:  # Propeller-Muetze
			var bc := toon(Color(0.95, 0.85, 0.2))
			sphere(head, "PropCap", 0.205, Vector3(0, 0.08, 0.01), bc, Vector3(1.02, 0.72, 1.02))
			for k in 4:
				var a := k * TAU / 4.0
				sphere(head, "PropSeg%d" % k, 0.06, Vector3(cos(a) * 0.17, 0.12, sin(a) * 0.17), toon([Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.95)][k % 2]), Vector3(1, 0.4, 1))
			cyl(head, "PropStick", 0.012, 0.012, 0.1, Vector3(0, 0.28, 0.01), toon(Color(0.2, 0.2, 0.25)))
			var blade := toon(Color(0.2, 0.8, 0.4))
			for side: float in [-1.0, 1.0]:
				var bl := box(head, "PropBlade%d" % int(side), Vector3(0.2, 0.012, 0.05), Vector3(side * 0.1, 0.33, 0.01), blade)
				bl.rotation.x = side * 0.25
		5:  # Wikingerhelm mit Hoernern
			var steel := mat(Color(0.62, 0.64, 0.7), 0.35)
			steel.metallic = 0.5
			sphere(head, "VikHelm", 0.215, Vector3(0, 0.07, 0.01), steel, Vector3(1.02, 0.78, 1.02))
			cyl(head, "VikRim", 0.218, 0.222, 0.04, Vector3(0, 0.03, 0.01), gold)
			box(head, "VikNose", Vector3(0.03, 0.12, 0.03), Vector3(0, 0.0, -0.205), steel)
			var horn := toon(Color(0.96, 0.92, 0.8))
			for side: float in [-1.0, 1.0]:
				var h := cyl(head, "Horn%d" % int(side), 0.0, 0.05, 0.22, Vector3(side * 0.24, 0.17, 0.0), horn)
				h.rotation.z = -side * 0.9
				sphere(head, "HornBase%d" % int(side), 0.05, Vector3(side * 0.19, 0.1, 0.0), horn)
		6:  # Heiligenschein (leuchtender Perlenring ueber dem Kopf)
			var glow := detail(Color(1.0, 0.92, 0.45), 0.3, 2.2)
			for k in 12:
				var a := k * TAU / 12.0
				sphere(head, "Halo%d" % k, 0.03, Vector3(cos(a) * 0.16, 0.36, sin(a) * 0.16 + 0.01), glow)
		7:  # Chili-Hut: riesige Schote als Muetze
			var chili := toon(Color(0.88, 0.12, 0.08))
			var pod := sphere(head, "ChiliPod", 0.15, Vector3(0.0, 0.25, 0.02), chili, Vector3(1.2, 0.8, 1.0))
			pod.rotation.z = 0.25
			sphere(head, "ChiliTip", 0.08, Vector3(0.2, 0.2, 0.02), chili, Vector3(1.2, 0.7, 0.8))
			cyl(head, "ChiliStem", 0.025, 0.04, 0.1, Vector3(-0.13, 0.36, 0.02), toon(Color(0.25, 0.6, 0.2)))
		8:  # Krone mit Zacken und Edelsteinen
			cyl(head, "CrownBand", 0.17, 0.165, 0.08, Vector3(0, 0.22, 0.01), gold)
			var gems := [Color(0.9, 0.1, 0.2), Color(0.2, 0.5, 1.0), Color(0.2, 0.85, 0.35)]
			for k in 6:
				var a := k * TAU / 6.0
				var sp := cyl(head, "CrownSpike%d" % k, 0.0, 0.04, 0.1, Vector3(cos(a) * 0.15, 0.31, sin(a) * 0.15 + 0.01), gold)
				sp.rotation = Vector3(sin(a) * 0.15, 0, -cos(a) * 0.15)
				sphere(head, "CrownBall%d" % k, 0.018, Vector3(cos(a) * 0.16, 0.36, sin(a) * 0.16 + 0.01), gold)
				if k % 2 == 0:
					sphere(head, "Gem%d" % k, 0.025, Vector3(cos(a) * 0.172, 0.22, sin(a) * 0.172 + 0.01), detail(gems[(k / 2) % 3], 0.15, 0.4))

## Zombie-Varianten: 0 Schlurfer, 1 Kotz-Zombie (dick), 2 Spuck-Zombie, 3 Grab-Zombie (Erde/Moos)
const ZOMBIES := [
	{"skin": Color(0.55, 0.72, 0.45), "shirt": Color(0.45, 0.42, 0.55), "pants": Color(0.25, 0.22, 0.2), "hair": Color(0.2, 0.18, 0.12), "hair_style": 3},
	{"skin": Color(0.62, 0.75, 0.38), "shirt": Color(0.75, 0.72, 0.6), "pants": Color(0.3, 0.3, 0.38), "hair": Color(0.3, 0.25, 0.2), "hair_style": 0, "fat": 0.8, "short_sleeve": true},
	{"skin": Color(0.5, 0.68, 0.55), "shirt": Color(0.55, 0.2, 0.2), "pants": Color(0.2, 0.2, 0.25), "hair": Color(0.12, 0.1, 0.1), "hair_style": 4},
	{"skin": Color(0.6, 0.62, 0.48), "shirt": Color(0.32, 0.28, 0.22), "pants": Color(0.28, 0.24, 0.18), "hair": Color(0.35, 0.32, 0.28), "hair_style": 1, "beard": true},
]

static func zombie(kind: int = 0, s: float = 1.0) -> Node3D:
	var o: Dictionary = (ZOMBIES[kind % ZOMBIES.size()] as Dictionary).duplicate()
	o["zombie"] = true
	o["s"] = s
	o["stiff"] = true
	var root := humanoid(o)
	root.name = "ZombieModel"
	root.set_meta("zkind", kind)
	var torso := root.get_node("Rig/Hips/Torso") as Node3D
	torso.rotation.x = -0.28   # gebueckt
	if kind == 3:
		# Grab-Zombie: Erdklumpen + Moos
		var dirt := toon(Color(0.33, 0.24, 0.16))
		sphere(torso, "Dirt1", 0.07 * s, Vector3(0.12 * s, 0.5 * s, -0.16 * s), dirt)
		sphere(torso, "Moss", 0.08 * s, Vector3(-0.15 * s, 0.6 * s, 0.1 * s), toon(Color(0.3, 0.55, 0.25)))
		var stars := Node3D.new()
		stars.name = "Stars"
		stars.position = Vector3(0, 2.05 * s, 0)
		stars.visible = false
		root.add_child(stars)
		var star_m := mat(Color(1, 0.9, 0.2), 0.3, 1.5)
		for k in 3:
			var a := k * TAU / 3.0
			var st := box(stars, "Star%d" % k, Vector3(0.16, 0.16, 0.05), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), star_m)
			st.rotation.z = PI / 4
	if kind == 2:
		var head := torso.get_node("Neck/Head") as Node3D
		var glob := sphere(head, "Glob", 0.07 * s, Vector3(0, -0.09 * s, -0.22 * s), mat(Color(0.6, 0.85, 0.4), 0.1, 0.4))
		glob.visible = false
	skin_humanoid(root)
	return root

## Grabscher (Kueche, Kriech-Zombie): Imbiss-Koch-Zombie auf dem Bauch, Arme mit Krallen nach vorn,
## Beine schleifen hinterher. Pose kommt komplett aus animate_grabscher() (kein animate_humanoid).
static func grabscher() -> Node3D:
	var o := {"skin": Color(0.52, 0.66, 0.42), "shirt": Color(0.9, 0.88, 0.8), "pants": Color(0.24, 0.23, 0.28), "hair": Color(0.14, 0.11, 0.09),
		"hair_style": 0, "hat": 3, "zombie": true, "stiff": true, "short_sleeve": true}
	var root := humanoid(o)
	root.name = "GrabscherModel"
	root.set_meta("arms_fixed", true)
	var rig := root.get_node("Rig") as Node3D
	rig.position.z = 0.3   # Koerper liegt laenglich: Mitte zwischen Kopf und Fuessen
	var torso := rig.get_node("Hips/Torso") as Node3D
	var dirt := toon(Color(0.33, 0.24, 0.16))
	box(torso, "Apron", Vector3(0.34, 0.44, 0.03), Vector3(0, 0.22, -0.17), toon(Color(0.96, 0.95, 0.92)))
	sphere(torso, "Dirt1", 0.06, Vector3(0.09, 0.14, -0.19), dirt)
	sphere(torso, "Dirt2", 0.05, Vector3(-0.1, 0.46, -0.16), dirt)
	sphere(torso, "Dirt3", 0.07, Vector3(0.0, 0.3, 0.15), dirt, Vector3(1.4, 1, 0.6))
	var nail := toon(Color(0.85, 0.82, 0.6))
	for side: String in ["ArmL", "ArmR"]:
		var arm := torso.get_node(side) as Node3D
		for k in 3:
			var c := box(arm, "Claw%d" % k, Vector3(0.022, 0.09, 0.022), Vector3((k - 1) * 0.035, -0.67, -0.03), nail)
			c.rotation.x = -0.35
	animate_grabscher(root, 0, 0.0, 0.0)
	skin_humanoid(root)
	return root

## state 0 kriechen | 1 eingraben (k 0..1) | 2 unten | 3 auftauchen (k) | 4 festhalten (k); t = Fx-Zeit
static func animate_grabscher(model: Node3D, state: int, k: float, t: float) -> void:
	if model == null:
		return
	var hips := model.get_node_or_null("Rig/Hips") as Node3D
	if hips == null:
		return
	var torso := hips.get_node_or_null("Torso") as Node3D
	var ll := hips.get_node_or_null("LegL") as Node3D
	var lr := hips.get_node_or_null("LegR") as Node3D
	if torso == null or ll == null or lr == null:
		return
	var head := torso.get_node_or_null("Neck/Head") as Node3D
	var al := torso.get_node_or_null("ArmL") as Node3D
	var ar := torso.get_node_or_null("ArmR") as Node3D
	var ph := float(model.get_instance_id() % 13)
	var c := t * 5.0 + ph
	var hip_y := 0.28
	var pitch := -1.35
	var roll := 0.0
	var head_x := 1.05
	var a_l := 2.5
	var a_r := 2.5
	var leg := -1.3
	var mouth := 1.0
	match state:
		0:
			pitch += sin(c * 2.0) * 0.05
			roll = sin(c) * 0.12
			a_l = 2.5 + sin(c) * 0.55
			a_r = 2.5 - sin(c) * 0.55
			hip_y += absf(sin(c)) * 0.03
			head_x += sin(t * 2.3 + ph) * 0.12
			leg += sin(c) * 0.08
		1, 2:
			var d := t * 16.0 + ph
			pitch = -1.5
			head_x = 0.5
			a_l = 2.0 + sin(d) * 0.6
			a_r = 2.0 - sin(d) * 0.6
			roll = sin(d * 0.5) * 0.2
		3:
			# Rausbrechen: aufbaeumen (Arme hoch), dann wieder auf den Bauch
			var up := 1.0 - smoothstep(0.35, 1.0, k)
			pitch = lerpf(-1.35, -0.25, up)
			hip_y = lerpf(0.28, 0.5, up)
			head_x = lerpf(1.05, 0.2, up)
			a_l = lerpf(2.5, 2.75, up) + sin(t * 30.0) * 0.1 * up
			a_r = lerpf(2.5, 2.75, up) - sin(t * 30.0) * 0.1 * up
			leg = lerpf(-1.3, -0.6, up)
			mouth = 1.0 + 4.0 * up
		4:
			var sh := sin(t * 30.0) * 0.08
			pitch = -0.9
			hip_y = 0.34
			head_x = 0.65 + sh
			a_l = 2.4 + sh
			a_r = 2.4 - sh
			leg = -1.15
			mouth = 3.0 + sin(t * 18.0) * 1.5
	hips.position.y = hip_y
	torso.rotation = Vector3(pitch, 0.0, roll)
	if head:
		head.rotation = Vector3(head_x, sin(t * 1.7 + ph) * 0.2, sin(t * 1.3 + ph) * 0.15)
		var m := head.get_node_or_null("Mouth") as Node3D
		if m:
			m.scale = Vector3(1.0, mouth, 1.0)
	if al:
		al.rotation = Vector3(a_l, 0.0, -0.18)
	if ar:
		ar.rotation = Vector3(a_r, 0.0, 0.18)
	var kick := sin(c + 1.0) * 0.06 if state == 0 else 0.0
	ll.rotation = Vector3(leg + kick, 0.0, -0.08)
	lr.rotation = Vector3(leg - kick, 0.0, 0.08)

## Boss "Der untote Doenermann": riesiger Zombie-Imbisswirt mit Doenerspiess.
static func doener_boss(radius := 3.0) -> Node3D:
	var s := radius * 0.72
	var root := humanoid({"skin": Color(0.5, 0.68, 0.42), "shirt": Color(0.93, 0.93, 0.9), "pants": Color(0.2, 0.2, 0.24),
		"hair": Color(0.1, 0.08, 0.06), "hair_style": 3, "hat": 3, "zombie": true, "fat": 1.0, "beard": true, "s": s, "short_sleeve": true})
	root.name = "DoenerBossModel"
	var torso := root.get_node("Rig/Hips/Torso") as Node3D
	torso.rotation.x = -0.18
	# Schuerze mit Sossenflecken
	var apron := box(torso, "Apron", Vector3(0.5, 0.55, 0.04) * s, Vector3(0, 0.22 * s, -0.36 * s), toon(Color(0.98, 0.98, 0.96)))
	apron.rotation.x = 0.12
	for k in 4:
		sphere(torso, "Sauce%d" % k, 0.04 * s, Vector3((k - 1.5) * 0.09 * s, (0.1 + 0.07 * (k % 2)) * s, -0.39 * s), detail(Color(0.75, 0.08, 0.05) if k % 2 == 0 else Color(0.95, 0.95, 0.85), 0.7))
	# Doenerspiess in der rechten Hand
	var el := torso.get_node("ArmR/Elbow") as Node3D
	var spit := Node3D.new()
	spit.name = "Spit"
	spit.position = Vector3(0, -0.3 * s, 0)
	el.add_child(spit)
	var steel := mat(Color(0.7, 0.7, 0.75), 0.25)
	steel.metallic = 0.8
	var rod := cyl(spit, "Rod", 0.02 * s, 0.02 * s, 1.0 * s, Vector3(0, -0.1 * s, -0.2 * s), steel)
	rod.rotation.x = PI / 2 - 0.3
	var meat := cyl(spit, "Meat", 0.14 * s, 0.2 * s, 0.5 * s, Vector3(0, -0.22 * s, -0.48 * s), toon(Color(0.62, 0.32, 0.15)))
	meat.rotation.x = PI / 2 - 0.3
	# Rage-Glut (wird in animate_doener_boss eingefaerbt)
	var glow := OmniLight3D.new()
	glow.name = "RageLight"
	glow.position = Vector3(0, 1.9 * s, -0.4 * s)
	glow.light_color = Color(1.0, 0.85, 0.3)
	glow.omni_range = radius * 1.4
	glow.light_energy = 0.0
	glow.shadow_enabled = false
	root.add_child(glow)
	var ar := torso.get_node("ArmR") as Node3D
	ar.rotation.x = 0.9
	# Details: Doenermesser links, grimmige Brauen, Schuerzen-Logo, Goldkettchen
	var ell := torso.get_node("ArmL/Elbow") as Node3D
	var knife := Node3D.new()
	knife.name = "Knife"
	knife.position = Vector3(0, -0.3 * s, 0)
	ell.add_child(knife)
	var blade := mat(Color(0.82, 0.84, 0.88), 0.2)
	blade.metallic = 0.85
	# Klinge verlaengert den Unterarm (Arm ist nach vorn gehoben -> Messer zeigt nach vorn)
	box(knife, "Handle", Vector3(0.05, 0.16, 0.06) * s, Vector3(0, -0.04 * s, 0), toon(Color(0.2, 0.12, 0.08)))
	box(knife, "Blade", Vector3(0.025, 0.5, 0.1) * s, Vector3(0, -0.36 * s, -0.02 * s), blade)
	var head := torso.get_node("Neck/Head") as Node3D
	var brow_m := toon(Color(0.1, 0.08, 0.06))
	for side: float in [-1.0, 1.0]:
		var br := box(head, "BossBrow%d" % int(side), Vector3(0.1, 0.025, 0.03) * s, Vector3(side * 0.075 * s, 0.1 * s, -0.17 * s), brow_m)
		br.rotation.z = -side * 0.45
	# Logo auf der Bauchwoelbung (Schuerze liegt verdeckt im dicken Bauch)
	var logo := cyl(torso, "Logo", 0.1 * s, 0.1 * s, 0.02 * s, Vector3(0, 0.3 * s, -0.56 * s), toon(Color(0.85, 0.15, 0.1)))
	logo.rotation.x = PI / 2 - 0.25
	var logo_i := cyl(torso, "LogoIn", 0.055 * s, 0.055 * s, 0.022 * s, Vector3(0, 0.302 * s, -0.567 * s), toon(Color(1.0, 0.85, 0.3)))
	logo_i.rotation.x = PI / 2 - 0.25
	var gold := mat(Color(1.0, 0.78, 0.25), 0.25, 0.3)
	gold.metallic = 0.7
	for k in 7:
		var a := lerpf(-1.1, 1.1, k / 6.0)
		sphere(torso, "Chain%d" % k, 0.025 * s, Vector3(sin(a) * 0.16 * s, (0.6 - cos(a) * 0.08) * s, -cos(a) * 0.17 * s - 0.05 * s), gold)
	# Perf: ein geskinntes Mesh statt ~20 Einzelteile (Boss ist gross und in allen 4 Ansichten sichtbar)
	skin_humanoid(root)
	return root

## Geist: Bettlaken mit Faltenrock, hohlen gluehenden Augen und "O"-Mund (Kind Nose = Mund, waechst beim Laden).
static func spook(c: Color = Color(0.9, 0.95, 1.0)) -> Node3D:
	var root := Node3D.new()
	root.name = "GhostModel"
	_shadow(root, 0.5)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.9
	root.add_child(body)
	var m := mat(Color(c, 0.82), 0.9, 0.35)
	m.emission = c.lerp(Color(0.5, 0.7, 1.0), 0.5)
	m.rim_enabled = true
	m.rim = 0.8
	sphere(body, "Head", 0.42, Vector3(0, 0.12, 0), m, Vector3(1.0, 1.1, 1.0))
	cyl(body, "Sheet", 0.42, 0.58, 0.75, Vector3(0, -0.35, 0), m)
	for i in 9:
		var a := i * TAU / 9.0
		var fl := cyl(body, "Tail%d" % i, 0.13, 0.02, 0.32, Vector3(cos(a) * 0.48, -0.86, sin(a) * 0.48), m)
		fl.rotation = Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4)
	for side: float in [-1.0, 1.0]:
		var arm := cap(body, "Sleeve%d" % int(side), 0.1, 0.5, Vector3(side * 0.46, -0.05, -0.12), m)
		arm.rotation = Vector3(-1.0, 0, side * 0.6)
	var hole := mat(Color(0.05, 0.02, 0.1), 0.9)
	var glow := mat(Color(0.4, 1.0, 0.9), 0.2, 3.0)
	for side: float in [-1.0, 1.0]:
		var e := sphere(body, "Eye%d" % int(side), 0.09, Vector3(side * 0.15, 0.2, -0.37), hole, Vector3(1, 1.3, 0.5))
		sphere(e, "EyeBulbG", 0.04, Vector3(0, 0, -0.04), glow)
	sphere(body, "Nose", 0.08, Vector3(0, -0.04, -0.4), hole, Vector3(1, 1.4, 0.5))
	merge_tree(root)
	return root

## Gehen/Schlurfen aus Positionsaenderung (kein Delta noetig). Fuer alle humanoid()-Modelle.
static func animate_humanoid(model: Node3D, t: float, hold_arms := false) -> void:
	if model == null or not model.is_inside_tree():
		return
	var rig := model.get_node_or_null("Rig") as Node3D
	if rig == null:
		return
	var gp := model.global_position
	var lp: Vector3 = model.get_meta("lp", gp)
	var lt: float = model.get_meta("lt", t - 0.016)
	var dist := Vector2(gp.x - lp.x, gp.z - lp.z).length()
	var dt := maxf(t - lt, 0.001)
	model.set_meta("lp", gp)
	model.set_meta("lt", t)
	if dist > 2.0:
		dist = 0.0   # Teleport/Respawn
	var spd := dist / dt
	var amp: float = lerpf(float(model.get_meta("amp", 0.0)), clampf(spd / 6.0, 0.0, 1.0), 0.2)
	model.set_meta("amp", amp)
	var zombie: bool = model.get_meta("zombie", false)
	var stride := 2.6 if zombie else 3.4
	var ph: float = float(model.get_meta("ph", 0.0)) + dist * stride
	model.set_meta("ph", ph)
	var hips := rig.get_node_or_null("Hips") as Node3D
	if hips == null:
		return
	var hip_y: float = model.get_meta("hip_y", 0.92)
	var sw := sin(ph)
	hips.position.y = hip_y + absf(cos(ph)) * 0.06 * amp * hip_y + sin(t * 2.0) * 0.008
	hips.rotation.y = sw * 0.12 * amp
	var ll := hips.get_node_or_null("LegL") as Node3D
	var lr := hips.get_node_or_null("LegR") as Node3D
	var lamp := 0.75 if not zombie else 0.5
	if ll:
		ll.rotation.x = sw * lamp * amp
		var kl := ll.get_node_or_null("Knee") as Node3D
		if kl: kl.rotation.x = -maxf(0.0, -cos(ph)) * 0.9 * amp
	if lr:
		lr.rotation.x = -sw * lamp * amp * (0.6 if zombie else 1.0)
		var kr := lr.get_node_or_null("Knee") as Node3D
		if kr: kr.rotation.x = -maxf(0.0, cos(ph)) * 0.9 * amp
	var torso := hips.get_node_or_null("Torso") as Node3D
	if torso == null:
		return
	var head := torso.get_node_or_null("Neck/Head") as Node3D
	if zombie:
		torso.rotation.z = sin(ph * 0.5) * 0.12 * amp + sin(t * 1.1) * 0.04
		if head:
			head.rotation.z = sin(t * 1.3 + float(model.get_instance_id() % 7)) * 0.3
			head.rotation.x = 0.15 + sin(t * 2.1) * 0.08
		for side in ["ArmL", "ArmR"]:
			var a := torso.get_node_or_null(side) as Node3D
			if a and not model.get_meta("arms_fixed", false):
				var k := 1.0 if side == "ArmL" else -1.0
				a.rotation.x = 1.35 + sin(t * 3.0 + k) * 0.12 + sw * 0.1 * k * amp
				a.rotation.z = k * -0.08
				var ez := a.get_node_or_null("Elbow") as Node3D
				if ez: ez.rotation.x = 0.15 + sin(t * 2.4 + k) * 0.1
	else:
		torso.rotation.z = -sw * 0.04 * amp
		if not hold_arms and not model.get_meta("arms_fixed", false):
			for side in ["ArmL", "ArmR"]:
				var a := torso.get_node_or_null(side) as Node3D
				if a:
					var k := 1.0 if side == "ArmL" else -1.0
					a.rotation.x = -sw * 0.6 * amp * k
					var ew := a.get_node_or_null("Elbow") as Node3D
					if ew: ew.rotation.x = 0.25 + 0.3 * amp

## Spieler-Animation fuer friend(): Gehen + Hicks-Ruck (Kopf/Flinte reissen hoch) + Hitze (rotes Gesicht).
static func animate_friend(model: Node3D, base: Color, heat: float, squash: float, alive: bool, t: float) -> void:
	var h := heat / 100.0 if heat > 1.0 else heat
	animate_humanoid(model, t, true)
	var torso := model.get_node_or_null("Rig/Hips/Torso") as Node3D
	if torso:
		torso.rotation.x = squash * 0.3
		var head := torso.get_node_or_null("Neck/Head") as Node3D
		if head:
			head.rotation.x = squash * 0.55 + sin(t * 1.7) * 0.03
			head.position.y = 0.2 + squash * 0.05
			var face := head.get_node_or_null("Face") as MeshInstance3D
			if face and face.material_override is StandardMaterial3D:
				var fm := face.material_override as StandardMaterial3D
				if not fm.has_meta("skin"):
					fm.set_meta("skin", fm.albedo_color)
				var c: Color = (fm.get_meta("skin") as Color).lerp(Color(1, 0.18, 0.08), clampf(h, 0.0, 1.0) * 0.75)
				if h > 0.8:
					c = c.lerp(Color.WHITE, (sin(t * 30.0) * 0.5 + 0.5) * (h - 0.8) * 2.0)
				if not alive:
					c = Color(0.55, 0.55, 0.55)
				fm.albedo_color = c
				fm.emission_enabled = h > 0.5
				fm.emission = Color(1, 0.3, 0.05)
				fm.emission_energy_multiplier = maxf(h - 0.5, 0.0) * 2.5
			var mouth := head.get_node_or_null("Mouth") as Node3D
			if mouth:
				mouth.scale = Vector3(1.0 - squash * 0.3, 1.0 + squash * 4.0, 1.0)
		var gun := torso.get_node_or_null("Gun") as Node3D
		if gun:
			gun.rotation.x = squash * 0.7
			gun.position.z = -0.28 + squash * 0.12
	var shirt := model.get_node_or_null("Rig/Hips/Torso/Shirt") as MeshInstance3D
	if shirt and shirt.material_override is StandardMaterial3D:
		(shirt.material_override as StandardMaterial3D).albedo_color = base if alive else base.darkened(0.6)
	var flame := model.get_node_or_null("Flame") as CPUParticles3D
	if flame == null and h > 0.6 and not _HL:
		flame = _flame()
		flame.position = Vector3(0, 2.0, 0)
		model.add_child(flame)
	if flame:
		flame.emitting = alive and h > 0.6
	var steam := model.get_node_or_null("Steam") as CPUParticles3D
	if steam == null and h > 0.3 and not _HL:
		steam = _heat_steam()
		steam.position = Vector3(0, 1.98, 0.04)   # Scheitel statt Ohren: Dampf steigt hinter/ueber dem Gesicht
		steam.emission_points = PackedVector3Array([Vector3(-0.12, 0, 0.04), Vector3(0.12, 0, 0.04)])
		model.add_child(steam)
	if steam:
		steam.emitting = alive and h > 0.3

## Zombie-Animation + Extra-Pose: act 0..1 (Kotzen/Spucken: Kopf vor, Bauch blaeht)
static func animate_zombie(model: Node3D, act: float, t: float) -> void:
	animate_humanoid(model, t)
	var torso := model.get_node_or_null("Rig/Hips/Torso") as Node3D
	if torso == null:
		return
	var base_lean := -0.28
	torso.rotation.x = base_lean - act * 0.35
	var head := torso.get_node_or_null("Neck/Head") as Node3D
	if head and act > 0.01:
		head.rotation.x = -act * 0.5
		var mouth := head.get_node_or_null("Mouth") as Node3D
		if mouth:
			mouth.scale = Vector3(1.0, 1.0 + act * 5.0, 1.0)
	var belly := torso.get_node_or_null("Belly") as Node3D
	if belly:
		belly.scale = Vector3.ONE * (1.0 + act * 0.25 + sin(t * 3.0) * 0.02)

## Spuck-Zombie: back 0..1 Kopf in den Nacken (Zielen), Glob sichtbar
static func animate_spitter(model: Node3D, back: float, t: float) -> void:
	animate_humanoid(model, t)
	var head := model.get_node_or_null("Rig/Hips/Torso/Neck/Head") as Node3D
	if head:
		head.rotation.x = lerpf(head.rotation.x, back * 0.7, 0.3)
		var glob := head.get_node_or_null("Glob") as Node3D
		if glob:
			glob.visible = back > 0.3
			glob.scale = Vector3.ONE * (0.8 + sin(t * 25.0) * 0.2)
		var mouth := head.get_node_or_null("Mouth") as Node3D
		if mouth:
			mouth.scale = Vector3(1.0, 1.0 + maxf(back, 0.0) * 4.0, 1.0)

## Boss: rage 0..1 -> Augen-/Lichtglut, Atmen, Spiess schwingen
static func animate_doener_boss(model: Node3D, rage: float, t: float) -> void:
	animate_humanoid(model, t)
	var torso := model.get_node_or_null("Rig/Hips/Torso") as Node3D
	if torso:
		var br := 1.0 + sin(t * (2.0 + rage * 5.0)) * (0.03 + rage * 0.04)
		torso.scale = Vector3(br, 1.0 / br, br)
		var ar := torso.get_node_or_null("ArmR") as Node3D
		if ar:
			ar.rotation.x = 0.9 + sin(t * (1.5 + rage * 4.0)) * (0.25 + rage * 0.4)
		var al := torso.get_node_or_null("ArmL") as Node3D
		if al:
			al.rotation.x = 1.4 + sin(t * 2.0) * 0.15
	var l := model.get_node_or_null("RageLight") as OmniLight3D
	if l:
		l.light_energy = rage * (1.5 + sin(t * 3.0) * 0.25)   # langsamer Puls statt ~2 Hz Lichtflackern
		l.light_color = Color(1.0, 0.85, 0.3).lerp(Color(1, 0.15, 0.05), rage)

## Scharf-Doener (Pickup, heilt): Fladenbrot-Tasche mit Fleisch, Salat, Zwiebeln, Chili-Sosse.
static func doener() -> Node3D:
	var root := Node3D.new()
	root.name = "DoenerModel"
	_shadow(root, 0.35)
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 0.55
	spin.rotation.z = 0.35
	root.add_child(spin)
	var bread := toon(Color(0.93, 0.75, 0.45))
	sphere(spin, "BreadL", 0.3, Vector3(-0.1, 0, 0), bread, Vector3(0.35, 1.0, 1.0))
	sphere(spin, "BreadR", 0.3, Vector3(0.1, 0, 0), bread, Vector3(0.35, 1.0, 1.0))
	sphere(spin, "Meat", 0.22, Vector3(0, 0.12, 0), toon(Color(0.6, 0.3, 0.14)), Vector3(0.6, 0.8, 1.1))
	for k in 5:
		var a := k * TAU / 5.0
		sphere(spin, "Salad%d" % k, 0.07, Vector3(sin(a) * 0.08, 0.24, cos(a) * 0.17), toon(Color(0.35, 0.8, 0.25)))
	sphere(spin, "Onion", 0.06, Vector3(0.04, 0.27, -0.05), toon(Color(0.85, 0.55, 0.85)))
	sphere(spin, "Tomato", 0.06, Vector3(-0.05, 0.26, 0.1), toon(Color(0.95, 0.2, 0.15)))
	sphere(spin, "Sauce", 0.1, Vector3(0, 0.3, 0.02), mat(Color(0.95, 0.15, 0.05), 0.4, 0.8), Vector3(0.9, 0.3, 1.4))
	return root

## Doenermann P2/P3: rotierende Spiess-Arme (len Meter, 2-3 Arme, Luecken zum Durchlaufen).
## Ursprung = Boss-xz, Arme entlang lokal -Z. Telegraph (live=false): pulsierend, durchscheinend.
static func doener_spiess(len: float, arms: int) -> Node3D:
	var root := Node3D.new()
	root.name = "DoenerSpiess"
	var n := maxi(int(arms), 1)
	root.set_meta("spiess_n", n)
	var inner := 2.0
	var span := maxf(len - inner, 1.5)
	for i in n:
		var arm := Node3D.new()
		arm.name = "Arm%d" % i
		arm.rotation.y = TAU * float(i) / float(n)
		root.add_child(arm)
		# Metallstange (Cylinder ist +Y, nach -Z klappen)
		var rod := cyl(arm, "Rod", 0.07, 0.07, span, Vector3(0, 0.85, -(inner + span * 0.5)), mat(Color(0.75, 0.78, 0.82), 0.25, 0.3))
		rod.rotation.x = PI / 2.0
		if rod.material_override:
			(rod.material_override as BaseMaterial3D).metallic = 0.8
		# Fleischscheiben entlang der Stange
		var slices := maxi(5, int(span / 0.7))
		for s in slices:
			var u := (float(s) + 0.5) / float(slices)
			var z := -(inner + span * u)
			var meat_col := Color(0.72, 0.28, 0.12).lerp(Color(0.45, 0.18, 0.08), u)
			var mk := mat(meat_col, 0.55, 0.8)
			var rad := 0.38 + 0.08 * sin(float(s) * 2.3)
			var sl := cyl(arm, "Meat%d" % s, rad, rad * 0.95, 0.42, Vector3(0, 0.85, z), mk)
			sl.rotation.x = PI / 2.0
			sl.rotation.z = float(s) * 0.4
		# Gluehende Kohle / Fett an der Spitze
		var tip := sphere(arm, "Tip", 0.12, Vector3(0, 0.85, -(inner + span)), mat(Color(1.0, 0.45, 0.08), 0.3, 2.5))
		# Warn-/Sizzle-Licht
		if not _HL:
			var ol := OmniLight3D.new()
			ol.name = "SizzleLight"
			ol.light_color = Color(1.0, 0.45, 0.12)
			ol.light_energy = 0.4
			ol.omni_range = 5.0
			ol.position = Vector3(0, 1.1, -(inner + span * 0.55))
			ol.shadow_enabled = false
			arm.add_child(ol)
			var p := CPUParticles3D.new()
			p.name = "Sizzle"
			p.position = Vector3(0, 1.05, -(inner + span * 0.5))
			p.amount = 18
			p.lifetime = 0.7
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(0.2, 0.15, span * 0.4)
			p.direction = Vector3.UP
			p.spread = 40.0
			p.gravity = Vector3(0, 1.0, 0)
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.2
			var sm := SphereMesh.new()
			sm.radius = 0.07
			sm.height = 0.14
			sm.radial_segments = 6
			sm.rings = 3
			var smt := StandardMaterial3D.new()
			smt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smt.vertex_color_use_as_albedo = true
			smt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.material = smt
			p.mesh = sm
			var g := Gradient.new()
			g.set_color(0, Color(1.0, 0.7, 0.2, 0.0))
			g.add_point(0.2, Color(1.0, 0.45, 0.1, 0.7))
			g.set_color(g.get_point_count() - 1, Color(0.3, 0.08, 0.02, 0.0))
			p.color_ramp = g
			p.emitting = false
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arm.add_child(p)
	return root

static func animate_doener_spiess(model: Node3D, k: float, live: bool, t: float) -> void:
	if not is_instance_valid(model):
		return
	var n := int(model.get_meta("spiess_n", model.get_child_count()))
	var pulse := 0.5 + 0.5 * absf(sin(t * (7.0 + 10.0 * k)))
	for i in n:
		var arm = model.get_node_or_null("Arm%d" % i)
		if not is_instance_valid(arm):
			continue
		# leichtes Wackeln wenn live
		arm.position.y = (0.04 * sin(t * 18.0 + float(i)) if live else 0.0)
		for ch in arm.get_children():
			if not is_instance_valid(ch):
				continue
			if ch is MeshInstance3D and ch.material_override is BaseMaterial3D:
				var m := ch.material_override as BaseMaterial3D
				if live:
					if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
						m.albedo_color.a = 1.0
					if String(ch.name).begins_with("Meat") or String(ch.name) == "Tip":
						m.emission_enabled = true
						m.emission_energy_multiplier = 1.6 + 0.8 * pulse
				else:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color.a = 0.18 + 0.4 * pulse
					if m.emission_enabled:
						m.emission_energy_multiplier = 0.5 + 1.4 * pulse
			if ch is OmniLight3D:
				ch.light_energy = (2.6 + 1.2 * pulse) if live else (0.6 + 1.8 * pulse)
				ch.light_color = Color(1.0, 0.4, 0.08) if live else Color(1.0, 0.75, 0.2)
			if ch is CPUParticles3D:
				ch.emitting = live

## Plattform-/Rampen-Look (Core setzt Collision). Origin = Bodenmitte (Plattform) bzw. steile Kante x=0, faellt nach +X (Rampe).
static func _plat_cols(theme: String) -> Dictionary:
	var t := theme
	if t == "cantine" or t == "":
		t = "kueche"
	if t == "nachtmarkt":
		return {"body": Color(0.38, 0.22, 0.13), "top": Color(0.52, 0.34, 0.18), "edge": Color(1.0, 0.72, 0.22), "band": Color(0.22, 0.12, 0.08), "ice": 0.0}
	if t == "eisdiele":
		return {"body": Color(0.68, 0.82, 0.9), "top": Color(0.86, 0.93, 0.98), "edge": Color(0.95, 0.55, 0.72), "band": Color(0.5, 0.7, 0.82), "ice": 1.0}
	return {"body": Color(0.52, 0.4, 0.3), "top": Color(0.66, 0.6, 0.5), "edge": Color(0.95, 0.55, 0.3), "band": Color(0.32, 0.22, 0.16), "ice": 0.0}

## Lauf-/Deckfarbe aller Ebenen: leicht abgedunkelt; Eis kraeftig blau (helles Deck verschwand im Frost-Boden)
static func _deck_col(col: Dictionary) -> Color:
	if float(col["ice"]) > 0.5:
		return (col["top"] as Color).lerp(Color(0.26, 0.42, 0.62), 0.85)
	return (col["top"] as Color).darkened(0.08)

## Deck-Material mit Arena-Muster (shaders/deck.gdshader), pro Theme gecacht
static var _deck_mats := {}
static func deck_mat(col: Dictionary, theme: String) -> Material:
	var style := 1 if theme == "nachtmarkt" else (2 if theme == "eisdiele" else 0)
	var c := _deck_col(col)
	var key := "%d|%s" % [style, c.to_html()]
	if not _deck_mats.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/deck.gdshader")
		sm.set_shader_parameter("col", c)
		sm.set_shader_parameter("style", style)
		_deck_mats[key] = sm
	return _deck_mats[key]

static func platform(size: Vector3, theme: String = "kueche") -> Node3D:
	var root := Node3D.new()
	root.name = "PlatformLook"
	var col: Dictionary = _plat_cols(theme)
	var h := size.y
	var body_c: Color = (col["body"] as Color).darkened(0.22)
	var body_m: Material = toon(body_c)
	if float(col["ice"]) > 0.5:
		var icy := mat(body_c, 0.25, 0.15)
		icy.metallic = 0.15
		body_m = icy
	# Body ends below the deck so it does not z-fight the Top slab (walk surface ~ y=h).
	var bh := maxf(h - 0.07, 0.08)
	box(root, "Body", Vector3(size.x, bh, size.z), Vector3(0, 0.02 + bh * 0.5, 0), body_m)
	# Darker sides: height reads from the high camera
	var side_m: Material = toon(body_c.darkened(0.42 if float(col["ice"]) < 0.5 else 0.6))
	var st := 0.06
	var sh := maxf(bh - 0.04, 0.06)
	box(root, "SideN", Vector3(size.x + 0.02, sh, st), Vector3(0, 0.02 + sh * 0.5, size.z * 0.5 + st * 0.4), side_m)
	box(root, "SideS", Vector3(size.x + 0.02, sh, st), Vector3(0, 0.02 + sh * 0.5, -size.z * 0.5 - st * 0.4), side_m)
	box(root, "SideE", Vector3(st, sh, size.z + 0.02), Vector3(size.x * 0.5 + st * 0.4, 0.02 + sh * 0.5, 0), side_m)
	box(root, "SideW", Vector3(st, sh, size.z + 0.02), Vector3(-size.x * 0.5 - st * 0.4, 0.02 + sh * 0.5, 0), side_m)
	# Ebenen-Lesbarkeit: dunkler AO-Fuss an der Bodenkante (gleiche Toon-Klasse -> verschmilzt, 0 Draw-Calls)
	box(root, "AoFoot", Vector3(size.x + 0.14, 0.16, size.z + 0.14), Vector3(0, 0.08, 0), toon(body_c.darkened(0.62)))
	# Deck: bottom ~h-0.05, top ~h+0.01 (flush with collision, no overlap with Body)
	# Deck leicht abgedunkelt (Eis: ohne Emission), damit helle Figuren/Hit-FX darauf abheben
	var deck_c: Color = _deck_col(col)
	var top_m: Material = deck_mat(col, theme) if not _HL else toon(deck_c)
	box(root, "Top", Vector3(size.x + 0.12, 0.06, size.z + 0.12), Vector3(0, h - 0.02, 0), top_m)
	# Innen-AO-Band entlang der Deckkante: Kante liest sich als Stufe (Fake-Occlusion, merged)
	var ao_m: Material = toon(deck_c.darkened(0.3))
	var ab := 0.26
	var ay := h + 0.016
	box(root, "AoN", Vector3(size.x - 0.04, 0.012, ab), Vector3(0, ay, size.z * 0.5 - 0.03 - ab * 0.5), ao_m)
	box(root, "AoS", Vector3(size.x - 0.04, 0.012, ab), Vector3(0, ay, -size.z * 0.5 + 0.03 + ab * 0.5), ao_m)
	box(root, "AoE", Vector3(ab, 0.012, size.z - 0.04 - ab * 2.0), Vector3(size.x * 0.5 - 0.03 - ab * 0.5, ay, 0), ao_m)
	box(root, "AoW", Vector3(ab, 0.012, size.z - 0.04 - ab * 2.0), Vector3(-size.x * 0.5 + 0.03 + ab * 0.5, ay, 0), ao_m)
	box(root, "Lip", Vector3(size.x + 0.08, 0.04, size.z + 0.08), Vector3(0, h - 0.07, 0), toon(col["band"]))
	var em := mat(col["edge"], 0.3, 1.35)
	var ew := 0.12
	box(root, "EdgeN", Vector3(size.x + 0.16, 0.08, ew), Vector3(0, h + 0.03, size.z * 0.5 + 0.03), em)
	box(root, "EdgeS", Vector3(size.x + 0.16, 0.08, ew), Vector3(0, h + 0.03, -size.z * 0.5 - 0.03), em)
	box(root, "EdgeE", Vector3(ew, 0.08, size.z + 0.16), Vector3(size.x * 0.5 + 0.03, h + 0.03, 0), em)
	box(root, "EdgeW", Vector3(ew, 0.08, size.z + 0.16), Vector3(-size.x * 0.5 - 0.03, h + 0.03, 0), em)
	box(root, "Band", Vector3(size.x + 0.05, 0.1, size.z + 0.05), Vector3(0, maxf(h * 0.38, 0.12), 0), toon(col["band"]))
	var bm := toon(col["band"])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			box(root, "Foot", Vector3(0.28, 0.14, 0.28), Vector3(sx * (size.x * 0.5 - 0.18), 0.07, sz * (size.z * 0.5 - 0.18)), bm)
	_drop_shadow(root, Vector2(size.x + 1.6, size.z + 1.6), Vector3(0, 0.02, 0), 0.5)
	outline(root, OL_PROP, INK, false, true)
	return root

static func ramp(size: Vector3, theme: String = "kueche") -> Node3D:
	var root := Node3D.new()
	root.name = "RampLook"
	var col: Dictionary = _plat_cols(theme)
	var run := size.x
	var h := size.y
	var w := size.z
	var mi := MeshInstance3D.new()
	mi.name = "Wedge"
	if not _HL:
		mi.mesh = _wedge_mesh(run, h, w)
	mi.material_override = toon((col["body"] as Color).darkened(0.18))
	root.add_child(mi)
	var hyp := sqrt(run * run + h * h)
	var ang := -atan2(h, run)
	var nrm := Vector3(h, run, 0).normalized()
	# Walk surface slightly above the wedge so the path reads and does not z-fight
	var walk := box(root, "Walk", Vector3(hyp, 0.04, w * 0.92), Vector3(run * 0.5, h * 0.5, 0) + nrm * 0.035, deck_mat(col, theme) if not _HL else toon(_deck_col(col)))
	walk.rotation.z = ang
	var tm := toon((col["band"] as Color).lightened(0.08))
	var steps := maxi(3, int(round(hyp / 0.55)))
	for i in steps:
		var u := (float(i) + 0.5) / float(steps)
		var p := Vector3(run * u, h * (1.0 - u), 0) + nrm * 0.05
		var td := box(root, "Tread%d" % i, Vector3(0.08, 0.03, w * 0.88), p, tm)
		td.rotation.z = ang
	# Chevrons point uphill (toward x=0, the platform edge)
	var em := mat(col["edge"], 0.3, 1.1)
	var nche := maxi(2, int(round(hyp / 1.4)))
	for i in nche:
		var u := 0.2 + 0.6 * (float(i) + 0.5) / float(nche)
		var p := Vector3(run * u, h * (1.0 - u), 0) + nrm * 0.07
		var a1 := box(root, "ChL%d" % i, Vector3(0.38, 0.04, 0.1), p + Vector3(0, 0, 0.18), em)
		a1.rotation = Vector3(0, 0.55, ang)
		var a2 := box(root, "ChR%d" % i, Vector3(0.38, 0.04, 0.1), p + Vector3(0, 0, -0.18), em)
		a2.rotation = Vector3(0, -0.55, ang)
	var strip := box(root, "Rail", Vector3(hyp, 0.06, 0.08), Vector3(run * 0.5, h * 0.5, 0) + nrm * 0.04 + Vector3(0, 0, w * 0.5 + 0.02), em)
	strip.rotation.z = ang
	var strip2 := box(root, "Rail2", Vector3(hyp, 0.06, 0.08), Vector3(run * 0.5, h * 0.5, 0) + nrm * 0.04 + Vector3(0, 0, -w * 0.5 - 0.02), em)
	strip2.rotation.z = ang
	_drop_shadow(root, Vector2(run + 0.8, w + 1.0), Vector3(run * 0.5, 0.02, 0), 0.32)
	outline(root, OL_PROP, INK, false, true)
	return root

## Zusatz-Deko nur 1-2P: Fx._perf_tick blendet Gruppe "fx_lite_off" ab 3 Views aus (Draw-Call-Budget 4P).
static func _lite_off(n) -> void:
	if n is Node:
		(n as Node).add_to_group("fx_lite_off")

static func _drop_shadow(parent: Node3D, size: Vector2, pos: Vector3, a: float) -> void:
	var shad := MeshInstance3D.new()
	shad.name = "DropShadow"
	var qm := QuadMesh.new()
	qm.size = size
	qm.orientation = PlaneMesh.FACE_Y
	if not _HL:
		shad.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color.WHITE
	sm.disable_receive_shadows = true
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.98, 0.5)
	tex.width = 128
	tex.height = 128
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, a))
	grad.add_point(0.55, Color(0, 0, 0, a * 0.65))
	grad.set_color(grad.get_point_count() - 1, Color(0, 0, 0, 0))
	tex.gradient = grad
	sm.albedo_texture = tex
	shad.material_override = sm
	shad.position = pos
	shad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shad)

## Keil: steile Seite bei x=0 (Hoehe h), faellt nach +X auf 0 ab, Breite z=width.
static func _wedge_mesh(run: float, h: float, w: float) -> ArrayMesh:
	var vs: Array = []
	var ns: Array = []
	var hw := w * 0.5
	_push_quad(vs, ns, Vector3(0, 0, -hw), Vector3(0, h, -hw), Vector3(0, h, hw), Vector3(0, 0, hw), Vector3(-1, 0, 0))
	_push_quad(vs, ns, Vector3(0, 0, hw), Vector3(run, 0, hw), Vector3(run, 0, -hw), Vector3(0, 0, -hw), Vector3(0, -1, 0))
	var sn := Vector3(h, run, 0).normalized()
	_push_quad(vs, ns, Vector3(0, h, -hw), Vector3(run, 0, -hw), Vector3(run, 0, hw), Vector3(0, h, hw), sn)
	_push_tri(vs, ns, Vector3(0, 0, -hw), Vector3(run, 0, -hw), Vector3(0, h, -hw), Vector3(0, 0, -1))
	_push_tri(vs, ns, Vector3(0, 0, hw), Vector3(0, h, hw), Vector3(run, 0, hw), Vector3(0, 0, 1))
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in vs.size():
		verts.append(vs[i])
		nrm.append(ns[i])
		idx.append(i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

static func _push_quad(vs: Array, ns: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_push_tri(vs, ns, a, b, c, n)
	_push_tri(vs, ns, a, c, d, n)

static func _push_tri(vs: Array, ns: Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	vs.append(a)
	vs.append(b)
	vs.append(c)
	ns.append(n)
	ns.append(n)
	ns.append(n)

static func stairs_look(run: float, h: float, width: float, theme: String = "kueche") -> Node3D:
	var root := Node3D.new()
	root.name = "StairsLook"
	var col: Dictionary = _plat_cols(theme)
	var steps := maxi(2, int(ceil(h / 0.22)))
	var rise := h / float(steps)
	var step_run := run / float(steps)
	var tm := toon(_deck_col(col))
	var bm := toon(col["body"])
	var em := mat(col["edge"], 0.35, 0.5)
	for i in steps:
		var y := rise * float(i + 1)
		var x := step_run * (float(i) + 0.5)
		box(root, "Step%d" % i, Vector3(step_run, y, width), Vector3(x, y * 0.5, 0), bm)
		box(root, "Tread%d" % i, Vector3(step_run + 0.02, 0.05, width + 0.04), Vector3(x, y + 0.02, 0), tm)
		box(root, "Nose%d" % i, Vector3(0.05, 0.05, width + 0.06), Vector3(x + step_run * 0.5, y + 0.04, 0), em)
	_drop_shadow(root, Vector2(run + 0.9, width + 1.0), Vector3(run * 0.5, 0.02, 0), 0.34)
	_lite_off(root.get_node("DropShadow"))
	outline(root, OL_PROP, INK, false, true)
	return root

static func bridge_look(length: float, h: float, width: float, thick: float, theme: String = "kueche") -> Node3D:
	var root := Node3D.new()
	root.name = "BridgeLook"
	var col: Dictionary = _plat_cols(theme)
	# origin: Bodenmitte, Span in +X, Oberkante bei y=h
	box(root, "Deck", Vector3(length, thick, width), Vector3(0, h - thick * 0.5, 0), toon(_deck_col(col)))
	var em := mat(col["edge"], 0.35, 0.55)
	box(root, "RailL", Vector3(length + 0.05, 0.12, 0.08), Vector3(0, h + 0.22, width * 0.5 - 0.04), em)
	box(root, "RailR", Vector3(length + 0.05, 0.12, 0.08), Vector3(0, h + 0.22, -width * 0.5 + 0.04), em)
	var post := toon(col["band"])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			box(root, "Post", Vector3(0.16, h, 0.16), Vector3(sx * (length * 0.5 - 0.15), h * 0.5, sz * (width * 0.5 - 0.1)), post)
	# Unterseite dunkler (Steg liest sich als schwebende Ebene) + Bodenschatten darunter
	box(root, "DeckUnder", Vector3(length - 0.04, 0.05, width - 0.04), Vector3(0, h - thick - 0.02, 0), toon((col["band"] as Color).darkened(0.35)))
	_drop_shadow(root, Vector2(length + 0.6, width + 1.2), Vector3(0, 0.02, 0), 0.4)
	_lite_off(root.get_node("DropShadow"))
	outline(root, OL_PROP, INK, false, true)
	return root


## Soft floor-shadow helper already defined above (_drop_shadow).

## Sprungpolster: leuchtende Scheibe, Pulse-Ring, Pfeil nach oben. Origin = Bodenmitte.
static func jump_pad(radius: float, theme: String = "kueche") -> Node3D:
	var root := Node3D.new()
	root.name = "JumpPadLook"
	var col: Dictionary = _plat_cols(theme)
	var edge: Color = col["edge"]
	var r := maxf(radius, 0.35)
	var base := cyl(root, "Base", r * 1.05, r * 1.12, 0.1, Vector3(0, 0.05, 0), toon((col["body"] as Color).darkened(0.1)))
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ink-Kante in Outline-Konstanten: von oben lesbar (Hull allein ist von der Kamera duenn).
	var ol: Material = toon(INK)
	var rim := cyl(root, "OlRim", r * 1.16, r * 1.2, 0.14, Vector3(0, 0.07, 0), ol)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ol_top := torus(root, "OlTop", r * 0.98, r * 1.18, Vector3(0, 0.12, 0), ol)
	ol_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := cyl(root, "Top", r * 0.92, r * 0.96, 0.05, Vector3(0, 0.11, 0), mat(edge, 0.25, 2.2))
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := MeshInstance3D.new()
	glow.name = "Glow"
	var gm := CylinderMesh.new()
	gm.top_radius = r * 1.05
	gm.bottom_radius = r * 1.05
	gm.height = 0.04
	gm.radial_segments = 20
	gm.rings = 1
	if not _HL:
		glow.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(edge.r, edge.g, edge.b, 0.55)
	gmat.emission_enabled = true
	gmat.emission = edge
	gmat.emission_energy_multiplier = 2.8
	gmat.disable_receive_shadows = true
	glow.material_override = gmat
	glow.position.y = 0.14
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	var ring := torus(root, "Ring", r * 0.55, r * 0.82, Vector3(0, 0.16, 0), mat(edge, 0.2, 3.0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring2 := torus(root, "Ring2", r * 0.22, r * 0.42, Vector3(0, 0.18, 0), mat(Color(1, 1, 0.7).lerp(edge, 0.4), 0.2, 2.4))
	ring2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Up-arrow (local +Y)
	var arrow := Node3D.new()
	arrow.name = "Arrow"
	arrow.position.y = 0.28
	root.add_child(arrow)
	var am := mat(Color(1.0, 0.95, 0.55).lerp(edge, 0.35), 0.2, 3.2)
	box(arrow, "Shaft", Vector3(0.12, 0.28, 0.12), Vector3(0, 0.1, 0), am)
	var head := box(arrow, "Head", Vector3(0.32, 0.14, 0.32), Vector3(0, 0.3, 0), am)
	head.rotation.y = PI / 4.0
	# Flatten head into a diamond chevron
	head.scale = Vector3(1.0, 0.7, 1.0)
	_drop_shadow(root, Vector2(r * 2.6, r * 2.6), Vector3(0, 0.02, 0), 0.3)
	if not _HL:
		var l := OmniLight3D.new()
		l.name = "PadLight"
		l.light_color = edge
		l.light_energy = 1.8
		l.omni_range = 4.5 + r
		l.position.y = 0.45
		l.shadow_enabled = false
		root.add_child(l)
	_jump_pad_idle_fx(root, r, edge)
	# force: Merge ueberspringen, damit Ring/Glow/Arrow/Partikel ihre Namen behalten
	outline(root, OL_PROP, INK, true, true)
	return root

static var _pad_spark_mesh: SphereMesh
static var _pad_draft_mesh: CylinderMesh
static var _pad_part_mat: StandardMaterial3D

static func _jump_pad_idle_fx(root: Node3D, r: float, edge: Color) -> void:
	if _pad_part_mat == null:
		_pad_part_mat = StandardMaterial3D.new()
		_pad_part_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pad_part_mat.vertex_color_use_as_albedo = true
		_pad_part_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pad_part_mat.disable_receive_shadows = true
	if _pad_spark_mesh == null:
		_pad_spark_mesh = SphereMesh.new()
		_pad_spark_mesh.radius = 0.045
		_pad_spark_mesh.height = 0.09
		_pad_spark_mesh.radial_segments = 6
		_pad_spark_mesh.rings = 3
		_pad_spark_mesh.material = _pad_part_mat
	if _pad_draft_mesh == null:
		_pad_draft_mesh = CylinderMesh.new()
		_pad_draft_mesh.top_radius = 0.02
		_pad_draft_mesh.bottom_radius = 0.045
		_pad_draft_mesh.height = 0.28
		_pad_draft_mesh.radial_segments = 6
		_pad_draft_mesh.rings = 1
		_pad_draft_mesh.material = _pad_part_mat
	var spark := CPUParticles3D.new()
	spark.name = "Sparkle"
	spark.amount = 14
	spark.lifetime = 0.75
	spark.preprocess = 0.6
	spark.emitting = true
	spark.explosiveness = 0.05
	spark.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	spark.emission_ring_radius = r * 0.72
	spark.emission_ring_inner_radius = r * 0.18
	spark.emission_ring_height = 0.06
	spark.emission_ring_axis = Vector3.UP
	spark.direction = Vector3.UP
	spark.spread = 22.0
	spark.gravity = Vector3(0, 1.2, 0)
	spark.initial_velocity_min = 0.35
	spark.initial_velocity_max = 1.35
	spark.angular_velocity_min = -40.0
	spark.angular_velocity_max = 40.0
	if not _HL:
		spark.mesh = _pad_spark_mesh
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.65, 0.95).lerp(Color(edge.r, edge.g, edge.b, 0.95), 0.35))
	g.set_color(g.get_point_count() - 1, Color(edge.r, edge.g, edge.b, 0.0))
	spark.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.35))
	cv.add_point(Vector2(0.35, 1.0))
	cv.add_point(Vector2(1, 0.0))
	spark.scale_amount_curve = cv
	spark.position.y = 0.16
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(spark)
	var draft := CPUParticles3D.new()
	draft.name = "Updraft"
	draft.amount = 10
	draft.lifetime = 1.15
	draft.preprocess = 0.8
	draft.emitting = true
	draft.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	draft.emission_sphere_radius = r * 0.32
	draft.direction = Vector3.UP
	draft.spread = 8.0
	draft.gravity = Vector3(0, 0.55, 0)
	draft.initial_velocity_min = 1.1
	draft.initial_velocity_max = 2.3
	draft.particle_flag_align_y = true
	if not _HL:
		draft.mesh = _pad_draft_mesh
	var g2 := Gradient.new()
	g2.set_color(0, Color(edge.r, edge.g, edge.b, 0.55))
	g2.set_color(g2.get_point_count() - 1, Color(1.0, 0.95, 0.7, 0.0))
	draft.color_ramp = g2
	var cv2 := Curve.new()
	cv2.add_point(Vector2(0, 0.7))
	cv2.add_point(Vector2(1, 0.15))
	draft.scale_amount_curve = cv2
	draft.position.y = 0.2
	draft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(draft)

static func animate_jump_pad(model: Node3D, t: float) -> void:
	if not is_instance_valid(model):
		return
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	var ring = model.get_node_or_null("Ring")
	if is_instance_valid(ring) and ring is Node3D:
		(ring as Node3D).rotation.y = t * 1.8
		(ring as Node3D).scale = Vector3.ONE * (1.0 + 0.12 * pulse)
	var ring2 = model.get_node_or_null("Ring2")
	if is_instance_valid(ring2) and ring2 is Node3D:
		(ring2 as Node3D).rotation.y = -t * 2.4
		(ring2 as Node3D).scale = Vector3.ONE * (1.0 + 0.08 * (1.0 - pulse))
	var glow = model.get_node_or_null("Glow")
	if is_instance_valid(glow) and glow is Node3D:
		(glow as Node3D).scale = Vector3(1.0 + 0.1 * pulse, 1.0, 1.0 + 0.1 * pulse)
	var arrow = model.get_node_or_null("Arrow")
	if is_instance_valid(arrow) and arrow is Node3D:
		(arrow as Node3D).position.y = 0.28 + 0.08 * pulse
	var l = model.get_node_or_null("PadLight")
	if is_instance_valid(l) and l is OmniLight3D:
		(l as OmniLight3D).light_energy = 1.4 + 1.1 * pulse
	var ol_top = model.get_node_or_null("OlTop")
	if is_instance_valid(ol_top) and ol_top is Node3D:
		(ol_top as Node3D).scale = Vector3(1.0 + 0.04 * pulse, 1.0, 1.0 + 0.04 * pulse)

## Landezonen-Telegraph (Boss-Slam, Knoedel u. a.). Shader-Marke (1 Quad pro Flaeche), Origin = Boden, Radius r.
## Ebenen-treu: beim ersten animate (Position bekannt) per hazard_split auf Boden/Deck/Rampe verteilt.
static func boss_target(r: float) -> Node3D:
	return hazard_marker(r, Color(1.0, 0.2, 0.28), 0.0, 1.6)

static func animate_boss_target(model: Node3D, k: float, _t: float) -> void:
	hazard_k(model, k)

## ---- Ebenen-treue Warnmarke (shaders/hazard_marker.gdshader) ----
## band_dy: Hoehenunterschied, in dem der Treffer noch zaehlt (Boss-Slam 1.6) -> nur diese Flaechen bekommen ein Stueck.
static var _hz_shader: Shader
static var _hz_gm = null   # untyped: may be freed
const HZ_MAX := 6

static func hazard_marker(r: float, col: Color, style: float = 0.0, band_dy: float = 1.6) -> Node3D:
	var root := Node3D.new()
	root.name = "HazardMark"
	var rad := maxf(r, 0.4)
	root.set_meta("hz_r", rad)
	root.set_meta("hz_col", col)
	root.set_meta("hz_style", style)
	root.set_meta("hz_band", band_dy)
	_hz_piece(root, 0)
	return root

static func _hz_piece(root: Node3D, i: int) -> MeshInstance3D:
	var rad := float(root.get_meta("hz_r")) if root.has_meta("hz_r") else 1.0
	var mi := MeshInstance3D.new()
	mi.name = "Hz%d" % i
	var pm := PlaneMesh.new()
	pm.size = Vector2(rad * 2.16, rad * 2.16)
	if not _HL:
		mi.mesh = pm
	if _hz_shader == null:
		_hz_shader = load("res://shaders/hazard_marker.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = _hz_shader
	sm.render_priority = 4   # ueber Rampen-Pfeilen / Deck-Toenung (transparent sortiert)
	if root.has_meta("hz_col"):
		var c: Color = root.get_meta("hz_col")
		sm.set_shader_parameter("col", c)
		sm.set_shader_parameter("hi", c.lerp(Color(1.0, 0.95, 0.7), 0.7))
	if root.has_meta("hz_style"):
		sm.set_shader_parameter("style", float(root.get_meta("hz_style")))
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-rad * 1.1, -8.0, -rad * 1.1), Vector3(rad * 2.2, 16.0, rad * 2.2))
	mi.position.y = 0.03
	root.add_child(mi)
	return mi

## Ladung k 0..1 an alle Stuecke; teilt beim ersten Aufruf (bzw. nach >0.4 m Versatz) auf die Flaechen auf.
static func hazard_k(model, k: float) -> void:
	if not is_instance_valid(model) or not (model is Node3D):
		return
	var m := model as Node3D
	if not m.is_inside_tree():
		return
	var gp := m.global_position
	var need := not m.has_meta("hz_at")
	if not need:
		var at: Vector3 = m.get_meta("hz_at")
		need = Vector2(at.x - gp.x, at.z - gp.z).length() > 0.4 or absf(at.y - gp.y) > 0.3
	if need:
		hazard_split(m)
	for c in m.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Hz"):
			var sm = (c as MeshInstance3D).material_override
			if sm is ShaderMaterial:
				(sm as ShaderMaterial).set_shader_parameter("k", k)

## Flaechen unter dem Kreis (game.platforms: Deck/Tier-2/Turm flach, Rampen/Treppen schraeg) im Gefahrenband.
static func hazard_split(m: Node3D) -> void:
	var gp := m.global_position
	m.set_meta("hz_at", gp)
	var rad := float(m.get_meta("hz_r")) if m.has_meta("hz_r") else 1.0
	var band := float(m.get_meta("hz_band")) if m.has_meta("hz_band") else 1.6
	var sc := maxf(absf(m.global_transform.basis.x.length()), 0.01)
	var rw := rad * maxf(sc, 1.0)   # Welt-Radius (Marke waechst bis 1.0)
	var loop = Engine.get_main_loop()
	var gm = null
	if loop is SceneTree:
		if not is_instance_valid(_hz_gm) or not (_hz_gm as Node).is_inside_tree():
			_hz_gm = (loop as SceneTree).get_first_node_in_group("game")
		gm = _hz_gm
	var c2 := Vector2(gp.x, gp.z)
	var lvl := gp.y - 0.04
	if is_instance_valid(gm) and gm.has_method("surface_below"):
		lvl = float(gm.surface_below(gp + Vector3.UP * 0.3, 0.35))
	var box := Rect2(c2 - Vector2(rw, rw), Vector2(rw, rw) * 2.0)
	var pieces: Array = []   # [surf, h, clip Rect2 | null, ramp Dictionary]
	if absf(lvl) < band:
		pieces.append([1, 0.0, null, {}])
	if is_instance_valid(gm) and "platforms" in gm:
		var arr = gm.get("platforms")
		if arr is Array:
			for pl in arr:
				if pieces.size() >= HZ_MAX:
					break
				if not (pl is Dictionary):
					continue
				var nd = pl.get("node")
				if nd != null and (not is_instance_valid(nd) or (nd as Node).is_queued_for_deletion()):
					continue
				var top := float(pl.get("top", 0.0))
				var rect: Rect2 = pl.get("rect", Rect2())
				var rr: Rect2 = pl.get("ramp", Rect2())
				var run := float(pl.get("run", 0.0))
				var is_ramp := rr.has_area() and run > 0.0
				if is_ramp and rr.intersects(box) and lvl - band < top and lvl + band > 0.0:
					var ax: Vector2 = pl.get("axis", Vector2.RIGHT)
					var ed: Vector2 = pl.get("edge", rr.get_center())
					pieces.append([2, top, rr, {"edge": ed, "axis": ax, "run": run}])
				if rect.has_area() and not (is_ramp and rect == rr) and rect.intersects(box) and absf(top - lvl) < band and top > 0.05:
					pieces.append([1, top, rect, {}])
	if pieces.is_empty():
		pieces.append([1, lvl, null, {}])
	var have: Array = []
	for c in m.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Hz"):
			have.append(c)
	while have.size() < pieces.size():
		have.append(_hz_piece(m, have.size()))
	for i in have.size():
		var mi := have[i] as MeshInstance3D
		if i >= pieces.size():
			mi.visible = false
			continue
		mi.visible = true
		var pc: Array = pieces[i]
		var sm := mi.material_override as ShaderMaterial
		if sm == null:
			continue
		var mode: int = pc[0]
		sm.set_shader_parameter("surf", mode)
		sm.set_shader_parameter("surf_h", float(pc[1]))
		sm.set_shader_parameter("lift", 0.06 if float(pc[1]) > 0.05 else 0.045)
		sm.set_shader_parameter("band", Vector2(lvl - band, lvl + band))
		var cr = pc[2]
		if cr is Rect2:
			var r2 := cr as Rect2
			sm.set_shader_parameter("use_clip", 1)
			sm.set_shader_parameter("clip", Vector4(r2.position.x, r2.position.y, r2.end.x, r2.end.y))
		else:
			sm.set_shader_parameter("use_clip", 0)
		if mode == 2:
			var rd: Dictionary = pc[3]
			sm.set_shader_parameter("r_edge", rd["edge"])
			sm.set_shader_parameter("r_axis", rd["axis"])
			sm.set_shader_parameter("r_run", float(rd["run"]))
			sm.set_shader_parameter("r_top", float(pc[1]))

## Knoedel-Hopser: Semmelknoedel mit Gesicht. Outline 0.035, Gesicht ohne Outline (detail/toon_detail).
static func knoedel() -> Node3D:
	var root := Node3D.new()
	root.name = "KnoedelModel"
	_shadow(root, 0.7)
	var squash := Node3D.new()
	squash.name = "Squash"
	root.add_child(squash)
	var dough := toon(Color(0.93, 0.82, 0.55))
	var dough_d := toon(Color(0.78, 0.64, 0.42))
	var flour := toon(Color(0.97, 0.92, 0.78))
	var body := sphere(squash, "Body", 0.65, Vector3(0, 0.62, 0), dough, Vector3(1.05, 0.92, 1.05))
	body.name = "Body"
	sphere(squash, "Belly", 0.42, Vector3(0, 0.38, -0.12), flour, Vector3(1.05, 0.7, 0.9))
	# Falten oben
	for i in 6:
		var a := float(i) * TAU / 6.0 + 0.2
		sphere(squash, "Fold%d" % i, 0.16, Vector3(cos(a) * 0.36, 1.08, sin(a) * 0.36), dough_d, Vector3(1.1, 0.7, 1.1))
	sphere(squash, "Crown", 0.22, Vector3(0, 1.16, 0), dough_d, Vector3(1.15, 0.7, 1.15))
	# Petersilie
	var herb := toon(Color(0.28, 0.62, 0.22))
	box(squash, "Parsley", Vector3(0.12, 0.16, 0.04), Vector3(0.08, 1.32, 0.04), herb)
	box(squash, "Parsley2", Vector3(0.04, 0.14, 0.12), Vector3(0.02, 1.3, -0.02), herb)
	# Gesicht (-Z), ohne Outline
	var face := Node3D.new()
	face.name = "Face"
	face.position = Vector3(0, 0.72, 0)
	squash.add_child(face)
	for side: float in [-1.0, 1.0]:
		var eye := sphere(face, "Eye%d" % int(side), 0.14, Vector3(side * 0.24, 0.06, -0.60), detail(Color.WHITE, 0.3))
		sphere(eye, "Pupil", 0.07, Vector3(0, -0.01, -0.1), detail(Color(0.12, 0.07, 0.05), 0.25))
		var brow := box(face, "Brow%d" % int(side), Vector3(0.22, 0.04, 0.04), Vector3(side * 0.24, 0.22, -0.62), toon_detail(Color(0.45, 0.28, 0.16)))
		brow.rotation.z = side * 0.18
		sphere(face, "Blush%d" % int(side), 0.08, Vector3(side * 0.34, -0.1, -0.52), detail(Color(1.0, 0.55, 0.5, 0.85), 0.5))
	var mouth := box(face, "Mouth", Vector3(0.22, 0.055, 0.045), Vector3(0, -0.16, -0.64), detail(Color(0.45, 0.15, 0.12), 0.6))
	mouth.name = "Mouth"
	# Kleine Armstummel
	for side: float in [-1.0, 1.0]:
		sphere(squash, "Arm%d" % int(side), 0.16, Vector3(side * 0.62, 0.58, 0.05), dough, Vector3(0.9, 0.7, 0.85))
	return root

## st: 0 idle, 1 crouch, 2 air, 3 land. k 0..1. Squash bleibt massvoll (Gegner skaliert schon den Holder).
static func animate_knoedel(model: Node3D, st: int, k: float, t: float) -> void:
	if not is_instance_valid(model):
		return
	var sq = model.get_node_or_null("Squash")
	if not is_instance_valid(sq):
		sq = model
	var kk := clampf(k, 0.0, 1.0)
	var sx := 1.0
	var sy := 1.0
	var face_x := 0.0
	var mouth_s := Vector3(1.0, 1.0, 1.0)
	var brow := 0.18
	match st:
		1:
			sx = 1.0 + 0.12 * kk
			sy = 1.0 - 0.16 * kk
			face_x = 0.12 * kk
			mouth_s = Vector3(1.0 + 0.2 * kk, 0.55, 1.0)
			brow = 0.18 + 0.35 * kk
		2:
			sx = 0.92
			sy = 1.12
			face_x = -0.08
			mouth_s = Vector3(0.7, 1.5, 1.0)
			brow = -0.15
		3:
			var rec := 1.0 - kk
			sx = 1.0 + 0.16 * rec
			sy = 1.0 - 0.14 * rec
			face_x = 0.06 * rec
			mouth_s = Vector3(1.15, 0.7 + 0.5 * kk, 1.0)
			brow = 0.25 * rec
		_:
			var wob := sin(t * 8.0) * 0.03
			sx = 1.0 + wob
			sy = 1.0 - wob
			mouth_s = Vector3(1.0, 0.9 + 0.2 * absf(sin(t * 3.0)), 1.0)
	(sq as Node3D).scale = Vector3(sx, sy, sx)
	var face = model.get_node_or_null("Squash/Face")
	if is_instance_valid(face) and face is Node3D:
		(face as Node3D).rotation.x = face_x
		var mo = face.get_node_or_null("Mouth")
		if is_instance_valid(mo) and mo is Node3D:
			(mo as Node3D).scale = mouth_s
		for side: int in [-1, 1]:
			var br = face.get_node_or_null("Brow%d" % side)
			if is_instance_valid(br) and br is Node3D:
				(br as Node3D).rotation.z = float(side) * brow
			var eye = face.get_node_or_null("Eye%d" % side)
			if is_instance_valid(eye) and eye is Node3D:
				var squint := 0.55 if st == 1 else (1.15 if st == 2 else 1.0)
				(eye as Node3D).scale.y = squint

## Hoehen-Marker fuer Ebene 2: Eckpfosten, leuchtende Kante, Boden-Schatten/Falllinien,
## Absprung-Markierung auf Ebene 1. Origin = Plattform-Node (y = parent.top / base).
## Turm (Core _add_tower, meta tower): Welt-Dressing aussen am 4x4-Block + Tier-3-Deck-Toenung + Rampen-Pfeile.
## Nur duenn aussen (<= 0.12 m vor der Seitenflaeche), nichts ueber Deckhoehe ausser Kanten-Lippe (<= 0.1 m)
## und Eckkappen ausserhalb der Grundflaeche. Origin = Bodenmitte des Turm-Bodys. ramp = meta "ramp" (dir/run/width/height).
const TIER3 := Color(1.0, 0.78, 0.3)
static func tower_dress(size: Vector3, theme: String, ramp: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TowerDress"
	var pal: Dictionary = _plat_cols(theme)
	var h := size.y
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var dir := str(ramp.get("dir", "+x"))
	var rax := (Vector2(1, 0) if dir.ends_with("x") else Vector2(0, 1)) * (1.0 if dir.begins_with("+") else -1.0)
	# Tier-3: warm-gold getoentes Deck (AO-Ring bleibt frei) + goldene Kanten-Lippe
	var t3: Color = _deck_col(pal).lerp(TIER3.darkened(0.25), 0.3)
	box(root, "T3Deck", Vector3(maxf(size.x - 0.62, 0.3), 0.012, maxf(size.z - 0.62, 0.3)), Vector3(0, h + 0.022, 0), toon(t3))
	var gold := mat(TIER3, 0.3, 1.6)
	box(root, "T3EdgeN", Vector3(size.x + 0.2, 0.03, 0.08), Vector3(0, h + 0.085, hz + 0.05), gold)
	box(root, "T3EdgeS", Vector3(size.x + 0.2, 0.03, 0.08), Vector3(0, h + 0.085, -hz - 0.05), gold)
	box(root, "T3EdgeE", Vector3(0.08, 0.03, size.z + 0.2), Vector3(hx + 0.05, h + 0.085, 0), gold)
	box(root, "T3EdgeW", Vector3(0.08, 0.03, size.z + 0.2), Vector3(-hx - 0.05, h + 0.085, 0), gold)
	# Seiten ohne Rampenseite: [normal, tangent, halbe Laenge, Abstand Mitte]
	var faces: Array = []
	for n: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if n.dot(rax) > 0.5:
			continue
		var along_x := absf(n.y) > 0.5
		faces.append([n, Vector2(1, 0) if along_x else Vector2(0, 1), hx if along_x else hz, hz if along_x else hx])
	var y0 := 0.22
	var y1 := h - 0.16
	if theme == "nachtmarkt":
		_tower_nachtmarkt(root, faces, size, y0, y1)
	elif theme == "eisdiele":
		_tower_eisdiele(root, faces, size, y0, y1)
	else:
		_tower_kueche(root, faces, size, y0, y1)
	# Rampe: Chevron-Decal bergauf (Shader), liegt knapp ueber der Lauf-Flaeche
	var run := float(ramp.get("run", h * 2.2))
	var w := float(ramp.get("width", 3.0))
	var yaw := 0.0
	match dir:
		"-x": yaw = PI
		"+z": yaw = -PI / 2
		"-z": yaw = PI / 2
	var half_ext := hx if absf(rax.x) > 0.5 else hz
	var holder := Node3D.new()
	holder.name = "RampDeco"
	holder.position = Vector3(rax.x * half_ext, 0, rax.y * half_ext)
	holder.rotation.y = yaw
	root.add_child(holder)
	var hyp := sqrt(run * run + h * h)
	var nrm := Vector3(h, run, 0).normalized()
	var dec := MeshInstance3D.new()
	dec.name = "Arrows"
	var pm := PlaneMesh.new()
	pm.size = Vector2(hyp * 0.86, w * 0.62)
	if not _HL:
		dec.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ramp_arrows.gdshader")
	sm.set_shader_parameter("col", TIER3.lerp(pal["edge"] as Color, 0.3))
	sm.set_shader_parameter("count", maxf(3.0, round(hyp / 1.4)))
	dec.material_override = sm
	dec.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dec.position = Vector3(run * 0.5, h * 0.5, 0) + nrm * 0.085
	dec.rotation.z = -atan2(h, run)
	holder.add_child(dec)
	outline(root, OL_PROP, INK, false, true)
	return root

static func _face_pos(f: Array, out: float, u: float, y: float) -> Vector3:
	var n: Vector2 = f[0]
	var t: Vector2 = f[1]
	var d: float = f[3]
	return Vector3(n.x * (d + out) + t.x * u, y, n.y * (d + out) + t.y * u)

static func _face_box(root: Node3D, nm: String, f: Array, out: float, u: float, y: float, w: float, hh: float, th: float, m: Material) -> MeshInstance3D:
	var t: Vector2 = f[1]
	var sz := Vector3(w if absf(t.x) > 0.5 else th, hh, th if absf(t.x) > 0.5 else w)
	return box(root, nm, sz, _face_pos(f, out, u, y), m)

## Kueche: Kachel-Verkleidung (creme/tuerkis) + Edelstahl-Dunstabzug-Band oben + Gewuerzregal mit Glaesern
static func _tower_kueche(root: Node3D, faces: Array, _size: Vector3, y0: float, y1: float) -> void:
	var ta := toon(Color(0.93, 0.91, 0.85))
	var tb := toon(Color(0.32, 0.64, 0.62))
	var grout := toon(Color(0.42, 0.4, 0.38))
	var steel := mat(Color(0.72, 0.74, 0.78), 0.3)
	steel.metallic = 0.6
	var wood := toon(Color(0.5, 0.3, 0.16))
	var jar_cols := [Color(0.85, 0.2, 0.1), Color(0.95, 0.75, 0.15), Color(0.35, 0.65, 0.2), Color(0.55, 0.32, 0.15), Color(0.95, 0.5, 0.15)]
	var ts := 0.5
	for fi in faces.size():
		var f: Array = faces[fi]
		var hl: float = f[2]
		var cols := int(floor(hl * 2.0 / ts))
		var rows := int(floor((y1 - y0 - 0.5) / ts))
		_face_box(root, "Grout%d" % fi, f, 0.075, 0.0, y0 + rows * ts * 0.5, hl * 2.0 - 0.1, rows * ts, 0.02, grout)
		for r in rows:
			for c in cols:
				var u := -hl + ts * 0.5 + c * ts + (hl * 2.0 - cols * ts) * 0.5
				_face_box(root, "Tile", f, 0.09, u, y0 + ts * 0.5 + r * ts, ts - 0.05, ts - 0.05, 0.03, ta if (r + c) % 2 == 0 else tb)
		# Dunstabzug-Band (Edelstahl) unter der Deckkante
		_face_box(root, "Hood%d" % fi, f, 0.1, 0.0, y1 - 0.18, hl * 2.0 + 0.1, 0.3, 0.05, steel)
		_face_box(root, "HoodLip%d" % fi, f, 0.12, 0.0, y1 - 0.34, hl * 2.0 + 0.12, 0.05, 0.06, toon(Color(0.4, 0.42, 0.46)))
		# Gewuerzregal: Brett + Glaeser
		var sy := y0 + 0.62
		_face_box(root, "Shelf%d" % fi, f, 0.2, 0.0, sy, hl * 2.0 - 0.4, 0.06, 0.2, wood)
		var nj := int(floor((hl * 2.0 - 0.6) / 0.42))
		for j in nj:
			var u2 := -hl + 0.5 + j * 0.42
			var jp := _face_pos(f, 0.2, u2, sy + 0.15)
			cyl(root, "Jar", 0.075, 0.075, 0.22, jp, toon(jar_cols[(j + fi) % jar_cols.size()]))
			cyl(root, "JarLid", 0.08, 0.08, 0.05, jp + Vector3(0, 0.13, 0), steel)

## Nachtmarkt: dunkle Holzplanken, Bambus-Eckpfosten, Stoffbahnen, leuchtende Papierlaternen (Emission, kein Licht)
static func _tower_nachtmarkt(root: Node3D, faces: Array, size: Vector3, y0: float, y1: float) -> void:
	var plank_a := toon(Color(0.32, 0.18, 0.1))
	var plank_b := toon(Color(0.26, 0.14, 0.08))
	var bamboo := toon(Color(0.72, 0.62, 0.3))
	var joint := toon(Color(0.5, 0.42, 0.18))
	var cloth := [toon(Color(0.78, 0.12, 0.12)), toon(Color(0.95, 0.68, 0.18))]
	var lantern := mat(Color(1.0, 0.45, 0.15), 0.5, 2.2)
	var cap := toon(Color(0.15, 0.08, 0.06))
	var h := size.y
	for fi in faces.size():
		var f: Array = faces[fi]
		var hl: float = f[2]
		var np := int(floor(hl * 2.0 / 0.26))
		for k in np:
			var u := -hl + 0.13 + k * 0.26 + (hl * 2.0 - np * 0.26) * 0.5
			_face_box(root, "Plank", f, 0.08, u, (y0 + y1) * 0.5, 0.22, y1 - y0, 0.03, plank_a if k % 2 == 0 else plank_b)
		# zwei Stoffbahnen haengen vom oberen Band
		for sgn: float in [-1.0, 1.0]:
			var u3 := sgn * hl * 0.45
			_face_box(root, "Cloth", f, 0.11, u3, y1 - 0.85, 0.62, 1.5, 0.02, cloth[int(sgn > 0.0)])
			_face_box(root, "ClothHem", f, 0.12, u3, y1 - 1.62, 0.66, 0.06, 0.03, cloth[int(sgn < 0.0)])
		_face_box(root, "Rail%d" % fi, f, 0.11, 0.0, y1 - 0.06, hl * 2.0 + 0.08, 0.1, 0.06, cap)
		# Laternen an der Wand (unter Deckhoehe)
		for sgn2: float in [-1.0, 0.0, 1.0]:
			var lp := _face_pos(f, 0.24, sgn2 * hl * 0.72, y1 - 0.45 - absf(sgn2) * 0.12)
			sphere(root, "Lantern", 0.15, lp, lantern, Vector3(1, 1.25, 1))
			cyl(root, "LanCap", 0.07, 0.09, 0.06, lp + Vector3(0, 0.2, 0), cap)
	# Bambus-Eckpfosten ausserhalb der Grundflaeche, Kappe knapp ueber Deck (Sicht frei)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cp := Vector3(sx * (hx + 0.13), 0, sz * (hz + 0.13))
			cyl(root, "Bamboo", 0.08, 0.09, h + 0.12, cp + Vector3(0, (h + 0.12) * 0.5, 0), bamboo)
			var j := 0.55
			while j < h:
				cyl(root, "Joint", 0.1, 0.1, 0.05, cp + Vector3(0, j, 0), joint)
				j += 0.6

## Eisdiele: Waffel-Verkleidung (Rauten), Glasur-Kante mit Tropfen + Streusel
static func _tower_eisdiele(root: Node3D, faces: Array, size: Vector3, y0: float, y1: float) -> void:
	var waffle := toon(Color(0.82, 0.58, 0.3))
	var waffle_d := toon(Color(0.62, 0.4, 0.18))
	var glaze_c := Color(0.98, 0.55, 0.72)
	var glaze := toon(glaze_c)
	var spr := [toon(Color(1, 1, 1)), toon(Color(0.4, 0.8, 1.0)), toon(Color(1.0, 0.9, 0.3)), toon(Color(0.5, 0.9, 0.4))]
	var h := size.y
	for fi in faces.size():
		var f: Array = faces[fi]
		var hl: float = f[2]
		_face_box(root, "Waffle%d" % fi, f, 0.07, 0.0, (y0 + y1) * 0.5 - 0.15, hl * 2.0, y1 - y0 - 0.3, 0.03, waffle)
		# Rauten-Raster: diagonale Rippen (kurze gedrehte Leisten, innerhalb der Flaeche)
		var step := 0.42
		var nu := int(floor(hl * 2.0 / step))
		var nv := int(floor((y1 - y0 - 0.5) / step))
		for a in nu:
			for b in nv:
				var u := -hl + step * 0.5 + a * step + (hl * 2.0 - nu * step) * 0.5
				var y := y0 + step * 0.5 + b * step
				var rib := _face_box(root, "Rib", f, 0.09, u, y, 0.3, 0.05, 0.03, waffle_d)
				var nn: Vector2 = f[0]
				rib.rotate(Vector3(nn.x, 0, nn.y), 0.785 if (a + b) % 2 == 0 else -0.785)
		# Glasur-Band oben + Tropfen
		_face_box(root, "Glaze%d" % fi, f, 0.11, 0.0, h - 0.2, hl * 2.0 + 0.14, 0.32, 0.05, glaze)
		var nd := int(floor(hl * 2.0 / 0.45))
		for k in nd:
			var u2 := -hl + 0.25 + k * 0.45
			var dl := 0.16 + 0.14 * float((k * 7 + fi * 3) % 4) / 3.0
			sphere(root, "Drip", 0.09, _face_pos(f, 0.12, u2, h - 0.38 - dl * 0.5), glaze, Vector3(1.0, 1.0 + dl * 4.0, 0.6))
			box(root, "Sprinkle", Vector3(0.1, 0.03, 0.03), _face_pos(f, 0.14, u2 + 0.12, h - 0.14 - 0.08 * float(k % 2)), spr[(k + fi) % spr.size()])

static func tier2_mark(size: Vector3, base: float, axis: Vector2, theme: String = "kueche") -> Node3D:
	var root := Node3D.new()
	root.name = "Tier2Mark"
	var pal: Dictionary = _plat_cols(theme)
	var col: Color = TIER2.lerp(pal["edge"] as Color, 0.16)
	var glow: Material = mat(col, 0.25, 2.6)
	var ink: Material = toon(INK)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var deck := size.y
	var ew := 0.1
	# Hoehen-Farbabstufung: Ebene 2 mit leicht kuehl getoentem Deck (toon -> verschmilzt mit Pfosten, 0 Draw-Calls)
	var t2deck: Color = (pal["top"] as Color).darkened(0.12).lerp(TIER2.darkened(0.4), 0.35)
	box(root, "T2Deck", Vector3(maxf(size.x - 0.62, 0.3), 0.012, maxf(size.z - 0.62, 0.3)), Vector3(0, deck + 0.022, 0), toon(t2deck))   # AO-Ring der Plattform bleibt sichtbar
	box(root, "T2EdgeN", Vector3(size.x + 0.22, 0.07, ew), Vector3(0, deck + 0.06, hz + 0.04), glow)
	box(root, "T2EdgeS", Vector3(size.x + 0.22, 0.07, ew), Vector3(0, deck + 0.06, -hz - 0.04), glow)
	box(root, "T2EdgeE", Vector3(ew, 0.07, size.z + 0.22), Vector3(hx + 0.04, deck + 0.06, 0), glow)
	box(root, "T2EdgeW", Vector3(ew, 0.07, size.z + 0.22), Vector3(-hx - 0.04, deck + 0.06, 0), glow)
	var i := 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			i += 1
			var cx := sx * (hx - 0.08)
			var cz := sz * (hz - 0.08)
			# Perf: Pfosten-Teile direkt an root -> werden unten mit verschmolzen
			var pp := Vector3(cx, deck, cz)
			box(root, "Pole%d" % i, Vector3(0.09, 0.85, 0.09), pp + Vector3(0, 0.42, 0), ink)
			var strip := box(root, "Strip%d" % i, Vector3(0.05, 0.78, 0.05), pp + Vector3(sx * 0.05, 0.44, sz * 0.05), glow)
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cap := cyl(root, "Cap%d" % i, 0.07, 0.07, 0.08, pp + Vector3(0, 0.88, 0), glow)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var side_h := maxf(deck - 0.1, 0.2)
			var side := box(root, "Down%d" % i, Vector3(0.05, side_h, 0.05), Vector3(sx * (hx + 0.02), deck - side_h * 0.5, sz * (hz + 0.02)), glow)
			side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var floor_y := 0.03 - base
			var line_h := maxf(base + deck - 0.05, 0.25)
			var lm := mat(Color(col.r, col.g, col.b, 0.42), 0.5, 1.4)
			var line := cyl(root, "Drop%d" % i, 0.025, 0.025, line_h, Vector3(sx * hx, floor_y + line_h * 0.5, sz * hz), lm)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shad_y := 0.025 - base
	_drop_shadow(root, Vector2(size.x + 0.9, size.z + 0.9), Vector3(0, shad_y, 0), 0.34)
	var foot := MeshInstance3D.new()
	foot.name = "FloorPrint"
	var qm := QuadMesh.new()
	qm.size = Vector2(size.x + 0.18, size.z + 0.18)
	qm.orientation = PlaneMesh.FACE_Y
	if not _HL:
		foot.mesh = qm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = Color(col.r, col.g, col.b, 0.22)
	fm.disable_receive_shadows = true
	foot.material_override = fm
	foot.position = Vector3(0, shad_y + 0.012, 0)
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(foot)
	var ax := axis
	if ax.length() < 0.1:
		ax = Vector2(0, 1)
	ax = ax.normalized()
	var sign := Node3D.new()
	sign.name = "Sign"
	sign.position = Vector3(ax.x * (hx + 0.2), deck - 0.18, ax.y * (hz + 0.2))
	sign.rotation.y = atan2(ax.x, ax.y)
	root.add_child(sign)
	box(sign, "Board", Vector3(0.72, 0.56, 0.06), Vector3.ZERO, toon(Color(0.12, 0.16, 0.2)))
	box(sign, "Hang", Vector3(0.05, 0.22, 0.05), Vector3(0, 0.36, 0), ink)
	box(sign, "Bar", Vector3(0.55, 0.05, 0.05), Vector3(0, 0.46, 0), ink)
	var c1 := box(sign, "ChevL", Vector3(0.28, 0.07, 0.07), Vector3(-0.08, 0.1, 0.045), glow)
	c1.rotation.z = 0.7
	var c2 := box(sign, "ChevR", Vector3(0.28, 0.07, 0.07), Vector3(0.08, 0.1, 0.045), glow)
	c2.rotation.z = -0.7
	var lab := Label3D.new()
	lab.name = "Num"
	lab.text = "2"
	lab.font_size = 64
	lab.outline_size = 16
	lab.outline_modulate = INK
	lab.modulate = col
	lab.pixel_size = 0.006
	lab.position = Vector3(0, -0.14, 0.04)
	sign.add_child(lab)
	var mark := Node3D.new()
	mark.name = "JumpFrom"
	mark.position = Vector3(ax.x * (hx + 0.58), 0.04, ax.y * (hz + 0.58))
	# local +Z = +axis, Pfeil entlang -Z zeigt auf die Plattform
	mark.rotation.y = atan2(-ax.x, ax.y)
	root.add_child(mark)
	var disc := cyl(mark, "Disc", 0.44, 0.44, 0.04, Vector3(0, 0.02, 0), mat(col, 0.3, 2.0))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shaft := box(mark, "Shaft", Vector3(0.14, 0.05, 0.45), Vector3(0, 0.05, -0.12), glow)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hl := box(mark, "HeadL", Vector3(0.12, 0.05, 0.32), Vector3(-0.12, 0.05, -0.4), glow)
	hl.rotation.y = 0.55
	hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hr := box(mark, "HeadR", Vector3(0.12, 0.05, 0.32), Vector3(0.12, 0.05, -0.4), glow)
	hr.rotation.y = -0.55
	hr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _HL:
		var lamp := OmniLight3D.new()
		lamp.name = "T2Light"
		lamp.light_color = col
		lamp.light_energy = 1.35
		lamp.omni_range = 6.0
		lamp.position = Vector3(0, deck + 0.7, 0)
		lamp.shadow_enabled = false
		root.add_child(lamp)
	# Perf: statische Teile verschmelzen (Sign/JumpFrom bleiben als animierte Pivots, FloorPrint/T2Light einzeln)
	merge_static(root, ["FloorPrint"])
	merge_static(sign)
	merge_static(mark)
	for n in [sign, mark]:
		(n as Node3D).add_to_group("fx_lod")
	# force: Namen fuer Animation behalten
	outline(root, OL_PROP, INK, true, true)
	return root

static func animate_tier2_mark(model: Node3D, t: float) -> void:
	if not is_instance_valid(model):
		return
	var pulse := 0.5 + 0.5 * sin(t * 3.2)
	var sign = model.get_node_or_null("Sign")
	if is_instance_valid(sign) and sign is Node3D:
		if not sign.has_meta("fx_base_y"):
			sign.set_meta("fx_base_y", (sign as Node3D).position.y)
		if sign.has_meta("fx_base_y"):
			(sign as Node3D).position.y = float(sign.get_meta("fx_base_y")) + 0.04 * pulse
		(sign as Node3D).rotation.z = 0.06 * sin(t * 1.6)
	var jf = model.get_node_or_null("JumpFrom")
	if is_instance_valid(jf) and jf is Node3D:
		(jf as Node3D).scale = Vector3.ONE * (1.0 + 0.08 * pulse)
	var fp = model.get_node_or_null("FloorPrint")
	if is_instance_valid(fp) and fp is MeshInstance3D:
		var m = (fp as MeshInstance3D).material_override
		if m:
			m.albedo_color.a = 0.14 + 0.12 * pulse
	var lamp = model.get_node_or_null("T2Light")
	if is_instance_valid(lamp) and lamp is OmniLight3D:
		(lamp as OmniLight3D).light_energy = 1.0 + 0.55 * pulse

## Boss-Slam auf andere Ebene: rote Lichtsaeule (Ursprung = Boden, waechst nach +Y). Additiv + unshaded, billig;
## OmniLight nur ohne Splitscreen-Lite (1-2 Views). Flackern per Tween auf den Materialien (Root-Scale gehoert dem Aufrufer).
static func boss_beam(h: float, lite: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "BossBeam"
	var mats: Array = []
	var specs := [
		[0.12, 0.32, Color(1.0, 0.85, 0.6, 0.9)],   # heisser Kern
		[0.35, 0.75, Color(1.0, 0.22, 0.12, 0.45)], # roter Mantel
	]
	for i in specs.size():
		var sp: Array = specs[i]
		var mi := MeshInstance3D.new()
		mi.name = "BeamCyl%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = float(sp[0])
		cm.bottom_radius = float(sp[1])
		cm.height = h
		cm.radial_segments = 10 if lite else 14
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		if not _HL:
			mi.mesh = cm
		var m := _beam_mat(sp[2] as Color)
		mi.material_override = m
		mi.position.y = h * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mats.append(m)
	var ring := MeshInstance3D.new()
	ring.name = "BeamRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 1.0
	tm.rings = 20 if lite else 28
	tm.ring_segments = 4
	if not _HL:
		ring.mesh = tm
	var rm := _beam_mat(Color(1.0, 0.35, 0.15, 0.8))
	ring.material_override = rm
	ring.scale = Vector3(1.1, 0.12, 1.1)
	ring.position.y = 0.04
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	mats.append(rm)
	if not lite and not _HL:
		var l := OmniLight3D.new()
		l.name = "BeamLight"
		l.light_color = Color(1.0, 0.3, 0.15)
		l.light_energy = 1.6
		l.omni_range = 4.5
		l.shadow_enabled = false
		l.position.y = 1.2
		root.add_child(l)
	root.ready.connect(FxModels._beam_go.bind(root, mats, ring))
	return root

static func _beam_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.disable_receive_shadows = true
	m.albedo_color = c
	m.set_meta("no_ol", true)
	return m

static func _beam_go(root: Node3D, mats: Array, ring: Node3D) -> void:
	if not is_instance_valid(root):
		return
	for i in mats.size():
		var m := mats[i] as StandardMaterial3D
		var a := m.albedo_color.a
		var tw := root.create_tween().set_loops()
		tw.tween_property(m, "albedo_color:a", a * 0.45, 0.06 + 0.02 * i)
		tw.tween_property(m, "albedo_color:a", a, 0.05 + 0.03 * i)
	if is_instance_valid(ring):
		var tr := root.create_tween().set_loops()
		tr.tween_property(ring, "scale", Vector3(1.35, 0.12, 1.35), 0.22).from(Vector3(0.8, 0.12, 0.8))

# ---------------------------------------------------------------------------------------------
# Perf: Humanoide als EIN geskinntes Mesh (statt ~10 Einzelmeshes + Outline je Teil).
# 4P-Splitscreen: jede Figur wird in jeder Ansicht gezeichnet -> Zombie ~25 -> ~8 Draw-Calls.
# Pivots (Rig/Hips/LegL/Knee/Torso/Neck/Head/ArmL/Elbow/Gun/...) bleiben als leere Knoten und werden wie bisher
# animiert; skin_sync.gd kopiert ihre Lage pro Frame auf die Knochen. Teile mit eigener Logik (MERGE_SKIP:
# Face/Shirt/Mouth/Belly/Glob/..., unsichtbare Meshes, Teilbaeume in SKIN_KEEP) bleiben normale Meshes.
const SKIN_KEEP := ["Stars"]
static var _skin_script: Script

static func skin_humanoid(root: Node3D) -> void:
	if _HL or root == null:
		return
	# Knochen: root (Index 0) + alle Pivot-Node3D (keine Meshes/Lichter/Partikel/Marker), ohne SKIN_KEEP-Teilbaeume
	var bones: Array[Node3D] = [root]
	var rests: Array[Transform3D] = [Transform3D.IDENTITY]
	var paths := PackedStringArray([""])
	var queue: Array = [[root, Transform3D.IDENTITY]]
	while not queue.is_empty():
		var it: Array = queue.pop_front()
		for c in (it[0] as Node).get_children():
			if not (c is Node3D) or c is MeshInstance3D or c is Light3D or c is GPUParticles3D or c is CPUParticles3D or c is Marker3D or c is Skeleton3D:
				continue
			if SKIN_KEEP.has(String(c.name)):
				continue
			var xf: Transform3D = (it[1] as Transform3D) * (c as Node3D).transform
			bones.append(c as Node3D)
			rests.append(xf)
			paths.append(String(root.get_path_to(c)))
			queue.append([c, xf])
	# Meshes je Knochen einsammeln (direkte Mesh-Kinder samt verschachtelter Mesh-Kinder)
	var groups := {}
	var order: Array[String] = []
	var victims: Array[MeshInstance3D] = []
	for bi in bones.size():
		var b := bones[bi]
		for c in b.get_children():
			if not (c is MeshInstance3D) or not _static_ok(c, []):
				continue
			var items: Array = []
			_collect_static(c, Transform3D.IDENTITY, [], items)
			victims.append(c as MeshInstance3D)
			for itm: Array in items:
				var mi: MeshInstance3D = itm[0]
				var base_m := mi.material_override as BaseMaterial3D
				var np: Material = base_m.next_pass
				var k := _mat_key(base_m) + "|np%d" % (np.get_instance_id() if np else 0)
				if not groups.has(k):
					var mm := base_m.duplicate() as BaseMaterial3D
					mm.vertex_color_use_as_albedo = true
					mm.albedo_color = Color.WHITE
					mm.next_pass = np
					if base_m.has_meta("no_ol"):
						mm.set_meta("no_ol", true)
					groups[k] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(),
						"b": PackedInt32Array(), "w": PackedFloat32Array(), "m": mm}
					order.append(k)
				var g: Dictionary = groups[k]
				var arr := mi.mesh.surface_get_arrays(0)
				var xf: Transform3D = rests[bi] * (itm[1] as Transform3D)
				var nb := xf.basis.inverse().transposed()
				var col := base_m.albedo_color
				var start := (g["v"] as PackedVector3Array).size()
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for j in vs.size():
					g["v"].append(xf * vs[j])
					g["n"].append((nb * ns[j]).normalized() if j < ns.size() else Vector3.UP)
					g["c"].append(col)
					g["b"].append_array(PackedInt32Array([bi, 0, 0, 0]))
					g["w"].append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
				var ids = arr[Mesh.ARRAY_INDEX]
				if ids == null or (ids as PackedInt32Array).is_empty():
					for j in vs.size():
						g["i"].append(start + j)
				else:
					for j: int in (ids as PackedInt32Array):
						g["i"].append(start + j)
	if victims.size() < 2:
		return
	var am := ArrayMesh.new()
	for k: String in order:
		var g: Dictionary = groups[k]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g["v"]
		a[Mesh.ARRAY_NORMAL] = g["n"]
		a[Mesh.ARRAY_COLOR] = g["c"]
		a[Mesh.ARRAY_INDEX] = g["i"]
		a[Mesh.ARRAY_BONES] = g["b"]
		a[Mesh.ARRAY_WEIGHTS] = g["w"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, g["m"])
	for v in victims:
		v.get_parent().remove_child(v)
		v.free()
	var skel := Skeleton3D.new()
	skel.name = "Skel"
	var skin := Skin.new()
	for i in bones.size():
		skel.add_bone("b%d" % i)
		skel.set_bone_rest(i, rests[i])
		skel.set_bone_pose(i, rests[i])
		skin.add_bind(i, rests[i].affine_inverse())
	if _skin_script == null:
		_skin_script = load("res://scripts/fx/skin_sync.gd")
	skel.set_script(_skin_script)
	root.set_meta("skin_bones", paths)
	root.add_child(skel)
	var smi := MeshInstance3D.new()
	smi.name = "Skinned"
	smi.mesh = am
	smi.skin = skin
	root.add_child(smi)
	smi.skeleton = smi.get_path_to(skel)

## ---- Poltergeist v2: gedrehtes Laken (Lathe) mit welligem Saum + Aermel in EINEM Mesh, Geister-Shader
## (Fresnel-Rand, Durchscheinen, Saum-Wabbeln auf der GPU). Kinder fuer animate_ghost: Body, Eye-1/Eye1, Nose.
static var _ghost_mesh: ArrayMesh = null
static var _ghost_mats := {}
static func _ghost_body_mesh() -> ArrayMesh:
	if _ghost_mesh != null:
		return _ghost_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	# Profil (Radius, Hoehe) von oben (Kopfkuppel) nach unten (ausgestellter Saum), Body-Raum
	var prof := [Vector2(0.0, 0.64), Vector2(0.16, 0.61), Vector2(0.29, 0.53), Vector2(0.38, 0.41), Vector2(0.43, 0.26),
		Vector2(0.45, 0.08), Vector2(0.46, -0.12), Vector2(0.5, -0.36), Vector2(0.56, -0.58), Vector2(0.62, -0.78)]
	var seg := 28
	var rings: Array = []
	for i in prof.size():
		var ring := []
		var pr: Vector2 = prof[i]
		for j in seg + 1:
			var a := TAU * j / seg
			var r := pr.x
			var y := pr.y
			if i == prof.size() - 1:
				y += 0.09 * sin(a * 6.0)       # Zipfel-Saum
				r += 0.04 * cos(a * 6.0)
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		rings.append(ring)
	for i in rings.size() - 1:
		for j in seg:
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][j + 1]
			var c: Vector3 = rings[i + 1][j]
			var d: Vector3 = rings[i + 1][j + 1]
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	st.index()   # indiziert, sonst verwirft append_from mit den (indizierten) Aermeln die Koerper-Dreiecke
	var body := st.commit()
	# Aermel als Kapseln dazu (gleiches Material -> 1 Draw)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(body, 0, Transform3D.IDENTITY)
	var cm := CapsuleMesh.new()
	cm.radius = 0.11
	cm.height = 0.5
	cm.radial_segments = 12
	cm.rings = 3
	for side: float in [-1.0, 1.0]:
		var xf := Transform3D(Basis.from_euler(Vector3(-1.05, 0, side * 0.65)), Vector3(side * 0.44, 0.02, -0.14))
		st2.append_from(cm, 0, xf)
	_ghost_mesh = st2.commit()
	return _ghost_mesh

## Geister-Laken (Lathe-Mesh + Geister-Shader) als Kind von parent. Material pro Farbe gecacht.
static func ghost_sheet(parent: Node3D, nm: String, c: Color, pos := Vector3.ZERO, scl := Vector3.ONE, rim := Color(0.45, 0.8, 1.0)) -> MeshInstance3D:
	var key := c.to_html() + rim.to_html()
	if not _ghost_mats.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/ghost.gdshader")
		sm.set_shader_parameter("base", Color(c, 0.8))
		sm.set_shader_parameter("rim", c.lerp(rim, 0.6))
		_ghost_mats[key] = sm
	var mi := MeshInstance3D.new()
	mi.name = nm
	if not _HL:
		mi.mesh = _ghost_body_mesh()
	mi.material_override = _ghost_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

static func spook2(c: Color = Color(0.92, 0.96, 1.0)) -> Node3D:
	var root := Node3D.new()
	root.name = "GhostModel"
	_shadow(root, 0.5)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.9
	root.add_child(body)
	ghost_sheet(body, "Sheet", c)
	# hohle Augen mit Glimmen + "O"-Mund (Nose: waechst beim Aufladen)
	var hole := detail(Color(0.06, 0.03, 0.12), 0.9)
	var glow := detail(Color(0.45, 1.0, 0.95), 0.2, 3.0)
	for side: float in [-1.0, 1.0]:
		var e := sphere(body, "Eye%d" % int(side), 0.085, Vector3(side * 0.15, 0.3, -0.36), hole, Vector3(1, 1.35, 0.5))
		sphere(e, "EyeBulbG", 0.035, Vector3(0, 0.01, -0.04), glow)
	sphere(body, "Nose", 0.075, Vector3(0, 0.08, -0.42), hole, Vector3(1, 1.35, 0.5))
	merge_tree(root)
	return root
