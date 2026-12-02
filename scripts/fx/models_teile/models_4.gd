extends "res://scripts/fx/models_teile/models_3.gd"
## Teil 4 von res://scripts/fx/models.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/models.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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

static func friend(pid: int, color: Color) -> Node3D:
	var o: Dictionary = (FRIENDS[pid % FRIENDS.size()] as Dictionary).duplicate()
	o["shirt"] = color
	var root := humanoid(o)
	root.name = "PlayerModel"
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
