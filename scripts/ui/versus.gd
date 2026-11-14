extends Control
## Versus-UI: Runden-HUD (Siegpunkte pro Spieler), Runden-Banner, Sieger-Screen. Hooks: game.vs_round_started/vs_round_won/vs_match_won.

var t := 0.0
var g: Node = null
var round_n := 0
var wins := {}
var banner := ""
var banner_col := Color.WHITE
var banner_t := 0.0
var winner := -1
var match_over := false
var cooldown := 0.0
var qa := OS.get_environment("HICKS_QA") == "1"
var _f := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _process(delta: float) -> void:
	t += delta
	if g == null or not is_instance_valid(g):
		g = UiUtil.game()
		if g == null or not bool(g.get("versus")) or not g.has_signal("vs_round_started"):
			g = null
			return
		g.vs_round_started.connect(_on_round)
		g.vs_round_won.connect(_on_round_won)
		g.vs_match_won.connect(_on_match)
		visible = true
	banner_t = maxf(0.0, banner_t - delta)
	_f += 1
	var fw := int(OS.get_environment("HICKS_VSWIN")) if OS.get_environment("HICKS_VSWIN") != "" else 0
	if fw > 0 and _f == fw and not match_over:
		_on_round_won(1, {0: 1, 1: 3, 2: 2, 3: 0})
		_on_match(1, {0: 1, 1: 3, 2: 2, 3: 0})
	if match_over:
		cooldown -= delta
		if cooldown <= 0.0 and UiUtil.any_pressed("confirm"):
			if g.has_method("restart"): g.restart()
			else:
				get_tree().paused = false
				get_tree().reload_current_scene()
	queue_redraw()

func _on_round(r: int) -> void:
	round_n = r
	if qa: print("VS round ", r)
	_banner("RUNDE %d" % r, Color("fff27a"))
	UiUtil.sfx("ui_select")

func _on_round_won(pid: int, w: Dictionary) -> void:
	wins = w
	if qa: print("VS won ", pid, " ", w)
	if pid < 0: _banner("UNENTSCHIEDEN", Color.WHITE)
	else: _banner("%s HOLT DIE RUNDE" % _name(pid), UiUtil.player_color(pid))

func _on_match(pid: int, w: Dictionary) -> void:
	wins = w
	winner = pid
	if qa: print("VS match ", pid, " ", w)
	match_over = true
	cooldown = 1.5
	t = 0.0
	UiUtil.sfx("victory")
	var fx := UiUtil.autoload("Fx")
	if fx and fx.has_method("shake"): fx.shake(14.0)

func _banner(s: String, c: Color) -> void:
	banner = s
	banner_col = c
	banner_t = 2.2

static func _name(pid: int) -> String:
	var inp := UiUtil.autoload("Inputs")
	if inp and inp.has_method("display_name"):
		var n := str(inp.display_name(pid))
		if n != "": return n
	return "P%d" % (pid + 1)

func _pids() -> Array:
	var ids: Array = []
	var ps = g.get("players") if g else null
	if ps is Dictionary: ids = ps.keys()
	for k in wins.keys():
		if not ids.has(k): ids.append(k)
	ids.sort()
	return ids

func _draw() -> void:
	if g == null: return
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var need: int = int(g.get("VS_WIN")) if g.get("VS_WIN") != null else 3
	var ids := _pids()
	# Runden-HUD oben mittig
	var bw := 150.0
	var x0 := sz.x / 2 - (ids.size() - 1) * bw / 2
	draw_rect(Rect2(Vector2(x0 - bw / 2 - 8, 4), Vector2(bw * ids.size() + 16, 58)), Color(0, 0, 0, 0.45))
	_center(font, "RUNDE %d  |  BIS %d" % [maxi(round_n, 1), need], Vector2(sz.x / 2, 78), 16, Color(1, 1, 1, 0.7))
	for i in ids.size():
		var pid := int(ids[i])
		var col := UiUtil.player_color(pid)
		var cx := x0 + i * bw
		_center(font, _name(pid), Vector2(cx, 26), 18, col)
		var w := int(wins.get(pid, 0))
		for k in need:
			var pc := Vector2(cx + (k - (need - 1) / 2.0) * 22, 44)
			if k < w: draw_circle(pc, 8, col)
			else: draw_arc(pc, 8, 0, TAU, 16, Color(col, 0.6), 2.0)
	# Runden-Banner
	if banner_t > 0.0 and not match_over:
		var a := clampf(banner_t * 2.0, 0, 1)
		var s := 1.0 + 0.25 * clampf(banner_t - 1.8, 0, 1)
		draw_rect(Rect2(Vector2(0, sz.y * 0.42), Vector2(sz.x, 90)), Color(0, 0, 0, 0.5 * a))
		_center(font, banner, Vector2(sz.x / 2, sz.y * 0.42 + 64), int(56 * s), Color(banner_col, a))
	if match_over: _draw_winner(sz, font, ids, need)

func _draw_winner(sz: Vector2, font: Font, ids: Array, need: int) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, minf(0.7, t)))
	var col := UiUtil.player_color(winner) if winner >= 0 else Color.WHITE
	var c := Vector2(sz.x / 2, sz.y * 0.36)
	# Strahlen
	for k in 16:
		var ang := t * 0.6 + TAU * k / 16.0
		draw_line(c, c + Vector2(cos(ang), sin(ang)) * sz.y * 0.5, Color(col, 0.12), 18)
	var wob := Vector2(0, sin(t * 6) * 6)
	_center(font, "%s GEWINNT!" % _name(winner), Vector2(sz.x / 2, sz.y * 0.4) + wob, 96, col)
	_center(font, "HICKS-DUELL", Vector2(sz.x / 2, sz.y * 0.26), 32, Color("fff27a"))
	# Rangliste nach Siegen
	var order := ids.duplicate()
	order.sort_custom(func(a, b): return int(wins.get(a, 0)) > int(wins.get(b, 0)))
	for i in order.size():
		var pid := int(order[i])
		var pc := UiUtil.player_color(pid)
		var y := sz.y * 0.54 + i * 44
		var a := clampf(t * 2.0 - 0.8 - i * 0.25, 0, 1)
		draw_rect(Rect2(Vector2(sz.x / 2 - 180, y - 30), Vector2(360, 38)), Color(pc, 0.18 * a))
		draw_string(font, Vector2(sz.x / 2 - 160, y), "%d. %s" % [i + 1, _name(pid)], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(pc, a))
		for k in need:
			var p := Vector2(sz.x / 2 + 60 + k * 26, y - 10)
			if k < int(wins.get(pid, 0)): draw_circle(p, 9, Color(pc, a))
			else: draw_arc(p, 9, 0, TAU, 16, Color(pc, 0.5 * a), 2.0)
	if cooldown <= 0.0:
		var bc := Vector2(sz.x / 2, sz.y * 0.92)
		draw_circle(bc, 24, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
		draw_line(bc + Vector2(-12, -12), bc + Vector2(12, 12), Color.WHITE, 5)
		draw_line(bc + Vector2(-12, 12), bc + Vector2(12, -12), Color.WHITE, 5)
		_center(font, "REVANCHE", bc + Vector2(0, 50), 18, Color(1, 1, 1, 0.7))

func _center(font: Font, txt: String, p: Vector2, fs: int, col: Color) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
