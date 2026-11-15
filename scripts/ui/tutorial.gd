extends Control
## TutorialOverlay: 3 kurze Hinweise in Welle 1 eines normalen Laufs (nicht Versus): Hicks, Chili, Wasser.
## Nur beim ersten Mal (user://tutorial.cfg). Aus bei HICKS_BOT/HICKS_QA, erzwingen mit HICKS_TUTORIAL=1.
## Signal hint_shown(idx) bei jedem Hinweis -> Sfx spielt tutorial_hint automatisch (sfx.gd HINT_SIGNALS).
## Ergänzt Inputs-Tutorial (unten mittig): Karte oben mittig, versteckt bei Pause / Pausemenü / Game Over.

signal hint_shown(idx: int)

const CFG := "user://tutorial.cfg"
const START := 1.5      # s nach Wellenstart
const SHOW := 5.0       # s pro Hinweis
const GAP := 0.8
const HINTS := [
	# [titel, text, farbe, aktion ("" = keine Taste)]
	["HICKS! = SCHUSS", "Deine Waffe feuert nur beim Hicksen. Einfach zielen, der Hicks drückt ab.", "ffd94d", ""],
	["CHILI", "Aufsammeln und mit {k} essen: schneller hicksen, aber die Hitze steigt. Bei 100 platzt du!", "ff4030", "chili"],
	["WASSER", "Aufsammeln und mit {k} trinken: kühlt dich ab, der Hicks wird langsamer.", "4dc3ff", "water"],
]
const JUMP_HINT := ["SPRINGEN", "Mit {k} springen: auf Ebenen, Rampen und Brücken – und über Angriffe drüber.", "7dd34a", "jump"]

## Hinweise inkl. Sprung, sobald Input die Action "jump" hat.
func _hints() -> Array:
	if _hint_cache.is_empty():
		_hint_cache = HINTS.duplicate()
		if UiUtil.has_action("jump"): _hint_cache.append(JUMP_HINT)
	return _hint_cache

var active := false
var done := false
var forced := false
var idx := -1
var t := 0.0
var _hooked := {}
var _hint_cache: Array = []

func _ready() -> void:
	name = "TutorialOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	forced = OS.get_environment("HICKS_TUTORIAL") == "1"
	if not forced:
		if OS.get_environment("HICKS_BOT") != "" or OS.get_environment("HICKS_QA") != "" or _seen():
			done = true

func _seen() -> bool:
	var c := ConfigFile.new()
	if c.load(CFG) != OK: return false
	return bool(c.get_value("tutorial", "seen", false))

func _mark_seen() -> void:
	if forced: return
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("tutorial", "seen", true)
	c.save(CFG)

func _process(delta: float) -> void:
	if done:
		visible = false
		set_process(false)
		return
	if not active:
		_hook()
		return
	var g := UiUtil.game()
	if g == null or bool(g.get("versus")):
		_finish(false)
		return
	visible = not _blocked()
	if not visible:
		return
	t += delta
	var slot := START + (idx + 1) * (SHOW + GAP)
	if t >= slot and idx + 1 < _hints().size():
		idx += 1
		hint_shown.emit(idx)
		if idx == _hints().size() - 1: _mark_seen()
	if idx >= _hints().size() - 1 and t >= START + _hints().size() * (SHOW + GAP):
		_finish(true)
		return
	queue_redraw()

func _finish(_ok: bool) -> void:
	done = true
	visible = false
	queue_redraw()

func _blocked() -> bool:
	if get_tree().paused: return true
	var p := get_parent()
	if p:
		for n in ["Pause", "GameOver", "Victory"]:
			var c := p.get_node_or_null(n)
			if c is CanvasItem and (c as CanvasItem).visible: return true
	return false

## Welle 1 abwarten (waves.wave_started), Versus nie.
func _hook() -> void:
	var g := UiUtil.game()
	if g == null: return
	if bool(g.get("versus")):
		return
	var w := get_tree().get_first_node_in_group("waves")
	if w == null and get_tree().current_scene:
		w = get_tree().current_scene.find_child("Waves", true, false)
	if w and w.has_signal("wave_started") and not _hooked.has(w.get_instance_id()):
		_hooked[w.get_instance_id()] = true
		w.wave_started.connect(_on_wave)

func _on_wave(n = 0) -> void:
	if done or active: return
	if int(n) != 1:
		return
	var inp := UiUtil.autoload("Inputs")
	if not forced and inp and "tutorial_enabled" in inp and not bool(inp.tutorial_enabled):
		_finish(false)
		return
	active = true
	t = 0.0
	idx = -1

func _key(action: String) -> String:
	var inp := UiUtil.autoload("Inputs")
	if action == "" or inp == null or not inp.has_method("glyph"): return ""
	var pid := 0
	if inp.has_method("joined_pids"):
		var bots = inp.get("bots")
		for p in inp.joined_pids():
			if not (bots is Dictionary and bots.has(p)):
				pid = int(p)
				break
	return "[%s]" % str(inp.glyph(pid, action))

func _draw() -> void:
	if not active or idx < 0 or idx >= _hints().size(): return
	var lt := t - (START + idx * (SHOW + GAP))
	if lt < 0.0 or lt > SHOW: return
	var a := clampf(lt * 4.0, 0.0, 1.0) * clampf((SHOW - lt) * 3.0, 0.0, 1.0)
	var pop := 1.0 + 0.12 * maxf(0.0, 1.0 - lt * 5.0)
	var h: Array = _hints()[idx]
	var col := Color(String(h[2]))
	var body := String(h[1]).replace("{k}", _key(String(h[3])))
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var fs_t := int(clampf(sz.y * 0.035, 18, 30) * pop)
	var fs_b := int(clampf(sz.y * 0.024, 13, 20))
	var w := clampf(sz.x * 0.46, 300.0, 620.0)
	var tw := w - 76.0
	var lines := font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, tw, fs_b, 3).y
	var hh := 18.0 + fs_t + 6.0 + lines + 14.0
	var pos := Vector2(sz.x * 0.5 - w * 0.5, clampf(sz.y * 0.26, 150.0, 200.0))
	pos.y += (1.0 - UiUtil.ease_out(lt * 4.0)) * -20.0
	UiUtil.panel(self, Rect2(pos, Vector2(w, hh)), UiUtil.PANEL, 16.0, Color(col, 0.8), a, 2.0, 14.0)
	draw_circle(pos + Vector2(38, hh * 0.5), 24, Color(col, 0.16 * a))
	# Icon: Hicks-Blase / Chili / Glas
	var ic := pos + Vector2(38, hh * 0.5)
	_icon(idx, ic, col, a)
	var tp := pos + Vector2(64, 16 + fs_t * 0.85)
	UiUtil.title(self, tp, String(h[0]), fs_t, Color(col.lerp(Color.WHITE, 0.15), a), 0)
	var step := "%d/%d" % [idx + 1, _hints().size()]
	var sw := UiUtil.text_w(step, 13)
	UiUtil.pill(self, Rect2(pos + Vector2(w - sw - 30, 10), Vector2(sw + 18, 20)), Color(UiUtil.INK, 0.8), Color(col, 0.5), a)
	UiUtil.text(self, pos + Vector2(w - sw - 21, 25), step, 13, Color(UiUtil.CREAM, 0.7 * a), 0, 0)
	draw_multiline_string(font, pos + Vector2(64, 16 + fs_t + 6 + fs_b * 0.9), body, HORIZONTAL_ALIGNMENT_LEFT, tw, fs_b, 3, Color(UiUtil.CREAM, 0.92 * a))
	# Fortschritt
	var bw := (w - 32.0) * clampf(1.0 - lt / SHOW, 0.0, 1.0)
	UiUtil.grad_rect(self, Rect2(pos + Vector2(16, hh - 6), Vector2(bw, 3)), Color(col, 0.3 * a), Color(col, 0.9 * a))

func _icon(i: int, c: Vector2, col: Color, a: float) -> void:
	var bob := sin(t * 5.0) * 2.0
	c.y += bob
	if i == 0:
		var r := 15.0 + 4.0 * maxf(0.0, sin(t * 6.0))
		draw_circle(c, r, Color(col, 0.85 * a))
		draw_arc(c, r, 0, TAU, 24, Color(0, 0, 0, a), 2.0)
		draw_string(ThemeDB.fallback_font, c + Vector2(-6, 6), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0, 0, 0, a))
	elif i == 1:
		var pts := PackedVector2Array([Vector2(-6, -15), Vector2(9, -12), Vector2(13, 0), Vector2(6, 15), Vector2(-3, 21), Vector2(-4, 9), Vector2(-10, -3)])
		for k in pts.size(): pts[k] = c + pts[k] * 0.9 + Vector2(0, -3)
		draw_colored_polygon(pts, Color(col, a))
		var ol := pts.duplicate(); ol.append(pts[0])
		draw_polyline(ol, Color(0, 0, 0, a), 2.0)
		draw_line(c + Vector2(0, -16), c + Vector2(4, -23), Color(0.3, 0.8, 0.2, a), 3.0)
	elif i == 3:
		var hop := absf(sin(t * 4.0)) * 8.0
		draw_rect(Rect2(c + Vector2(-16, 12), Vector2(32, 5)), Color(col, 0.5 * a))
		draw_circle(c + Vector2(0, -hop), 10, Color(col, a))
		draw_arc(c + Vector2(0, -hop), 10, 0, TAU, 20, Color(0, 0, 0, a), 2.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -hop - 14), c + Vector2(5, -hop - 14), c + Vector2(0, -hop - 22)]), Color(UiUtil.CREAM, a))
	else:
		var gl := PackedVector2Array([c + Vector2(-11, -16), c + Vector2(11, -16), c + Vector2(8, 16), c + Vector2(-8, 16)])
		var wl := sin(t * 5.0) * 1.5
		var wt := PackedVector2Array([c + Vector2(-10, -4 + wl), c + Vector2(10, -4 - wl), c + Vector2(8, 15), c + Vector2(-8, 15)])
		draw_colored_polygon(gl, Color(0.8, 0.9, 1.0, 0.35 * a))
		draw_colored_polygon(wt, Color(col, a))
		var ol := gl.duplicate(); ol.append(gl[0])
		draw_polyline(ol, Color(0, 0, 0, a), 2.0)
