extends Control
## Sieg-Banner nach dem Boss (Spiel laeuft danach weiter). 7 s oder X schliesst.

var t := 0.0
var show_t := 0.0
var hooked := {}
var score := 0
var wave := 0
var combo := 0
var elapsed := 0.0
var bosses := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _process(delta: float) -> void:
	t += delta
	if not get_tree().paused:
		elapsed += delta
	for w in get_tree().get_nodes_in_group("waves"):
		if not hooked.has(w.get_instance_id()) and w.has_signal("boss_spawned"):
			hooked[w.get_instance_id()] = true
			w.boss_spawned.connect(_on_boss)
	if visible:
		show_t -= delta
		queue_redraw()
		if show_t <= 0.0 or (show_t < 5.5 and UiUtil.any_pressed("confirm")):
			visible = false

func _on_boss(b: Node) -> void:
	if b and b.has_signal("died"):
		b.died.connect(_on_boss_died, CONNECT_ONE_SHOT)

func _show() -> void:
	var go := get_parent().get_node_or_null("GameOver")
	if go and go.visible:
		return
	bosses += 1
	if OS.get_environment("HICKS_QA") != "": print("QA VICTORY boss=%d" % bosses)
	var g := UiUtil.game()
	score = int(g.total_score()) if g and g.has_method("total_score") else 0
	combo = int(UiUtil.prop(g, ["best_combo"], 0)) if g else 0
	var hud := get_parent().get_node_or_null("HUD")
	wave = int(hud.get("wave")) if hud else 0
	show_t = 7.0
	visible = true
	UiUtil.sfx("burp")
	var inp := UiUtil.autoload("Inputs")
	if inp and inp.has_method("rumble_event_all"): inp.rumble_event_all("victory")
	elif inp and inp.has_method("rumble_all"): inp.rumble_all(0.5, 0.8, 0.5)
	var fx := UiUtil.autoload("Fx")
	if fx and fx.has_method("victory"): fx.victory(6.0)

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var k := clampf((7.0 - show_t) * 3.0, 0.0, 1.0) * clampf(show_t * 2.0, 0.0, 1.0)
	draw_rect(Rect2(Vector2(0, sz.y * 0.22), Vector2(sz.x, sz.y * 0.5)), Color(0.05, 0.02, 0.1, 0.7 * k))
	# Strahlen
	var c := Vector2(sz.x / 2, sz.y * 0.4)
	for i in 12:
		var a := t * 0.6 + i * TAU / 12.0
		var p := PackedVector2Array([c, c + Vector2.from_angle(a) * sz.x, c + Vector2.from_angle(a + 0.12) * sz.x])
		draw_colored_polygon(p, Color(1, 0.85, 0.3, 0.06 * k))
	var txt := "SIEG!" if bosses <= 1 else "SIEG! x%d" % bosses
	var fs := UiUtil.snap_fs(110 * (1.0 + 0.06 * sin(t * 6)))
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(c.x - w / 2 + 5, c.y + 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * k))
	draw_string(font, Vector2(c.x - w / 2, c.y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color("ffd94d").lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 9)), k))
	var sub := "DER UNTOTE DÖNERMANN IST BESIEGT"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(font, Vector2(c.x - sw / 2, c.y + 50), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, k))
	var st := "SCORE %d    WELLE %d    COMBO %d    ZEIT %d:%02d" % [score, wave, combo, int(elapsed) / 60, int(elapsed) % 60]
	var stw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(c.x - stw / 2, c.y + 100), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.8 * k))
	var nt := "WEITER GEHT'S - ES HICKST NOCH!"
	var nw := font.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2(c.x - nw / 2, c.y + 140), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.6, 0.6, (0.5 + 0.5 * sin(t * 4)) * k))


func _on_boss_died(_e = null) -> void:
	_show()
