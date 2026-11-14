extends Control
## Game Over, wenn alle Spieler tot sind. X = neu starten.

var had_players := false
var t := 0.0
var wave := 0
var cooldown := 0.0
var score := 0
var record := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _process(delta: float) -> void:
	t += delta
	if not visible:
		var players := get_tree().get_nodes_in_group("players")
		var alive := 0
		for p in players:
			var dead := bool(UiUtil.prop(p, ["dead", "is_dead"], false)) or float(UiUtil.prop(p, ["hp"], 1.0)) <= 0.0
			if not dead and not p.is_queued_for_deletion():
				alive += 1
		if players.size() > 0:
			had_players = true
		if had_players and alive == 0:
			_show()
		return
	cooldown -= delta
	queue_redraw()
	if cooldown <= 0.0 and UiUtil.any_pressed("confirm"):
		get_tree().paused = false
		get_tree().reload_current_scene()

func _show() -> void:
	visible = true
	cooldown = 1.0
	var hud := get_parent().get_node_or_null("HUD")
	if hud:
		wave = int(hud.get("wave"))
	var g := UiUtil.game()
	score = int(g.total_score()) if g and g.has_method("total_score") else 0
	record = UiUtil.save_best(score, wave)
	UiUtil.sfx("explode")
	var fx := UiUtil.autoload("Fx")
	if fx and fx.has_method("shake"):
		fx.shake(20.0)
	get_tree().paused = true

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.2, 0, 0, min(0.75, t)))
	var txt := "HICKS... X_X"
	var fs := 96
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var wob := Vector2(sin(t * 7) * 6, 0)
	draw_string(font, Vector2(sz.x / 2 - w / 2, sz.y * 0.42) + wob, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ff4d4d"))
	if wave > 0:
		var wt := "%d" % wave
		var ww := font.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		draw_string(font, Vector2(sz.x / 2 - ww / 2, sz.y * 0.58), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color.WHITE)
	var st := ("★ " if record else "") + str(score)
	var sw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	draw_string(font, Vector2(sz.x / 2 - sw / 2, sz.y * 0.66), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color("ffd94d") if record else Color.WHITE)
	if cooldown <= 0.0:
		var c := Vector2(sz.x / 2, sz.y * 0.8)
		draw_circle(c, 30, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
		draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), Color.WHITE, 5)
		draw_line(c + Vector2(-12, 12), c + Vector2(12, -12), Color.WHITE, 5)
