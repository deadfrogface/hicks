extends "res://scripts/fx/models_teile/models_2.gd"
## Teil 3 von res://scripts/fx/models.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/models.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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
			sm.emission_energy_multiplier = 0.6 + (1.5 + sin(t * 25.0) * 0.5 if state == 2 else 0.0)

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
		var fl := 0.85 + 0.15 * sin(t * 13.0) * sin(t * 7.3)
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

## Zombie-Varianten: 0 Schlurfer, 1 Kotz-Zombie (dick), 2 Spuck-Zombie, 3 Grab-Zombie (Erde/Moos)
const ZOMBIES := [
	{"skin": Color(0.55, 0.72, 0.45), "shirt": Color(0.45, 0.42, 0.55), "pants": Color(0.25, 0.22, 0.2), "hair": Color(0.2, 0.18, 0.12), "hair_style": 3},
	{"skin": Color(0.62, 0.75, 0.38), "shirt": Color(0.75, 0.72, 0.6), "pants": Color(0.3, 0.3, 0.38), "hair": Color(0.3, 0.25, 0.2), "hair_style": 0, "fat": 0.8, "short_sleeve": true},
	{"skin": Color(0.5, 0.68, 0.55), "shirt": Color(0.55, 0.2, 0.2), "pants": Color(0.2, 0.2, 0.25), "hair": Color(0.12, 0.1, 0.1), "hair_style": 4},
	{"skin": Color(0.6, 0.62, 0.48), "shirt": Color(0.32, 0.28, 0.22), "pants": Color(0.28, 0.24, 0.18), "hair": Color(0.35, 0.32, 0.28), "hair_style": 1, "beard": true},
]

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

static var _pad_spark_mesh: SphereMesh
static var _pad_draft_mesh: CylinderMesh
static var _pad_part_mat: StandardMaterial3D
