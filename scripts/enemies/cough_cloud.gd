extends Node2D
## Hustenwolke: treibt langsam, waechst, schadet Spielern bei Kontakt.
const EB := preload("res://scripts/enemies/enemy_base.gd")
var vel := Vector2.ZERO
var life := 3.0
var r := 10.0
var damage := 1.0
var _hit := {}
var _t := 0.0

func _ready() -> void:
	add_to_group("enemy_projectiles")

func _physics_process(delta: float) -> void:
	_t += delta
	position += vel * delta
	vel = vel.move_toward(Vector2.ZERO, 60.0 * delta)
	r = minf(r + 14.0 * delta, 34.0)
	life -= delta
	if life <= 0:
		queue_free()
		return
	for p in get_tree().get_nodes_in_group("players"):
		if _hit.has(p) or not is_instance_valid(p): continue
		if global_position.distance_to(p.global_position) < r + 10.0:
			_hit[p] = true
			EB.hurt_player(p, damage, self)
	queue_redraw()

func _draw() -> void:
	var f := EB.al("Fx")
	if f and f.has_method("draw_cough_cloud"):
		f.draw_cough_cloud(self, r, clampf(life, 0.0, 1.0))
		return
	var a := clampf(life, 0.0, 1.0) * 0.7
	for i in 5:
		var ang := _t * 1.5 + i * TAU / 5.0
		draw_circle(Vector2(cos(ang), sin(ang)) * r * 0.45, r * 0.6, Color(0.55, 0.75, 0.35, a * 0.6))
	draw_circle(Vector2.ZERO, r * 0.7, Color(0.65, 0.85, 0.4, a))
