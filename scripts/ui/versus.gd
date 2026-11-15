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
var history: Array = []   # Rundensieger der Reihe nach (-1 = unentschieden)
var vstats := {}          # pid -> {kills, hicks, score} (game.run_stats beim Matchende)
var _pod_snd := 0         # Podest-Einträge, die schon ihren Sound hatten
var _strip_snd := false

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
		history = [1, 2, 0, -1, 2]
		var dr := OS.get_environment("HICKS_VSDRAW") == "1"   # QA: Unentschieden-Screen
		_on_round_won(-1 if dr else 1, {0: 1, 1: 3, 2: 2, 3: 0})
		_on_match(-1 if dr else 1, {0: 1, 1: 2 if dr else 3, 2: 2, 3: 0})
	if match_over:
		_end_sfx()
		cooldown -= delta
		if cooldown <= 0.0 and UiUtil.any_pressed("back"):
			UiUtil.to_title()
			return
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

func _on_round_won(pid, w) -> void:
	if match_over: return   # nach Matchende (auch QA-Sieger) nichts mehr überschreiben
	pid = int(pid) if pid != null else -1
	if w is Dictionary: wins = w
	history.append(pid)
	if qa: print("VS won ", pid, " ", w)
	if pid < 0: _banner("UNENTSCHIEDEN", Color.WHITE)
	else: _banner("%s HOLT DIE RUNDE" % _name(pid), UiUtil.player_color(pid))

func _on_match(pid, w) -> void:
	if match_over: return
	pid = int(pid) if pid != null else -1
	var hud := get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud: hud.visible = false
	if w is Dictionary: wins = w
	elif g and g.get("vs_wins") is Dictionary: wins = g.vs_wins
	winner = pid
	vstats.clear()
	if g and g.has_method("run_stats"):
		for e in g.run_stats():
			if e is Dictionary: vstats[int(e.get("pid", 0))] = e
	if qa: print("VS match ", pid, " ", w)
	match_over = true
	cooldown = 1.5
	t = 0.0
	_pod_snd = 0
	_strip_snd = false
	# Fanfare macht Sfx selbst per vs_match_won (music_versus_match_win, dedupe); kein "victory" doppelt.
	var sx := UiUtil.autoload("Sfx")
	if pid < 0: UiUtil.sfx("versus_round_draw")
	elif sx and sx.has_method("music_versus_match_win"): sx.music_versus_match_win(pid)
	var fx := UiUtil.autoload("Fx")
	if fx and fx.has_method("shake"): fx.shake(14.0)

## Endscreen-SFX im Takt der Animation: Podest (letzte Plätze zuerst, Tick steigt), Runden-Leiste.
func _end_sfx() -> void:
	var n := _pids().size()
	while _pod_snd < n and t >= 0.5 + _pod_snd * 0.22:
		_pod_snd += 1
		var sx := UiUtil.autoload("Sfx")
		if sx and sx.has_method("play"):
			if _pod_snd == n and winner >= 0: sx.play("stats_done", null, 1)
			else: sx.play("stats_tick", null, _pod_snd - 1)
	if not _strip_snd and not history.is_empty() and t >= 1.6:
		_strip_snd = true
		UiUtil.sfx("ui_move")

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
	if match_over:
		_draw_winner(sz, font, ids, need)
		return
	# Runden-HUD oben mittig
	var bw := 150.0
	var x0 := sz.x / 2 - (ids.size() - 1) * bw / 2
	UiUtil.panel(self, Rect2(Vector2(x0 - bw / 2 - 8, 6), Vector2(bw * ids.size() + 16, 58)), UiUtil.PANEL, 14.0, Color(UiUtil.ORANGE, 0.7))
	var rt := "RUNDE %d  ·  BIS %d" % [maxi(round_n, 1), need]
	var rw := UiUtil.text_w(rt, 14)
	UiUtil.pill(self, Rect2(Vector2(sz.x / 2 - rw / 2 - 14, 60), Vector2(rw + 28, 24)), UiUtil.ORANGE, Color(UiUtil.CREAM, 0.7))
	UiUtil.text(self, Vector2(sz.x / 2, 77), rt, 14, UiUtil.CREAM, 1, 3, UiUtil.bold())
	for i in ids.size():
		var pid := int(ids[i])
		var col := UiUtil.player_color(pid)
		var cx := x0 + i * bw
		UiUtil.text(self, Vector2(cx, 28), _name(pid), 18, col.lerp(Color.WHITE, 0.15), 1, 4, UiUtil.bold())
		var w := int(wins.get(pid, 0))
		for k in need:
			var pc := Vector2(cx + (k - (need - 1) / 2.0) * 22, 44)
			if k < w: draw_circle(pc, 8, col)
			else: draw_arc(pc, 8, 0, TAU, 16, Color(col, 0.6), 2.0)
	# Runden-Banner
	if banner_t > 0.0 and not match_over:
		var a := clampf(banner_t * 2.0, 0, 1)
		var s := 1.0 + 0.25 * clampf(banner_t - 1.8, 0, 1)
		var bwid := (UiUtil.text_w(banner, int(56 * s), UiUtil.bold()) + 120) * UiUtil.ease_out((2.2 - banner_t) * 5.0)
		UiUtil.panel(self, Rect2(Vector2(sz.x / 2 - bwid / 2, sz.y * 0.42), Vector2(bwid, 90)), UiUtil.PANEL, 22.0, Color(banner_col, 0.8), a, 3.0, 14.0)
		UiUtil.title(self, Vector2(sz.x / 2, sz.y * 0.42 + 64), banner, int(56 * s), Color(banner_col, a))
	if match_over: _draw_winner(sz, font, ids, need)

## Sieger-Screen: Strahlen, "X GEWINNT!" (pid -1: UNENTSCHIEDEN), Podest nach Siegen mit Figuren,
## Siegpunkten und Stats, Runden-Leiste (Sieger je Runde), Tasten REVANCHE / TITEL.
func _draw_winner(sz: Vector2, font: Font, ids: Array, need: int) -> void:
	var k := clampf(minf(sz.x / 1280.0, sz.y / 720.0), 0.55, 1.6)
	var bga := minf(0.84, t * 1.5)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]), PackedColorArray([Color(0.12, 0.04, 0.18, bga), Color(0.12, 0.04, 0.18, bga), Color(0.04, 0.01, 0.06, bga), Color(0.04, 0.01, 0.06, bga)]))
	var draw_res := winner < 0
	var col := UiUtil.player_color(winner) if not draw_res else Color(0.85, 0.85, 0.9)
	var c := Vector2(sz.x / 2, sz.y * 0.2)
	var ra := _ease(t * 1.5)
	for i in 18:
		var ang := t * 0.5 + TAU * i / 18.0
		draw_line(c, c + Vector2(cos(ang), sin(ang)) * sz.x * 0.7 * ra, Color(col, 0.1), 22 * k)
	var dw := UiUtil.text_w("HICKS-DUELL", int(20 * k), UiUtil.bold())
	UiUtil.pill(self, Rect2(Vector2(sz.x / 2 - dw / 2 - 18 * k, sz.y * 0.075 - 24 * k), Vector2(dw + 36 * k, 34 * k)), UiUtil.CHILI, UiUtil.CREAM, ra)
	UiUtil.text(self, Vector2(sz.x / 2, sz.y * 0.075), "HICKS-DUELL", int(20 * k), Color(UiUtil.CREAM, ra), 1, 3, UiUtil.bold())
	var hp := _ease((t - 0.15) * 2.5)
	var hs := 1.0 + 0.5 * (1.0 - hp) + 0.03 * sin(t * 6.0)
	var head := "UNENTSCHIEDEN!" if draw_res else "%s GEWINNT!" % _name(winner)
	_center_o(font, head, Vector2(sz.x / 2, sz.y * 0.2 + sin(t * 5.0) * 4.0 * k), int(80 * k * hs), Color(col, hp), 12)
	if draw_res:
		_center(font, "Kein Sieger - nochmal!", Vector2(sz.x / 2, sz.y * 0.27), int(20 * k), Color(1, 1, 1, 0.7 * hp))
	# Rangliste: Siege, dann Score
	var order := ids.duplicate()
	order.sort_custom(_rank_cmp)
	var n := order.size()
	var places: Array = []   # Platz je Eintrag (Gleichstand = gleicher Platz)
	for i in n:
		var pl := i
		if i > 0 and int(wins.get(order[i], 0)) == int(wins.get(order[i - 1], 0)) and (draw_res or i > 1): pl = places[i - 1]
		places.append(pl)
	var slots: Array = {1: [0], 2: [0, 1], 3: [1, 0, 2], 4: [3, 1, 0, 2]}.get(n, range(n))
	var bw := minf(210.0 * k, (sz.x * 0.86) / maxf(1, n) - 16.0 * k)
	var base_y := sz.y * 0.8
	var heights := [0.27, 0.2, 0.15, 0.11]
	for si in slots.size():
		var i: int = slots[si]
		var pid := int(order[i])
		var pc := UiUtil.player_color(pid)
		var pl: int = places[i]
		var enter := 0.5 + (n - 1 - i) * 0.22   # letzte Plätze zuerst, Sieger zuletzt
		var a := _ease((t - enter) * 2.5)
		if a <= 0.0: continue
		var bh: float = sz.y * heights[mini(pl, 3)] * a
		var x: float = sz.x / 2 + (si - (n - 1) / 2.0) * (bw + 16 * k) - bw / 2
		var top := base_y - bh
		var r := Rect2(Vector2(x, top), Vector2(bw, bh))
		UiUtil.panel(self, r, Color(pc.darkened(0.6).lerp(UiUtil.PANEL, 0.4), 0.95), 14.0, Color(pc, 0.95), 1.0, 3.0, 12.0)
		UiUtil.grad_rect(self, Rect2(r.position + Vector2(14, 4), Vector2(bw - 28, minf(6.0 * k, bh * 0.2))), Color(pc, 0.3), pc.lightened(0.2))
		var cx: float = x + bw / 2
		# Platz-Nummer im Block
		if bh > 40 * k:
			_center_o(font, "%d." % (pl + 1), Vector2(cx, top + 46 * k), int((40 if pl == 0 else 30) * k), Color(1, 1, 1, 0.9 * a), 6)
		# Stats im Block
		var e: Dictionary = vstats.get(pid, {})
		if not e.is_empty() and bh > 90 * k:
			var line := "%d KILLS  %d HICKS" % [int(e.get("kills", 0)), int(e.get("hicks", 0))]
			_center(font, line, Vector2(cx, top + 74 * k), int(14 * k), Color(1, 1, 1, 0.75 * a))
		# Figur + Name + Siegpunkte über dem Block
		var jump := absf(sin(t * 5.0 + pid)) * 10.0 * k if pl == 0 and not draw_res else 0.0
		var fc := Vector2(cx, top - 30 * k - jump)
		_figure(fc, 22.0 * k, pc, a, pl == 0 and not draw_res)
		_center_o(font, _name(pid), Vector2(cx, fc.y - 34 * k), int(22 * k), Color(pc, a), 5)
		var w := int(wins.get(pid, 0))
		for kk in need:
			var pp := Vector2(cx + (kk - (need - 1) / 2.0) * 22 * k, base_y + 22 * k)
			if kk < w: draw_circle(pp, 8 * k, Color(pc, a))
			else: draw_arc(pp, 8 * k, 0, TAU, 16, Color(pc, 0.5 * a), 2.0)
	# Runden-Leiste
	if not history.is_empty():
		var ha := _ease((t - 1.6) * 3.0)
		var hy := sz.y * 0.885
		var step := 30.0 * k
		var lbl := "RUNDEN"
		var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
		var totw := lw + 12 * k + history.size() * step
		var hx := sz.x / 2 - totw / 2
		draw_string(font, Vector2(hx, hy + 5 * k), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), Color(1, 1, 1, 0.6 * ha))
		hx += lw + 12 * k + step / 2
		for ri in history.size():
			var rp := int(history[ri])
			var rc := UiUtil.player_color(rp) if rp >= 0 else Color(0.5, 0.5, 0.5)
			var pc := Vector2(hx + ri * step, hy)
			draw_circle(pc, 12.5 * k, Color(UiUtil.INK, 0.9 * ha))
			draw_circle(pc, 10.5 * k, Color(rc, ha))
			_center(font, str(ri + 1) if rp >= 0 else "-", pc + Vector2(0, 5 * k), int(13 * k), Color(0, 0, 0, ha))
	if cooldown <= 0.0:
		var inp := UiUtil.autoload("Inputs")
		var bc := Vector2(sz.x / 2, sz.y * 0.955)
		if inp and inp.has_method("glyph_code"):
			var parts := [["confirm", "REVANCHE"], ["back", "TITEL"]]
			var pw := UiUtil.draw_prompts(self, bc, parts, 30.0 * k, 1.0, -1, true)
			UiUtil.pill(self, Rect2(bc - Vector2(pw / 2 + 22 * k, 22 * k), Vector2(pw + 44 * k, 44 * k)), UiUtil.PANEL, Color(UiUtil.CREAM, 0.45))
			UiUtil.draw_prompts(self, bc, parts, 30.0 * k)
		else:
			draw_circle(bc, 20, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
			_center(font, "REVANCHE", bc + Vector2(30, 6), 18, Color(1, 1, 1, 0.7))

func _rank_cmp(a, b) -> bool:
	var wa := int(wins.get(a, 0))
	var wb := int(wins.get(b, 0))
	if wa != wb: return wa > wb
	if int(a) == winner: return true
	if int(b) == winner: return false
	return int(vstats.get(a, {}).get("score", 0)) > int(vstats.get(b, {}).get("score", 0))

## Einfacher Hicks-Kerl (Fx.draw_player setzt eigene Transforms, daher hier selbst gezeichnet).
func _figure(c: Vector2, r: float, col: Color, a: float, crown: bool) -> void:
	var sq := 1.0 + 0.08 * sin(t * 7.0 + c.x)
	draw_circle(c + Vector2(0, r * 0.9), r * 0.8, Color(0, 0, 0, 0.3 * a))
	draw_circle(c, r + 3.0, Color(0.1, 0.05, 0.1, a))
	draw_circle(c, r, Color(col, a))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.3, Color(col.lightened(0.35), a))
	for side in [-1.0, 1.0]:
		var ep := c + Vector2(side * r * 0.36, -r * 0.2 * sq)
		draw_circle(ep, r * 0.26, Color(1, 1, 1, a))
		draw_circle(ep + Vector2(0, r * 0.06), r * 0.12, Color(0.1, 0.05, 0.1, a))
	draw_arc(c + Vector2(0, r * 0.25), r * 0.35, 0.3, PI - 0.3, 8, Color(0.1, 0.05, 0.1, a), 2.0)
	if crown:
		var cr := c + Vector2(0, -r - 2.0)
		var cs := r * 0.8
		draw_colored_polygon(PackedVector2Array([cr + Vector2(-cs, 0), cr + Vector2(-cs, -cs * 0.9), cr + Vector2(-cs * 0.4, -cs * 0.35), cr + Vector2(0, -cs * 1.1), cr + Vector2(cs * 0.4, -cs * 0.35), cr + Vector2(cs, -cs * 0.9), cr + Vector2(cs, 0)]), Color("ffd94d", a))

static func _ease(x: float) -> float:
	var v := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - v, 3.0)

func _center_o(_font: Font, txt: String, p: Vector2, fs: int, col: Color, _ol: int) -> void:
	UiUtil.title(self, p, txt, fs, col)

func _center(_font: Font, txt: String, p: Vector2, fs: int, col: Color) -> void:
	UiUtil.text(self, p, txt, fs, col, 1, 2)
