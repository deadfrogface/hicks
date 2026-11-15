extends Node3D
## Animiert das Pfefferminz-Geist-Modell selbst + rieselnde Schneeflocken.
func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 1.4
	p.local_coords = false
	p.position = Vector3(0, 0.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.direction = Vector3.DOWN
	p.spread = 30.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0, -0.6, 0)
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	var m := BoxMesh.new()
	m.size = Vector3(0.07, 0.07, 0.07)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not FxModels._HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(g.get_point_count() - 1, Color(0.7, 1.0, 0.95, 0.0))
	p.color_ramp = g
	add_child(p)

func _process(_d: float) -> void:
	Fx.animate_mint_ghost(self)
