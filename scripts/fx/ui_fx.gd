extends RefCounted
## Art-Looks fuer Title/Menue/Lobby/Pause/Game-Over (opt-in fuer Build). Zugriff nur ueber Fx.* Wrapper.
## Keine fremden Assets: Fonts = ThemeDB.fallback_font (+ FontVariation), alles Code/Shader.

const INK := Color(0.07, 0.03, 0.1)
const CREAM := Color("fff1d6")
const ORANGE := Color("ff8a1f")
const CHILI := Color("e8322a")
const GOLD := Color("ffc94d")
const WATER := Color("4db8ff")
const HERB := Color("7dd34a")
const PANEL := Color(0.13, 0.06, 0.19, 0.86)
const PANEL_HI := Color(0.22, 0.11, 0.3, 0.92)

## Arena-Paletten fuer Hintergruende (a = tief, b = mitte, accent, Kacheln)
const PALS := {
	"kueche": {"a": Color(0.1, 0.06, 0.14), "b": Color(0.34, 0.13, 0.36), "accent": Color("ff8a1f"), "tile_a": Color(0.92, 0.9, 0.84), "tile_b": Color(0.3, 0.62, 0.6)},
	"nachtmarkt": {"a": Color(0.05, 0.03, 0.1), "b": Color(0.22, 0.08, 0.3), "accent": Color(1.0, 0.62, 0.2), "tile_a": Color(0.3, 0.18, 0.12), "tile_b": Color(0.16, 0.1, 0.18)},
	"eisdiele": {"a": Color(0.12, 0.14, 0.3), "b": Color(0.42, 0.55, 0.85), "accent": Color(1.0, 0.6, 0.78), "tile_a": Color(0.86, 0.94, 1.0), "tile_b": Color(0.55, 0.75, 0.92)},
}

static var _font: FontVariation = null
static var _theme: Theme = null
static var _bg_shader: Shader = null
static var _ov_shader: Shader = null

static func palette(theme_name: String = "kueche") -> Dictionary:
	var d: Dictionary = (PALS.get(theme_name, PALS["kueche"]) as Dictionary).duplicate()
	d["ink"] = INK
	d["cream"] = CREAM
	d["orange"] = ORANGE
	d["chili"] = CHILI
	d["gold"] = GOLD
	d["water"] = WATER
	d["herb"] = HERB
	d["panel"] = PANEL
	d["panel_hi"] = PANEL_HI
	return d

static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 0.9
		_font.spacing_glyph = 1
	return _font

static func _box(bg: Color, border: Color, bw: int, radius: int, shadow: float = 6.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(INK, 0.55)
	sb.shadow_size = int(shadow)
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.anti_aliasing = true
	return sb

## Zentrales Theme als Ressource (im Editor bearbeitbar). Neu erzeugen aus build_theme():
##   godot --headless --path . -s res://scripts/fx/bake_theme.gd
const THEME_PATH := "res://art/ui_theme.tres"


## Gemeinsames Theme (Panel, Button, Label, LineEdit, ProgressBar). Einmal geladen, geteilt.
## Die Schrift (FontVariation auf der eingebauten Schrift) setzt der Code, sie liegt nicht in der .tres.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var th: Theme = load(THEME_PATH) if ResourceLoader.exists(THEME_PATH) else build_theme()
	th.default_font = font()
	_theme = th
	return th


## Baut das Theme ohne Schrift (Quelle für art/ui_theme.tres).
static func build_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 22
	var pnl := _box(PANEL, Color(CREAM, 0.3), 2, 16, 10.0)
	th.set_stylebox("panel", "Panel", pnl)
	th.set_stylebox("panel", "PanelContainer", pnl)
	th.set_stylebox("normal", "Button", _box(PANEL, Color(CREAM, 0.3), 2, 14))
	th.set_stylebox("hover", "Button", _box(PANEL_HI, ORANGE, 3, 14, 10.0))
	th.set_stylebox("focus", "Button", _box(PANEL_HI, ORANGE, 3, 14, 12.0))
	th.set_stylebox("pressed", "Button", _box(ORANGE.darkened(0.25), GOLD, 3, 14, 4.0))
	th.set_stylebox("disabled", "Button", _box(Color(PANEL, 0.5), Color(CREAM, 0.12), 2, 14, 0.0))
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		th.set_color(k, "Button", CREAM)
	th.set_color("font_pressed_color", "Button", INK)
	th.set_color("font_disabled_color", "Button", Color(CREAM, 0.4))
	th.set_color("font_outline_color", "Button", INK)
	th.set_constant("outline_size", "Button", 6)
	th.set_color("font_color", "Label", CREAM)
	th.set_color("font_outline_color", "Label", INK)
	th.set_constant("outline_size", "Label", 6)
	th.set_stylebox("normal", "LineEdit", _box(Color(INK, 0.85), Color(CREAM, 0.35), 2, 10, 0.0))
	th.set_stylebox("focus", "LineEdit", _box(Color(INK, 0.9), GOLD, 3, 10, 0.0))
	th.set_color("font_color", "LineEdit", CREAM)
	th.set_color("caret_color", "LineEdit", GOLD)
	th.set_stylebox("background", "ProgressBar", _box(Color(INK, 0.8), Color(CREAM, 0.25), 2, 8, 0.0))
	th.set_stylebox("fill", "ProgressBar", _box(ORANGE, Color(GOLD, 0.8), 0, 8, 0.0))
	return th

## Vollflaechiger Shader-Hintergrund (ColorRect, Maus ignoriert)
static func menu_bg(theme_name: String = "kueche") -> ColorRect:
	if _bg_shader == null:
		_bg_shader = load("res://shaders/menu_bg.gdshader")
	var p := palette(theme_name)
	var cr := ColorRect.new()
	cr.name = "FxMenuBg"
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = _bg_shader
	sm.set_shader_parameter("col_a", p["a"])
	sm.set_shader_parameter("col_b", p["b"])
	sm.set_shader_parameter("accent", p["accent"])
	sm.set_shader_parameter("tile_a", p["tile_a"])
	sm.set_shader_parameter("tile_b", p["tile_b"])
	cr.material = sm
	return cr

## Hintergrund hinter parent ein-/ausblenden (idempotent, pro Frame aufrufbar)
static func menu_bg_set(parent: Control, on: bool, theme_name: String = "kueche") -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var old := parent.get_node_or_null("FxMenuBg") as CanvasItem
	if not on:
		if old != null:
			old.queue_free()
		return
	if old != null:
		return
	var bg := menu_bg(theme_name)
	bg.show_behind_parent = true
	parent.add_child(bg)
	parent.move_child(bg, 0)

## Overlay-Presets: "gameover" (entsaettigt, rot-lila), "versus" (Rand in Gewinnerfarbe + Konfetti),
## "pause" (leicht abgedunkelt). mode "" entfernt das Overlay.
static func overlay(parent: Control, mode: String, win_col: Color = Color(0, 0, 0, 0)) -> Control:
	if parent == null or not is_instance_valid(parent):
		return null
	var old := parent.get_node_or_null("FxUiOverlay")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	if mode == "":
		return null
	if _ov_shader == null:
		_ov_shader = load("res://shaders/ui_overlay.gdshader")
	var root := Control.new()
	root.name = "FxUiOverlay"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.show_behind_parent = true
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var cr := ColorRect.new()
	cr.name = "Grade"
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = _ov_shader
	var desat := 0.65
	var darken := 0.25
	var tint := Color(0.32, 0.12, 0.4)
	var rim := Color(0, 0, 0, 0)
	var blur := 1.5
	if mode == "gameover":
		desat = 0.8
		darken = 0.3
		tint = Color(0.45, 0.12, 0.2)
		rim = Color(CHILI, 0.35)
	elif mode == "versus":
		desat = 0.55
		darken = 0.2
		rim = Color(win_col, 0.85) if win_col.a > 0.0 else Color(GOLD, 0.35)
		tint = win_col.darkened(0.5) if win_col.a > 0.0 else tint
	elif mode == "pause":
		desat = 0.45
		darken = 0.35
		blur = 2.5
	sm.set_shader_parameter("desat", desat)
	sm.set_shader_parameter("darken", darken)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("rim", rim)
	sm.set_shader_parameter("blur", blur)
	sm.set_shader_parameter("fade", 0.0)
	cr.material = sm
	root.add_child(cr)
	if mode == "versus" or mode == "gameover":
		root.add_child(_confetti(parent, win_col if mode == "versus" else Color(0, 0, 0, 0)))
	parent.add_child(root)
	parent.move_child(root, 0)
	var tw := root.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sm, "shader_parameter/fade", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return root

## Konfetti/Funken: Gewinnerfarbe + Gold + Creme (Versus), sonst Asche-Funken (Game-Over)
static func _confetti(parent: Control, col: Color) -> CPUParticles2D:
	var sz := parent.get_viewport_rect().size
	var p := CPUParticles2D.new()
	p.name = "Confetti"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	var win := col.a > 0.0
	p.amount = 120 if win else 40
	p.lifetime = 4.0
	p.preprocess = 0.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	if win:
		p.position = Vector2(sz.x * 0.5, -20)
		p.emission_rect_extents = Vector2(sz.x * 0.5, 10)
		p.direction = Vector2(0, 1)
		p.spread = 25.0
		p.gravity = Vector2(0, 160)
		p.initial_velocity_min = 60.0
		p.initial_velocity_max = 180.0
		p.angular_velocity_min = -360.0
		p.angular_velocity_max = 360.0
		p.scale_amount_min = 9.0
		p.scale_amount_max = 16.0
	else:
		p.position = Vector2(sz.x * 0.5, sz.y + 10)
		p.emission_rect_extents = Vector2(sz.x * 0.5, 10)
		p.direction = Vector2(0, -1)
		p.spread = 20.0
		p.gravity = Vector2(0, -30)
		p.initial_velocity_min = 40.0
		p.initial_velocity_max = 110.0
		p.scale_amount_min = 2.0
		p.scale_amount_max = 4.5
	var g := Gradient.new()
	if win:
		g.set_color(0, col.lightened(0.2))
		g.add_point(0.35, GOLD)
		g.add_point(0.7, CREAM)
		g.set_color(g.get_point_count() - 1, Color(col, 0.0))
		p.color_initial_ramp = g
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.add_point(0.8, Color.WHITE)
		fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
		p.color_ramp = fade
	else:
		g.set_color(0, Color(1.0, 0.55, 0.2, 0.0))
		g.add_point(0.2, Color(1.0, 0.5, 0.2, 0.85))
		g.set_color(g.get_point_count() - 1, Color(0.6, 0.15, 0.1, 0.0))
		p.color_ramp = g
	p.emitting = true
	return p

## Logo "HICKS!" mit Toon-Kontur, Extrusion und Glanz. Aus _draw() von ci aufrufen.
## center = Mitte der Grundlinie, size = Schriftgroesse, t = Zeit, hic 0..1 = Hicks-Hopser.
static func draw_logo(ci: CanvasItem, center: Vector2, size: float, t: float, hic: float = 0.0, text: String = "HICKS!") -> void:
	if ci == null:
		return
	var f := font()
	var fs := int(size)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := center - Vector2(w * 0.5, 0)
	var cols := [CHILI, ORANGE, GOLD, HERB, WATER, CHILI]
	var ol := maxi(4, int(size * 0.2))
	var depth := maxi(3, int(size * 0.06))
	for i in text.length():
		var ch := text[i]
		var x := f.get_string_size(text.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var hop := -size * 0.27 * hic * (1.0 if i % 2 == 0 else 0.6)
		var p := base + Vector2(x, sin(t * 3.0 + float(i)) * size * 0.05 + hop)
		var lc: Color = cols[i % cols.size()]
		# Schlagschatten + Extrusion (Tinte -> dunkle Buchstabenfarbe)
		ci.draw_string_outline(f, p + Vector2(size * 0.03, depth + size * 0.06), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, Color(INK, 0.45))
		for k in range(depth, 0, -1):
			ci.draw_string_outline(f, p + Vector2(0, k), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, CREAM.darkened(0.35))
		ci.draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, CREAM)
		ci.draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(ol * 0.55), INK)
		for k in range(depth, 0, -1):
			ci.draw_string(f, p + Vector2(0, float(k) * 0.6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lc.darkened(0.45))
		ci.draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lc)
		# Glanz oben
		ci.draw_string(f, p + Vector2(0, -size * 0.035), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(lc.lightened(0.45), 0.4))
