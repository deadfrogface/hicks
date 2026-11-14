extends Control
## Arcade-Namenseingabe für Highscores, per Pad oder Tastatur.
##   var ne = preload("res://scripts/input/name_entry.gd").new(); ne.pid = 0; add_child(ne)
##   ne.submitted.connect(func(n): ...)   # n = "HICKS" (Großbuchstaben, max Inputs.NAME_LEN)
## Pad: hoch/runter = Zeichen, links/rechts = Stelle, X = weiter (auf letzter Stelle/OK = fertig),
##      O = löschen/zurück, OPTIONS = fertig. Tastatur: tippen, Backspace, Enter.
## Startwert: zuletzt gespeicherter Name des Spielers. Rumble/Glyphen über Inputs.
const GlyphsLib := preload("res://scripts/input/glyphs.gd")
signal submitted(name: String)
signal changed(name: String)

const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-. "
var pid := 0
var max_len := 5
var font_size := 40
var color := Color(1, 0.85, 0.3)
var chars: Array = []   # Index in CHARS pro Stelle
var cursor := 0
var done := false
var _blink := 0.0
var _armed := false   # erst nach Loslassen der Bestätigen-Taste reagieren (kein Durchrutschen vom Game Over)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var inp = _inp()
	if inp: max_len = inp.NAME_LEN
	var start: String = inp.player_name(pid) if inp else ""
	if start == "": start = "AAA"
	chars.clear()
	for i in max_len:
		chars.append(maxi(CHARS.find(start[i]), 0) if i < start.length() else CHARS.length() - 1)
	cursor = mini(start.length(), max_len - 1) if start != "AAA" else 0
	custom_minimum_size = Vector2(font_size * 0.9 * (max_len + 2), font_size * 2.2)

func _inp():
	return get_node_or_null("/root/Inputs")

func text() -> String:
	var s := ""
	for c in chars: s += CHARS[c]
	return s.strip_edges()

func _process(d: float) -> void:
	_blink += d
	queue_redraw()
	var inp = _inp()
	if done or inp == null: return
	if not _armed:
		_armed = not (inp.held(pid, "confirm") or inp.held(pid, "back"))
		return
	var kb: bool = inp.is_keyboard(pid) if inp.is_joined(pid) else true
	var n: Vector2i = inp.nav(pid)
	if not kb or not _typing_key():
		if n.y != 0: _set_char(cursor, posmod(chars[cursor] - n.y, CHARS.length()))
		if n.x != 0: _move(n.x)
	if not kb and inp.pressed(pid, "pause"):
		_submit(); return
	if inp.pressed(pid, "confirm"):
		if cursor >= max_len - 1 or kb: _submit()
		else: _move(1)
	elif inp.pressed(pid, "back"):
		_backspace()

## Tastatur: WASD sind auch Buchstaben -> beim Tippen keine Nav aus WASD
func _typing_key() -> bool:
	for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		if Input.is_physical_key_pressed(k): return true
	return false

func _unhandled_input(e: InputEvent) -> void:
	if done or not (e is InputEventKey) or not e.pressed or e.echo: return
	var inp = _inp()
	if inp and inp.is_joined(pid) and not inp.is_keyboard(pid): return
	var u := String.chr(e.unicode).to_upper() if e.unicode > 0 else ""
	if u != "" and CHARS.find(u) >= 0 and u != " " or (u == " " and cursor > 0):
		_set_char(cursor, CHARS.find(u))
		_move(1)
		get_viewport().set_input_as_handled()

func _set_char(i: int, c: int) -> void:
	chars[i] = c
	_tick()
	changed.emit(text())

func _move(dx: int) -> void:
	cursor = clampi(cursor + dx, 0, max_len - 1)
	_tick()

func _backspace() -> void:
	if CHARS[chars[cursor]] == " " and cursor > 0:
		cursor -= 1
	chars[cursor] = CHARS.length() - 1
	_tick()
	changed.emit(text())

func _tick() -> void:
	var inp = _inp()
	if inp: inp.rumble(pid, 0.15, 0.0, 0.03)

func _submit() -> void:
	var t := text()
	if t == "": t = "HICKS"
	done = true
	var inp = _inp()
	if inp:
		inp.set_player_name(pid, t)
		inp.rumble_event(pid, "pickup")
	submitted.emit(t)

func _draw() -> void:
	var f := get_theme_default_font()
	var cw := font_size * 0.9
	var x0 := (size.x - cw * max_len) * 0.5
	var y := font_size * 1.1
	for i in max_len:
		var ch: String = CHARS[chars[i]]
		var cx := x0 + cw * i
		var sel := i == cursor and not done
		var col := color if sel else Color(1, 1, 1, 0.9)
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(f, Vector2(cx + (cw - w) * 0.5, y), ch if ch != " " else "_", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col if ch != " " else Color(1, 1, 1, 0.35))
		if sel:
			var a := 0.6 + 0.4 * sin(_blink * 8.0)
			var m := cx + cw * 0.5
			var s := font_size * 0.18
			draw_colored_polygon(PackedVector2Array([Vector2(m, y - font_size * 1.05 - s), Vector2(m - s, y - font_size * 1.05), Vector2(m + s, y - font_size * 1.05)]), Color(color, a))
			draw_colored_polygon(PackedVector2Array([Vector2(m, y + font_size * 0.35 + s), Vector2(m - s, y + font_size * 0.35), Vector2(m + s, y + font_size * 0.35)]), Color(color, a))
	# Hinweiszeile mit Glyphen
	var inp = _inp()
	if inp == null or done: return
	var fam: String = inp.pad_family(pid)
	var hx := x0
	var hy := y + font_size * 0.95
	var gs := font_size * 0.45
	for part in ([["confirm", "OK"], ["back", "Löschen"]] if fam == "kb" else [["confirm", "Weiter"], ["back", "Löschen"], ["pause", "Fertig"]]):
		var code: String = inp.glyph_code(pid, part[0])
		if code == "": continue
		hx += GlyphsLib.draw(self, Vector2(hx, hy), code, fam, gs, f) + 4
		draw_string(f, Vector2(hx, hy + gs * 0.3), part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(gs * 0.75), Color(1, 1, 1, 0.8))
		hx += f.get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(gs * 0.75)).x + 14
