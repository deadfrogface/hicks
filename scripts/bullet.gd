extends Node2D
## Hicks salvo bullet. Owned by Core. Hits nodes in group "enemies".
var vel := Vector2.ZERO
var dmg := 10.0
var life := 1.1
var radius := 5.0
var color := Color.WHITE
var shooter: Node = null
var pid := 0

func _physics_process(dt: float) -> void:
	position += vel * dt
	life -= dt
	var game := get_tree().get_first_node_in_group("game")
	if life <= 0.0 or (game and not game.ARENA.has_point(position)):
		queue_free()
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		var er: float = e.get("radius") if e.get("radius") != null else 16.0
		if e is Node2D and e.global_position.distance_to(global_position) < er + radius:
			if e.has_method("take_damage"):
				e.take_damage(dmg, shooter)
			Fx.burst(global_position, color, 4)
			Sfx.play("hit", global_position)
			queue_free()
			return
	queue_redraw()

func _draw() -> void:
	Fx.draw_bullet(self, pid, vel.normalized())
