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

static func make(pos: Vector3, color: Color, n: int, power: float, smoke: bool) -> Node3D:
	if DisplayServer.get_name() == "headless":
		# Dummy-Renderer kann keine Partikel-MultiMeshes -> leerer Platzhalter
		var dummy := Node3D.new()
		dummy.position = pos
		_autofree(dummy, 0.5)
		return dummy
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
	var m := SphereMesh.new()
	m.radius = 0.12 * (2.5 if smoke else 1.0) * sqrt(power)
	m.height = m.radius * 2.0
	m.radial_segments = 8
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	p.mesh = m
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5 if smoke else 1.0))
	curve.add_point(Vector2(1, 1.6 if smoke else 0.0))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, color.lightened(0.4))
	g.set_color(1, Color(color, 0.0))
	p.color_ramp = g
	p.emitting = true
	_autofree(p, p.lifetime + 0.3)
	return p

static func ring(pos: Vector3, color: Color, radius: float, life := 0.4) -> Node3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	if DisplayServer.get_name() != "headless":
		mi.mesh = t
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.15, 0)
	mi.scale = Vector3.ONE * 0.1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.ready.connect(func():
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(m, "albedo_color:a", 0.0, life)
		tw.chain().tween_callback(mi.queue_free))
	return mi

static func flash_light(pos: Vector3, color: Color, range_m: float) -> Node3D:
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 1.0, 0)
	l.light_color = color
	l.omni_range = range_m
	l.light_energy = 4.0
	l.ready.connect(func():
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.0, 0.3)
		tw.tween_callback(l.queue_free))
	return l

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
	lb.ready.connect(func():
		lb.scale = Vector3.ONE * 1.6
		var tw := lb.create_tween().set_parallel(true)
		tw.tween_property(lb, "scale", Vector3.ONE, 0.12)
		tw.tween_property(lb, "position:y", lb.position.y + 0.8, 0.7)
		tw.tween_property(lb, "modulate:a", 0.0, 0.3).set_delay(0.4)
		tw.chain().tween_callback(lb.queue_free))
	return lb
