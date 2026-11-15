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
	var c := SubViewportContainer.new()
	c.stretch = true
	c.show_behind_parent = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.add_child(fx.build_title_scene())
	c.add_child(vp)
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
	if UiUtil.any_pressed("confirm"):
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
	var fs := 140
	var title := "HICKS!"
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(sz.x / 2 - w / 2, sz.y * 0.36)
	var jump := Vector2(0, -40 * hic)
	for i in title.length():
		var ch := title[i]
		var off := Vector2(0, sin(t * 3 + i) * 8) + jump * (1.0 if i % 2 == 0 else 0.6)
		var x := font.get_string_size(title.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, base + Vector2(x, 0) + off + Vector2(6, 6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5))
		draw_string(font, base + Vector2(x, 0) + off, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiUtil.player_color(i))
	# Rekord
	var best := UiUtil.load_best()
	if best.score > 0:
		var bt := "* %d   W %d" % [best.score, best.wave]
		var bw := font.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string(font, Vector2(sz.x / 2 - bw / 2, sz.y * 0.48), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("ffd94d"))
	# Chili + Wasser Icons
	_draw_chili(Vector2(sz.x * 0.05, sz.y * 0.6), 1.0 + hic * 0.3)
	_draw_drop(Vector2(sz.x * 0.95, sz.y * 0.6), 1.0)
	# Modus: 1 Figur = Solo, 4 Figuren = Koop
	for m in N_MODES:
		var mc := Vector2(sz.x / 2 + (m - (N_MODES - 1) / 2.0) * 240, sz.y * 0.63)
		var on := m == sel
		draw_rect(Rect2(mc - Vector2(110, 40), Vector2(220, 80)), (Color(0.1, 0.05, 0.15, 0.7 if on else 0.45)) if has_3d else Color(1, 1, 1, 0.18 if on else 0.05))
		if on:
			draw_rect(Rect2(mc - Vector2(110, 40), Vector2(220, 80)), Color.WHITE, false, 4.0)
		if m == 3:
			_draw_versus(mc + Vector2(0, -6 - (8 * hic if on else 0.0)))
		elif m == 2:
			_draw_daily(mc + Vector2(0, -6 - (8 * hic if on else 0.0)), font)
		else:
			var n := 1 if m == 0 else 4
			for k in n:
				var fp := mc + Vector2((k - (n - 1) / 2.0) * 34, -6 - (8 * hic if on else 0.0))
				draw_circle(fp, 13, UiUtil.player_color(k))
		var lbl: String = ["SOLO", "KOOP", "DAILY", "VERSUS"][m]
		var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, mc + Vector2(-lw / 2, 32), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 1.0 if on else 0.5))
	# Tages-Modifier unter den Karten, wenn DAILY gewaehlt
	if sel == 2 and mod_name != "":
		var my := sz.y * 0.63 + 50
		var t1 := "TAGES-CHALLENGE: " + mod_name
		var w1 := font.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var w2 := font.get_string_size(mod_desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var bw := maxf(w1, w2) + 40
		draw_rect(Rect2(Vector2(sz.x / 2 - bw / 2, my), Vector2(bw, 58)), Color(0.05, 0.1, 0.2, 0.75))
		draw_string(font, Vector2(sz.x / 2 - w1 / 2, my + 25), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("7af0ff"))
		draw_string(font, Vector2(sz.x / 2 - w2 / 2, my + 48), mod_desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.85))
	# Knopf-Hinweis: blaues X
	var a := 0.5 + 0.5 * sin(t * 5)
	var c := Vector2(sz.x / 2, sz.y * (0.9 if sel == 2 and mod_name != "" else 0.82))
	draw_circle(c, 34, Color(0.25, 0.45, 1, 0.4 + 0.6 * a))
	draw_line(c + Vector2(-14, -14), c + Vector2(14, 14), Color.WHITE, 6)
	draw_line(c + Vector2(-14, 14), c + Vector2(14, -14), Color.WHITE, 6)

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
