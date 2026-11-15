extends Node3D
## Hicks salvo bullet (3D, flies in x/z). Owned by Core. Hits group "enemies".
const G := preload("res://scripts/game.gd")
var vel := Vector3.ZERO
var dmg := 10.0
var life := 1.1
var radius := 0.2
var color := Color.WHITE
var shooter: Node = null
var pid := 0
var ignore: Node = null   # infected enemy does not hit itself
var pierce := 0           # MEGA-HICKS: passes through this many enemies
var mega := false
var _hit: Array = []

func _ready() -> void:
	add_to_group("bullets")
	var v = G.fx("build_bullet", [pid])
	if v == null:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = radius
		s.height = radius * 2
		m.mesh = s
		m.material_override = G.mat(color, 2.0)
		v = m
	if mega and v is Node3D:
		v.scale = Vector3.ONE * 2.6
	add_child(v)

func _physics_process(dt: float) -> void:
	position += vel * dt
	life -= dt
	var game := get_tree().get_first_node_in_group("game")
	if life <= 0.0 or (game and not game.play_rect.has_point(Vector2(position.x, position.z))):
		queue_free()
		return
	if game and game.versus and game.cover_hit(position):
		G.fx("burst", [global_position, color, 3])
		queue_free()
		return
	if vel.length() > 0.01:
		look_at(global_position + vel, Vector3.UP)
	if game and game.get("versus") == true:   # VERSUS: hit other players
		for q in get_tree().get_nodes_in_group("players"):
			if q.get("pid") == pid or not (q is Node3D): continue
			if G.dist_xz(q.global_position, global_position) < float(q.get("radius")) + radius:
				q.take_damage(game.VS_HIT_DMG * (2.0 if mega else 1.0), shooter if is_instance_valid(shooter) else global_position - vel.normalized())
				G.fx("burst", [global_position, color, 6])
				queue_free()
				return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or e == ignore or _hit.has(e): continue
		var er: float = e.get("radius") if e.get("radius") != null else 0.6
		if G.dist_xz(e.global_position, global_position) < er + radius:
			if is_instance_valid(shooter) and shooter.has_method("deal"):
				shooter.deal(e, dmg)
			elif e.has_method("take_damage"):
				e.take_damage(dmg, shooter)
			G.fx("burst", [global_position, color, 4])
			Sfx.play("hit", global_position)
			if pierce > 0:
				pierce -= 1
				_hit.append(e)
				continue
			queue_free()
			return
