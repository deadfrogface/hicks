extends Control
## TutorialOverlay: kurze Hinweise in Welle 1 eines normalen Laufs (nicht Versus): Hicks, Chili, Wasser, Sprung.
## Dazu kontextuell (einmal): Stampfer (player.stomped) und Sprungpolster (jump_pad_used / Nähe).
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
const STOMP_HINT := ["STAMPFER!", "Aus großer Höhe (ab 2,6 m) auf Gegner landen: Stampfer-Schaden im Umkreis.", "ff8a1f", ""]
const PAD_HINT := ["SPRUNGPOLSTER", "Drauf laufen -> hoch auf Etage 2.", "ffe14d", ""]
const CTX_IDX := {"stomp": 10, "pad": 11}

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
var _skip_ctx := false
var _ctx_seen := {"stomp": false, "pad": false}
var _ctx_kind := ""     # "stomp" | "pad" | ""
var _ctx_t := 0.0
var _ctx_queue: Array = []

func _ready() -> void:
	name = "TutorialOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	forced = OS.get_environment("HICKS_TUTORIAL") == "1"
	_load_ctx()
	if not forced:
		if OS.get_environment("HICKS_BOT") != "" or OS.get_environment("HICKS_QA") != "":
			done = true
			_skip_ctx = true
			set_process(false)
			return
		if _seen():
			done = true
		if _ctx_all_seen() and done:
			set_process(false)
			return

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

func _load_ctx() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) != OK: return
	_ctx_seen["stomp"] = bool(c.get_value("tutorial", "stomp", false))
	_ctx_seen["pad"] = bool(c.get_value("tutorial", "pad", false))

func _mark_ctx(kind: String) -> void:
	_ctx_seen[kind] = true
	if forced: return
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("tutorial", kind, true)
	c.save(CFG)

func _ctx_all_seen() -> bool:
	return bool(_ctx_seen.get("stomp", false)) and bool(_ctx_seen.get("pad", false))

func _seq_busy() -> bool:
	return active

func _process(delta: float) -> void:
	t += delta
	if not _skip_ctx:
		_hook_ctx()
		_tick_pads()
	if not done:
		if not active:
			_hook()
		else:
			var g := UiUtil.game()
			if g == null or bool(g.get("versus")):
				if g and bool(g.get("versus")): _skip_ctx = true
				_finish(false)
			else:
				var slot := START + (idx + 1) * (SHOW + GAP)
				if t >= slot and idx + 1 < _hints().size():
					idx += 1
					hint_shown.emit(idx)
					if idx == _hints().size() - 1: _mark_seen()
				if idx >= _hints().size() - 1 and t >= START + _hints().size() * (SHOW + GAP):
					_finish(true)
	if _ctx_kind != "":
		_ctx_t += delta
		if _ctx_t >= SHOW:
			_ctx_kind = ""
			_ctx_t = 0.0
			if not _ctx_queue.is_empty() and not _seq_busy():
				_show_ctx(str(_ctx_queue.pop_front()))
	elif not _ctx_queue.is_empty() and not _seq_busy() and not _blocked():
		_show_ctx(str(_ctx_queue.pop_front()))
	if _skip_ctx and done:
		visible = false
		set_process(false)
		return
	if done and _ctx_all_seen() and _ctx_kind == "" and _ctx_queue.is_empty():
		visible = false
		set_process(false)
		return
	visible = not _blocked() and (_seq_busy() or _ctx_kind != "")
	if visible:
		queue_redraw()

func _finish(_ok: bool) -> void:
	done = true
	active = false
	idx = -1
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
		_skip_ctx = true
		return
	active = true
	t = 0.0
	idx = -1

## Stampfer / Sprungpolster: Signale + Nähe, je einmal, nicht während der Welle-1-Karten.
func _hook_ctx() -> void:
	if _skip_ctx: return
	var g := UiUtil.game()
	if g and bool(g.get("versus")):
		_skip_ctx = true
		return
	if g and g.has_signal("jump_pad_used") and not _hooked.has("pad_sig"):
		_hooked["pad_sig"] = true
		g.jump_pad_used.connect(_on_pad_used)
	for p in get_tree().get_nodes_in_group("players"):
		var id := "stomp_%d" % p.get_instance_id()
		if p.has_signal("stomped") and not _hooked.has(id):
			_hooked[id] = true
			p.stomped.connect(_on_stomped)

func _tick_pads() -> void:
	if _skip_ctx or bool(_ctx_seen.get("pad", false)): return
	if "pad" in _ctx_queue or _ctx_kind == "pad": return
	var pads := get_tree().get_nodes_in_group("jump_pads")
	if pads.is_empty(): return
	for pad in pads:
		if not is_instance_valid(pad) or not (pad is Node3D): continue
		var pr: float = float(pad.get_meta("radius", 0.9)) if pad.has_meta("radius") else 0.9
		var pp: Vector3 = (pad as Node3D).global_position
		for p in get_tree().get_nodes_in_group("players"):
			if not (p is Node3D): continue
			var d: Vector3 = (p as Node3D).global_position - pp
			if Vector2(d.x, d.z).length() <= pr + 1.6:
				_queue_ctx("pad")
				return

func _on_stomped(_player = null, _fall = 0.0) -> void:
	_queue_ctx("stomp")

func _on_pad_used(_pad = null, _player = null) -> void:
	_queue_ctx("pad")

func _queue_ctx(kind: String) -> void:
	if _skip_ctx or bool(_ctx_seen.get(kind, false)): return
	if _ctx_kind == kind or kind in _ctx_queue: return
	var inp := UiUtil.autoload("Inputs")
	if not forced and inp and "tutorial_enabled" in inp and not bool(inp.tutorial_enabled):
		return
	if _ctx_kind == "" and not _seq_busy() and not _blocked():
		_show_ctx(kind)
	else:
		_ctx_queue.append(kind)

func _show_ctx(kind: String) -> void:
	if kind == "" or bool(_ctx_seen.get(kind, false)): return
	_ctx_kind = kind
	_ctx_t = 0.0
	_mark_ctx(kind)
	hint_shown.emit(int(CTX_IDX.get(kind, 10)))
	queue_redraw()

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
	if _seq_busy():
		var lt := t - (START + idx * (SHOW + GAP))
		if lt >= 0.0 and lt <= SHOW and idx < _hints().size():
			var h: Array = _hints()[idx]
			_draw_card(h, lt, "%d/%d" % [idx + 1, _hints().size()], idx)
			return
	if _ctx_kind != "" and _ctx_t <= SHOW:
		var h2: Array = STOMP_HINT if _ctx_kind == "stomp" else PAD_HINT
		_draw_card(h2, _ctx_t, "", 10 if _ctx_kind == "stomp" else 11)

func _draw_card(h: Array, lt: float, step: String, icon_i: int) -> void:
	var a := clampf(lt * 4.0, 0.0, 1.0) * clampf((SHOW - lt) * 3.0, 0.0, 1.0)
	var pop := 1.0 + 0.12 * maxf(0.0, 1.0 - lt * 5.0)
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
	var ic := pos + Vector2(38, hh * 0.5)
	_icon(icon_i, ic, col, a)
	UiUtil.title(self, pos + Vector2(64, 16 + fs_t * 0.85), String(h[0]), fs_t, Color(col.lerp(Color.WHITE, 0.15), a), 0)
	if step != "":
		var sw := UiUtil.text_w(step, 13)
		UiUtil.pill(self, Rect2(pos + Vector2(w - sw - 30, 10), Vector2(sw + 18, 20)), Color(UiUtil.INK, 0.8), Color(col, 0.5), a)
		UiUtil.text(self, pos + Vector2(w - sw - 21, 25), step, 13, Color(UiUtil.CREAM, 0.7 * a), 0, 0)
	draw_multiline_string(font, pos + Vector2(64, 16 + fs_t + 6 + fs_b * 0.9), body, HORIZONTAL_ALIGNMENT_LEFT, tw, fs_b, 3, Color(UiUtil.CREAM, 0.92 * a))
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
	elif i == 10:
		var boom := 1.0 + 0.15 * absf(sin(t * 8.0))
		draw_arc(c + Vector2(0, 6), 10.0 * boom, 0, TAU, 20, Color(col, 0.55 * a), 3.0)
		draw_arc(c + Vector2(0, 6), 16.0 * boom, 0, TAU, 20, Color(col, 0.25 * a), 2.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -4), c + Vector2(8, -4), c + Vector2(0, 14)]), Color(col, a))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -16), c + Vector2(5, -16), c + Vector2(0, -4)]), Color(UiUtil.CREAM, a))
	elif i == 11:
		var bounce := absf(sin(t * 5.0)) * 5.0
		draw_arc(c + Vector2(0, 8), 14, 0, TAU, 24, Color(col, 0.35 * a), 3.0)
		draw_circle(c + Vector2(0, 8), 8, Color(col, 0.7 * a))
		draw_circle(c + Vector2(0, 8), 3, Color(UiUtil.INK, a))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -2 - bounce), c + Vector2(7, -2 - bounce), c + Vector2(0, -16 - bounce)]), Color(UiUtil.CREAM, a))
	else:
		var gl := PackedVector2Array([c + Vector2(-11, -16), c + Vector2(11, -16), c + Vector2(8, 16), c + Vector2(-8, 16)])
		var wl := sin(t * 5.0) * 1.5
		var wt := PackedVector2Array([c + Vector2(-10, -4 + wl), c + Vector2(10, -4 - wl), c + Vector2(8, 15), c + Vector2(-8, 15)])
		draw_colored_polygon(gl, Color(0.8, 0.9, 1.0, 0.35 * a))
		draw_colored_polygon(wt, Color(col, a))
		var ol := gl.duplicate(); ol.append(gl[0])
		draw_polyline(ol, Color(0, 0, 0, a), 2.0)
