## Zentrales Theme (art/ui_theme.tres) entspricht dem Code-Bau (UiFx.build_theme()).
extends HicksTestCase

const UiFx := preload("res://scripts/fx/ui_fx.gd")


func test_tres_gleich_code() -> void:
	var a: Theme = load(UiFx.THEME_PATH)
	var b: Theme = UiFx.build_theme()
	check(a != null, "ui_theme.tres laedt")
	if a == null:
		return
	check_eq(a.default_font_size, b.default_font_size, "Schriftgroesse")
	for t: String in b.get_type_list():
		for n: String in b.get_stylebox_list(t):
			var sa: StyleBoxFlat = a.get_stylebox(n, t)
			var sb: StyleBoxFlat = b.get_stylebox(n, t)
			for p: String in ["bg_color", "border_color", "border_width_left", "corner_radius_top_left", "shadow_size", "shadow_color", "content_margin_left"]:
				check_eq(sa.get(p), sb.get(p), "%s/%s.%s" % [t, n, p])
		for n: String in b.get_color_list(t):
			check_eq(a.get_color(n, t), b.get_color(n, t), "Farbe %s/%s" % [t, n])
		for n: String in b.get_constant_list(t):
			check_eq(a.get_constant(n, t), b.get_constant(n, t), "Konstante %s/%s" % [t, n])


func test_theme_mit_schrift() -> void:
	var th := UiFx.theme()
	check(th.default_font is FontVariation, "Schrift kommt aus dem Code")
