extends Control
## Titelbild: großes wackelndes HICKS!, X drücken startet.

const MAIN_SCENE := "res://scenes/main.tscn"
var t := 0.0
var hic := 0.0
var next_hic := 1.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var s := UiUtil.autoload("Sfx")
	if s and s.has_method("music"):
		s.music(true)

func _process(delta: float) -> void:
	t += delta
	hic = max(0.0, hic - delta * 4.0)
	next_hic -= delta
	if next_hic <= 0.0:
		next_hic = randf_range(0.6, 2.0)
		hic = 1.0
		UiUtil.sfx("hicks")
	if UiUtil.any_pressed("confirm"):
		UiUtil.sfx("burp")
		if ResourceLoader.exists(MAIN_SCENE):
			get_tree().change_scene_to_file(MAIN_SCENE)
	queue_redraw()

func _draw() -> void:
	var sz := get_viewport_rect().size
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
	var base := Vector2(sz.x / 2 - w / 2, sz.y * 0.45)
	var jump := Vector2(0, -40 * hic)
	for i in title.length():
		var ch := title[i]
		var off := Vector2(0, sin(t * 3 + i) * 8) + jump * (1.0 if i % 2 == 0 else 0.6)
		var x := font.get_string_size(title.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, base + Vector2(x, 0) + off + Vector2(6, 6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5))
		draw_string(font, base + Vector2(x, 0) + off, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiUtil.player_color(i))
	# Chili + Wasser Icons
	_draw_chili(Vector2(sz.x * 0.2, sz.y * 0.7), 1.0 + hic * 0.3)
	_draw_drop(Vector2(sz.x * 0.8, sz.y * 0.7), 1.0)
	# Knopf-Hinweis: blaues X
	var a := 0.5 + 0.5 * sin(t * 5)
	var c := Vector2(sz.x / 2, sz.y * 0.75)
	draw_circle(c, 34, Color(0.25, 0.45, 1, 0.4 + 0.6 * a))
	draw_line(c + Vector2(-14, -14), c + Vector2(14, 14), Color.WHITE, 6)
	draw_line(c + Vector2(-14, 14), c + Vector2(14, -14), Color.WHITE, 6)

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
