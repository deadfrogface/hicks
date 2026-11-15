extends Node3D
## Softeis-Kugel der Kanone: Bogenflug, Bodenmarker, Einschlag r 1.3 -> frost + kleiner Schaden, Eispfuetze 5 s.
## Hooks: Fx.build_softeis_blob() / Sfx "softeis_splat"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const PATCH := preload("res://scripts/enemies/ice_patch.gd")
const R := 1.3
var from := Vector3.ZERO
var to := Vector3.ZERO
var flight := 0.85
var height := 3.5
var damage := 0.4
var freeze := 1.0
var t := 0.0
var blob: Node3D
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
	mm.albedo_color = Color(0.6, 0.85, 1.0, 0.4)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm
	marker.position.y = 0.03
	add_child(marker)
	var f := EB.al("Fx")
	if f and f.has_method("build_softeis_blob"): blob = f.build_softeis_blob()
	if not (blob is Node3D):
		var gm := MeshInstance3D.new()
		if not FxModels._HL: gm.mesh = EB.sphere(0.32)
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color(1.0, 0.85, 0.9)
		gm.material_override = sm
		blob = gm
	blob.top_level = true
	add_child(blob)
	blob.global_position = from

func _physics_process(delta: float) -> void:
	t += delta
	var k := clampf(t / flight, 0.0, 1.0)
	var p := from.lerp(Vector3(to.x, 0.2, to.z), k)
	p.y += sin(k * PI) * height
	blob.global_position = p
	marker.scale = Vector3.ONE * (0.5 + 0.5 * k)
	if k < 1.0: return
	for pl in get_tree().get_nodes_in_group("players"):
		if pl is Node3D and is_instance_valid(pl) and not pl.is_in_group("downed") and pl.get("dead") != true:
			var d: Vector3 = pl.global_position - global_position
			d.y = 0.0
			if d.length() < R + 0.3:
				EB.hurt_player(pl, damage, self)
				if pl.has_method("frost"): pl.frost(freeze)
				EB.call_al("Fx", "pop_text", [pl.global_position + Vector3.UP * 2.0, "BRAINFREEZE!", Color(0.6, 0.9, 1.0)])
	var pt: Node3D = PATCH.new()
	pt.size = Vector2(R * 2.4, R * 2.4)
	pt.life = 5.0
	pt.position = Vector3(global_position.x, 0.0, global_position.z)
	get_parent().add_child(pt)
	EB.call_al("Sfx", "play", ["softeis_splat", global_position])
	EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, Color(1.0, 0.85, 0.9), 12])
	queue_free()
