class_name Gfx
extends RefCounted
## Grafik-Qualitaetsstufe (Pausemenue "GRAFIK"), gespeichert in UiUtil.SAVE [opts] gfx.
##   0 NIEDRIG: 70 % Render-Aufloesung, kein MSAA, keine Echtzeit-Schatten, Fx-Sparmodus immer an
##              (weniger Partikel, LOD, keine Deko-Punktlichter – Laternen/Pickups leuchten per Emission)
##   1 MITTEL:  native Aufloesung, MSAA 2x bei 1-2 Ansichten, Schatten bei 1-2 Spielern   (Standard, Laptops)
##   2 HOCH:    native Aufloesung, MSAA 4x (2x bei 3-4 Ansichten), Schatten bei 1-2 Spielern
## Wer darauf reagiert: HiResView (Aufloesung/MSAA), game._tune_shadows, FxBurst3D.lite()/Fx._perf_tick (Sparmodus).

const NAMES := ["NIEDRIG", "MITTEL", "HOCH"]
const DEFAULT := 1
static var _level := -1
static var changed_at := 0   # Engine-Frame der letzten Aenderung (Beobachter vergleichen)

static func level() -> int:
	if _level < 0:
		var env := OS.get_environment("HICKS_GFX")
		if env.is_valid_int():
			_level = clampi(int(env), 0, 2)
		else:
			var c := ConfigFile.new()
			c.load(UiUtil.SAVE)
			_level = clampi(int(c.get_value("opts", "gfx", DEFAULT)), 0, 2)
	return _level

static func set_level(l: int) -> void:
	_level = clampi(l, 0, 2)
	changed_at = Engine.get_process_frames()
	var c := ConfigFile.new()
	c.load(UiUtil.SAVE)
	c.set_value("opts", "gfx", _level)
	c.save(UiUtil.SAVE)
	apply()

## Alles Laufende neu einstellen (Views, Schatten, Lichter).
static func apply() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for v in tree.get_nodes_in_group("hires_views"):
		v.call("refresh")
	var g := tree.get_first_node_in_group("game")
	if g and g.has_method("_tune_shadows"):
		g.call_deferred("_tune_shadows")

static func level_name() -> String:
	return NAMES[level()]

static func render_scale() -> float:
	return [0.7, 1.0, 1.0][level()] * dyn_scale

# ---------------- Automatische Aufloesung (immer an) ----------------
## Faellt die Bildrate merklich unter 60, wird die 3D-Aufloesung in Schritten gesenkt (bis 60 % der Stufe),
## bei stabil guter Bildrate wieder angehoben. Hilft Onboard-GPUs, die meist an der Pixelmenge haengen.
static var dyn_scale := 1.0
static var _acc := 0.0
static var _dts: PackedFloat32Array = PackedFloat32Array()
static var _good := 0.0
static func dyn_tick(delta: float) -> void:
	if Engine.time_scale < 0.99:
		return   # Hitstop/Zeitlupe verfaelscht die Messung
	_acc += delta
	_dts.append(delta)
	if _acc < 1.0:
		return
	_acc = 0.0
	# 75. Perzentil statt Mittelwert: einzelne Lade-/Kompilier-Spitzen senken die Aufloesung nicht
	var s := _dts.duplicate()
	s.sort()
	var avg := s[int(s.size() * 0.75)]
	_dts.clear()
	# Ziel = Bildschirmfrequenz bzw. FPS-Limit (max. 60): ein 50-Hz-Bildschirm mit VSync liefert immer 20 ms und
	# darf die Aufloesung NICHT dauerhaft senken. 7 % Toleranz.
	var target := 60.0
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz > 1.0: target = minf(target, hz)
	if Engine.max_fps > 0: target = minf(target, float(Engine.max_fps))
	var bad := 1.0 / (target * 0.93)
	var good := 1.0 / (target * 1.07)
	var old := dyn_scale
	# Untergrenze: insgesamt nie unter ~52 % (NIEDRIG 0.7 x 0.75, sonst 0.6) – darunter wird es Pixelbrei
	var lo := 0.75 if level() == 0 else 0.6
	if avg > bad and dyn_scale > lo:
		dyn_scale = maxf(lo, dyn_scale - (0.15 if avg > bad * 1.4 else 0.08))
		_good = 0.0
	elif avg < good or (avg < bad * 0.9 and dyn_scale < 1.0):
		_good += 1.0
		if _good >= 2.0 and dyn_scale < 1.0:
			dyn_scale = minf(1.0, dyn_scale + 0.05)
			_good = 0.0
	else:
		_good = 0.0
	if not is_equal_approx(old, dyn_scale):
		var tree := Engine.get_main_loop() as SceneTree
		if tree:
			for v in tree.get_nodes_in_group("hires_views"):
				v.call("refresh")

static func msaa(views: int) -> Viewport.MSAA:
	match level():
		0: return Viewport.MSAA_DISABLED
		1: return Viewport.MSAA_2X if views <= 2 else Viewport.MSAA_DISABLED
		_: return Viewport.MSAA_4X if views <= 2 else Viewport.MSAA_2X

static func shadows(views: int) -> bool:
	return level() > 0 and views <= 2

## Fx-Sparmodus unabhaengig von der Spielerzahl erzwingen
static func force_lite() -> bool:
	return level() == 0

## Budget fuer Deko-Punktlichter (Laternen, Pickup-Glow, Sprungpolster ...), jeweils die naechsten zu Spielern.
## Im Compatibility-Renderer zeichnet jedes Punktlicht die beleuchteten Objekte erneut -> teuer auf Onboard-GPUs.
## -1 = unbegrenzt. NIEDRIG 0 | MITTEL 6 (Sparmodus 4) | HOCH unbegrenzt (Sparmodus 4)
static func omni_budget(_views: int, lite: bool) -> int:
	match level():
		0: return 0
		1: return 4 if lite else 6
		_: return 4 if lite else -1

# ---------------- Kamera-Zoom (Pausemenue "KAMERA-ZOOM", gespeichert als [opts] cam_zoom) ----------------
## Faktor auf den Kamera-Abstand (SplitScreen.BASE_OFFSET). NAH zeigt Figuren-Details, WEIT mehr Ueberblick.
const ZOOM_NAMES := ["NAH", "NORMAL", "WEIT"]
const ZOOM_SCALE := [0.72, 0.86, 1.0]
const ZOOM_DEFAULT := 1
static var _zoom := -1

static func zoom_level() -> int:
	if _zoom < 0:
		var env := OS.get_environment("HICKS_ZOOM")
		if env.is_valid_int():
			_zoom = clampi(int(env), 0, 2)
		else:
			var c := ConfigFile.new()
			c.load(UiUtil.SAVE)
			_zoom = clampi(int(c.get_value("opts", "cam_zoom", ZOOM_DEFAULT)), 0, 2)
	return _zoom

static func set_zoom(z: int) -> void:
	_zoom = clampi(z, 0, 2)
	var c := ConfigFile.new()
	c.load(UiUtil.SAVE)
	c.set_value("opts", "cam_zoom", _zoom)
	c.save(UiUtil.SAVE)

static func zoom_name() -> String:
	return ZOOM_NAMES[zoom_level()]

static func cam_scale() -> float:
	return ZOOM_SCALE[zoom_level()]
