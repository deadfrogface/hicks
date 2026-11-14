extends CanvasLayer
## Tutorial-Hinweise in den ersten ~30 s eines Solo-Laufs. Glyphen folgen Gerät + Belegung (PS-Pad/Tastatur).
## Wird von Inputs automatisch an den game-Node gehängt; aus mit Inputs.tutorial_enabled = false (gespeichert).
const STEPS := [
	# [text, action die den Schritt beendet ("" = nur Zeit), min_s, max_s]
	["{move} laufen   {aim} zielen", "", 3.0, 5.0],
	["Deine Waffe schießt nur beim HICKS! – einfach zielen und im Takt bleiben", "", 3.5, 5.5],
	["{chili} CHILI: schnellere Hicks, aber Hitze steigt!", "chili", 1.5, 7.0],
	["{water} WASSER kühlt ab, Hicks werden langsamer", "water", 1.5, 7.0],
	["{dash} RÜLPS-DASH zum Ausweichen", "dash", 1.0, 5.0],
]
var step := 0
var t := 0.0
var lbl: Label
var _done_at := -1.0

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_PAUSABLE
	lbl = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl.anchor_left = 0.0; lbl.anchor_right = 1.0
	lbl.offset_top = -150; lbl.offset_bottom = -100
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 10)
	lbl.modulate.a = 0.0
	add_child(lbl)

func text_for(i: int) -> String:
	var s: String = STEPS[i][0]
	for a in ["move", "aim", "chili", "water", "dash"]:
		s = s.replace("{%s}" % a, "[%s]" % Inputs.glyph(0, a))
	return s

func _process(d: float) -> void:
	if not Inputs.tutorial_enabled or step >= STEPS.size():
		lbl.modulate.a = move_toward(lbl.modulate.a, 0.0, d * 4.0)
		if lbl.modulate.a <= 0.0: queue_free()
		return
	t += d
	var st: Array = STEPS[step]
	var act: String = st[1]
	if act != "" and _done_at < 0.0 and Inputs.pressed(0, act):
		_done_at = t + 0.6   # erledigt -> kurz bestätigen, dann weiter
	var end_t: float = minf(st[3], maxf(_done_at, st[2])) if _done_at > 0.0 else st[3]
	if t >= end_t and t >= st[2]:
		step += 1; t = 0.0; _done_at = -1.0
		return
	lbl.text = text_for(step)
	var a := clampf(t * 4.0, 0.0, 1.0) * clampf((end_t - t) * 3.0, 0.0, 1.0)
	lbl.modulate.a = a
