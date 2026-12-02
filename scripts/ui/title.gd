extends Control
## Titelbild: großes wackelndes HICKS!, X drücken startet (beim ersten Mal mit Story-Intro).

const MAIN_SCENE := "res://scenes/main.tscn"
const INTRO_SCENE := "res://scenes/ui/intro.tscn"
const IntroScript := preload("res://scripts/ui/intro.gd")
var t := 0.0
var hic := 0.0
var next_hic := 1.0
var sel := 0          # 0 = Solo, 1 = Koop, 2 = Daily (Tages-Seed, solo), 3 = Versus (2-4P Hicks-Duell)
const N_MODES := 4
var axis_latch := {}  # device -> bool
var has_3d := false
var mod_name := ""
var mod_desc := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if OS.get_environment("HICKS_TITLE_SEL") != "":
		sel = clampi(int(OS.get_environment("HICKS_TITLE_SEL")), 0, N_MODES - 1)
	UiUtil.apply_opts()
	_load_mod()
	_add_3d()
	var s := UiUtil.autoload("Sfx")
	if s and s.has_method("music_track"):
		s.music_track("title")
	elif s and s.has_method("music"):
		s.music(true)

## 3D-Buehne (Art) hinter dem 2D-Titel
func _add_3d() -> void:
	var fx := UiUtil.autoload("Fx")
	if fx == null or not fx.has_method("build_title_scene"):
		return
	# HiResView: 3D in nativer Aufloesung + MSAA (statt 1280x720 hochskaliert)
	var c := HiResView.new()
	c.show_behind_parent = true
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := c.viewport
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.add_child(fx.build_title_scene())
	add_child(c)
	has_3d = true

func _process(delta: float) -> void:
	t += delta
	hic = max(0.0, hic - delta * 4.0)
	next_hic -= delta
	if next_hic <= 0.0:
		next_hic = randf_range(0.6, 2.0)
		hic = 1.0
		UiUtil.sfx("ui_select")
	_nav()
	_qa_shot()
	if UiUtil.any_pressed("confirm") and not Demo.mode_allowed(sel):
		UiUtil.sfx("ui_error")
	elif UiUtil.any_pressed("confirm"):
		var multi := sel == 1 or sel == 3
		UiUtil.mode = "coop" if multi else "solo"
		var inp := UiUtil.autoload("Inputs")
		if inp and "solo" in inp:
			inp.solo = not multi
		Engine.set_meta("hicks_versus", sel == 3)
		if sel == 2:
			Engine.set_meta("hicks_daily", true)
		elif Engine.has_meta("hicks_daily"):
			Engine.remove_meta("hicks_daily")
		UiUtil.sfx("ui_select")
		# Story-Intro beim ersten Start der Session (Doener, Schrotflinte, Zombie, HICKS!)
		if ResourceLoader.exists(INTRO_SCENE) and not IntroScript.skip_wanted():
			get_tree().change_scene_to_file(INTRO_SCENE)
		elif ResourceLoader.exists(MAIN_SCENE):
			get_tree().change_scene_to_file(MAIN_SCENE)
	queue_redraw()

func _draw() -> void:
	var sz := get_viewport_rect().size
	if not has_3d:
		draw_rect(Rect2(Vector2.ZERO, sz), Color("1a0f24"))
	# Hintergrund-Blasen
	for i in 24:
		var p := Vector2(fmod(i * 173.0 + t * (20 + i), sz.x), fmod(i * 97.0 - t * (30 + i * 2), sz.y))
		if p.y < 0: p.y += sz.y
		draw_circle(p, 6 + (i % 5) * 4, Color(1, 0.4, 0.2, 0.08))
	var font := ThemeDB.fallback_font
	var bf := UiUtil.bold()
	var intro := UiUtil.ease_out(t * 1.5)
	# Logo: fette Buchstaben, Creme-Kontur + Tinte, wippen, springen beim Hicks
	var fs := 150
	var title := "HICKS!"
	var w := bf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(sz.x / 2 - w / 2, sz.y * 0.36 - (1.0 - intro) * 200.0)
	var jump := Vector2(0, -40 * hic)
	var lcol := [UiUtil.CHILI, UiUtil.ORANGE, UiUtil.GOLD, UiUtil.HERB, UiUtil.WATER, UiUtil.CHILI]
	for i in title.length():
		var ch := title[i]
		var off := Vector2(0, sin(t * 3 + i) * 8) + jump * (1.0 if i % 2 == 0 else 0.6)
		var x := bf.get_string_size(title.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := base + Vector2(x, 0) + off
		draw_string_outline(bf, p + Vector2(0, 10), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 34, Color(0, 0, 0, 0.35))
		draw_string_outline(bf, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 34, UiUtil.CREAM)
		draw_string_outline(bf, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, UiUtil.INK)
		var lc: Color = lcol[i % lcol.size()]
		draw_string(bf, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lc)
		draw_string(bf, p + Vector2(0, -fs * 0.04), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(lc.lightened(0.25), 0.35))
	# Untertitel-Band
	var sub := "DER DÖNER-SCHLUCKAUF-SHOOTER"
	var sw := UiUtil.text_w(sub, 18, bf)
	var sr := Rect2(Vector2(sz.x / 2 - sw / 2 - 22, sz.y * 0.4), Vector2(sw + 44, 32))
	UiUtil.pill(self, sr, UiUtil.CHILI, UiUtil.CREAM, intro)
	UiUtil.text(self, Vector2(sz.x / 2, sr.position.y + 23), sub, 18, Color(UiUtil.CREAM, intro), 1, 3, bf)
	# Rekord
	var best := UiUtil.load_best()
	if best.score > 0:
		var bt := "REKORD %d  ·  WELLE %d" % [best.score, best.wave]
		var bw := UiUtil.text_w(bt, 18)
		var br := Rect2(Vector2(sz.x / 2 - bw / 2 - 18, sz.y * 0.4 + 40), Vector2(bw + 36, 26))
		UiUtil.pill(self, br, UiUtil.PANEL, Color(UiUtil.GOLD, 0.6), intro)
		UiUtil.text(self, Vector2(sz.x / 2, br.position.y + 19), bt, 18, Color(UiUtil.GOLD, intro), 1, 3)
	# Chili + Wasser Icons
	_draw_chili(Vector2(sz.x * 0.05, sz.y * 0.6), 1.0 + hic * 0.3)
	_draw_drop(Vector2(sz.x * 0.95, sz.y * 0.6), 1.0)
	# Modus-Karten
	var descs := ["Allein gegen die Horde", "Bis zu 4 Spieler zusammen", "Tages-Seed mit Modifier", "2-4 Spieler gegeneinander"]
	for m in N_MODES:
		var on := m == sel
		var ci := UiUtil.ease_back((t - 0.25 - m * 0.08) * 3.0)
		if ci <= 0.01: continue
		var lift := (10.0 + 3.0 * sin(t * 4.0)) if on else 0.0
		var mc := Vector2(sz.x / 2 + (m - (N_MODES - 1) / 2.0) * 240, sz.y * 0.65 - lift + (1.0 - ci) * 80.0)
		var cr := Rect2(mc - Vector2(105, 48), Vector2(210, 96))
		UiUtil.panel(self, cr, UiUtil.PANEL_HI if on else UiUtil.PANEL, 16.0, UiUtil.ORANGE if on else Color(UiUtil.CREAM, 0.3), clampf(ci, 0, 1), 3.0 if on else 2.0, 16.0 if on else 8.0)
		if on:
			UiUtil.frame(self, cr.grow(6.0), UiUtil.ORANGE, 22.0, 2.0, 0.35 + 0.3 * sin(t * 5.0))
			UiUtil.grad_rect(self, Rect2(cr.position + Vector2(16, 4), Vector2(cr.size.x - 32, 3)), Color(UiUtil.ORANGE, 0.0), Color(UiUtil.GOLD, 0.9))
		var ic := mc + Vector2(0, -12 - (8 * hic if on else 0.0))
		if m == 3:
			_draw_versus(ic)
		elif m == 2:
			_draw_daily(ic, font)
		else:
			var n := 1 if m == 0 else 4
			for k in n:
				var fp := ic + Vector2((k - (n - 1) / 2.0) * 34, 0)
				draw_circle(fp + Vector2(0, 2), 14, Color(0, 0, 0, 0.35))
				draw_circle(fp, 13, UiUtil.player_color(k))
				draw_circle(fp + Vector2(-4, -4), 4, Color(1, 1, 1, 0.35))
		var lbl: String = ["SOLO", "KOOP", "DAILY", "VERSUS"][m]
		UiUtil.text(self, mc + Vector2(0, 32), lbl, 22, Color(UiUtil.CREAM if on else Color(UiUtil.CREAM, 0.6)), 1, 4, bf)
		if not Demo.mode_allowed(m):
			# TODO(Text): Hinweis für gesperrte Modi in der Demo
			UiUtil.text(self, mc + Vector2(0, -40), "VOLLVERSION", 16, Color(UiUtil.GOLD, 0.9), 1, 3)
	# Beschreibung der Auswahl / Tages-Modifier
	var my := sz.y * 0.65 + 66
	var t1: String = descs[sel]
	var t2 := ""
	if sel == 2 and mod_name != "":
		t1 = "TAGES-CHALLENGE: " + mod_name
		t2 = mod_desc
	var w1 := UiUtil.text_w(t1, 20)
	var w2 := UiUtil.text_w(t2, 16)
	var dw := maxf(w1, w2) + 48
	var dr := Rect2(Vector2(sz.x / 2 - dw / 2, my), Vector2(dw, 58 if t2 != "" else 36))
	UiUtil.panel(self, dr, UiUtil.PANEL, 14.0, Color("7af0ff", 0.6) if sel == 2 else Color(UiUtil.CREAM, 0.35), intro)
	UiUtil.text(self, Vector2(sz.x / 2, my + 25), t1, 20, Color("7af0ff") if sel == 2 else UiUtil.CREAM, 1, 3)
	if t2 != "":
		UiUtil.text(self, Vector2(sz.x / 2, my + 48), t2, 16, Color(UiUtil.CREAM, 0.85), 1, 3)
	# Start-Hinweis
	var a := 0.75 + 0.25 * sin(t * 5)
	var c := Vector2(sz.x / 2, minf(sz.y - 34, dr.end.y + 44))
	var inp := UiUtil.autoload("Inputs")
	if inp and inp.has_method("glyph_code"):
		var pw := UiUtil.draw_prompts(self, c, [["confirm", "START"]], 34.0, 1.0, -1, true)
		UiUtil.pill(self, Rect2(c - Vector2(pw * 0.5 + 22, 24), Vector2(pw + 44, 48)), Color(UiUtil.CHILI, a), UiUtil.CREAM, intro)
		UiUtil.draw_prompts(self, c, [["confirm", "START"]], 34.0, intro)
	else:
		draw_circle(c, 30, Color(0.25, 0.45, 1, 0.4 + 0.6 * a))
		draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), Color.WHITE, 6)
		draw_line(c + Vector2(-12, 12), c + Vector2(12, -12), Color.WHITE, 6)

func _nav() -> void:
	var d := 0
	var ip := UiUtil.autoload("Inputs")
	if ip and ip.has_method("nav"):
		var v: Vector2i = ip.nav(-1)
		d = v.x if v.x != 0 else v.y
		if d != 0:
			sel = clampi(sel + d, 0, N_MODES - 1)
			UiUtil.sfx("ui_move")
		return
	if Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_up"): d = -1
	if Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_down"): d = 1
	for dev in Input.get_connected_joypads():
		var x := Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		var v := x if absf(x) > absf(y) else y
		var on := absf(v) > 0.6
		if on and not axis_latch.get(dev, false):
			d = 1 if v > 0 else -1
		axis_latch[dev] = on
	if d != 0:
		sel = clampi(sel + d, 0, N_MODES - 1)
		UiUtil.sfx("ui_move")

## Zwei Figuren gegeneinander + Blitz
func _draw_versus(c: Vector2) -> void:
	draw_circle(c + Vector2(-36, 0), 13, UiUtil.player_color(0))
	draw_circle(c + Vector2(36, 0), 13, UiUtil.player_color(1))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -18), c + Vector2(8, -18), c + Vector2(2, -2), c + Vector2(10, -2), c + Vector2(-6, 20), c + Vector2(-2, 3), c + Vector2(-10, 3)]), Color("fff27a"))

## Tages-Modifier (Core: game.gd DAILY_MODS / daily_mod_for)
func _load_mod() -> void:
	if not ResourceLoader.exists("res://scripts/game.gd"): return
	var gs: Script = load("res://scripts/game.gd")
	if gs == null: return
	var mods = gs.get_script_constant_map().get("DAILY_MODS")
	if not (mods is Dictionary) or not gs.has_method("daily_mod_for"): return
	var id := OS.get_environment("HICKS_DAILY_MOD")
	if not mods.has(id): id = str(gs.daily_mod_for(int(Time.get_date_string_from_system().replace("-", ""))))
	if mods.has(id):
		mod_name = str(mods[id].get("name", id))
		mod_desc = str(mods[id].get("desc", ""))

## Kalenderblatt mit heutigem Datum (Tages-Seed)
func _draw_daily(c: Vector2, font: Font) -> void:
	var r := Rect2(c - Vector2(24, 20), Vector2(48, 40))
	draw_rect(r, Color.WHITE)
	draw_rect(Rect2(r.position, Vector2(48, 11)), Color("e82020"))
	var d := Time.get_date_dict_from_system()
	var dt := "%02d.%02d" % [d.day, d.month]
	var dw := font.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, Vector2(c.x - dw / 2, c.y + 15), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("1a0f24"))

func _draw_chili(p: Vector2, s: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		pts.append(p + Vector2(cos(a) * 18, sin(a) * 50 - 10) * s * Vector2(1, 1))
	pts.append(p + Vector2(-18, -10) * s)
	draw_colored_polygon(pts, Color("e82020"))
	draw_line(p + Vector2(0, -10) * s, p + Vector2(8, -30) * s, Color("3bb33b"), 6)

func _draw_drop(p: Vector2, s: float) -> void:
	draw_circle(p + Vector2(0, 12) * s, 22 * s, Color("4db8ff"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-20, 6) * s, p + Vector2(20, 6) * s, p + Vector2(0, -36) * s]), Color("4db8ff"))

var _f := 0
func _qa_shot() -> void:
	_f += 1
	var shot := OS.get_environment("HICKS_TITLE_SHOT")
	if shot != "" and _f == 60:
		get_viewport().get_texture().get_image().save_png(shot)
