extends Control
## Pause: Options/Esc toggelt. Menü mit Stick/Steuerkreuz, links/rechts ändert Werte, X bestätigt.
## Rechts: Highscore-Tabelle.

const TITLE_SCENE := "res://scenes/ui/title.tscn"
enum { RESUME, SFXV, MUSICV, AMBV, GFXV, ZOOMV, AIM, RUMBLE, TUTOR, BOTLV, STICKS, DEADZ, P_AIM, P_RUMBLE, P_INVY, HAT, B_CHILI, B_WATER, B_DASH, B_SPRINT, B_RECENTER, B_JUMP, B_RESET, B_PROFILE, TITLE }
const N_ITEMS := 25
const POPT := {P_AIM: "aim_assist", P_RUMBLE: "rumble", P_INVY: "invert_y"}
const BIND := {B_CHILI: "chili", B_WATER: "water", B_DASH: "dash", B_SPRINT: "sprint", B_RECENTER: "recenter", B_JUMP: "jump"}
var pid := 0
var capturing := ""
var t := 0.0
var sel := 0
var latch := {}
var opts := {}
var table := []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	UiUtil.apply_opts()

func _process(delta: float) -> void:
	t += delta
	var over := get_parent().get_node_or_null("GameOver")
	if over and over.visible:
		return
	var inp := UiUtil.autoload("Inputs")
	if capturing != "":
		queue_redraw()
		if inp and inp.has_method("is_capturing") and not inp.is_capturing():
			capturing = ""
		return
	if (_mp("pause") if visible else UiUtil.any_pressed("pause")):
		if not visible and inp and inp.has_method("any_pressed"):
			pid = maxi(0, int(inp.any_pressed("pause")))
		_toggle(not visible)
		return
	if visible and _mp("back"):
		UiUtil.sfx("ui_back")
		_toggle(false)
		return
	if not visible:
		return
	var d := _nav()
	if d.y != 0:
		sel = posmod(sel + d.y, N_ITEMS)
		UiUtil.sfx("ui_move")
	if d.x != 0:
		_change(d.x)
	if _mp("confirm"):
		match sel:
			RESUME: _toggle(false)
			TITLE:
				if inp and inp.has_method("close_menu"): inp.close_menu()
				get_tree().paused = false
				var s := UiUtil.autoload("Sfx")
				if s and s.has_method("music"): s.music(false)
				get_tree().change_scene_to_file(TITLE_SCENE)
			B_CHILI, B_WATER, B_DASH, B_SPRINT, B_RECENTER, B_JUMP:
				if sel == B_JUMP and not UiUtil.has_action("jump"):
					pass
				elif inp and inp.has_method("start_capture"):
					capturing = BIND[sel]
					inp.start_capture(pid, capturing)
			B_RESET:
				if inp and inp.has_method("reset_bindings"):
					inp.reset_bindings()
					UiUtil.sfx("ui_select")
			B_PROFILE:
				if inp and inp.has_method("reset_profile"):
					inp.reset_profile(pid)
					if inp.has_method("reset_popts"): inp.reset_popts(pid)
					UiUtil.sfx("ui_select")
			_: _change(0 if sel == RUMBLE or sel == AIM else 1)
	queue_redraw()

func _change(d: int) -> void:
	match sel:
		SFXV: opts.sfx = clampi(int(opts.sfx) + d, 0, 10)
		MUSICV: opts.music = clampi(int(opts.music) + d, 0, 10)
		AMBV: opts.amb = clampi(int(opts.get("amb", 7)) + d, 0, 10)
		ZOOMV:
			Gfx.set_zoom(posmod(Gfx.zoom_level() + (d if d != 0 else 1), 3))
			UiUtil.sfx("ui_move")
			return
		GFXV:
			# Grafikstufe NIEDRIG/MITTEL/HOCH: sofort wirksam (Aufloesung, MSAA, Schatten, Sparmodus), gespeichert
			Gfx.set_level(posmod(Gfx.level() + (d if d != 0 else 1), 3))
			opts = UiUtil.get_opts()
			UiUtil.sfx("ui_move")
			return
		AIM:
			var ia := UiUtil.autoload("Inputs")
			if ia and "aim_assist_strength" in ia:
				var st := float(ia.aim_assist_strength)
				st = snappedf(clampf(st + d * 0.1, 0.0, 1.0), 0.1) if d != 0 else (0.0 if st >= 1.0 else snappedf(minf(st + 0.1, 1.0), 0.1))
				ia.aim_assist_strength = st
				opts.aim_assist = st > 0.0
			else:
				opts.aim_assist = not opts.aim_assist
		BOTLV:
			var bi := UiUtil.autoload("Inputs")
			if bi and "bot_level" in bi:
				bi.bot_level = posmod(int(bi.bot_level) + (d if d != 0 else 1), 3)
				UiUtil.sfx("ui_move")
		TUTOR:
			var ti := UiUtil.autoload("Inputs")
			if ti and "tutorial_enabled" in ti:
				ti.tutorial_enabled = not ti.tutorial_enabled
				UiUtil.sfx("ui_move")
		RUMBLE:
			var inp := UiUtil.autoload("Inputs")
			var lv := _rumble_level()
			lv = clampi(lv + d, 0, 4) if d != 0 else (lv + 1) % 5
			opts.rumble = lv > 0
			if inp and "rumble_strength" in inp:
				if lv > 0: inp.rumble_strength = lv * 0.25
			elif opts.rumble and inp and inp.has_method("rumble_all"): inp.rumble_all(0.4, 0.4, 0.2)
		STICKS, DEADZ:
			var ip := UiUtil.autoload("Inputs")
			if ip and sel == STICKS and "swap_sticks" in ip:
				ip.swap_sticks = not ip.swap_sticks
			if ip and sel == DEADZ:
				_set_dz(ip, snappedf(clampf(_get_dz(ip) + d * 0.1, 0.3, 2.0), 0.1))
			UiUtil.sfx("ui_move")
			return
		HAT:
			# Freigeschaltete Huete durchschalten, Figur sofort neu bauen
			Unlocks.cycle_hat(pid, d if d != 0 else 1)
			var g := UiUtil.game()
			if g and "players" in g and (g.players as Dictionary).has(pid):
				var pl = g.players[pid]
				if is_instance_valid(pl) and pl.has_method("rebuild_visual"): pl.rebuild_visual()
			UiUtil.sfx("ui_move")
			return
		P_AIM, P_RUMBLE, P_INVY:
			var po := UiUtil.autoload("Inputs")
			if po and po.has_method("step_popt"):
				po.step_popt(pid, POPT[sel], d if d != 0 else 1)
				UiUtil.sfx("ui_move")
			return
		_: return
	UiUtil.set_opts(opts)
	UiUtil.sfx("ui_move")

func _mp(a: String) -> bool:
	var ip := UiUtil.autoload("Inputs")
	if ip and ip.has_method("menu_pressed"): return ip.menu_pressed(a)
	return UiUtil.any_pressed(a)

func _toggle(on: bool) -> void:
	var mi := UiUtil.autoload("Inputs")
	if mi and mi.has_method("open_menu"):
		if on: mi.open_menu(pid)
		else: mi.close_menu()
	visible = on
	sel = 0
	if on:
		opts = UiUtil.get_opts()
		table = UiUtil.load_table()
		if ResourceLoader.exists("res://scripts/highscore.gd"):
			var hs = load("res://scripts/highscore.gd")
			var g := UiUtil.game()
			var mode := "solo" if g and g.has_method("is_solo") and g.is_solo() else "coop"
			if g and g.has_method("mode_name") and str(g.mode_name()) == "daily": mode = "daily"
			table = []
			for e in hs.table(mode).slice(0, 5):
				var d: Dictionary = (e as Dictionary).duplicate()
				d["mode"] = mode
				table.append(d)
	get_tree().paused = on
	UiUtil.sfx("ui_pause" if on else "ui_unpause")

func _nav() -> Vector2i:
	var ip := UiUtil.autoload("Inputs")
	if ip and ip.has_method("menu_nav"):
		return ip.menu_nav()
	if ip and ip.has_method("nav"):
		return ip.nav(-1)
	var d := Vector2i.ZERO
	if Input.is_action_just_pressed("ui_up"): d.y = -1
	if Input.is_action_just_pressed("ui_down"): d.y = 1
	if Input.is_action_just_pressed("ui_left"): d.x = -1
	if Input.is_action_just_pressed("ui_right"): d.x = 1
	for dev in Input.get_connected_joypads():
		var x := Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		var on := maxf(absf(x), absf(y)) > 0.6
		if on and not latch.get(dev, false):
			if absf(y) > absf(x): d.y = 1 if y > 0 else -1
			else: d.x = 1 if x > 0 else -1
		latch[dev] = on
	return d

func _gl(inp: Node, a: String) -> String:
	if capturing == a: return "..." if fmod(t * 3.0, 1.0) > 0.5 else "?"
	if a == "jump" and not UiUtil.has_action("jump"): return "-"
	return inp.glyph(pid, a) if inp and inp.has_method("glyph") else a

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]), PackedColorArray([Color(0.1, 0.03, 0.14, 0.78), Color(0.06, 0.02, 0.1, 0.7), Color(0.03, 0.01, 0.05, 0.82), Color(0.08, 0.02, 0.1, 0.85)]))
	var inp := UiUtil.autoload("Inputs")
	var mcol: Color = inp.menu_color() if inp and inp.has_method("menu_color") else UiUtil.ORANGE
	var items := [["WEITER", ""], ["SOUND", _bar(int(opts.get("sfx", 8)))], ["MUSIK", _bar(int(opts.get("music", 7)))], ["UMGEBUNG", _bar(int(opts.get("amb", 7)))], ["GRAFIK", "< %s >" % Gfx.level_name()], ["KAMERA-ZOOM", "< %s >" % Gfx.zoom_name()], ["ZIELHILFE STAERKE", _aim_text(inp)], ["RUMBLE GESAMT", "AUS" if _rumble_level() == 0 else "%d %%" % (_rumble_level() * 25)], ["TUTORIAL", ("AN" if inp.tutorial_enabled else "AUS") if inp and "tutorial_enabled" in inp else "-"], ["BOTS", ("< %s >" % inp.bot_level_name()) if inp and inp.has_method("bot_level_name") else "-"], ["STICKS", ("GETAUSCHT" if inp.swap_sticks else "NORMAL") if inp and "swap_sticks" in inp else "-"], ["DEADZONE P%d" % (pid + 1), ("< x%.1f >" % _get_dz(inp)) if inp and (inp.has_method("get_deadzone") or "deadzone_scale" in inp) else "-"], ["ZIELHILFE P%d" % (pid + 1), _popt(inp, "aim_assist")], ["VIBRATION P%d" % (pid + 1), _popt(inp, "rumble", true)], ["Y INVERT. P%d" % (pid + 1), _popt(inp, "invert_y")], ["HUT P%d" % (pid + 1), "< %s >  %d/%d" % [Unlocks.hat_name(Unlocks.hat_of(pid)), Unlocks.unlocked_count() + 1, Unlocks.HATS.size()]], ["CHILI", _gl(inp, "chili")], ["WASSER", _gl(inp, "water")], ["PUPS-DASH", _gl(inp, "dash")], ["SPRINT", _gl(inp, "sprint")], ["KAMERA", _gl(inp, "recenter")], ["SPRUNG", _gl(inp, "jump")], ["STANDARD", ""], ["PROFIL ZURUECKSETZEN", _profile_text(inp)], ["TITEL", ""]]
	# Menue-Panel links mit PAUSE-Kopf
	var rh := minf(42.0, sz.y * 0.72 / items.size())
	var mx := sz.x * 0.06
	var mw := sz.x * 0.5
	var top := sz.y * 0.17
	UiUtil.panel(self, Rect2(Vector2(mx, top - 16), Vector2(mw, rh * items.size() + 30)), UiUtil.PANEL, 18.0, Color(UiUtil.ORANGE, 0.6), 1.0, 2.0, 16.0)
	var hc := Vector2(mx + 24, top - 34)
	var s := 1.0 + 0.04 * sin(t * 4)
	UiUtil.panel(self, Rect2(hc + Vector2(0, -26) * s, Vector2(12, 36) * s), UiUtil.CREAM, 3.0, UiUtil.INK, 1.0, 2.0, 4.0)
	UiUtil.panel(self, Rect2(hc + Vector2(18, -26) * s, Vector2(12, 36) * s), UiUtil.CREAM, 3.0, UiUtil.INK, 1.0, 2.0, 4.0)
	UiUtil.title(self, hc + Vector2(44, 8), "PAUSE", 42, UiUtil.CREAM, 0)
	UiUtil.text(self, hc + Vector2(200, 4), "P%d" % (pid + 1), 18, mcol, 0, 3, UiUtil.bold())
	var fs := int(clampf(rh * 0.68, 12, 22))
	for i in items.size():
		var p := Vector2(mx + 30, top + i * rh + rh * 0.5)
		var on := i == sel
		var sect := i == 1 or i == 16 or i == items.size() - 3
		if sect:
			draw_line(Vector2(mx + 20, top + i * rh + 1), Vector2(mx + mw - 20, top + i * rh + 1), Color(UiUtil.CREAM, 0.12), 1.0)
		if on:
			var rr := Rect2(Vector2(mx + 12, top + i * rh + 2), Vector2(mw - 24, rh - 4))
			UiUtil.panel(self, rr, Color(mcol, 0.22), minf(10.0, rh * 0.4), mcol, 1.0, 2.0, 0.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -6), p + Vector2(-4, 0), p + Vector2(-12, 6)]), mcol)
		var col := Color(UiUtil.CREAM, 1.0 if on else 0.6)
		UiUtil.text(self, p + Vector2(0, fs * 0.36), items[i][0], fs, col, 0, 3 if on else 0, UiUtil.bold() if on else null)
		if i >= 1 and i <= 3:   # Lautstaerke als echter Balken
			var v := int(opts.get(["sfx", "music", "amb"][i - 1], 7))
			var bx := mx + mw * 0.52
			var bwid := mw * 0.36
			UiUtil.text(self, Vector2(bx, p.y + fs * 0.36), "<", fs, Color(UiUtil.GOLD, 1.0 if on else 0.4), 0, 0)
			UiUtil.bar(self, Rect2(Vector2(bx + 16, p.y - 5), Vector2(bwid, 10)), v / 10.0, UiUtil.ORANGE, UiUtil.GOLD, -1.0, 1.0 if on else 0.6, 10)
			UiUtil.text(self, Vector2(bx + bwid + 24, p.y + fs * 0.36), ">", fs, Color(UiUtil.GOLD, 1.0 if on else 0.4), 0, 0)
		elif items[i][1] != "":
			UiUtil.text(self, p + Vector2(mw * 0.52, fs * 0.36), items[i][1], fs, UiUtil.GOLD if on else Color(UiUtil.GOLD, 0.6), 0, 3 if on else 0)
	# Highscores
	var hx := sz.x * 0.62
	var hr := Rect2(Vector2(hx, sz.y * 0.17 - 16), Vector2(sz.x * 0.33, sz.y * 0.5))
	UiUtil.panel(self, hr, UiUtil.PANEL, 18.0, Color(UiUtil.GOLD, 0.5), 1.0, 2.0, 16.0)
	UiUtil.title(self, hr.position + Vector2(24, 46), "HIGHSCORES", 28, UiUtil.GOLD, 0)
	if table.is_empty():
		UiUtil.text(self, hr.position + Vector2(24, 100), "-", 24, Color(UiUtil.CREAM, 0.5), 0, 0)
	for i in table.size():
		var e: Dictionary = table[i]
		var y := hr.position.y + 100 + i * 44
		if i % 2 == 0:
			UiUtil.panel(self, Rect2(Vector2(hr.position.x + 12, y - 28), Vector2(hr.size.x - 24, 40)), Color(1, 1, 1, 0.05), 8.0, Color(0, 0, 0, 0), 1.0, 0.0, 0.0)
		UiUtil.text(self, Vector2(hr.position.x + 24, y), "%d." % (i + 1), 22, Color(UiUtil.GOLD, 0.8), 0, 0)
		UiUtil.text(self, Vector2(hr.position.x + 64, y), str(e.get("score", 0)), 22, UiUtil.CREAM, 0, 0, UiUtil.bold())
		if str(e.get("name", "")) != "":
			UiUtil.text(self, Vector2(hr.position.x + 64, y + 13), str(e.get("name")).substr(0, 23), 11, Color(UiUtil.CREAM, 0.5), 0, 0)
		UiUtil.text(self, Vector2(hr.position.x + 184, y), "W%d %s" % [int(e.get("wave", 0)), {"solo": "1P", "daily": "DAILY"}.get(e.get("mode", ""), "KOOP")], 18, Color(UiUtil.CREAM, 0.6), 0, 0)
	# Tasten-Hinweis
	if inp and inp.has_method("glyph_code"):
		var bc := Vector2(hr.position.x + hr.size.x * 0.5, hr.end.y + 44)
		var parts := [["confirm", "WAEHLEN"], ["back", "WEITER"]]
		var pw := UiUtil.draw_prompts(self, bc, parts, 26.0, 1.0, pid, true)
		UiUtil.pill(self, Rect2(bc - Vector2(pw / 2 + 18, 20), Vector2(pw + 36, 40)), UiUtil.PANEL, Color(UiUtil.CREAM, 0.4))
		UiUtil.draw_prompts(self, bc, parts, 26.0, 1.0, pid)

func _popt(inp: Node, key: String, arrows := false) -> String:
	if not (inp and inp.has_method("popt_label")): return "-"
	var l: String = inp.popt_label(pid, key)
	return ("< %s >" % l) if arrows else l

func _bar(v: int) -> String:
	return "< " + "#".repeat(v) + "-".repeat(10 - v) + " >"

func _profile_text(inp: Node) -> String:
	if not (inp and inp.has_method("reset_profile")):
		return "-"
	return "P%d" % (pid + 1) + (" (eigenes)" if inp.has_method("has_profile") and inp.has_profile(pid) else "")

func _aim_text(inp: Node) -> String:
	if inp and "aim_assist_strength" in inp:
		var v := roundi(float(inp.aim_assist_strength) * 10.0)
		return _bar(v) + (" AUS" if v == 0 else " %d%%" % (v * 10))
	return "AN" if opts.get("aim_assist", true) else "AUS"

func _get_dz(ip: Node) -> float:
	if ip and ip.has_method("get_deadzone"):
		return float(ip.get_deadzone(pid))
	if ip and "deadzone_scale" in ip:
		return float(ip.deadzone_scale)
	return 1.0

func _set_dz(ip: Node, v: float) -> void:
	if ip.has_method("set_deadzone"):
		ip.set_deadzone(pid, v)
	elif "deadzone_scale" in ip:
		ip.deadzone_scale = v

func _rumble_level() -> int:
	if not opts.get("rumble", true):
		return 0
	var ip := UiUtil.autoload("Inputs")
	if ip and "rumble_strength" in ip:
		return clampi(roundi(ip.rumble_strength * 4.0), 1, 4)
	return 4
