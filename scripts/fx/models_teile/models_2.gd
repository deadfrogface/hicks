extends "res://scripts/fx/models_teile/models_1.gd"
## Teil 2 von res://scripts/fx/models.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/models.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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
	sm.set_shader_parameter("tiles", size / 1.5)
	sm.set_shader_parameter("col_a", Color(0.6, 0.58, 0.52))
	sm.set_shader_parameter("col_b", Color(0.32, 0.5, 0.48))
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
		(glob.material_override as StandardMaterial3D).emission_energy_multiplier = 0.9 + (3.0 + sin(t * 30.0) if state == 1 else 0.0)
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
