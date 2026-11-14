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
	stats.clear()
	if g and g.has_method("run_stats"):
		for e in g.run_stats():
			if e is Dictionary: stats.append(e)
	if stats.is_empty():
		for grp in ["players", "downed"]:
			for p in get_tree().get_nodes_in_group(grp):
				stats.append({"pid": int(UiUtil.prop(p, ["pid"], 0)), "score": int(UiUtil.prop(p, ["score"], 0)), "kills": int(UiUtil.prop(p, ["kills"], 0)), "hicks": int(UiUtil.prop(p, ["hicks_n"], 0)), "revives": int(UiUtil.prop(p, ["revives_n"], 0)), "perks": UiUtil.prop(p, ["perks"], {})})
	stats.sort_custom(func(a, b): return int(a.get("pid", 0)) < int(b.get("pid", 0)))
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
	if cnt_done or stats.is_empty(): return
	cnt = clampf((t - CNT_START) / CNT_DUR, 0.0, 1.0)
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

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.2, 0, 0, min(0.75, t)))
	var txt := "HICKS... X_X"
	var fs := 96
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var wob := Vector2(sin(t * 7) * 6, 0)
	draw_string(font, Vector2(sz.x * 0.36 - w / 2, sz.y * 0.42) + wob, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ff4d4d"))
	if wave > 0:
		var wt := "WELLE %d" % wave
		var ww := font.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		draw_string(font, Vector2(sz.x * 0.36 - ww / 2, sz.y * 0.58), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color.WHITE)
	var st := ("* " if record else "") + str(score)
	var sw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	draw_string(font, Vector2(sz.x * 0.36 - sw / 2, sz.y * 0.66), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color("ffd94d") if record else Color.WHITE)
	if record:
		var rt := "NEUER REKORD!"
		var rw := font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string(font, Vector2(sz.x * 0.36 - rw / 2, sz.y * 0.73), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color("ffd94d").lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 8)))
	_draw_stats(sz, font)
	var hx := sz.x * 0.68
	draw_rect(Rect2(Vector2(hx - 20, sz.y * 0.2), Vector2(sz.x * 0.3, sz.y * 0.56)), Color(1, 1, 1, 0.06))
	draw_string(font, Vector2(hx, sz.y * 0.285), _header(), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("ffd94d"))
	if run_mode != "":
		var tx := hx
		for tb in TABS:
			var lbl: String = {"solo": "SOLO", "coop": "KOOP", "daily": "DAILY"}[tb]
			var on: bool = tb == mode
			var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			if on: draw_rect(Rect2(Vector2(tx - 6, sz.y * 0.205), Vector2(lw + 12, 24)), Color(1, 0.85, 0.3, 0.3))
			draw_string(font, Vector2(tx, sz.y * 0.205 + 19), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 1.0 if on else 0.45))
			tx += lw + 24
		draw_string(font, Vector2(tx, sz.y * 0.205 + 19), "< >", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.35))
	if table.is_empty():
		draw_string(font, Vector2(hx, sz.y * 0.36), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.5))
	for i in table.size():
		var e: Dictionary = table[i]
		var y := sz.y * 0.36 + i * 44
		var me := i == rank
		if me:
			draw_rect(Rect2(Vector2(hx - 10, y - 30), Vector2(sz.x * 0.28, 40)), Color(1, 0.85, 0.3, 0.2 + 0.15 * sin(t * 6)))
		var col := Color("ffd94d") if me else Color.WHITE
		draw_string(font, Vector2(hx, y), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(col, 0.7))
		draw_string(font, Vector2(hx + 40, y), str(e.get("score", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
		if str(e.get("name", "")) != "":
			draw_string(font, Vector2(hx + 40, y + 14), str(e.get("name")).substr(0, 23), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.6))
		var info := "W%d %s" % [int(e.get("wave", 0)), "1P" if e.get("mode", "") == "solo" else "KOOP"]
		if mode != "":
			info = "W%d  %dP" % [int(e.get("wave", 0)), int(e.get("players", 1))]
			if int(e.get("combo", 0)) >= 2: info += "  x%d" % int(e.get("combo", 0))
		draw_string(font, Vector2(hx + 160, y), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(col, 0.7))
	if is_instance_valid(name_entry):
		name_entry.size = name_entry.custom_minimum_size
		name_entry.position = Vector2(hx - 20 + (sz.x * 0.3 - name_entry.size.x) * 0.5, sz.y * 0.36 + table.size() * 44 + 6)
		_center(font, "NAME EINGEBEN", Vector2(sz.x * 0.36, sz.y * 0.94), 24, Color(1, 0.85, 0.3, 0.6 + 0.4 * sin(t * 5)))
	elif cooldown <= 0.0:
		var c := Vector2(sz.x * 0.36, sz.y * 0.94)
		draw_circle(c, 24, Color(0.25, 0.45, 1, 0.5 + 0.5 * sin(t * 5)))
		draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), Color.WHITE, 5)
		draw_line(c + Vector2(-12, 12), c + Vector2(12, -12), Color.WHITE, 5)

func _header() -> String:
	match mode:
		"solo": return "* SOLO"
		"coop": return "* KOOP"
		"daily": return "* DAILY " + Time.get_date_string_from_system()
	return "* HIGHSCORES"

## Run-Stats pro Spieler (game.run_stats): Score, Kills, Hicks, Revives (nur Koop), Perk-Icons.
func _draw_stats(sz: Vector2, font: Font) -> void:
	if stats.is_empty(): return
	var n := stats.size()
	var cw := minf(190.0, sz.x * 0.66 / n)
	var y0 := sz.y * 0.76
	var fx := UiUtil.autoload("Fx")
	var coop := n > 1
	for i in n:
		var e: Dictionary = stats[i]
		var pid := int(e.get("pid", 0))
		var col := UiUtil.player_color(pid)
		var x := sz.x * 0.36 + (i - (n - 1) / 2.0) * cw
		var a := clampf(t * 2.0 - 0.6 - i * 0.25, 0, 1)
		if a <= 0.0: continue
		draw_rect(Rect2(Vector2(x - cw * 0.46, y0 - 22), Vector2(cw * 0.92, 92)), Color(0, 0, 0, 0.35 * a))
		draw_rect(Rect2(Vector2(x - cw * 0.46, y0 - 22), Vector2(4, 92)), Color(col, a))
		var inp := UiUtil.autoload("Inputs")
		var nm: String = inp.display_name(pid) if inp and inp.has_method("display_name") else "P%d" % (pid + 1)
		var head := "%s  %d" % [nm, _cv(e, "score")]
		_center(font, head, Vector2(x, y0), 20, Color(col, a))
		var line := "%d KILLS  %d HICKS" % [_cv(e, "kills"), _cv(e, "hicks")]
		if coop: line += "  %d REV" % _cv(e, "revives")
		_center(font, line, Vector2(x, y0 + 24), 14 if coop else 16, Color(1, 1, 1, 0.85 * a))
		var pk = e.get("perks", {})
		if pk is Dictionary and fx and fx.has_method("draw_perk_icon"):
			var ids: Array = []
			for k in pk.keys():
				if int(pk[k]) > 0: ids.append(k)
			for j in ids.size():
				fx.draw_perk_icon(self, str(ids[j]), Vector2(x + (j - (ids.size() - 1) / 2.0) * 30, y0 + 50), 24, int(pk[ids[j]]), a)

func _center(font: Font, txt: String, p: Vector2, fs: int, col: Color) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
