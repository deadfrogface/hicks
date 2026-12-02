class_name FxModels
extends "res://scripts/fx/models_teile/models_4.gd"
## Aufgeteilt in 4 Teile unter res://scripts/fx/models_teile (Vererbungskette, Code nur verschoben).
## 3D-Modelle, nur aus Primitiv-Meshes per Code. Ueber Fx.build_*() aufrufen.
## Einheit: 1 = 1 m. Figuren stehen auf y=0, schauen nach -Z.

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
		l.light_energy = rage * (1.5 + sin(t * 12.0) * 0.5)
		l.light_color = Color(1.0, 0.85, 0.3).lerp(Color(1, 0.15, 0.05), rage)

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
