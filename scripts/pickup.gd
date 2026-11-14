extends Node3D
## Chili / water pickup (3D). Owned by Core.
const G := preload("res://scripts/game.gd")
var kind := "chili"
var radius := 0.6
var t := 0.0
var visual: Node3D

func _ready() -> void:
	add_to_group("pickups")
	visual = G.fx("build_chili" if kind == "chili" else "build_water", [])
	if visual == null:
		var m := MeshInstance3D.new()
		if kind == "chili":
			var s := CapsuleMesh.new()
			s.radius = 0.2
			s.height = 0.8
			m.mesh = s
			m.rotation.z = 0.6
			m.material_override = G.mat(Color("ff3020"), 0.8)
		else:
			var c := CylinderMesh.new()
			c.top_radius = 0.25
			c.bottom_radius = 0.25
			c.height = 0.7
			m.mesh = c
			m.material_override = G.mat(Color("40a0ff"), 0.8)
		visual = Node3D.new()
		visual.add_child(m)
	add_child(visual)

func _physics_process(dt: float) -> void:
	t += dt
	if G.fx3d():
		G.fx("animate_pickup", [visual])
	else:
		visual.position.y = 0.6 + sin(t * 4.0) * 0.15
		visual.rotation.y = t * 2.0
	for p in get_tree().get_nodes_in_group("players"):
		if G.dist_xz(p.global_position, global_position) < radius + p.radius:
			p.add_item(kind)
			if p.has_method("_rum"): p._rum("pickup")
			G.fx("burst", [global_position + Vector3.UP * 0.6, Color("ff3020") if kind == "chili" else Color("40a0ff"), 8])
			queue_free()
			return
