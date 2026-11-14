extends Node2D
## Chili / water pickup. Owned by Core. Fx.draw_pickup(ci, kind, t) if Art provides it.
var kind := "chili"
var radius := 14.0
var t := 0.0

func _ready() -> void:
	add_to_group("pickups")

func _physics_process(dt: float) -> void:
	t += dt
	queue_redraw()
	for p in get_tree().get_nodes_in_group("players"):
		if p.global_position.distance_to(global_position) < radius + p.radius:
			p.add_item(kind)
			Fx.burst(global_position, Color("ff3020") if kind == "chili" else Color("40a0ff"), 8)
			queue_free()
			return

func _draw() -> void:
	draw_set_transform(Vector2(0, sin(t * 4.0) * 3.0))
	if kind == "chili": Fx.draw_chili(self)
	else: Fx.draw_water(self)
