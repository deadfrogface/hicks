extends Node3D
## Popcorn-Tuete: Korn. Fliegt gerade (9 m/s, max 7 m) mit kleinem Huepfer, Treffer r0.5.
## Hooks: Fx.build_popcorn_korn()
const EB := preload("res://scripts/enemies/enemy_base.gd")
var dir := Vector3.FORWARD
var damage := 0.5
var speed := 9.0
var t := 0.0
var _y0 := 0.9

func _ready() -> void:
	_y0 = position.y
	var f := EB.al("Fx")
	var v = f.build_popcorn_korn() if f and f.has_method("build_popcorn_korn") else null
	if v is Node3D:
		add_child(v)
	else:
		var mi := MeshInstance3D.new()
		if not FxModels._HL: mi.mesh = EB.sphere(0.15)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.95, 0.75)
		mi.material_override = m
		add_child(mi)

func _physics_process(delta: float) -> void:
	t += delta
	if t * speed > 7.0:
		queue_free()
		return
	global_position += dir * speed * delta
	global_position.y = _y0 + absf(sin(t * 9.0)) * 0.4
	rotation.x += delta * 12.0
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("dead") == true or p.is_in_group("downed"): continue
		if EB.flat(p.global_position - global_position).length() < 0.5:
			EB.hurt_player(p, damage, dir * 4.0)
			EB.call_al("Fx", "burst", [global_position, Color(1, 0.95, 0.75), 4])
			queue_free()
			return
