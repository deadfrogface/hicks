extends Node3D
## Story-Intro-Ausstattung (Imbiss-Raum aus scripts/ui/intro.gd): Haengelampen mit Lichtkegeln, Neon-Rahmen,
## Spiess-Dampf, Staub im Licht, Nacht-Strasse hinter der Tuer (Mond, Laterne, Haeuser-Silhouetten).
## Einbau (intro.gd, nach dem Licht-Block in _build): _stage.add_child(Fx.build_intro_dressing())
## Die Lichtkegel folgen den OmniLights der Buehne (Flackern beim Zombie-Auftritt).
const LAMP_X := [-2.5, 2.5]
const LAMP_Y := 3.8
const LAMP_Z := 0.5
var _cones: Array = []      # [MeshInstance3D, StandardMaterial3D, x]
var _lamps: Array = []      # Bulb-Materialien
var _t := 0.0

func _ready() -> void:
	name = "IntroDressing"
	_build()

func _build() -> void:
	var solid := Node3D.new()
	solid.name = "Solid"
	add_child(solid)
	var ink := FxModels.toon(Color(0.12, 0.1, 0.14))
	var shade_m := FxModels.toon(Color(0.2, 0.42, 0.38))
	for x: float in LAMP_X:
		var cord := FxModels.cyl(solid, "Cord", 0.015, 0.015, 1.2, Vector3(x, LAMP_Y + 0.75, LAMP_Z), ink)
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := FxModels.cyl(solid, "Shade", 0.12, 0.42, 0.3, Vector3(x, LAMP_Y + 0.2, LAMP_Z), shade_m)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Neon-Rahmen um den SCHARF-IMBISS-Schriftzug (Label in intro.gd bei (-2.8, 3.6, -4.4))
	var neon := FxModels.mat(Color(1.0, 0.25, 0.45), 0.3, 2.6)
	var fr := [[Vector3(6.2, 0.06, 0.06), Vector3(-2.8, 4.12, -4.47)], [Vector3(6.2, 0.06, 0.06), Vector3(-2.8, 3.08, -4.47)],
		[Vector3(0.06, 1.1, 0.06), Vector3(-5.9, 3.6, -4.47)], [Vector3(0.06, 1.1, 0.06), Vector3(0.3, 3.6, -4.47)]]
	for f: Array in fr:
		var b := FxModels.box(self, "Neon", f[0], f[1], neon)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fliesen-Zierleiste ueber der Theke (gruen) + Abzugshaube ueber dem Spiess
	FxModels.box(solid, "TileTrim", Vector3(12, 0.1, 0.06), Vector3(0, 1.25, -4.42), FxModels.toon(Color(0.25, 0.55, 0.45)))
	var hood := FxModels.cyl(solid, "Hood", 0.35, 0.85, 0.5, Vector3(-4.8, 3.3, -3.9), FxModels.toon(Color(0.62, 0.64, 0.68)))
	hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	FxModels.cyl(solid, "Duct", 0.2, 0.2, 1.0, Vector3(-4.8, 4.0, -3.9), FxModels.toon(Color(0.55, 0.57, 0.6)))
	_night(solid)
	FxModels.outline(solid, FxModels.OL_PROP)
	if FxModels._HL:
		return
	# Lichtkegel (additiv, ohne Schatten), Glueh-Birne
	for x: float in LAMP_X:
		var cm := StandardMaterial3D.new()
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.albedo_color = Color(1.0, 0.85, 0.55, 0.07)
		cm.disable_receive_shadows = true
		var cone := FxModels.cyl(self, "Cone", 0.3, 2.1, LAMP_Y, Vector3(x, LAMP_Y * 0.5, LAMP_Z), cm)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cones.append([cone, cm, x])
		var bm := FxModels.mat(Color(1.0, 0.92, 0.7), 0.2, 3.0)
		var bulb := FxModels.sphere(self, "Bulb", 0.11, Vector3(x, LAMP_Y + 0.02, LAMP_Z), bm)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lamps.append(bm)
	add_child(_spit_steam(Vector3(-4.8, 2.7, -3.9)))
	add_child(_dust())

## Nacht-Strasse hinter der Tuer (x > 6.1): sichtbar, wenn die Tuer auffliegt; Zombies laufen davor.
func _night(solid: Node3D) -> void:
	var sky := FxModels.mat(Color(0.1, 0.12, 0.3), 1.0)
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bg := FxModels.box(self, "NightSky", Vector3(0.1, 9.0, 16.0), Vector3(14.0, 3.5, 0.5), sky)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var moon := FxModels.mat(Color(1.0, 0.95, 0.75), 0.5, 1.6)
	var mo := FxModels.sphere(self, "Moon", 0.55, Vector3(13.6, 3.3, -3.6), moon)
	mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var house := FxModels.toon(Color(0.07, 0.06, 0.12))
	var hs := [[Vector3(1.0, 2.4, 2.2), Vector3(13.2, 1.2, -5.6)], [Vector3(1.0, 2.9, 1.8), Vector3(13.2, 1.45, -1.9)], [Vector3(1.0, 2.2, 2.4), Vector3(13.2, 1.1, 0.4)]]
	var win := FxModels.mat(Color(1.0, 0.8, 0.35), 0.4, 1.4)
	for i in hs.size():
		var h: Array = hs[i]
		FxModels.box(solid, "House%d" % i, h[0], h[1], house)
		var hp: Vector3 = h[1]
		var hsz: Vector3 = h[0]
		for k in 2:
			var w := FxModels.box(self, "HWin", Vector3(0.05, 0.35, 0.3), Vector3(hp.x - 0.52, hp.y + hsz.y * 0.2 - k * 0.8, hp.z + (0.4 if k == 0 else -0.4)), win)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var street := FxModels.toon(Color(0.12, 0.12, 0.18))
	var st := FxModels.box(solid, "Street", Vector3(8.0, 0.1, 16.0), Vector3(10.1, -0.06, 0.5), street)
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Strassenlaterne
	var pole := FxModels.toon(Color(0.15, 0.15, 0.2))
	FxModels.cyl(solid, "Pole", 0.06, 0.08, 3.6, Vector3(10.6, 1.8, -3.2), pole)
	FxModels.box(solid, "Arm", Vector3(0.7, 0.08, 0.08), Vector3(10.3, 3.6, -3.2), pole)
	var head := FxModels.box(self, "LampHead", Vector3(0.3, 0.12, 0.2), Vector3(10.0, 3.52, -3.2), FxModels.mat(Color(0.75, 0.9, 1.0), 0.3, 2.4))
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sl := OmniLight3D.new()
	sl.name = "StreetLight"
	sl.position = Vector3(10.0, 3.2, -3.0)
	sl.light_color = Color(0.55, 0.7, 1.0)
	sl.light_energy = 1.6
	sl.omni_range = 7.0
	sl.shadow_enabled = false
	add_child(sl)

func _spit_steam(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "SpitSteam"
	p.position = pos
	p.amount = 10
	p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.mesh = _puff(0.16)
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.96, 0.9, 0.28))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.5))
	cv.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = cv
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.position = Vector3(0, 2.0, 0.3)
	p.amount = 40
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(5.0, 1.6, 3.0)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.08
	var m := QuadMesh.new()
	m.size = Vector2(0.025, 0.025)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	m.material = mt
	p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.9, 0.7, 0.0))
	g.add_point(0.5, Color(1, 0.9, 0.7, 0.55))
	g.set_color(g.get_point_count() - 1, Color(1, 0.9, 0.7, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

static func _puff(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 8
	m.rings = 4
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	return m

## Kegel + Birne folgen der Helligkeit der Deckenlicht-OmniLights (gleiche x-Position) der Buehne
func _process(d: float) -> void:
	_t += d
	var par := get_parent()
	if par == null:
		return
	for i in _cones.size():
		var c: Array = _cones[i]
		var e := 1.4
		for ch in par.get_children():
			var ol := ch as OmniLight3D
			if ol and absf(ol.position.x - float(c[2])) < 0.3 and absf(ol.position.y - LAMP_Y) < 0.3:
				e = ol.light_energy
				break
		var k := clampf(e / 1.4, 0.0, 1.2)
		var cm := c[1] as StandardMaterial3D
		var col := cm.albedo_color
		col.a = 0.07 * k
		cm.albedo_color = col
		var bm := _lamps[i] as StandardMaterial3D
		bm.emission_energy_multiplier = 0.4 + 2.6 * k
