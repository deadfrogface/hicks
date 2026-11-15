extends Control
## HUD: pro Spieler Hitze-, HP- und Hicks-Anzeige. Liest Gruppe "players".

var wave := 0
var wave_flash := 0.0
var wave_theme := ""   # Gegner: Themen-Welle (zombies|geister)
var _waves_ref: WeakRef
var hic_flash := {}   # pid -> 0..1
var connected := {}   # instance_id -> true
var t := 0.0
var join_time := {}  # pid -> t beim Beitritt
var boss_seen_max := 0.0
var phase_flash := 0.0   # Core: game.boss_phase_changed
var phase_n := 0
var _phase_hook := int(OS.get_environment("HICKS_BOSSPHASE")) if OS.get_environment("HICKS_BOSSPHASE").is_valid_int() else 0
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
var perk_off := {}       # pid -> {ids, sel, t, lx} (game.perk_offer)
var perk_done := {}      # pid -> [name, lvl, t] kurz nach Wahl
var arena_txt := ""       # Arena-Wechsel-Banner (game.arena_changed)
var arena_t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var inp := UiUtil.autoload("Inputs")
	if inp and inp.has_signal("leaving"):
		inp.leaving.connect(_on_leaving)

## Gebunden statt typisierter Lambda (Crash-Regel).
func _on_leaving(pid, pr) -> void:
	leave_prog[int(pid)] = [float(pr), t]

func _process(delta: float) -> void:
	t += delta
	if UiUtil.mode == "solo":
		var inp := UiUtil.autoload("Inputs")
		if inp and "join_enabled" in inp:
			var n := get_tree().get_nodes_in_group("players").size() + get_tree().get_nodes_in_group("downed").size()
			if n > 0: solo_started = true
			inp.join_enabled = n == 0 and not solo_started
	wave_flash = max(0.0, wave_flash - delta)
	phase_flash = max(0.0, phase_flash - delta)
	if _phase_hook > 0 and Engine.get_process_frames() >= _phase_hook:   # QA: HICKS_BOSSPHASE=frame -> game.boss_phase(boss, 2)
		_phase_hook = 0
		var g2 := UiUtil.game()
		var bs := get_tree().get_nodes_in_group("bosses") + get_tree().get_nodes_in_group("boss")
		if g2 and g2.has_method("boss_phase") and not bs.is_empty(): g2.boss_phase(bs[0], 2)
	combo_pop = maxf(0.0, combo_pop - delta * 4.0)
	combo_fade = maxf(0.0, combo_fade - delta)
	chain_t = maxf(0.0, chain_t - delta)
	arena_t = maxf(0.0, arena_t - delta)
	for k in hic_flash.keys():
		hic_flash[k] = max(0.0, hic_flash[k] - delta * 3.0)
	_perk_input(delta)
	_hook_signals()
	queue_redraw()

func _hook_signals() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		var id := p.get_instance_id()
		if connected.has(id):
			continue
		connected[id] = true
		if p.has_signal("hiccup"):
			p.hiccup.connect(_on_hiccup.bind(_pid(p)))
	var w := get_tree().get_first_node_in_group("waves")
	if w == null:
		w = get_tree().current_scene.find_child("Waves", true, false) if get_tree().current_scene else null
	if w and w.has_signal("wave_started") and not connected.has(w.get_instance_id()):
		connected[w.get_instance_id()] = true
		w.wave_started.connect(_on_wave)
		_waves_ref = weakref(w)

	var g := UiUtil.game()
	if g and g.has_signal("combo_changed") and not g.combo_changed.is_connected(_on_combo):
		g.combo_changed.connect(_on_combo)
		combo_sig = true
	if g and g.has_signal("boss_phase_changed") and not g.boss_phase_changed.is_connected(_on_boss_phase):
		g.boss_phase_changed.connect(_on_boss_phase)
	if g and g.has_signal("hicks_chain") and not g.hicks_chain.is_connected(_on_chain):
		g.hicks_chain.connect(_on_chain)
	if g and g.has_signal("hicks_chain_multi") and not g.hicks_chain_multi.is_connected(_on_chain_multi):
		g.hicks_chain_multi.connect(_on_chain_multi)
	if g and g.has_signal("perk_offer") and not g.perk_offer.is_connected(_on_perk_offer):
		g.perk_offer.connect(_on_perk_offer)
		g.perk_chosen.connect(_on_perk_chosen)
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
	var w: Object = _waves_ref.get_ref() if _waves_ref else null
	wave_theme = str(w.get("wave_theme")) if w and w.get("wave_theme") != null else ""

func _on_boss_phase(_boss, n) -> void:
	phase_n = int(n)
	phase_flash = 2.2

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
		var hs := 1.0       # Splitscreen: Slot skaliert mit der View-Hoehe (360 px = 1.0)
		var vr := Rect2(Vector2.ZERO, sz)
		if ss:
			var r: Rect2 = ss.rect_for(pid)
			vr = r
			hs = clampf(minf(r.size.y / 360.0, r.size.x / 520.0), 0.55, 1.0)
			o = r.position + Vector2(16 * hs, r.size.y - 86 * hs)
		else:
			var corner := [Vector2(16, 16), Vector2(sz.x - slot_w - 16, 16), Vector2(16, sz.y - 86), Vector2(sz.x - slot_w - 16, sz.y - 86)]
			o = corner[posmod(pid, 4)]
		# alles relativ zu o zeichnen, um o skaliert: T(p) = o + (p - o) * hs
		draw_set_transform(o * (1.0 - hs), 0.0, Vector2(hs, hs))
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
		var inp_n := UiUtil.autoload("Inputs")
		var pn: String = inp_n.player_name(pid) if inp_n and inp_n.has_method("player_name") else ""
		if pn != "":
			draw_string(font, o + Vector2(10, 66), pn, HORIZONTAL_ALIGNMENT_LEFT, 54, 11, Color(col, 0.9 * a))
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
				var hy := 92.0 if o.y + 100.0 * hs < vr.end.y else -36.0   # unten kein Platz -> ueber dem Score
				draw_string(font, o + Vector2(0, hy), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.85 * ha * a))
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
			bo.y += 34
		# Versus-Power-ups (Core: turbo_t / shield_t), blinken in der letzten 1,5 s
		var turbo := float(UiUtil.prop(p, ["turbo_t"], 0.0))
		if turbo > 0.0 and not dead and (turbo > 1.5 or fmod(t * 6.0, 1.0) > 0.35):
			_badge(bo, font, "TURBO %.1f" % turbo, Color("ffe14d"), 1.0 + 0.06 * sin(t * 20.0))
			bo.y += 34
		var shield := float(UiUtil.prop(p, ["shield_t"], 0.0))
		if shield > 0.0 and not dead:
			if shield > 1.5 or fmod(t * 6.0, 1.0) > 0.35:
				_badge(bo, font, "SCHILD %.1f" % shield, Color("6be0ff"), 1.0)
			draw_arc(o + Vector2(36, 35), 24, 0, TAU, 32, Color("6be0ff", 0.6 + 0.4 * sin(t * 6.0)), 3)
			bo.y += 34
		if p.is_in_group("downed") and p.has_method("revive_progress"):
			var rp: float = clamp(float(p.revive_progress()), 0.0, 1.0)
			draw_arc(o + Vector2(36, 35), 26, -PI / 2, -PI / 2 + TAU * rp, 32, Color("7dff6b"), 5)
		elif dead:
			draw_line(o + Vector2(10, 10), o + Vector2(slot_w - 10, 60), Color(1, 0, 0, 0.8), 5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_boss(sz, font)
	_draw_combo(sz, font)
	_draw_chain(sz, font)
	_draw_arena(sz, font)
	_draw_perks(sz, font)
	_draw_daily(sz, font)
	if wave > 0:
		var txt := "%d" % wave
		var fs := 40 + int(wave_flash * 30)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if _split():   # Splitscreen: Welle liegt auf dem Trenner -> dunkles Schild dahinter
			draw_rect(Rect2(Vector2(sz.x / 2 - w / 2 - 12, 56 - fs * 0.8), Vector2(w + 24, fs * 0.95)), Color(0.05, 0.03, 0.1, 0.75))
		draw_string(font, Vector2(sz.x / 2 - w / 2, 56), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.6 + 0.4 * min(wave_flash, 1.0)))
		if wave_theme != "":
			_draw_theme(sz, font)
	if players.is_empty():
		var c := Vector2(sz.x / 2, sz.y - 60)
		draw_circle(c, 26, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
		draw_line(c + Vector2(-10, -10), c + Vector2(10, 10), Color.WHITE, 5)
		draw_line(c + Vector2(-10, 10), c + Vector2(10, -10), Color.WHITE, 5)

## Tages-Challenge: Modifier-Name oben mittig, Beschreibung die ersten 8 s
func _draw_daily(sz: Vector2, font: Font) -> void:
	var g := UiUtil.game()
	if g == null or not bool(g.get("daily")): return
	var id := str(g.get("daily_mod")) if g.get("daily_mod") != null else ""
	var mods = g.get_script().get_script_constant_map().get("DAILY_MODS") if g.get_script() else null
	if id == "" or not (mods is Dictionary) or not mods.has(id): return
	var nm := "TAGES: " + str(mods[id].get("name", id))
	var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var y := 4.0
	draw_rect(Rect2(Vector2(sz.x / 2 - w / 2 - 10, y), Vector2(w + 20, 22)), Color(0.05, 0.1, 0.2, 0.7))
	draw_string(font, Vector2(sz.x / 2 - w / 2, y + 17), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("7af0ff"))
	if t < 8.0:
		var ds := str(mods[id].get("desc", ""))
		var dw := font.get_string_size(ds, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(sz.x / 2 - dw / 2, y + 40), ds, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.85 * clampf(8.0 - t, 0, 1)))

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
	var pos := Vector2(sz.x / 2 - w / 2, maxf(sz.y * 0.26, 232.0))   # unter COMBO (y 156 + Balken)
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

var _split_ref: WeakRef
func _split() -> Node:
	if _split_ref:
		var r = _split_ref.get_ref()
		if r != null and is_instance_valid(r) and r.is_inside_tree():
			return r
	var cs := get_tree().current_scene
	if cs == null:
		return null
	for n in cs.find_children("*", "Control", true, false):
		if n is SplitScreen:
			_split_ref = weakref(n)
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
	if phase_flash > 1.6:   # Phasenwechsel: Balken blitzt weiss
		draw_rect(Rect2(pos, Vector2(w, 18)), Color(1, 1, 1, (phase_flash - 1.6) / 0.6))
	draw_rect(Rect2(pos, Vector2(w, 18)), Color(1, 1, 1, 0.6), false, 2.0)
	if phase_flash > 0.0 and phase_n >= 2:
		var ptxt := "PHASE %d!" % phase_n
		var k := minf(phase_flash, 1.0)
		var pfs := int(30 + 26 * minf((phase_flash - 1.2) * 2.0, 1.0)) if phase_flash > 1.2 else 30
		var sh := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 4.0 * maxf(0.0, phase_flash - 1.4)
		var pw := font.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
		var pp := Vector2(sz.x / 2 - pw / 2, pos.y + 52 + pfs) + sh
		draw_string_outline(font, pp, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, 8, Color(0.15, 0, 0.05, 0.85 * k))
		draw_string(font, pp, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Color("ff4d8a").lerp(Color.WHITE, 0.4 * pulse) * Color(1, 1, 1, k))
	var ph := int(UiUtil.prop(boss, ["boss_phase"], 0))
	if ph > 0:
		for k in 3:
			draw_circle(Vector2(pos.x + w + 22 + k * 18, pos.y + 9), 6, Color("ff4d8a") if k < ph else Color(1, 1, 1, 0.2))
	var name := str(UiUtil.prop(boss, ["boss_name"], "DER UNTOTE DÖNERMANN"))
	var nw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(sz.x / 2 - nw / 2, pos.y + 40), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.9))


## Perk-Wahl (game.perk_offer): pro Spieler 3 Karten in seiner View, links/rechts + X, Auto-Pick nach 8 s (Core).
func _on_perk_offer(pid, ids) -> void:
	if pid == null or not (ids is Array) or ids.is_empty(): return
	pid = int(pid)
	perk_off[pid] = {"ids": ids, "sel": 1 if ids.size() > 1 else 0, "t": 0.0, "lx": 0.0}
	UiUtil.sfx("ui_pause")

func _on_perk_chosen(pid, id, lvl) -> void:
	if pid == null or id == null: return
	pid = int(pid); id = str(id); lvl = int(lvl) if lvl != null else 1
	perk_off.erase(pid)
	var g := _game()
	var nm: String = id.to_upper()
	if g and "PERKS" in g and g.PERKS.has(id): nm = g.PERKS[id].name
	perk_done[pid] = [nm, lvl, 1.2]
	UiUtil.sfx("ui_select")

func _perk_input(delta: float) -> void:
	for k in perk_done.keys():
		perk_done[k][2] -= delta
		if perk_done[k][2] <= 0.0: perk_done.erase(k)
	if perk_off.is_empty(): return
	var inp := UiUtil.autoload("Inputs")
	var g := _game()
	for pid in perk_off.keys():
		var o: Dictionary = perk_off[pid]
		o.t += delta
		if g and "perk_pending" in g and not g.perk_pending.has(pid):
			perk_off.erase(pid)
			continue
		if inp == null: continue
		var x := 0.0
		if inp.has_method("get_move"): x = inp.get_move(pid).x
		if absf(x) > 0.6 and absf(o.lx) <= 0.6:
			o.sel = clampi(o.sel + (1 if x > 0 else -1), 0, o.ids.size() - 1)
			UiUtil.sfx("ui_move")
		o.lx = x
		if o.t > 0.35 and inp.has_method("pressed") and inp.pressed(pid, "confirm") and g and g.has_method("choose_perk"):
			g.choose_perk(pid, o.ids[o.sel])

func _game() -> Node:
	var gs := get_tree().get_nodes_in_group("game")
	if not gs.is_empty(): return gs[0]
	return get_tree().current_scene

func _view_rect(pid: int, sz: Vector2) -> Rect2:
	var ss := _split()
	if ss and ss.has_method("rect_for"): return ss.rect_for(pid)
	return Rect2(Vector2.ZERO, sz)

func _draw_perks(sz: Vector2, font: Font) -> void:
	var g := _game()
	for pid in perk_done.keys():
		var r := _view_rect(pid, sz)
		var d: Array = perk_done[pid]
		var txt: String = d[0] + (" %d" % d[1] if d[1] > 1 else "") + "!"
		var fs := int(clampf(r.size.y * 0.07, 22, 44))
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, r.position + Vector2((r.size.x - w) * 0.5, r.size.y * 0.32 - (1.2 - d[2]) * 30.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiUtil.player_color(pid), clampf(d[2] * 2.0, 0, 1)))
	for pid in perk_off.keys():
		var o: Dictionary = perk_off[pid]
		var r := _view_rect(pid, sz)
		var col := UiUtil.player_color(pid)
		var n: int = o.ids.size()
		var pop := minf(1.0, o.t * 5.0)
		var cw := minf(200.0, (r.size.x - 40.0) / n - 10.0)
		var ch := minf(150.0, r.size.y * 0.42)
		var tot := n * cw + (n - 1) * 10.0
		var base := r.position + Vector2((r.size.x - tot) * 0.5, r.size.y * 0.5 - ch * 0.5)
		var fs_t := int(clampf(r.size.y * 0.055, 16, 30))
		var ip := UiUtil.autoload("Inputs")
		var head := "%s: PERK WAEHLEN" % (ip.display_name(pid) if ip and ip.has_method("display_name") else "P%d" % (pid + 1))
		var hw := font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t).x
		draw_string(font, r.position + Vector2((r.size.x - hw) * 0.5, base.y - 14), head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t, Color(col, pop))
		var p := _player_node(pid)
		for i in n:
			var id: String = o.ids[i]
			var nm := id.to_upper()
			var desc := ""
			if g and "PERKS" in g and g.PERKS.has(id):
				nm = g.PERKS[id].name
				desc = g.PERKS[id].desc
			var lvl := 0
			if p and "perks" in p: lvl = int(p.perks.get(id, 0))
			var sel: bool = i == o.sel
			var s := (1.0 + 0.06 * sin(t * 8.0)) if sel else 0.92
			var c := base + Vector2(i * (cw + 10.0), 0)
			var rc := Rect2(c + Vector2(cw, ch) * (1.0 - s * pop) * 0.5, Vector2(cw, ch) * s * pop)
			draw_rect(rc, Color(0.1, 0.05, 0.15, 0.85))
			draw_rect(rc, Color(col, 1.0) if sel else Color(1, 1, 1, 0.35), false, 4.0 if sel else 2.0)
			if pop < 1.0: continue
			var fs := int(clampf(cw * 0.1, 12, 20))
			var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var fx := UiUtil.autoload("Fx")
			var iy := rc.size.y * 0.3
			if fx and fx.has_method("draw_perk_icon"):
				var isz := clampf(rc.size.y * 0.26, 18, 44)
				fx.draw_perk_icon(self, id, rc.position + Vector2(rc.size.x * 0.5, 8 + isz * 0.5), isz, lvl, 1.0)
				iy = 14 + isz + fs * 0.8
			draw_string(font, rc.position + Vector2((rc.size.x - nw) * 0.5, iy), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col if sel else Color.WHITE)
			draw_multiline_string(font, rc.position + Vector2(8, iy + fs * 1.1), desc, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x - 16, maxi(10, fs - 5), 3, Color(1, 1, 1, 0.85))
			var lv := "Stufe %d > %d" % [lvl, lvl + 1]
			var lw := font.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, fs - 6)).x
			draw_string(font, rc.position + Vector2((rc.size.x - lw) * 0.5, rc.size.y - 10), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, fs - 6), Color(1, 0.85, 0.3, 0.9))
		var left: float = 8.0 - o.t
		if g and "PERK_TIMEOUT" in g: left = float(g.PERK_TIMEOUT) - o.t
		var bw := tot * clampf(left / 8.0, 0, 1)
		draw_rect(Rect2(base + Vector2(0, ch + 10), Vector2(bw, 6)), Color(col, 0.8))

func _player_node(pid: int) -> Node:
	for p in get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("downed"):
		if _pid(p) == pid: return p
	return null


## Gebunden statt Lambda: kein Capture auf freigegebenen Spieler (Hotjoin-Leave). hiccup(player) + gebundene pid.
func _on_hiccup(_pl, pid: int) -> void:
	hic_flash[pid] = 1.0

## Themen-Welle unter der Wellennummer: gross beim Start, danach kleines Schild
func _draw_theme(sz: Vector2, font: Font) -> void:
	var zom := wave_theme == "zombies"
	var txt := "ZOMBIE-HORDE!" if zom else "GEISTERSTUNDE!"
	var col := Color(0.55, 0.9, 0.35) if zom else Color(0.75, 0.88, 1.0)
	var k := minf(wave_flash, 1.0)
	var fs := int(18 + 22 * k)
	var wob := sin(t * (14.0 if zom else 5.0)) * (3.0 if zom else 6.0) * k
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := 56.0 + 14.0 + fs
	var a := 0.75 + 0.25 * k if zom else 0.55 + 0.35 * (0.5 + 0.5 * sin(t * 3.0))
	draw_rect(Rect2(Vector2(sz.x / 2 - tw / 2 - 10, y - fs * 0.85), Vector2(tw + 20, fs * 1.1)), Color(0.05, 0.03, 0.1, 0.55 * a))
	draw_string_outline(font, Vector2(sz.x / 2 - tw / 2 + wob, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8 * a))
	draw_string(font, Vector2(sz.x / 2 - tw / 2 + wob, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, a))
