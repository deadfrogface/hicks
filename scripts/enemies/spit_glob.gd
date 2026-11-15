extends Node3D
## Spuck-Lama-Batzen: fliegt im Bogen zum Ziel (Schatten warnt), platscht, hinterlaesst Pfuetze.
const EB := preload("res://scripts/enemies/enemy_base.gd")
var from := Vector3.ZERO
var to := Vector3.ZERO
var flight := 0.9
var height := 4.0
var damage := 1.0
var t := 0.0
var landed := false
var glob: Node3D
var puddle: Node3D
var marker: MeshInstance3D
var tick := 0.0
const PUDDLE_R := 1.3
const PUDDLE_LIFE := 3.0
const COL := Color(0.75, 0.95, 0.55)

static func _mat(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if c.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", 1.6)
	top_level = true
	global_position = Vector3(to.x, 0.0, to.z)
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = PUDDLE_R
	cm.bottom_radius = PUDDLE_R
	cm.height = 0.02
	if not FxModels._HL: marker.mesh = cm
	marker.material_override = _mat(Color(COL.r, COL.g, COL.b, 0.35), true)
	marker.position.y = 0.03
	add_child(marker)
	var f := EB.al("Fx")
	if f and f.has_method("build_spit_glob"):
		glob = f.build_spit_glob()
	else:
		var gm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.3
		sm.height = 0.6
		if not FxModels._HL: gm.mesh = sm
		gm.material_override = _mat(COL)
		glob = gm
	glob.top_level = true
	add_child(glob)
	glob.global_position = from

func _physics_process(delta: float) -> void:
	t += delta
	if not landed:
		var k := clampf(t / flight, 0.0, 1.0)
		var p := from.lerp(Vector3(to.x, 0.2, to.z), k)
		p.y += sin(k * PI) * height
		glob.global_position = p
		marker.scale = Vector3.ONE * (0.5 + 0.5 * k)
		if k >= 1.0: _land()
		return
	tick -= delta
	if tick <= 0.0:
		tick = 0.4
		for pl in get_tree().get_nodes_in_group("players"):
			if pl is Node3D and not pl.is_in_group("downed") and pl.get("dead") != true:
				var d: Vector3 = pl.global_position - global_position
				d.y = 0.0
				if d.length() < PUDDLE_R and pl.global_position.y < 1.0:
					EB.hurt_player(pl, 0.4, self)
					EB.call_al("Sfx", "play", ["puddle_step", global_position])
	if t > PUDDLE_LIFE - 0.5:
		var fade := maxf(0.0, (PUDDLE_LIFE - t) * 2.0)
		if puddle: EB.call_al("Fx", "set_spit_puddle_fade", [puddle, fade])
		else: marker.scale = Vector3.ONE * fade
	if t > PUDDLE_LIFE: queue_free()

func _land() -> void:
	landed = true
	t = 0.0
	tick = 0.4
	glob.queue_free()
	var f := EB.al("Fx")
	if f and f.has_method("build_spit_puddle"):
		puddle = f.build_spit_puddle(PUDDLE_R)
		add_child(puddle)
		marker.visible = false
	else:
		marker.material_override = _mat(Color(COL.r * 0.8, COL.g * 0.8, COL.b * 0.6, 0.75))
		marker.scale = Vector3.ONE
	if f and f.has_method("spit_splash"): f.spit_splash(global_position)
	else: EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, COL, 12])
	EB.call_al("Sfx", "play", ["puddle_splat", global_position])
	for pl in get_tree().get_nodes_in_group("players"):
		if pl is Node3D and not pl.is_in_group("downed"):
			var d: Vector3 = pl.global_position - global_position
			d.y = 0.0
			if d.length() < PUDDLE_R:
				EB.hurt_player(pl, damage, self)
				if pl.get("pid") != null:
					EB.call_al("Inputs", "rumble_event", [pl.pid, "spit_hit"])
