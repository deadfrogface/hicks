extends SceneTree
## Steam-Grafiken aus dem Spiel selbst rendern (keine fremden Assets): Titelbuehne mit den vier Doener-Freunden,
## Zombies/Geistern drumherum und dem HICKS!-Logo. Schreibt nach res://art/steam/.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://scripts/tools/steam_capsules.gd
## Formate laut Steamworks (Store + Bibliothek). library_hero ohne Text/Logo, library_logo transparent nur Logo.

const OUT := "res://art/steam/"
## name, Breite, Hoehe, Logo (0 aus, 1 mit, 2 nur Logo transparent), Logo-Hoehe (Anteil),
## Kamera-Abstand, Kamera-Hoehe, Blickpunkt-Hoehe, horizontales Sichtfeld (Grad), max. Logobreite (Anteil)
const SPECS := [
	["header_capsule", 920, 430, 1, 0.26, 6.6, 2.0, 2.75, 66.0, 0.6],
	["small_capsule", 462, 174, 1, 0.5, 6.8, 2.0, 2.7, 70.0, 0.62],
	["main_capsule", 1232, 706, 1, 0.24, 6.8, 2.2, 2.85, 62.0, 0.6],
	["vertical_capsule", 748, 896, 1, 0.15, 5.4, 2.1, 2.75, 64.0, 0.86],
	["library_capsule", 600, 900, 1, 0.14, 5.2, 2.1, 2.85, 64.0, 0.86],
	["library_hero", 3840, 1240, 0, 0.0, 7.0, 1.9, 1.9, 78.0, 0.0],
	["library_logo", 1280, 720, 2, 0.62, 0.0, 0.0, 0.0, 0.0, 0.9],
	["page_background", 1438, 810, 0, 0.0, 7.5, 2.0, 1.8, 70.0, 0.0],
]
const ONLY := ""   # zum Testen z. B. "header_capsule"

var _i := -1
var _f := 0
var _vp: SubViewport
var _figs: Array = []

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# erstes Format erst im ersten Frame bauen: in _initialize laeuft der Baum noch nicht, _ready der Szene kaeme
	# sonst NACH dem Umstellen von Kamera/Figuren

func _next() -> void:
	if _vp:
		_vp.queue_free()
		_vp = null
	_i += 1
	_f = 0
	_figs = []
	var only := OS.get_environment("CAPS")
	while _i < SPECS.size() and only != "" and not only.split(",").has(String(SPECS[_i][0])):
		_i += 1
	if _i >= SPECS.size():
		return
	var s: Array = SPECS[_i]
	_vp = SubViewport.new()
	_vp.size = Vector2i(s[1], s[2])
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.transparent_bg = int(s[3]) == 2
	root.add_child(_vp)
	if int(s[3]) != 2:
		_build_stage(_vp, float(s[5]), float(s[6]), float(s[7]), float(s[8]))
	if int(s[3]) >= 1:
		var cl := CanvasLayer.new()
		_vp.add_child(cl)
		var logo := Logo.new()
		logo.h_frac = float(s[4])
		logo.max_w = float(s[9])
		logo.tagline = int(s[3]) == 1 or int(s[3]) == 2
		logo.size = Vector2(s[1], s[2])
		cl.add_child(logo)

func _build_stage(vp: SubViewport, dist: float, cam_h: float, look_y: float, hfov: float) -> void:
	var fx := root.get_node("Fx")
	var stage: Node3D = fx.build_title_scene()
	stage.set_process(false)   # stilles Standbild: keine Kamerafahrt / Parade
	vp.add_child(stage)
	# Eigene Freunde (laufen normal, Skelett-Sync aktiv); die der angehaltenen Titelszene ausblenden
	for f in stage.get("_figs"):
		(f as Node3D).visible = false
	var crew := Node3D.new()
	vp.add_child(crew)
	for i in 4:
		var f: Node3D = fx.build_player(i)
		f.position = Vector3([-1.7, -0.58, 0.58, 1.7][i], 0.0, [0.5, 1.0, 1.0, 0.5][i])
		f.rotation.y = PI + [0.55, 0.18, -0.18, -0.55][i]
		crew.add_child(f)
		_figs.append(f)
	# Horde dahinter: Zombies am Boden, Geister in der Luft
	var foes := [["build_bear", Vector3(-3.4, 0, -0.9), 0.6], ["build_bear", Vector3(3.5, 0, -1.0), -0.6],
		["build_bear", Vector3(-1.5, 0, -2.8), 0.2], ["build_bear", Vector3(1.4, 0, -2.8), -0.2],
		["build_ghost", Vector3(-0.2, 3.1, -2.6), 0.0], ["build_mint_ghost", Vector3(4.6, 2.4, -2.4), -0.5],
		["build_laternen_geist", Vector3(-4.6, 2.6, -2.6), 0.4], ["build_bear", Vector3(-5.4, 0, -2.4), 0.8], ["build_bear", Vector3(5.6, 0, -2.6), -0.8]]
	for e in foes:
		if not fx.has_method(e[0]): continue
		var m = fx.call(e[0])
		if m is Node3D:
			(m as Node3D).position = e[1]
			(m as Node3D).rotation.y = PI + float(e[2])   # Modelle schauen nach -Z -> zur Kamera drehen
			stage.add_child(m)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = hfov
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, cam_h, dist), Vector3(0, look_y, 0))
	cam.current = true

func _process(_d: float) -> bool:
	if _i < 0:
		_next()
		return false
	if _i >= SPECS.size():
		return true
	_f += 1
	if _f == 40:
		var img := _vp.get_texture().get_image()
		var p: String = OUT + String(SPECS[_i][0]) + ".png"
		img.save_png(p)
		print("capsule ", p, " ", img.get_size())
		_next()
	return false

## HICKS!-Logo wie im Titel (title.gd), auf h_frac der Bildhoehe skaliert, Breite begrenzt.
class Logo extends Control:
	var h_frac := 0.3
	var max_w := 0.86
	var tagline := true

	func _draw() -> void:
		var bf := UiUtil.bold()
		var title := "HICKS!"
		var fs := int(size.y * h_frac / 0.72)
		var w := bf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > size.x * max_w:
			fs = int(fs * size.x * max_w / w)
			w = bf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var k := fs / 150.0
		var top := size.y * (0.5 if not tagline else 0.44) - fs * 0.36 if h_frac > 0.5 else size.y * 0.06
		var base := Vector2(size.x / 2 - w / 2, top + fs * 0.75)
		var lcol := [UiUtil.CHILI, UiUtil.ORANGE, UiUtil.GOLD, UiUtil.HERB, UiUtil.WATER, UiUtil.CHILI]
		for i in title.length():
			var ch := title[i]
			var x := bf.get_string_size(title.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := base + Vector2(x, sin(i * 1.3) * 6.0 * k)
			draw_string_outline(bf, p + Vector2(0, 10 * k), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(34 * k), Color(0, 0, 0, 0.35))
			draw_string_outline(bf, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(34 * k), UiUtil.CREAM)
			draw_string_outline(bf, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(18 * k), UiUtil.INK)
			var lc: Color = lcol[i % lcol.size()]
			draw_string(bf, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lc)
			draw_string(bf, p + Vector2(0, -fs * 0.04), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(lc.lightened(0.25), 0.35))
		if tagline and size.y * h_frac > 60.0:
			var sub := "DER DÖNER-SCHLUCKAUF-SHOOTER"
			var sfs := maxi(10, int(18 * k * 1.15))
			var sw := UiUtil.text_w(sub, sfs, bf)
			var sr := Rect2(Vector2(size.x / 2 - sw / 2 - 22 * k, base.y + fs * 0.12), Vector2(sw + 44 * k, sfs * 1.75))
			UiUtil.pill(self, sr, UiUtil.CHILI, UiUtil.CREAM, 1.0)
			UiUtil.text(self, Vector2(size.x / 2, sr.position.y + sfs * 1.27), sub, sfs, UiUtil.CREAM, 1, 3, bf)
