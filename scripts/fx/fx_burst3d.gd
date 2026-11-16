class_name FxBurst3D
extends RefCounted
## 3D-Einweg-Effekte mit CPUParticles3D (laeuft im Compatibility-Renderer und headless).

static func _autofree(n: Node, t: float) -> void:
	var tm := Timer.new()
	tm.wait_time = t
	tm.one_shot = true
	tm.autostart = true
	tm.timeout.connect(n.queue_free)
	n.add_child(tm)

## Perf: Mesh/Material/Kurve pro Variante einmal bauen statt pro Burst; Gradient pro Farbe cachen.
## Max. MAX_LIVE gleichzeitige Bursts, darueber werden kleine Bursts verworfen bzw. Partikel reduziert.
const MAX_LIVE := 48
## Perf-Budget nach Splitscreen-Views (Fx._perf_tick setzt views): ab 3 Views weniger Bursts/Partikel/Blitzlichter.
const MAX_LIVE_LITE := 22
const MAX_FLASH := 4
const MAX_FLASH_LITE := 2
static var views := 1
static var _live := 0
static var _flash_live := 0

static func lite() -> bool:
	return views >= 3 or Gfx.force_lite()

static func max_live() -> int:
	return MAX_LIVE_LITE if lite() else MAX_LIVE
static var _meshes := {}
static var _curves := {}
static var _grads := {}
static var _mat: StandardMaterial3D

static func _mesh(smoke: bool, power: float) -> SphereMesh:
	var r := snappedf(0.12 * (2.5 if smoke else 1.0) * sqrt(power), 0.02)
	var key := "%s%.2f" % [smoke, r]
	if _meshes.has(key):
		return _meshes[key]
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m := SphereMesh.new()
	m.radius = maxf(r, 0.04)
	m.height = m.radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	m.material = _mat
	_meshes[key] = m
	return m

static func _curve(smoke: bool) -> Curve:
	if not _curves.has(smoke):
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.5 if smoke else 1.0))
		curve.add_point(Vector2(1, 1.6 if smoke else 0.0))
		_curves[smoke] = curve
	return _curves[smoke]

static func _grad(color: Color) -> Gradient:
	var key := color.to_html()
	if not _grads.has(key):
		if _grads.size() > 96:
			_grads.clear()
		var g := Gradient.new()
		g.set_color(0, color.lightened(0.4))
		g.set_color(1, Color(color, 0.0))
		_grads[key] = g
	return _grads[key]

static func _dec() -> void:
	_live = maxi(0, _live - 1)

static func make(pos: Vector3, color: Color, n: int, power: float, smoke: bool) -> Node3D:
	var cap := max_live()
	if DisplayServer.get_name() == "headless" or (_live >= cap and n < 20) or _live >= cap * 2:
		# Dummy-Renderer bzw. Budget voll -> leerer Platzhalter
		var dummy := Node3D.new()
		dummy.position = pos
		_autofree(dummy, 0.1)
		return dummy
	if lite():
		n = maxi(2, int(n * 0.55))
	if _live > cap / 2:
		n = maxi(2, n / 2)
	_live += 1
	var p := CPUParticles3D.new()
	p.position = pos + Vector3(0, 0.5, 0)
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(n, 1)
	p.lifetime = 1.2 if smoke else 0.55
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, 1.5, 0) if smoke else Vector3(0, -12, 0)
	p.initial_velocity_min = 2.0 * power * (0.4 if smoke else 1.0)
	p.initial_velocity_max = 8.0 * power * (0.4 if smoke else 1.0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	if not FxModels._HL: p.mesh = _mesh(smoke, power)
	p.scale_amount_curve = _curve(smoke)
	p.color_ramp = _grad(color)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("fx_budgeted", true)
	p.emitting = true
	p.tree_exited.connect(FxBurst3D._dec)
	_autofree(p, p.lifetime + 0.3)
	return p

static var _torus: TorusMesh
static func ring(pos: Vector3, color: Color, radius: float, life := 0.4) -> Node3D:
	var mi := MeshInstance3D.new()
	if _torus == null:
		_torus = TorusMesh.new()
		_torus.inner_radius = 0.85
		_torus.outer_radius = 1.0
		_torus.rings = 24
		_torus.ring_segments = 6
	if DisplayServer.get_name() != "headless":
		mi.mesh = _torus
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.15, 0)
	mi.scale = Vector3.ONE * 0.1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.ready.connect(FxBurst3D._ring_go.bind(mi, m, radius, life))
	return mi

static func _ring_go(mi: MeshInstance3D, m: StandardMaterial3D, radius: float, life: float) -> void:
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)

static func _flash_dec() -> void:
	_flash_live = maxi(0, _flash_live - 1)

## Blitz: leuchtendes Billboard statt echtem OmniLight. Ein neues Punktlicht zwingt den Compatibility-Renderer zu
## neuen Shader-Varianten (Kompilier-Haenger bei JEDEM Hicks auf Laptops) und zeichnet alles in Reichweite erneut.
## Das Sprite sieht aehnlich aus (heller Glutball), kostet aber nur 1 Draw und keine Kompilierung.
static var _glow_tex: GradientTexture2D
static func flash_light(pos: Vector3, color: Color, range_m: float) -> Node3D:
	if _flash_live >= (MAX_FLASH_LITE if lite() else MAX_FLASH):
		var dummy := Node3D.new()
		dummy.position = pos
		_autofree(dummy, 0.1)
		return dummy
	_flash_live += 1
	if _glow_tex == null:
		_glow_tex = GradientTexture2D.new()
		_glow_tex.width = 64
		_glow_tex.height = 64
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.add_point(0.35, Color(1, 1, 1, 0.35))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
		_glow_tex.gradient = g
	var sp := Sprite3D.new()
	sp.name = "FxFlash"
	sp.texture = _glow_tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.no_depth_test = false
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.modulate = Color(color.lightened(0.3), 0.75)
	sp.pixel_size = clampf(range_m, 2.0, 8.0) * 0.55 / 64.0   # Durchmesser ~ 0.55 x Lichtreichweite
	sp.position = pos + Vector3(0, 0.8, 0)
	sp.tree_exited.connect(FxBurst3D._flash_dec)
	sp.ready.connect(FxBurst3D._flash_go.bind(sp))
	return sp

static func _flash_go(sp: Sprite3D) -> void:
	var tw := sp.create_tween()
	tw.tween_property(sp, "modulate:a", 0.0, 0.22)
	tw.tween_callback(sp.queue_free)

static func _light_go(l: OmniLight3D) -> void:
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.3)
	tw.tween_callback(l.queue_free)

static func pop_text(pos: Vector3, text: String, color: Color) -> Node3D:
	var lb := Label3D.new()
	lb.text = text
	lb.modulate = color
	lb.outline_modulate = Color(0.06, 0.03, 0.08)
	lb.font_size = 96
	lb.outline_size = 24
	lb.pixel_size = 0.006
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.position = pos + Vector3(randf_range(-0.2, 0.2), 1.4, 0)
	lb.ready.connect(FxBurst3D._text_go.bind(lb))
	return lb

static func _text_go(lb: Label3D) -> void:
	lb.scale = Vector3.ONE * 1.6
	var tw := lb.create_tween().set_parallel(true)
	tw.tween_property(lb, "scale", Vector3.ONE, 0.12)
	tw.tween_property(lb, "position:y", lb.position.y + 0.8, 0.7)
	tw.tween_property(lb, "modulate:a", 0.0, 0.3).set_delay(0.4)
	tw.chain().tween_callback(lb.queue_free)
