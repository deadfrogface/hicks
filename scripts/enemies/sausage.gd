extends Node3D
## Wurst vom Grillmeister: fliegt im Bogen, Bodenmarker warnt, Einschlag r 1.1.
## Hooks: Fx.build_sausage() / Sfx "sausage_land"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const R := 1.1
var from := Vector3.ZERO
var to := Vector3.ZERO
var flight := 0.9
var height := 4.5
var damage := 0.8
var t := 0.0
var wurst: Node3D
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
	mm.albedo_color = Color(1, 0.35, 0.1, 0.35)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm
	marker.position.y = 0.03
	add_child(marker)
	var f := EB.al("Fx")
	if f and f.has_method("build_sausage"):
		wurst = f.build_sausage()
	else:
		var gm := MeshInstance3D.new()
		var cap := CapsuleMesh.new(); cap.radius = 0.14; cap.height = 0.7
		if not FxModels._HL: gm.mesh = cap
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.65, 0.3, 0.15)
		gm.material_override = sm
		wurst = gm
	wurst.top_level = true
	add_child(wurst)
	wurst.global_position = from

func _physics_process(delta: float) -> void:
	t += delta
	var k := clampf(t / flight, 0.0, 1.0)
	var p := from.lerp(Vector3(to.x, 0.2, to.z), k)
	p.y += sin(k * PI) * height
	wurst.global_position = p
	wurst.rotation.z += delta * 12.0
	marker.scale = Vector3.ONE * (0.5 + 0.5 * k)
	if k < 1.0: return
	for pl in get_tree().get_nodes_in_group("players"):
		if pl is Node3D and not pl.is_in_group("downed") and pl.get("dead") != true:
			var d: Vector3 = pl.global_position - global_position
			d.y = 0.0
			if d.length() < R + 0.3:
				EB.hurt_player(pl, damage, self)
	EB.call_al("Sfx", "play", ["sausage_land", global_position])
	EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, Color(0.8, 0.4, 0.15), 10])
	queue_free()
