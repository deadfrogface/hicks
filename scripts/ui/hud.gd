extends Control
## HUD: pro Spieler Hitze-, HP- und Hicks-Anzeige. Liest Gruppe "players".

var wave := 0
var wave_flash := 0.0
var hic_flash := {}   # pid -> 0..1
var connected := {}   # instance_id -> true
var t := 0.0
var join_time := {}  # pid -> t beim Beitritt
var boss_seen_max := 0.0
var solo_started := false
var leave_prog := {}  # pid -> [progress, t]
var combo_n := 0          # letzter Combo-Stand (game.combo_changed), global fuer alle Spieler
var combo_on := false
var combo_pop := 0.0      # Puls bei +1
var combo_fade := 0.0     # Ausblenden nach Combo-Ende
var combo_sig := false
var chain_n := 0          # KETTE xN (game.hicks_chain / hicks_chain_multi)
var chain_hits := 0
var chain_t := 0.0        # Restzeit Anzeige
var arena_txt := ""       # Arena-Wechsel-Banner (game.arena_changed)
var arena_t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var inp := UiUtil.autoload("Inputs")
	if inp and inp.has_signal("leaving"):
		inp.leaving.connect(func(pid: int, pr: float): leave_prog[pid] = [pr, t])

func _process(delta: float) -> void:
	t += delta
	if UiUtil.mode == "solo":
		var inp := UiUtil.autoload("Inputs")
		if inp and "join_enabled" in inp:
			var n := get_tree().get_nodes_in_group("players").size() + get_tree().get_nodes_in_group("downed").size()
			if n > 0: solo_started = true
			inp.join_enabled = n == 0 and not solo_started
	wave_flash = max(0.0, wave_flash - delta)
	combo_pop = maxf(0.0, combo_pop - delta * 4.0)
	combo_fade = maxf(0.0, combo_fade - delta)
	chain_t = maxf(0.0, chain_t - delta)
	arena_t = maxf(0.0, arena_t - delta)
	for k in hic_flash.keys():
		hic_flash[k] = max(0.0, hic_flash[k] - delta * 3.0)
	_hook_signals()
	queue_redraw()

func _hook_signals() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		var id := p.get_instance_id()
		if connected.has(id):
			continue
		connected[id] = true
		if p.has_signal("hiccup"):
			p.hiccup.connect(func(_a = null, _b = null, _c = null): hic_flash[_pid(p)] = 1.0)
	var w := get_tree().get_first_node_in_group("waves")
	if w == null:
		w = get_tree().current_scene.find_child("Waves", true, false) if get_tree().current_scene else null
	if w and w.has_signal("wave_started") and not connected.has(w.get_instance_id()):
		connected[w.get_instance_id()] = true
		w.wave_started.connect(_on_wave)

	var g := UiUtil.game()
	if g and g.has_signal("combo_changed") and not g.combo_changed.is_connected(_on_combo):
		g.combo_changed.connect(_on_combo)
		combo_sig = true
	if g and g.has_signal("hicks_chain") and not g.hicks_chain.is_connected(_on_chain):
		g.hicks_chain.connect(_on_chain)
	if g and g.has_signal("hicks_chain_multi") and not g.hicks_chain_multi.is_connected(_on_chain_multi):
		g.hicks_chain_multi.connect(_on_chain_multi)
	if g and g.has_signal("arena_changed") and not g.arena_changed.is_connected(_on_arena):
		g.arena_changed.connect(_on_arena)

func _on_chain(_a = null, _b = null, hits = 0) -> void:
	_chain_show(2, int(hits) if hits is int else 0)

func _on_chain_multi(players = [], hits = 0) -> void:
	_chain_show(players.size() if players is Array else 2, int(hits) if hits is int else 0)

func _chain_show(n: int, hits: int) -> void:
	# Stufen x2 -> x3 -> x4 kurz nacheinander: hoechste Stufe gewinnt
	if chain_t > 0.6 and n < chain_n:
		return
	chain_n = maxi(2, n)
	chain_hits = hits
	chain_t = 1.6

func _on_arena(arena = "") -> void:
	var a := String(arena)
	if a == "" or a == "kueche" and wave <= 1:
		return
	arena_txt = {"nachtmarkt": "NACHTMARKT!", "kueche": "KUECHE!"}.get(a, a.to_upper() + "!")
	arena_t = 3.0

func _on_combo(c: int, _pos = null) -> void:
	if c > 0:
		combo_n = c
		combo_on = true
		combo_pop = 1.0
		combo_fade = 0.0
	elif combo_on:
		combo_on = false
		combo_fade = 0.6

func _on_wave(n: int) -> void:
	wave = n
	wave_flash = 2.0

func _pid(p: Node) -> int:
	return int(UiUtil.prop(p, ["pid", "player_id", "id", "index"], 0))

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var players := get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("downed")
	var slot_w := 220.0
	for p in players:
		var pid := _pid(p)
		var col := UiUtil.player_color(pid)
		var o: Vector2
		var ss := _split()
		if ss:
			var r: Rect2 = ss.rect_for(pid)
			o = r.position + Vector2(16, r.size.y - 86)
		else:
			var corner := [Vector2(16, 16), Vector2(sz.x - slot_w - 16, 16), Vector2(16, sz.y - 86), Vector2(sz.x - slot_w - 16, sz.y - 86)]
			o = corner[posmod(pid, 4)]
		var hp := float(UiUtil.prop(p, ["hp"], 0.0))
		var max_hp := float(UiUtil.prop(p, ["max_hp", "hp_max", "MAX_HP"], 100.0))
		var heat := float(UiUtil.prop(p, ["heat"], 0.0))
		var max_heat := float(UiUtil.prop(p, ["max_heat", "MAX_HEAT"], 100.0))
		var dead := bool(UiUtil.prop(p, ["dead", "is_dead"], false)) or hp <= 0.0
		var a := 0.35 if dead else 1.0
		draw_rect(Rect2(o, Vector2(slot_w, 70)), Color(0, 0, 0, 0.45 * a))
		draw_rect(Rect2(o, Vector2(6, 70)), Color(col, a))
		var lv: Array = leave_prog.get(pid, [0.0, -9.0])
		if lv[0] > 0.0 and t - lv[1] < 0.25:
			draw_rect(Rect2(o + Vector2(0, -30), Vector2(slot_w, 24)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(o + Vector2(0, -30), Vector2(slot_w * clampf(lv[0], 0, 1), 24)), Color(1, 0.3, 0.3, 0.8))
			draw_string(font, o + Vector2(8, -12), "VERLASSEN...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		# Hicks-Blase
		var f: float = hic_flash.get(pid, 0.0)
		draw_circle(o + Vector2(36, 35), 18 + f * 10, Color(col, 0.3 + 0.7 * f) if not dead else Color(0.3, 0.3, 0.3))
		draw_string(font, o + Vector2(24, 43), "P%d" % (pid + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.BLACK)
		# HP
		_bar(o + Vector2(66, 12), Vector2(140, 16), hp / max(1.0, max_hp), Color("ff3355"), a)
		# Hitze, blinkt ab 75 %
		var hr: float = clamp(heat / max(1.0, max_heat), 0.0, 1.0)
		var hc := Color("ff9a1f").lerp(Color("ff1f1f"), hr)
		if hr > 0.75 and fmod(t * 8.0, 1.0) > 0.5:
			hc = Color.WHITE
		_bar(o + Vector2(66, 40), Vector2(140, 16), hr, hc, a)
		# Steuerungs-Hinweis die ersten 8 s
		if not join_time.has(pid):
			join_time[pid] = t
		if t - join_time[pid] < 8.0 and not dead:
			var inp := UiUtil.autoload("Inputs")
			if inp and inp.has_method("glyph"):
				var hint := "%s Chili  %s Wasser  %s Dash" % [inp.glyph(pid, "chili"), inp.glyph(pid, "water"), inp.glyph(pid, "dash")]
				var ha := clampf(8.0 - (t - join_time[pid]), 0.0, 1.0)
				draw_string(font, o + Vector2(0, 92), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.85 * ha * a))
		# Score + Hitze-Multi
		var sc := int(UiUtil.prop(p, ["score"], 0))
		var mult := int(p.heat_mult()) if p.has_method("heat_mult") else 1
		draw_string(font, o + Vector2(0, -8), str(sc), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(col, a))
		if mult > 1:
			var ms := 26 + int(6 * sin(t * 12))
			draw_string(font, o + Vector2(font.get_string_size(str(sc), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 12, -8), "x%d" % mult, HORIZONTAL_ALIGNMENT_LEFT, -1, ms, Color("ff5a1f") if mult == 2 else Color("ff1f1f"))
		var g := UiUtil.game()
		if g and g.has_method("is_solo") and g.is_solo():
			for li in int(UiUtil.prop(g, ["solo_lives"], 0)):
				draw_circle(o + Vector2(slot_w - 12 - li * 22, -16), 8, col)
		# Status: SAUER! (Gurke) / FROST (Minz-Geist)
		var bo := o + Vector2(slot_w + 8, 0)
		var sour := float(UiUtil.prop(p, ["sour_t"], 0.0))
		if sour > 0.0 and not dead:
			_badge(bo, font, "SAUER! %.1f" % sour, Color("7dff4a"), 1.0 + 0.08 * sin(t * 16.0))
			bo.y += 34
		var frost := float(UiUtil.prop(p, ["frost_t"], 0.0))
		if frost > 0.0 and not dead:
			_badge(bo, font, "FROST %.1f" % frost, Color("9fe8ff"), 1.0)
		if p.is_in_group("downed") and p.has_method("revive_progress"):
			var rp: float = clamp(float(p.revive_progress()), 0.0, 1.0)
			draw_arc(o + Vector2(36, 35), 26, -PI / 2, -PI / 2 + TAU * rp, 32, Color("7dff6b"), 5)
		elif dead:
			draw_line(o + Vector2(10, 10), o + Vector2(slot_w - 10, 60), Color(1, 0, 0, 0.8), 5)
	_draw_boss(sz, font)
	_draw_combo(sz, font)
	_draw_chain(sz, font)
	_draw_arena(sz, font)
	if wave > 0:
		var txt := "%d" % wave
		var fs := 40 + int(wave_flash * 30)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(sz.x / 2 - w / 2, 56), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.6 + 0.4 * min(wave_flash, 1.0)))
	if players.is_empty():
		var c := Vector2(sz.x / 2, sz.y - 60)
		draw_circle(c, 26, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
		draw_line(c + Vector2(-10, -10), c + Vector2(10, 10), Color.WHITE, 5)
		draw_line(c + Vector2(-10, 10), c + Vector2(10, -10), Color.WHITE, 5)

## Combo: global (game.combo zaehlt Kills aller Spieler) -> oben mittig unter Welle/Boss,
## schrumpfender Timer-Balken aus game.combo_left().
func _draw_combo(sz: Vector2, font: Font) -> void:
	var g := UiUtil.game()
	if g == null:
		return
	if not combo_sig:
		var c := int(UiUtil.prop(g, ["combo"], 0))
		if c != combo_n or (c == 0 and combo_on): _on_combo(c)
	if combo_n < 2 or not (combo_on or combo_fade > 0.0):
		return
	var a := 1.0 if combo_on else combo_fade / 0.6
	var ct := "%dx COMBO" % combo_n
	var cfs := 28 + mini(combo_n, 20) + int(combo_pop * 14)
	var cw := font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var cc := Color("ffd94d").lerp(Color("ff3355"), clampf(combo_n / 15.0, 0.0, 1.0))
	var y := 156.0
	var shake := sin(t * 30) * minf(combo_n, 10) * 0.4 if combo_on else 0.0
	draw_string(font, Vector2(sz.x / 2 - cw / 2 + shake + 2, y + 2), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(0, 0, 0, 0.6 * a))
	draw_string(font, Vector2(sz.x / 2 - cw / 2 + shake, y), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(cc, a))
	var left := clampf(float(g.combo_left()), 0.0, 1.0) if combo_on and g.has_method("combo_left") else 0.0
	var bw := 180.0
	var bp := Vector2(sz.x / 2 - bw / 2, y + 10)
	draw_rect(Rect2(bp, Vector2(bw, 7)), Color(0, 0, 0, 0.6 * a))
	draw_rect(Rect2(bp + Vector2(bw * (1.0 - left) / 2, 0), Vector2(bw * left, 7)), Color(cc.lerp(Color.WHITE, combo_pop * 0.6), a))
	draw_rect(Rect2(bp, Vector2(bw, 7)), Color(1, 1, 1, 0.4 * a), false, 1.0)

func _draw_chain(sz: Vector2, font: Font) -> void:
	if chain_t <= 0.0:
		return
	var age := 1.6 - chain_t
	var a := clampf(chain_t / 0.4, 0.0, 1.0)
	var fs := int((44 + 10 * (chain_n - 2)) * (1.0 + 0.5 * maxf(0.0, 0.25 - age) * 4.0))
	var txt := "KETTE x%d!" % chain_n
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(sz.x / 2 - w / 2, sz.y * 0.26)
	var col := Color("7fe8ff") if chain_n == 2 else (Color("c78bff") if chain_n == 3 else Color("ffe34a"))
	draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.8 * a))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, a))
	if chain_hits > 0:
		var sub := "%d TREFFER" % chain_hits
		var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string_outline(font, Vector2(sz.x / 2 - sw / 2, pos.y + 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8 * a))
		draw_string(font, Vector2(sz.x / 2 - sw / 2, pos.y + 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, a))

func _draw_arena(sz: Vector2, font: Font) -> void:
	if arena_t <= 0.0:
		return
	var a := clampf(arena_t / 0.6, 0.0, 1.0) * clampf((3.0 - arena_t) / 0.2, 0.0, 1.0)
	var fs := 84
	var w := font.get_string_size(arena_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := sz.y * 0.45
	draw_rect(Rect2(0, y - 78, sz.x, 104), Color(0.08, 0.03, 0.15, 0.6 * a))
	var x := sz.x / 2 - w / 2
	for i in arena_txt.length():
		var ch := arena_txt[i]
		var lc := Color.from_hsv(fmod(0.02 + i * 0.09 + t * 0.3, 1.0), 0.75, 1.0)
		var dy := sin(t * 8.0 + i * 0.7) * 6.0
		draw_string_outline(font, Vector2(x, y + dy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0, 0, 0, a))
		draw_string(font, Vector2(x, y + dy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(lc, a))
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var sub := "WELLE %d" % wave
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(sz.x / 2 - sw / 2, y + 18), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.8 * a))

func _badge(pos: Vector2, font: Font, txt: String, col: Color, sc: float) -> void:
	var fs := int(20 * sc)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_rect(Rect2(pos, Vector2(w + 16, 28)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(pos, Vector2(4, 28)), col)
	draw_string(font, pos + Vector2(10, 21), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _bar(pos: Vector2, size: Vector2, ratio: float, col: Color, a: float) -> void:
	draw_rect(Rect2(pos, size), Color(0.1, 0.1, 0.1, 0.8 * a))
	draw_rect(Rect2(pos, Vector2(size.x * clamp(ratio, 0.0, 1.0), size.y)), Color(col, a))
	draw_rect(Rect2(pos, size), Color(1, 1, 1, 0.5 * a), false, 2.0)

func _split() -> Node:
	var cs := get_tree().current_scene
	if cs == null:
		return null
	for n in cs.find_children("*", "Control", true, false):
		if n is SplitScreen:
			return n
	return null

func _draw_boss(sz: Vector2, font: Font) -> void:
	var boss: Node = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_in_group("bosses") or e.is_in_group("boss") or "boss_phase" in e or (e.get_script() and "boss" in String(e.get_script().resource_path)):
			boss = e
			break
	if boss == null or boss.is_queued_for_deletion():
		return
	var hp := float(UiUtil.prop(boss, ["hp"], 0.0))
	var mx := float(UiUtil.prop(boss, ["max_hp"], 1.0))
	var w := sz.x * 0.5
	var pos := Vector2(sz.x / 2 - w / 2, 76)
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	draw_rect(Rect2(pos - Vector2(4, 4), Vector2(w + 8, 26)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(pos, Vector2(w * clampf(hp / max(1.0, mx), 0.0, 1.0), 18)), Color("ff4d8a").lerp(Color("ffffff"), 0.25 * pulse))
	draw_rect(Rect2(pos, Vector2(w, 18)), Color(1, 1, 1, 0.6), false, 2.0)
	var ph := int(UiUtil.prop(boss, ["boss_phase"], 0))
	if ph > 0:
		for k in 3:
			draw_circle(Vector2(pos.x + w + 22 + k * 18, pos.y + 9), 6, Color("ff4d8a") if k < ph else Color(1, 1, 1, 0.2))
	var name := "DAS ZWERCHFELL"
	var nw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(sz.x / 2 - nw / 2, pos.y + 40), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.9))
