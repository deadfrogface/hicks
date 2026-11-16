class_name Glyphs
## Controller-Familien + Tasten-Icons (per Code gezeichnet).
## Inputs.pad_family(pid) -> "ps"|"xbox"|"nintendo"|"generic"|"kb"
## Glyphs.label(code, fam) -> Text, Glyphs.draw(ci, pos, code, fam, size) -> zeichnet Icon, gibt Breite zurück.

const FACE := {
	"ps":       ["X", "O", "[]", "/\\"],
	"xbox":     ["A", "B", "X", "Y"],
	"nintendo": ["B", "A", "Y", "X"],
	"generic":  ["1", "2", "3", "4"]}
const SYS := {   # b:4 back, b:5 guide, b:6 start, b:7 LS, b:8 RS, b:9 LB, b:10 RB, b:15 misc, t:4 LT, t:5 RT
	"ps":       {"b:4": "SHARE", "b:5": "PS", "b:6": "OPTIONS", "b:7": "L3", "b:8": "R3", "b:9": "L1", "b:10": "R1", "b:15": "TOUCH", "t:4": "L2", "t:5": "R2"},
	"xbox":     {"b:4": "VIEW", "b:5": "XBOX", "b:6": "MENU", "b:7": "LS", "b:8": "RS", "b:9": "LB", "b:10": "RB", "b:15": "SHARE", "t:4": "LT", "t:5": "RT"},
	"nintendo": {"b:4": "-", "b:5": "HOME", "b:6": "+", "b:7": "LS", "b:8": "RS", "b:9": "L", "b:10": "R", "b:15": "CAPTURE", "t:4": "ZL", "t:5": "ZR"},
	"generic":  {"b:4": "SELECT", "b:5": "HOME", "b:6": "START", "b:7": "L3", "b:8": "R3", "b:9": "L1", "b:10": "R1", "b:15": "MISC", "t:4": "L2", "t:5": "R2"}}
const DPAD := {"b:11": "DP-hoch", "b:12": "DP-runter", "b:13": "DP-links", "b:14": "DP-rechts"}
## Icon-Farben der Face-Buttons
const PS_COL := [Color(0.45, 0.65, 1.0), Color(1.0, 0.4, 0.4), Color(1.0, 0.55, 0.85), Color(0.35, 0.9, 0.65)]
const XB_COL := [Color(0.4, 0.85, 0.3), Color(0.95, 0.3, 0.3), Color(0.3, 0.55, 1.0), Color(1.0, 0.8, 0.2)]

## Familie aus SDL-GUID (Vendor-Bytes 8-11) bzw. Name.
static func family_of(guid: String, joy_name: String = "") -> String:
	var g := guid.to_lower()
	if g.length() >= 12:
		match g.substr(8, 4):
			"4c05": return "ps"
			"5e04": return "xbox"
			"7e05": return "nintendo"
	var n := (joy_name + " " + guid).to_lower()
	for k in ["dualsense", "dualshock", "playstation", "ps4", "ps5", "ps3", "sony"]:
		if k in n: return "ps"
	for k in ["xbox", "xinput", "x-box", "microsoft"]:
		if k in n: return "xbox"
	for k in ["nintendo", "switch", "pro controller", "joy-con"]:
		if k in n: return "nintendo"
	return "generic"

static func label(code: String, fam: String) -> String:
	if fam == "kb" or code.begins_with("k:") or code.begins_with("m:"):
		match code.substr(0, 1):
			"k": return key_label(int(code.substr(2)))
			"m": return ["", "Linksklick", "Rechtsklick", "Mittelklick"][clampi(int(code.substr(2)), 0, 3)]
	if not FACE.has(fam): fam = "generic"
	if code.begins_with("b:"):
		var i := int(code.substr(2))
		if i >= 0 and i < 4: return FACE[fam][i]
	if SYS[fam].has(code): return SYS[fam][code]
	if DPAD.has(code): return DPAD[code]
	return "Taste %s" % code.substr(2)

## Zeichnet ein Icon (Kreis für Face-Buttons, Pille für Schultern/System, Tastenkappe für Tastatur).
static func draw(ci: CanvasItem, pos: Vector2, code: String, fam: String, size := 22.0, font: Font = null) -> float:
	if font == null: font = ThemeDB.fallback_font
	var fs := int(size * 0.55)
	var txt := label(code, fam)
	var r := size * 0.5
	var c := pos + Vector2(r, 0)
	if code.begins_with("b:") and int(code.substr(2)) < 4 and fam != "kb":
		var i := int(code.substr(2))
		ci.draw_circle(c, r, Color(0.08, 0.08, 0.1, 0.9))
		ci.draw_arc(c, r, 0, TAU, 24, Color(1, 1, 1, 0.5), 1.5, true)
		if fam == "ps":
			var col: Color = PS_COL[i]
			var s := r * 0.48
			match i:
				0:
					ci.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 2.5, true)
					ci.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 2.5, true)
				1: ci.draw_arc(c, s, 0, TAU, 20, col, 2.5, true)
				2: ci.draw_rect(Rect2(c - Vector2(s, s), Vector2(s, s) * 2), col, false, 2.5)
				3: ci.draw_polyline(PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 1.05, s * 0.75), c + Vector2(-s * 1.05, s * 0.75), c + Vector2(0, -s * 1.1)]), col, 2.5, true)
		else:
			var col2: Color = XB_COL[i] if fam == "xbox" else Color(0.9, 0.9, 0.9)
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col2)
		return size
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var bw := maxf(size, tw + size * 0.5)
	var rect := Rect2(pos - Vector2(0, r), Vector2(bw, size))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.92, 0.92, 0.95, 0.95) if (fam == "kb" or code.begins_with("k:") or code.begins_with("m:")) else Color(0.08, 0.08, 0.1, 0.9)
	sb.set_corner_radius_all(int(r * (0.3 if sb.bg_color.v > 0.5 else 1.0)))
	sb.border_color = Color(1, 1, 1, 0.5); sb.set_border_width_all(1)
	ci.draw_style_box(sb, rect)
	var tc := Color(0.1, 0.1, 0.12) if sb.bg_color.v > 0.5 else Color(1, 1, 1)
	ci.draw_string(font, Vector2(pos.x + (bw - tw) * 0.5, pos.y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
	return bw


## Tastennamen deutsch/kurz (HUD, Tutorial, Remap). Rest: Godot-Name.
const KEY_DE := {KEY_SPACE: "Leertaste", KEY_ESCAPE: "Esc", KEY_CTRL: "Strg", KEY_SHIFT: "Shift", KEY_BACKSPACE: "Rück", KEY_ENTER: "Enter", KEY_KP_ENTER: "Enter", KEY_TAB: "Tab", KEY_ALT: "Alt", KEY_DELETE: "Entf", KEY_INSERT: "Einfg", KEY_CAPSLOCK: "Feststell"}
static func key_label(kc: int) -> String:
	return KEY_DE.get(kc, OS.get_keycode_string(kc))
