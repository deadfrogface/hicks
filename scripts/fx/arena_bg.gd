class_name ArenaBG
extends Node2D
## Arena-Hintergrund. In game.gd: var bg := ArenaBG.new(); bg.rect = Rect2(...); add_child(bg)

@export var rect := Rect2(0, 0, 1280, 720)

func _ready() -> void:
	z_index = -100

func set_rect(r: Rect2) -> void:
	rect = r
	queue_redraw()

func _draw() -> void:
	Fx.draw_arena(self, rect)
