extends Node3D
## Eiskoenig wirft Kugel-Kumpel: Bogenflug mit Marker, Einschlag r 1.0 (0.5 Schaden), dann schluepft ein Kugel-Kumpel.
const EB := preload("res://scripts/enemies/enemy_base.gd")
const R := 1.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var flight := 1.0
var height := 5.0
var damage := 0.5
var tier := 2
var spawner: Node = null
var t := 0.0
var ball: Node3D
var marker: MeshInstance3D

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", R + 0.3)
	top_level = true
	global_position = Vector3(to.x, 0.0, to.z)
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = R; cm.bottom_radius = R; cm.height = 0.02
	if not FxModels._HL: marker.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.75, 0.85, 0.4)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm
	marker.position.y = 0.03
	add_child(marker)
	var f := EB.al("Fx")
	if f and f.has_method("build_kugel_kumpel"): ball = f.build_kugel_kumpel([0.38, 0.55, 0.8][tier - 1], randi() % 6)
	if not (ball is Node3D):
		var gm := MeshInstance3D.new()
		if not FxModels._HL: gm.mesh = EB.sphere(0.5)
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color(1.0, 0.75, 0.82)
		gm.material_override = sm
		ball = gm
	ball.top_level = true
	add_child(ball)
	ball.global_position = from

func _physics_process(delta: float) -> void:
	t += delta
	var k := clampf(t / flight, 0.0, 1.0)
	var p := from.lerp(Vector3(to.x, 0.0, to.z), k)
	p.y += sin(k * PI) * height
	ball.global_position = p
	ball.rotation.x -= delta * 10.0
	marker.scale = Vector3.ONE * (0.5 + 0.5 * k)
	if k < 1.0: return
	for pl in get_tree().get_nodes_in_group("players"):
		if pl is Node3D and is_instance_valid(pl) and not pl.is_in_group("downed") and pl.get("dead") != true:
			if EB.flat(pl.global_position - global_position).length() < R + 0.3:
				EB.hurt_player(pl, damage, self)
	EB.call_al("Sfx", "play", ["scoop_spawn", global_position])
	EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, Color(1.0, 0.8, 0.9), 10])
	if is_instance_valid(spawner) and spawner.has_method("spawn_scoop"):
		spawner.spawn_scoop(Vector3(global_position.x, 0.0, global_position.z), tier)
	queue_free()
