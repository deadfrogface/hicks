class_name UiUtil
## Kleine Helfer, damit die UI auch mit Stubs/fehlenden Autoloads läuft.

static var mode := "coop"  # "solo" oder "coop", gesetzt im Titel

const COLORS := [Color("ff4d4d"), Color("4dc3ff"), Color("ffd94d"), Color("7dff6b")]

static func autoload(name: String) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(name)

static func any_pressed(action: String) -> bool:
	var inp := autoload("Inputs")
	if inp and inp.has_method("any_pressed"):
		if int(inp.any_pressed(action)) != -1:
			return true
	elif inp and inp.has_method("pressed"):
		for pid in 4:
			if inp.pressed(pid, action):
				return true
	var fallback := {"confirm": "ui_accept", "pause": "ui_cancel"}
	if fallback.has(action) and Input.is_action_just_pressed(fallback[action]):
		return true
	if InputMap.has_action(action) and Input.is_action_just_pressed(action):
		return true
	return false

static func sfx(name: String) -> void:
	var s := autoload("Sfx")
	if s and s.has_method("play"):
		s.play(name)

static func prop(obj: Object, names: Array, default_value = null):
	if obj == null:
		return default_value
	for n in names:
		var v = obj.get(n)
		if v != null:
			return v
	return default_value

static func player_color(pid: int) -> Color:
	return COLORS[posmod(pid, 4)]

const SAVE := "user://hicks_save.cfg"

static func load_best() -> Dictionary:
	var c := ConfigFile.new()
	c.load(SAVE)
	return {"score": int(c.get_value("best", "score", 0)), "wave": int(c.get_value("best", "wave", 0))}

## Speichert neuen Rekord, gibt true zurück wenn Score-Rekord.
## Platz (0-4) des letzten save_best-Eintrags in der Top-5, sonst -1.
static var last_rank := -1

static func save_best(score: int, wave: int) -> bool:
	var b := load_best()
	var c := ConfigFile.new()
	c.load(SAVE)
	var rec: bool = score > int(b.score)
	c.set_value("best", "score", max(score, b.score))
	c.set_value("best", "wave", max(wave, b.wave))
	var table: Array = c.get_value("best", "table", [])
	last_rank = -1
	if score > 0:
		var id := Time.get_ticks_usec()
		table.append({"score": score, "wave": wave, "mode": mode, "id": id})
		table.sort_custom(func(x, y): return int(x.score) > int(y.score))
		table = table.slice(0, 5)
		for i in table.size():
			if int(table[i].get("id", 0)) == id: last_rank = i
	c.set_value("best", "table", table)
	c.save(SAVE)
	return rec

static func game() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("game") if tree else null

static func load_table() -> Array:
	var c := ConfigFile.new()
	c.load(SAVE)
	return c.get_value("best", "table", [])

## Optionen: volume 0..10, aim_assist, rumble. Persistiert und sofort angewendet.
static func get_opts() -> Dictionary:
	var c := ConfigFile.new()
	c.load(SAVE)
	return {"sfx": int(c.get_value("opts", "sfx", 8)), "music": int(c.get_value("opts", "music", 7)), "aim_assist": bool(c.get_value("opts", "aim_assist", true)), "rumble": bool(c.get_value("opts", "rumble", true)), "amb": int(c.get_value("opts", "amb", 7))}

static func set_opts(o: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(SAVE)
	for k in o:
		c.set_value("opts", k, o[k])
	c.save(SAVE)
	apply_opts(o)

static func apply_opts(o: Dictionary = {}) -> void:
	if o.is_empty():
		o = get_opts()
	var sf := autoload("Sfx")
	if sf and sf.has_method("set_bus_volume") and AudioServer.get_bus_index("SFX") != -1:
		sf.set_bus_volume("SFX", clampi(int(o.sfx), 0, 10) / 10.0)
		if sf.has_method("set_category_volume"):
			sf.set_category_volume("music", clampi(int(o.music), 0, 10) / 10.0)
			sf.set_category_volume("ambience", clampi(int(o.get("amb", 7)), 0, 10) / 10.0)
		else:
			sf.set_bus_volume("Music", clampi(int(o.music), 0, 10) / 10.0)
	else:
		var v: int = clampi(int(o.sfx), 0, 10)
		AudioServer.set_bus_mute(0, v == 0)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, v / 10.0)))
	var inp := autoload("Inputs")
	if inp:
		if "aim_assist" in inp: inp.aim_assist = bool(o.aim_assist)
		if "rumble_enabled" in inp: inp.rumble_enabled = bool(o.rumble)

const TITLE_SCENE := "res://scenes/ui/title.tscn"

## Zurück zum Titel (wie Pausemenü): Pause aus, Zeit normal, Musik aus, Szene wechseln.
static func to_title() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	var inp := autoload("Inputs")
	if inp and inp.has_method("close_menu"): inp.close_menu()
	tree.paused = false
	Engine.time_scale = 1.0
	var s := autoload("Sfx")
	if s and s.has_method("music"): s.music(false)
	tree.change_scene_to_file(TITLE_SCENE)

## Tasten-Hinweise mittig bei c: parts = [[action, label], ...], Glyphen aus Inputs (pid -1 = letztes Gerät).
## Ohne Inputs: nur Text. Gibt die Breite zurück.
static func draw_prompts(ci: CanvasItem, c: Vector2, parts: Array, size: float = 30.0, a: float = 1.0, pid: int = -1, measure: bool = false) -> float:
	var font := ThemeDB.fallback_font
	var fs := int(size * 0.62)
	var inp := autoload("Inputs")
	var fam := str(inp.pad_family(pid)) if inp and inp.has_method("pad_family") else "kb"
	var items: Array = []
	var tot := 0.0
	for p in parts:
		var code := str(inp.glyph_code(pid, str(p[0]))) if inp and inp.has_method("glyph_code") else ""
		var lw := font.get_string_size(str(p[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var gw := 0.0
		if code != "":
			var tw := font.get_string_size(Glyphs.label(code, fam), HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 0.55)).x
			gw = size if code.begins_with("b:") and int(code.substr(2)) < 4 and fam != "kb" else maxf(size, tw + size * 0.5)
		items.append([code, str(p[1]), gw, lw])
		tot += gw + (8.0 if gw > 0.0 else 0.0) + lw
	tot += size * 1.2 * maxf(0, items.size() - 1)
	if measure or a <= 0.01:
		return tot
	var x := c.x - tot * 0.5
	for it in items:
		if float(it[2]) > 0.0:
			var gx := x
			Glyphs.draw(ci, Vector2(gx, c.y), str(it[0]), fam, size, font)
			x += float(it[2]) + 8.0
		ci.draw_string_outline(font, Vector2(x, c.y + fs * 0.36), str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.7 * a))
		ci.draw_string(font, Vector2(x, c.y + fs * 0.36), str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
		x += float(it[3]) + size * 1.2
	return tot

# ---------------------------------------------------------------------------
# Design-System (Build): warme Doener-Imbiss-Palette + gemeinsame Zeichen-Helfer.
# Alles per Code (StyleBoxFlat/Polygone), keine Assets.
const ORANGE := Color("ff8a1f")
const CHILI := Color("e8322a")
const CREAM := Color("fff1d6")
const GOLD := Color("ffc94d")
const WATER := Color("4db8ff")
const HERB := Color("7dd34a")
const PANEL := Color(0.13, 0.06, 0.19, 0.86)     # dunkles Lila
const PANEL_HI := Color(0.22, 0.11, 0.3, 0.92)
const EDGE := Color(1.0, 0.86, 0.66, 0.55)        # Creme-Rand
const INK := Color(0.07, 0.03, 0.1)
const SHADOW := Color(0, 0, 0, 0.45)

static var _sb_cache := {}
static var _bold: Font = null

## Fette Variante der Fallback-Schrift (Ueberschriften).
static func bold() -> Font:
	if _bold == null:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 0.9
		fv.spacing_glyph = 1
		_bold = fv
	return _bold

static func _sb(col: Color, radius: int, border: int, bcol: Color, shadow: int, center: bool) -> StyleBoxFlat:
	var key := "%s|%d|%d|%s|%d|%s" % [col.to_html(), radius, border, bcol.to_html(), shadow, center]
	if _sb_cache.has(key):
		return _sb_cache[key]
	if _sb_cache.size() > 400:
		_sb_cache.clear()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.draw_center = center
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 6
	sb.set_border_width_all(border)
	sb.border_color = bcol
	sb.shadow_size = shadow
	sb.shadow_color = Color(0, 0, 0, 0.4 * col.a if center else 0.0)
	sb.shadow_offset = Vector2(0, shadow * 0.5)
	sb.anti_aliasing = true
	_sb_cache[key] = sb
	return sb

static func _q(c: Color) -> Color:
	# Alpha quantisieren -> Cache bleibt klein bei Fades
	return Color(c.r, c.g, c.b, snappedf(c.a, 0.05))

## Abgerundetes Panel mit Schatten + Outline. a = Deckkraft-Faktor (Fades).
static func panel(ci: CanvasItem, r: Rect2, col: Color = PANEL, radius: float = 10.0, edge: Color = EDGE, a: float = 1.0, border: float = 2.0, shadow: float = 8.0) -> void:
	if a <= 0.01 or r.size.x < 1.0 or r.size.y < 1.0:
		return
	var c := _q(Color(col, col.a * a))
	var e := _q(Color(edge, edge.a * a))
	ci.draw_style_box(_sb(c, int(radius), int(border), e, int(shadow), true), r)

## Nur Rand (z. B. Auswahl-Rahmen).
static func frame(ci: CanvasItem, r: Rect2, col: Color, radius: float = 10.0, width: float = 3.0, a: float = 1.0) -> void:
	if a <= 0.01: return
	ci.draw_style_box(_sb(Color(0, 0, 0, 0), int(radius), int(width), _q(Color(col, col.a * a)), 0, false), r)

## Pille (voll gerundet), z. B. Badges/Tags.
static func pill(ci: CanvasItem, r: Rect2, col: Color, edge: Color = Color(0, 0, 0, 0), a: float = 1.0) -> void:
	panel(ci, r, col, r.size.y * 0.5, edge, a, 2.0 if edge.a > 0.0 else 0.0, 4.0)

## Horizontaler Verlauf (Rechteck) von c1 nach c2.
static func grad_rect(ci: CanvasItem, r: Rect2, c1: Color, c2: Color) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0: return
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([c1, c2, c2, c1]))

## Balken mit Rahmen, Verlauf, Ghost-Bar (verzoegerter Schaden) und Glanzlicht.
static func bar(ci: CanvasItem, r: Rect2, ratio: float, c1: Color, c2: Color, ghost: float = -1.0, a: float = 1.0, ticks: int = 0) -> void:
	var rad := minf(r.size.y * 0.5, 6.0)
	panel(ci, r.grow(2.0), Color(INK, 0.85), rad + 2.0, Color(CREAM, 0.6), a, 2.0, 3.0)
	var inner := r.grow(-1.0)
	var rt := clampf(ratio, 0.0, 1.0)
	if ghost > rt:
		ci.draw_rect(Rect2(inner.position + Vector2(inner.size.x * rt, 0), Vector2(inner.size.x * (clampf(ghost, 0, 1) - rt), inner.size.y)), Color(1, 0.95, 0.85, 0.75 * a))
	if rt > 0.0:
		var fr := Rect2(inner.position, Vector2(inner.size.x * rt, inner.size.y))
		grad_rect(ci, fr, Color(c1, a), Color(c2.lerp(c1, 1.0 - rt), a))
		ci.draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.35)), Color(1, 1, 1, 0.25 * a))
		ci.draw_rect(Rect2(fr.position + Vector2(0, fr.size.y - 2.0), Vector2(fr.size.x, 2.0)), Color(0, 0, 0, 0.25 * a))
	for i in range(1, ticks):
		var x := inner.position.x + inner.size.x * i / float(ticks)
		ci.draw_line(Vector2(x, inner.position.y + 1), Vector2(x, inner.end.y - 1), Color(0, 0, 0, 0.35 * a), 1.0)

## Text mit Outline. align: 0 links, 1 mittig (pos.x = Mitte), 2 rechts. Gibt Breite zurueck.
## Perf: animierte Schriftgroessen auf Stufen runden. Jede neue Groesse zwingt Godot, alle Glyphen (+Outline)
## neu zu rastern -> 10-17 ms pro Frame bei Pop-Animationen. Mit Stufen greift der Glyphen-Cache.
static func snap_fs(size: float) -> int:
	var s := int(round(size))
	if s <= 24:
		return maxi(6, s)
	return int(round(s / 4.0)) * 4

## Übersetzung über lang/texte.csv (Schlüssel = deutscher Text). Ohne Eintrag bleibt der Text unverändert.
static func t(s: String) -> String:
	return String(TranslationServer.translate(s))

static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: int = 0, outline: int = -1, f: Font = null) -> float:
	s = t(s)
	var font: Font = f if f != null else ThemeDB.fallback_font
	size = snap_fs(size)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	var ol := outline if outline >= 0 else maxi(3, int(size * 0.18))
	if ol > 0:
		ci.draw_string_outline(font, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ol, Color(INK, 0.85 * col.a))
	ci.draw_string(font, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w

## Ueberschrift: fett, mit weichem Schlagschatten.
static func title(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: int = 1) -> float:
	s = t(s)
	var f := bold()
	size = snap_fs(size)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	var off := Vector2(0, maxf(2.0, size * 0.06))
	ci.draw_string_outline(f, Vector2(x, pos.y) + off, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, int(size * 0.2)), Color(0, 0, 0, 0.45 * col.a))
	ci.draw_string_outline(f, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, int(size * 0.16)), Color(INK, 0.95 * col.a))
	ci.draw_string(f, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w

static func text_w(s: String, size: int, f: Font = null) -> float:
	s = t(s)
	var font: Font = f if f != null else ThemeDB.fallback_font
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Ease-Out (0..1) fuer Einblendungen.
static func ease_out(x: float) -> float:
	var v := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - v, 3.0)

## Ease mit Ueberschwingen (Pop-In).
static func ease_back(x: float) -> float:
	var v := clampf(x, 0.0, 1.0)
	var c1 := 1.70158
	return 1.0 + (c1 + 1.0) * pow(v - 1.0, 3.0) + c1 * pow(v - 1.0, 2.0)

## Jump-Action vorhanden? (Input baut "jump" gerade ein)
static func has_action(action: String) -> bool:
	var inp := autoload("Inputs")
	if inp and inp.has_method("has_action"):
		return bool(inp.has_action(action))
	if inp and "DEFAULT_PAD" in inp and inp.DEFAULT_PAD is Dictionary:
		return inp.DEFAULT_PAD.has(action)
	return InputMap.has_action(action)

## Kleines Chili-/Wasser-Icon fuer Hinweise.
static func icon_chili(ci: CanvasItem, p: Vector2, s: float, a: float = 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var ang := PI * i / 8.0
		pts.append(p + Vector2(cos(ang) * 0.36, sin(ang) * 0.9 - 0.15) * s)
	pts.append(p + Vector2(-0.36, -0.15) * s)
	ci.draw_colored_polygon(pts, Color(CHILI, a))
	ci.draw_line(p + Vector2(0, -0.15) * s, p + Vector2(0.18, -0.55) * s, Color(HERB, a), maxf(1.5, s * 0.12))

static func icon_drop(ci: CanvasItem, p: Vector2, s: float, a: float = 1.0) -> void:
	ci.draw_circle(p + Vector2(0, 0.2) * s, 0.36 * s, Color(WATER, a))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.33, 0.08) * s, p + Vector2(0.33, 0.08) * s, p + Vector2(0, -0.55) * s]), Color(WATER, a))
	ci.draw_circle(p + Vector2(-0.12, 0.12) * s, 0.08 * s, Color(1, 1, 1, 0.7 * a))
