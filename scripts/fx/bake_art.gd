extends SceneTree
## Rendert die Code-Grafik mit Godot zu PNGs in res://art/ (Icon, Sprites).
## Start (braucht Display, nicht headless):
##   godot --path . --rendering-driver opengl3 --script res://scripts/fx/bake_art.gd

const FxScript := preload("res://scripts/fx/fx.gd")
var fx: Node
var vp: SubViewport
var holder: Node2D
var jobs: Array = []
var frame := 0

func _init() -> void:
	fx = FxScript.new()
	fx.name = "Fx"
	root.add_child(fx)
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	holder = Node2D.new()
	vp.add_child(holder)
	# name, size, scale, draw-callable
	jobs = [
		["icon", 512, 9.0, func(ci): _icon(ci)],
		["player_1", 128, 1.9, func(ci): fx.draw_player(ci, 0, Vector2.RIGHT, 0.0, 0.0)],
		["player_2", 128, 1.9, func(ci): fx.draw_player(ci, 1, Vector2.RIGHT, 0.0, 0.0)],
		["player_3", 128, 1.9, func(ci): fx.draw_player(ci, 2, Vector2.RIGHT, 0.0, 0.0)],
		["player_4", 128, 1.9, func(ci): fx.draw_player(ci, 3, Vector2.RIGHT, 0.0, 0.0)],
		["bear", 128, 2.0, func(ci): fx.draw_bear(ci, 0.5)],
		["ghost", 128, 2.2, func(ci): fx.draw_ghost(ci, 0.4, false)],
		["boss", 256, 1.2, func(ci): fx.draw_diaphragm(ci, 1.0, 0.3)],
		["chili", 64, 2.0, func(ci): fx.draw_chili(ci)],
		["water", 64, 2.0, func(ci): fx.draw_water(ci)],
	]

func _icon(ci: CanvasItem) -> void:
	ci.draw_circle(Vector2.ZERO, 27.0, Color(0.06, 0.03, 0.08))
	ci.draw_circle(Vector2.ZERO, 25.0, Color(0.2, 0.13, 0.24))
	fx.draw_player(ci, 0, Vector2(1, -0.3), 0.55, 0.9)
	ci.draw_set_transform(Vector2(-14, -16), -0.3, Vector2(0.4, 0.4))
	ci.draw_string_outline(ThemeDB.fallback_font, Vector2(-30, 0), "HICKS!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0.06, 0.03, 0.08))
	ci.draw_string(ThemeDB.fallback_font, Vector2(-30, 0), "HICKS!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _process(_d: float) -> bool:
	frame += 1
	var idx := (frame - 6) / 3
	if frame < 6:
		return false
	var sub := (frame - 6) % 3
	if idx >= jobs.size():
		print("BAKE_OK ", jobs.size(), " PNGs in res://art/")
		return true
	var j: Array = jobs[idx]
	if sub == 0:
		vp.size = Vector2i(j[1], j[1])
		holder.position = Vector2(j[1], j[1]) / 2.0 + Vector2(0, -4) * j[2]
		holder.scale = Vector2(j[2], j[2])
		for c in holder.get_signal_connection_list("draw"):
			holder.draw.disconnect(c.callable)
		var cb: Callable = j[3]
		holder.draw.connect(func(): cb.call(holder))
		holder.queue_redraw()
	elif sub == 2:
		var img := vp.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://art/%s.png" % j[0]))
	return false
