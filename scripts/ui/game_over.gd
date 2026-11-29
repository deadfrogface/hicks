extends Control
## Game Over, wenn alle Spieler tot sind. X = neu starten.

var had_players := false
var t := 0.0
var wave := 0
var cooldown := 0.0
var score := 0
var record := false
var dead_t := 0.0
var table: Array = []
var rank := -1
var stats: Array = []  # [{pid, score, kills, hicks, revives, perks}] (game.run_stats)
var mode := ""  # Tab: "solo" | "coop" | "daily"
var run_mode := ""  # Modus dieses Laufs
var run_rank := -1
var cnt := 0.0  # Hochzaehl-Fortschritt 0..1
var tick_t := 0.0
var last_sum := -1
var cnt_done := false
const CNT_START := 0.9
const CNT_DUR := 1.4
const TABS := ["solo", "coop", "daily"]
const HS_PATH := "res://scripts/highscore.gd"
var HS: Script = load(HS_PATH) if ResourceLoader.exists(HS_PATH) else null
const NAME_ENTRY := "res://scripts/input/name_entry.gd"
var name_entry: Control = null   # aktiv bei Platz in der Tabelle (Input-Widget), blockiert X-Neustart

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _process(delta: float) -> void:
	t += delta
	if not visible:
		var g := UiUtil.game()
		if g and g.has_signal("game_over"):
			if not g.game_over.is_connected(_show):
				g.game_over.connect(_show)
		var players := get_tree().get_nodes_in_group("players")
		var alive := 0
		for p in players:
			var dead := bool(UiUtil.prop(p, ["dead", "is_dead"], false)) or float(UiUtil.prop(p, ["hp"], 1.0)) <= 0.0
			if not dead and not p.is_queued_for_deletion():
				alive += 1
		if players.size() > 0:
			had_players = true
		# Fallback, falls game_over nicht kommt: 2,5 s niemand am Leben (Death-Slowmo laeuft vorher aus)
		var lives := int(g.get("solo_lives")) if g and g.has_method("is_solo") and g.is_solo() and g.get("solo_lives") != null else 0
		if get_tree().paused or lives > 0:
			dead_t = 0.0
		else:
			dead_t = dead_t + delta / maxf(Engine.time_scale, 0.05) if had_players and alive == 0 else 0.0
		if g and bool(g.get("versus")): dead_t = 0.0
		if dead_t > 4.0:
			_show()
		return
	cooldown -= delta
	_count(delta)
	queue_redraw()
	if HS and run_mode != "":
		var dx := 0
		var inp := UiUtil.autoload("Inputs")
		if inp and inp.has_method("nav"):
			dx = (inp.nav(-1) as Vector2i).x
		elif Input.is_action_just_pressed("ui_left"): dx = -1
		elif Input.is_action_just_pressed("ui_right"): dx = 1
		if dx != 0:
			_set_tab(TABS[posmod(TABS.find(mode) + dx, TABS.size())])
			UiUtil.sfx("ui_move")
	if is_instance_valid(name_entry):
		return
	if cooldown <= 0.0 and UiUtil.any_pressed("back"):
		UiUtil.to_title()
		return
	if cooldown <= 0.0 and UiUtil.any_pressed("confirm"):
		var g := UiUtil.game()
		if g and g.has_method("restart"):
			g.restart()
		else:
			get_tree().paused = false
			get_tree().reload_current_scene()

func _show() -> void:
	if visible:
		return
	visible = true
	cooldown = 1.0
	t = 0.0
	cnt = 0.0
	tick_t = 0.0
	last_sum = -1
	cnt_done = false
	var hud := get_parent().get_node_or_null("HUD")
	if hud:
		wave = int(hud.get("wave"))
		hud.visible = false   # Welle/Combo nicht durch den Screen scheinen lassen
	var g := UiUtil.game()
	score = int(g.total_score()) if g and g.has_method("total_score") else 0
	if HS:
		# Core speichert selbst vor game_over; nur nachholen, falls game_over nicht kam (Fallback/QA)
		if g and g.has_method("_record_highscore"):
			g._record_highscore()
		var ok: bool = not (g and "_hs_recorded" in g) or bool(g.get("_hs_recorded"))
		var lm := _tab_of(str(HS.last_mode))
		var gm := _tab_of(str(g.mode_name())) if g and g.has_method("mode_name") else ("solo" if UiUtil.mode == "solo" else "coop")
		run_mode = lm if ok and str(HS.last_mode) != "" else gm
		run_rank = int(HS.last_rank) if ok and lm == run_mode else -1
		record = run_rank == 0
		_set_tab(run_mode)
		_start_name_entry()
	else:
		record = UiUtil.save_best(score, wave)
		rank = UiUtil.last_rank
		table = UiUtil.load_table()
	if OS.get_environment("HICKS_GO_REC") == "1": record = true   # QA: Rekord-Anzeige erzwingen
	stats.clear()
	if g and g.has_method("run_stats"):
		for e in g.run_stats():
			if e is Dictionary: stats.append(e)
	if stats.is_empty():
		for grp in ["players", "downed"]:
			for p in get_tree().get_nodes_in_group(grp):
				stats.append({"pid": int(UiUtil.prop(p, ["pid"], 0)), "score": int(UiUtil.prop(p, ["score"], 0)), "kills": int(UiUtil.prop(p, ["kills"], 0)), "hicks": int(UiUtil.prop(p, ["hicks_n"], 0)), "revives": int(UiUtil.prop(p, ["revives_n"], 0)), "perks": UiUtil.prop(p, ["perks"], {})})
	stats.sort_custom(func(a, b): return int(a.get("pid", 0)) < int(b.get("pid", 0)))
	# nur wenn diese Runde gezaehlt wurde (Versus zaehlt nicht -> sonst alte Meldung)
	var counted: bool = g != null and g.get("_hs_recorded") == true and g.get("versus") != true
	unlock_new = Unlocks.last_new.duplicate() if counted else []
	unlock_goal = Unlocks.next_goal() if counted else []
	UiUtil.sfx("explode")
	var fx := UiUtil.autoload("Fx")
	if fx and fx.has_method("shake"):
		fx.shake(20.0)
	get_tree().paused = true

## Highscore-Platz: Namenseingabe per Pad/Tastatur (niedrigster menschlicher Spieler). Nicht bei Bots/QA.
func _start_name_entry() -> void:
	if run_rank < 0 or not ResourceLoader.exists(NAME_ENTRY): return
	for e in ["HICKS_BOT", "HICKS_QA", "HICKS_SHOT", "HICKS_GO"]:
		if OS.get_environment(e) != "": return
	var inp := UiUtil.autoload("Inputs")
	if inp == null or not inp.has_method("name_entry_pid"): return
	var pid: int = inp.name_entry_pid()
	if pid < 0: return
	name_entry = load(NAME_ENTRY).new()
	name_entry.pid = pid
	name_entry.color = UiUtil.player_color(pid)
	add_child(name_entry)
	name_entry.submitted.connect(_on_name, CONNECT_ONE_SHOT)

func _on_name(n: String) -> void:
	if HS and HS.has_method("set_last_name"): HS.set_last_name(n)
	_set_tab(mode)
	UiUtil.sfx("ui_confirm")
	cooldown = 0.6
	if is_instance_valid(name_entry): name_entry.queue_free()
	name_entry = null

## Stats hochzaehlen: stats_tick pro sichtbarem Schritt, am Ende stats_done (1 = Rekord).
func _count(delta: float) -> void:
	if cnt_done: return
	cnt = clampf((t - CNT_START) / CNT_DUR, 0.0, 1.0)
	if stats.is_empty():
		cnt_done = cnt >= 1.0
		return
	tick_t -= delta
	var sm := 0
	for e in stats:
		sm += _cv(e, "score") + _cv(e, "kills") + _cv(e, "hicks") + _cv(e, "revives")
	if sm != last_sum and cnt > 0.0 and tick_t <= 0.0:
		last_sum = sm
		tick_t = 0.06
		UiUtil.sfx("stats_tick")
	if cnt >= 1.0:
		cnt_done = true
		var s := UiUtil.autoload("Sfx")
		if s and s.has_method("play"):
			s.play("stats_done", null, 1 if record else 0)

func _cv(e: Dictionary, k: String) -> int:
	var v: float = float(e.get(k, 0))
	return int(round(v * (1.0 - pow(1.0 - cnt, 3.0))))

static func _tab_of(m: String) -> String:
	if m.begins_with("daily"): return "daily"
	return "solo" if m == "solo" else "coop"

func _set_tab(m: String) -> void:
	mode = m
	table = HS.table(m)
	rank = run_rank if m == run_mode else -1

## Layout: links (0..0.66 w) Titel, Welle, Score, Rekord/Platz, Spieler-Spalten; rechts Toplisten-Panel
## (gleitet nach dem Hochzaehlen herein). Skaliert mit der Fenstergroesse (1280x720 = 1.0).
func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var k := clampf(minf(sz.x / 1280.0, sz.y / 720.0), 0.55, 1.6)
	var lx := sz.x * 0.36
	var bga := minf(0.82, t * 1.2)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]), PackedColorArray([Color(0.2, 0.04, 0.12, bga), Color(0.12, 0.03, 0.16, bga), Color(0.05, 0.01, 0.08, bga), Color(0.18, 0.02, 0.06, bga)]))
	# Titel faellt rein
	var ta := _ease(t * 2.5)
	var txt := "HICKS... X_X"
	var wob := Vector2(sin(t * 7) * 6 * k, 0)
	var ty := lerpf(-40.0, sz.y * 0.17, ta)
	UiUtil.title(self, Vector2(lx, ty) + wob, txt, int(84 * k), Color(UiUtil.CHILI.lightened(0.15), ta))
	# Welle-Badge
	if wave > 0:
		var wa := _ease((t - 0.3) * 3.0)
		var wt := "WELLE %d" % wave
		var wfs := UiUtil.snap_fs(52 * k * (1.0 + 0.25 * (1.0 - wa)))
		var ww := font.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
		var wy := sz.y * 0.29
		ww = UiUtil.text_w(wt, wfs, UiUtil.bold())
		UiUtil.pill(self, Rect2(Vector2(lx - ww / 2 - 28 * k, wy - wfs * 0.86), Vector2(ww + 56 * k, wfs * 1.12)), UiUtil.PANEL, UiUtil.ORANGE, wa)
		UiUtil.title(self, Vector2(lx, wy), wt, wfs, Color(UiUtil.CREAM, wa))
	# Gesamt-Score zaehlt mit hoch
	var sa := _ease((t - 0.5) * 3.0)
	var sv := int(round(score * (1.0 - pow(1.0 - cnt, 3.0))))
	var scol := UiUtil.GOLD if record and cnt_done else UiUtil.CREAM
	UiUtil.text(self, Vector2(lx, sz.y * 0.335), "PUNKTE", int(15 * k), Color(UiUtil.GOLD, 0.8 * sa), 1, 3)
	UiUtil.title(self, Vector2(lx, sz.y * 0.415), str(sv), int(56 * k), Color(scol, sa))
	# Rekord / Platz nach dem Hochzaehlen
	var da := t - (CNT_START + CNT_DUR)
	if cnt_done and da > 0.0:
		var ra := _ease(da * 3.0)
		var ry := sz.y * 0.475
		if record:
			var pop := 1.0 + 0.6 * (1.0 - _ease(da * 4.0)) + 0.06 * sin(t * 9.0)
			var rt := "NEUER REKORD!"
			var rfs := UiUtil.snap_fs(40 * k * pop)
			var rw := font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
			for j in 10:   # Funken
				var ang := t * 1.6 + TAU * j / 10.0
				var rr := rw * 0.55 + 10.0 * sin(t * 5.0 + j)
				var sp := Vector2(lx, ry - rfs * 0.35) + Vector2(cos(ang) * rr, sin(ang) * rfs * 0.9)
				draw_circle(sp, 3.0 * k + 2.0 * sin(t * 8.0 + j), Color.from_hsv(fmod(j * 0.1 + t * 0.4, 1.0), 0.6, 1.0, ra))
			var x := lx - rw / 2
			for ci in rt.length():
				var ch := rt[ci]
				var lc := Color.from_hsv(fmod(0.12 + ci * 0.05 + t * 0.5, 1.0), 0.55, 1.0, ra)
				var dy := sin(t * 9.0 + ci * 0.6) * 4.0 * k
				draw_string_outline(font, Vector2(x, ry + dy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, 8, Color(0, 0, 0, 0.8 * ra))
				draw_string(font, Vector2(x, ry + dy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, lc)
				x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
		elif run_rank >= 0:
			UiUtil.title(self, Vector2(lx, ry), "PLATZ %d IN DER TOPLISTE!" % (run_rank + 1), int(30 * k), Color(UiUtil.GOLD, ra))
		elif not table.is_empty():
			var rt2 := "REKORD: %d" % int(table[0].get("score", 0))
			var rw2 := UiUtil.text_w(rt2, int(18 * k))
			UiUtil.pill(self, Rect2(Vector2(lx - rw2 / 2 - 16, ry - 22 * k), Vector2(rw2 + 32, 30 * k)), UiUtil.PANEL, Color(UiUtil.GOLD, 0.5), ra)
			UiUtil.text(self, Vector2(lx, ry), rt2, int(18 * k), Color(UiUtil.CREAM, 0.85 * ra), 1, 3)
	_draw_stats(sz, font, k)
	_draw_table(sz, font, k)
	_draw_unlock(sz, k)
	var py := sz.y * 0.95
	if is_instance_valid(name_entry):
		UiUtil.text(self, Vector2(lx, py), "NAME EINGEBEN", int(24 * k), Color(UiUtil.GOLD, 0.6 + 0.4 * sin(t * 5)), 1, 4, UiUtil.bold())
	elif cooldown <= 0.0:
		var inp := UiUtil.autoload("Inputs")
		if inp and inp.has_method("glyph_code"):
			var pa := UiUtil.ease_out(-cooldown * 3.0)
			var parts := [["confirm", "NOCHMAL"], ["back", "TITEL"]]
			var pw := UiUtil.draw_prompts(self, Vector2(lx, py), parts, 30.0 * k, 1.0, -1, true)
			UiUtil.pill(self, Rect2(Vector2(lx - pw / 2 - 22 * k, py - 23 * k), Vector2(pw + 44 * k, 46 * k)), UiUtil.PANEL, Color(UiUtil.CREAM, 0.45), pa)
			UiUtil.draw_prompts(self, Vector2(lx, py), parts, 30.0 * k, pa)
		else:
			var c := Vector2(lx, py)
			draw_circle(c, 24, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
			draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), Color.WHITE, 5)
			draw_line(c + Vector2(-12, 12), c + Vector2(12, -12), Color.WHITE, 5)

## Freischaltungen (Unlocks): neue Huete gross und bunt, sonst dezent das naechste Ziel mit Fortschritt.
var unlock_new: Array = []
var unlock_goal: Array = []
func _draw_unlock(sz: Vector2, k: float) -> void:
	var ua := _ease((t - (CNT_START + CNT_DUR) - 0.4) * 2.5)
	if ua <= 0.0: return
	var lx := sz.x * 0.36
	var y := sz.y * 0.875
	if not unlock_new.is_empty():
		var names: PackedStringArray = []
		for id in unlock_new: names.append(Unlocks.hat_name(int(id)))
		var txt := "NEUER HUT: %s!" % ", ".join(names)
		var pop := 1.0 + 0.4 * (1.0 - ua) + 0.04 * sin(t * 8.0)
		var fs := UiUtil.snap_fs(30 * k * pop)
		var w := UiUtil.text_w(txt, fs, UiUtil.bold())
		UiUtil.pill(self, Rect2(Vector2(lx - w / 2 - 24 * k, y - fs * 0.95), Vector2(w + 48 * k, fs * 1.3)), UiUtil.PANEL, Color.from_hsv(fmod(t * 0.4, 1.0), 0.5, 1.0), ua)
		UiUtil.title(self, Vector2(lx, y), txt, fs, Color(UiUtil.GOLD, ua))
		UiUtil.text(self, Vector2(lx, y + 24 * k), "aufsetzen: Pause > HUT", int(15 * k), Color(UiUtil.CREAM, 0.75 * ua), 1, 3)
	elif unlock_goal.size() == 3:
		var id := int(unlock_goal[0])
		var cur := mini(int(unlock_goal[1]), int(unlock_goal[2]))
		var txt := "NAECHSTER HUT: %s  -  %s  (%d/%d)" % [Unlocks.hat_name(id), String(Unlocks.HATS[id][3]), cur, int(unlock_goal[2])]
		UiUtil.text(self, Vector2(lx, y), txt, int(17 * k), Color(UiUtil.CREAM, 0.8 * ua), 1, 3)
		var bw := 260.0 * k
		var r := Rect2(Vector2(lx - bw / 2, y + 10 * k), Vector2(bw, 6 * k))
		draw_rect(r, Color(0, 0, 0, 0.4 * ua))
		draw_rect(Rect2(r.position, Vector2(bw * float(cur) / maxf(1.0, float(unlock_goal[2])), r.size.y)), Color(UiUtil.GOLD, ua))

static func _ease(x: float) -> float:
	var v := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - v, 3.0)

## Toplisten-Panel rechts: gleitet nach dem Hochzaehlen von rechts herein.
func _draw_table(sz: Vector2, font: Font, k: float) -> void:
	var sl := _ease((t - (CNT_START + CNT_DUR) + 0.15) * 2.5) if cnt_done else 0.0
	if sl <= 0.0: return
	var hx := sz.x * 0.68 + (1.0 - sl) * sz.x * 0.35
	var pw := sz.x * 0.3
	var top := sz.y * 0.2
	UiUtil.panel(self, Rect2(Vector2(hx - 20, top), Vector2(pw, sz.y * 0.6)), UiUtil.PANEL, 16.0, Color(UiUtil.GOLD, 0.55), sl, 2.0, 14.0)
	UiUtil.grad_rect(self, Rect2(Vector2(hx - 4, top + 3), Vector2(pw - 32, 3)), Color(UiUtil.GOLD, 0.0), Color(UiUtil.GOLD, 0.8 * sl))
	UiUtil.title(self, Vector2(hx, top + 70 * k), _header(), int(26 * k), Color(UiUtil.GOLD, sl), 0)
	if run_mode != "":
		var tx := hx
		for tb in TABS:
			var lbl: String = {"solo": "SOLO", "coop": "KOOP", "daily": "DAILY"}[tb]
			var on: bool = tb == mode
			var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * k)).x
			if on: UiUtil.pill(self, Rect2(Vector2(tx - 8, top + 11 * k), Vector2(lw + 16, 24 * k)), Color(UiUtil.ORANGE, 0.85), Color(UiUtil.CREAM, 0.6), sl)
			draw_string(font, Vector2(tx, top + 29 * k), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * k), Color(1, 1, 1, (1.0 if on else 0.45) * sl))
			tx += lw + 24
		draw_string(font, Vector2(tx, top + 29 * k), "< >", HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * k), Color(1, 1, 1, 0.35 * sl))
	var y0 := top + 112 * k
	var rh := minf(44.0 * k, (sz.y * 0.6 - 120 * k) / 5.0)
	if table.is_empty():
		draw_string(font, Vector2(hx, y0), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, int(24 * k), Color(1, 1, 1, 0.5 * sl))
	for i in table.size():
		var e: Dictionary = table[i]
		var y := y0 + i * rh
		var me := i == rank
		var ra := sl * _ease((t - (CNT_START + CNT_DUR) - 0.1 - i * 0.07) * 4.0)
		if me:
			UiUtil.panel(self, Rect2(Vector2(hx - 10, y - rh * 0.68), Vector2(pw - 40, rh * 0.9)), Color(UiUtil.GOLD, 0.2 + 0.12 * sin(t * 6)), 8.0, Color(UiUtil.GOLD, 0.7), ra, 2.0, 0.0)
		elif i % 2 == 0:
			UiUtil.panel(self, Rect2(Vector2(hx - 10, y - rh * 0.68), Vector2(pw - 40, rh * 0.9)), Color(1, 1, 1, 0.04), 8.0, Color(0, 0, 0, 0), ra, 0.0, 0.0)
		var col := UiUtil.GOLD if me else UiUtil.CREAM
		var fs := int(24 * k)
		draw_string(font, Vector2(hx, y), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, 0.7 * ra))
		draw_string(font, Vector2(hx + 40 * k, y), str(e.get("score", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, ra))
		if str(e.get("name", "")) != "":
			draw_string(font, Vector2(hx + 40 * k, y + 14 * k), str(e.get("name")).substr(0, 23), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), Color(col, 0.6 * ra))
		var info := "W%d %s" % [int(e.get("wave", 0)), "1P" if e.get("mode", "") == "solo" else "KOOP"]
		if mode != "":
			info = "W%d  %dP" % [int(e.get("wave", 0)), int(e.get("players", 1))]
			if int(e.get("combo", 0)) >= 2: info += "  x%d" % int(e.get("combo", 0))
		draw_string(font, Vector2(hx + 150 * k, y), info, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * k), Color(col, 0.7 * ra))
	if is_instance_valid(name_entry):
		name_entry.size = name_entry.custom_minimum_size
		name_entry.position = Vector2(hx - 20 + (pw - name_entry.size.x) * 0.5, y0 + table.size() * rh)

func _header() -> String:
	match mode:
		"solo": return "* SOLO"
		"coop": return "* KOOP"
		"daily": return "* DAILY " + Time.get_date_string_from_system()
	return "* HIGHSCORES"

## Run-Stats pro Spieler (game.run_stats): Spalten gleiten von unten herein (vor dem Hochzaehlen),
## Score/Kills/Hicks/Revives (Koop) zaehlen hoch, Perk-Icons, MVP-Krone im Koop.
func _draw_stats(sz: Vector2, font: Font, k: float) -> void:
	if stats.is_empty(): return
	var n := stats.size()
	var gap := 12.0 * k
	var cw := minf(200.0 * k, (sz.x * 0.6 - gap * (n - 1)) / n)
	var ch := minf(sz.y * 0.3, 210.0 * k)
	var y0 := sz.y * 0.53
	var fx := UiUtil.autoload("Fx")
	var coop := n > 1
	var mvp := -1
	if coop and cnt_done:
		var best := -1
		for e in stats:
			if int(e.get("score", 0)) > best:
				best = int(e.get("score", 0)); mvp = int(e.get("pid", 0))
	var inp := UiUtil.autoload("Inputs")
	var tot := n * cw + (n - 1) * gap
	var fsc := clampf(cw / 190.0, 0.6, 1.2)
	for i in n:
		var e: Dictionary = stats[i]
		var pid := int(e.get("pid", 0))
		var col := UiUtil.player_color(pid)
		var a := _ease((t - 0.35 - i * 0.12) * 3.0)
		if a <= 0.0: continue
		var x := sz.x * 0.36 - tot * 0.5 + i * (cw + gap)
		var y := y0 + (1.0 - a) * 60.0 * k
		var r := Rect2(Vector2(x, y), Vector2(cw, ch))
		UiUtil.panel(self, r, UiUtil.PANEL, 14.0, Color(col, 0.95 if pid == mvp else 0.5), a, 3.0 if pid == mvp else 2.0, 12.0)
		UiUtil.grad_rect(self, Rect2(r.position + Vector2(14, 3), Vector2(cw - 28, 4 * k)), Color(col, 0.2 * a), Color(col, a))
		var cx := x + cw * 0.5
		var nm: String = inp.display_name(pid) if inp and inp.has_method("display_name") else "P%d" % (pid + 1)
		UiUtil.text(self, Vector2(cx, y + 30 * fsc), nm, int(20 * fsc), Color(col.lerp(Color.WHITE, 0.15), a), 1, 4, UiUtil.bold())
		if pid == mvp:
			var cr := Vector2(cx, y - 8 * k)
			var cs := 14.0 * k
			draw_colored_polygon(PackedVector2Array([cr + Vector2(-cs, 0), cr + Vector2(-cs, -cs * 0.9), cr + Vector2(-cs * 0.4, -cs * 0.35), cr + Vector2(0, -cs * 1.1), cr + Vector2(cs * 0.4, -cs * 0.35), cr + Vector2(cs, -cs * 0.9), cr + Vector2(cs, 0)]), Color("ffd94d", a))
			_center(font, "MVP", Vector2(cx, y + ch - 8 * k), int(14 * fsc), Color("ffd94d", a * (0.7 + 0.3 * sin(t * 6.0))))
		UiUtil.title(self, Vector2(cx, y + 66 * fsc), str(_cv(e, "score")), int(32 * fsc), Color(UiUtil.CREAM, a))
		var rows := [["KILLS", _cv(e, "kills")], ["HICKS", _cv(e, "hicks")]]
		if coop: rows.append(["REVIVES", _cv(e, "revives")])
		var ry := y + 92 * fsc
		var rfs := int(15 * fsc)
		for rw in rows:
			draw_line(Vector2(x + 12 * fsc, ry + 5 * fsc), Vector2(x + cw - 12 * fsc, ry + 5 * fsc), Color(UiUtil.CREAM, 0.08 * a), 1.0)
			draw_string(font, Vector2(x + 12 * fsc, ry), str(rw[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, Color(UiUtil.GOLD, 0.75 * a))
			var vs := str(rw[1])
			var vw := font.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
			draw_string(font, Vector2(x + cw - 12 * fsc - vw, ry), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, Color(1, 1, 1, a))
			ry += rfs + 6 * fsc
		var pk = e.get("perks", {})
		if pk is Dictionary and fx and fx.has_method("draw_perk_icon"):
			var ids: Array = []
			for pkid in pk.keys():
				if int(pk[pkid]) > 0: ids.append(pkid)
			var isz := minf(24.0 * fsc, (cw - 12.0) / maxf(1, ids.size()) - 4.0)
			var iy := minf(ry + isz * 0.4, y + ch - isz * 0.6 - (14 * k if pid == mvp else 4.0))
			for j in ids.size():
				fx.draw_perk_icon(self, str(ids[j]), Vector2(cx + (j - (ids.size() - 1) / 2.0) * (isz + 4), iy), isz, int(pk[ids[j]]), a)

func _center_o(font: Font, txt: String, p: Vector2, fs: int, col: Color, ol: int) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, p - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, Color(0, 0, 0, 0.75 * col.a))
	draw_string(font, p - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _center(font: Font, txt: String, p: Vector2, fs: int, col: Color) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
