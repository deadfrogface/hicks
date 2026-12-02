extends Node
## Teil 1 von res://scripts/fx/fx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/fx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

const PLAYER_COLORS := [
	Color(1.0, 0.82, 0.25),  # P1 Senfgelb
	Color(0.35, 0.85, 1.0),  # P2 Himmelblau
	Color(1.0, 0.4, 0.7),    # P3 Pink
	Color(0.55, 1.0, 0.45),  # P4 Gurkengruen
]
const COL_BG := Color(0.12, 0.08, 0.16)
const COL_FLOOR_A := Color(0.2, 0.13, 0.24)
const COL_FLOOR_B := Color(0.17, 0.11, 0.21)
const COL_WALL := Color(0.95, 0.55, 0.3)
const COL_OUTLINE := Color(0.06, 0.03, 0.08)
const COL_CHILI := Color(0.95, 0.15, 0.1)
const COL_WATER := Color(0.3, 0.7, 1.0)
const COL_COUGH := Color(0.6, 0.75, 0.35, 0.55)

var _trauma := 0.0
var _shake_offset := Vector2.ZERO
var _time := 0.0
var _hitstop_left := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if not FxModels._HL:
		get_tree().node_added.connect(_on_node_added)

# ---------------- Perf-Governor (4P-Splitscreen) ----------------
## Ab 3 Views (FxBurst3D.lite): One-Shot-Partikel ~60 %, max LITE_OMNI_MAX Deko-Omnis (naechste zu Spielern),
## LOD-Sichtweite fuer Gruppe "fx_lod". 1-2 Spieler: unveraendert.
const LITE_OMNI_MAX := 4
const LITE_PART_SCALE := 0.6
const LOD_RANGE := 24.0
const LOD_MARGIN := 3.0
const BUDGET_LIGHTS := ["PickLight", "PadLight", "T2Light", "RageLight", "SizzleLight", "FxLamp", "ThemePulse", "Glow", "BeamLight"]
var _lite := false
var _lod_n := -1
var _blights: Array = []  # untyped: may hold freed lights

func _on_node_added(n: Node) -> void:
	if n is OmniLight3D:
		var nm := String(n.name).rstrip("0123456789")
		if BUDGET_LIGHTS.has(nm):
			_blights.append(n)
		return
	if not _lite or not (n is CPUParticles3D):
		return
	var p := n as CPUParticles3D
	if p.one_shot and p.amount >= 6 and not p.has_meta("fx_budgeted"):
		p.set_meta("fx_budgeted", true)
		p.amount = maxi(3, int(float(p.amount) * LITE_PART_SCALE))

var _off_n := -1
func _apply_lod(n) -> void:
	if not is_instance_valid(n) or not (n is Node):
		return
	var gis: Array = (n as Node).find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		gis.append(n)
	for g in gis:
		var gi := g as GeometryInstance3D
		gi.visibility_range_end = LOD_RANGE if _lite else 0.0
		gi.visibility_range_end_margin = LOD_MARGIN if _lite else 0.0

func _cmp_first(a: Array, b: Array) -> bool:
	return float(a[0]) < float(b[0])

# ---------------- Staub-Pool (Jump/Land, feste Node-Anzahl) ----------------
const DUST_POOL := 8
var _dustp: Array = []  # untyped: may hold freed objects
var _dustp_i := 0

# ---------------- Boss-Arena-Look ----------------
var _boss_amt := 0.0
var _floor_mat: ShaderMaterial = null
var _floor_node: Node = null
var _menu_label: Label3D = null
var _menu_text := ""

func _boss_arena(dt: float) -> void:
	var boss: Node3D = null
	for b in grp("bosses"):
		if b is Node3D and is_instance_valid(b) and b.is_inside_tree():
			boss = b
			break
	var target := 1.0 if boss else 0.0
	if _boss_amt == 0.0 and target == 0.0:
		return
	if _floor_mat == null or not is_instance_valid(_floor_node):
		var s := get_tree().current_scene
		var fl := s.find_child("Floor", true, false) as MeshInstance3D if s else null
		if fl == null or not (fl.material_override is ShaderMaterial):
			return
		_floor_mat = fl.material_override as ShaderMaterial
		_floor_node = fl
		_menu_label = s.find_child("Menu", true, false) as Label3D
		if _menu_label:
			_menu_text = _menu_label.text
	_boss_amt = move_toward(_boss_amt, target, dt * 0.6)
	_floor_mat.set_shader_parameter("boss", _boss_amt)
	if boss:
		_floor_mat.set_shader_parameter("boss_pos", Vector2(boss.global_position.x, boss.global_position.z))
		var r = boss.get("radius")
		if r is float:
			_floor_mat.set_shader_parameter("boss_r", r)
	if is_instance_valid(_menu_label):
		_menu_label.text = "ACHTUNG:\nZOMBIE-\nALARM!\n\nImbiss geschlossen" if target > 0.5 else _menu_text
		_menu_label.modulate = Color(1, 0.45, 0.4) if target > 0.5 else Color(0.95, 0.95, 0.9)

# ---------------- Hit-Funken (Pool, feste Node-Anzahl) ----------------
const SPARK_POOL := 10
var _sparks: Array = []  # untyped: may hold freed objects
var _spark_i := 0

# ---------------- Hit-FX pro Spielerfarbe (4P-Lesbarkeit) ----------------
## Gegner-Treffer: Funken weiss -> Spielerfarbe + kurzer heller Kern + Ring in Spielerfarbe (feste Pool-Groesse).
## Schuetze: source (falls Gegner ihn durchreicht) > naechstes Projektil (bullet.pid) > naechster Spieler.
const HITMARK_POOL := 10
var _spark_default: Gradient = null
var _spark_grads := {}
var _hitmarks: Array = []  # untyped: may hold freed objects
var _hm_i := 0
var _hm_torus: TorusMesh = null
var _hm_core: SphereMesh = null

func _spark_grad(pid: int) -> Gradient:
	if not _spark_grads.has(pid):
		var c := player_color(pid)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 0.95))
		g.add_point(0.3, c.lightened(0.3))
		g.set_color(g.get_point_count() - 1, Color(c.darkened(0.15), 0.0))
		_spark_grads[pid] = g
	return _spark_grads[pid]

func _hit_pid(enemy: Node3D, source) -> int:
	if source is Node and is_instance_valid(source):
		var s := source as Node
		var sh = s.get("shooter")
		if sh is Node and is_instance_valid(sh) and sh.get("pid") != null:
			return int(sh.get("pid"))
		if s.get("pid") != null:
			return int(s.get("pid"))
	var ep := enemy.global_position
	var er := 0.6
	var rr = enemy.get("radius")
	if rr is float or rr is int:
		er = float(rr)
	var best := (er + 1.6) * (er + 1.6)
	var pid := -1
	for b in grp("bullets"):
		if not is_instance_valid(b) or not (b is Node3D) or b.get("pid") == null:
			continue
		var bp := (b as Node3D).global_position
		var d := Vector2(bp.x - ep.x, bp.z - ep.z).length_squared()
		if d < best:
			best = d
			pid = int(b.get("pid"))
	if pid >= 0:
		return pid
	var bd := 1e9
	for p in grp("players"):
		if not is_instance_valid(p) or not (p is Node3D) or p.get("pid") == null:
			continue
		var pp := (p as Node3D).global_position
		var d2 := Vector2(pp.x - ep.x, pp.z - ep.z).length_squared()
		if d2 < bd:
			bd = d2
			pid = int(p.get("pid"))
	return pid

func _hitmark_off(h) -> void:
	if is_instance_valid(h) and h is Node3D:
		(h as Node3D).visible = false

func _mk_hitmark() -> Node3D:
	if _hm_torus == null:
		_hm_torus = TorusMesh.new()
		_hm_torus.inner_radius = 0.82
		_hm_torus.outer_radius = 1.0
		_hm_torus.rings = 20
		_hm_torus.ring_segments = 4
		_hm_core = SphereMesh.new()
		_hm_core.radius = 0.22
		_hm_core.height = 0.44
		_hm_core.radial_segments = 8
		_hm_core.rings = 4
	var h := Node3D.new()
	h.name = "FxHitMark"
	h.visible = false
	for i in 2:
		var mi := MeshInstance3D.new()
		if not FxModels._HL: mi.mesh = _hm_torus if i == 0 else _hm_core
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if i == 1 else BaseMaterial3D.BLEND_MODE_MIX
		m.no_depth_test = i == 0
		m.render_priority = 2
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(mi)
	_fx_parent().add_child(h)
	return h

## Spieler-Visual -> Spieler-Node (oder null)
func _hurt_player_of(n: Node) -> Node:
	var q: Node = n
	for i in 4:
		if q == null:
			return null
		if q.is_in_group("players"):
			return q
		q = q.get_parent()
	return null

var _hurt_mat: StandardMaterial3D = null
var _vign := {}  # pid -> [CanvasLayer, ColorRect, ShaderMaterial]

func _player_hurt(p: Node3D, visual: Node3D) -> void:
	var pid := int(p.get("pid")) if p.get("pid") != null else 0
	var c := player_color(pid)
	if _hurt_mat == null:
		_hurt_mat = StandardMaterial3D.new()
		_hurt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hurt_mat.albedo_color = Color(1.0, 0.35, 0.3, 0.8)
		_hurt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash3d(visual)
	get_tree().create_timer(0.09, true, false, true).timeout.connect(_flash3d_red.bind(visual))
	if FxModels._HL:
		return
	var gp := p.global_position
	gp.y = floor_y(gp)
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(gp + Vector3.UP * 0.06, Color(c, 0.95), 1.7, 0.32))
	par.add_child(FxBurst3D.ring(gp + Vector3.UP * 0.1, Color(1.0, 0.22, 0.15, 0.85), 1.05, 0.22))
	_hurt_vignette(pid, c)

func _flash3d_red(v) -> void:
	if is_instance_valid(v) and v is Node3D:
		_flash3d(v, _hurt_mat, 0.12)

func _hurt_vignette(pid: int, c: Color) -> void:
	var host: Node = self
	var gm := get_tree().get_first_node_in_group("game")
	if is_instance_valid(gm):
		var sp = gm.get("split")
		if sp is Node and is_instance_valid(sp):
			var views = sp.get("views")
			if views is Dictionary and (views as Dictionary).has(pid) and views[pid] is Dictionary:
				var vp = (views[pid] as Dictionary).get("viewport")
				if vp is SubViewport and is_instance_valid(vp):
					host = vp
	var row = _vign.get(pid)
	if not (row is Array) or not is_instance_valid(row[0]) or (row[0] as Node).get_parent() != host:
		if row is Array and is_instance_valid(row[0]):
			(row[0] as Node).queue_free()
		var cl := CanvasLayer.new()
		cl.name = "FxHurtVignette%d" % pid
		cl.layer = 4
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/hurt_vignette.gdshader")
		rect.material = sm
		rect.visible = false
		cl.add_child(rect)
		host.add_child(cl)
		row = [cl, rect, sm]
		_vign[pid] = row
	var rc := row[1] as ColorRect
	var mat := row[2] as ShaderMaterial
	mat.set_shader_parameter("rim", c)
	mat.set_shader_parameter("amount", 0.55 if FxBurst3D.lite() else 0.42)
	rc.visible = true
	if rc.has_meta("fx_tw"):
		var old = rc.get_meta("fx_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var tw := rc.create_tween()
	tw.tween_method(_vign_set.bind(mat), 1.0, 0.0, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_hitmark_off_ci.bind(rc))
	rc.set_meta("fx_tw", tw)

func _vign_set(v: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("strength", v)

func _hitmark_off_ci(rc) -> void:
	if is_instance_valid(rc) and rc is CanvasItem:
		(rc as CanvasItem).visible = false

func player_color(pid: int) -> Color:
	return PLAYER_COLORS[posmod(pid, PLAYER_COLORS.size())]

# ---------------- Screenshake / Hitstop ----------------

## amt ~ 0.1 (klein) bis 1.0 (riesig)
func shake(amt: float) -> void:
	if amt > 1.5:
		amt = amt / 20.0  # Pixel-Angaben (z.B. 3, 16) in Trauma umrechnen
	_trauma = clampf(_trauma + amt, 0.0, 1.2)

## Kurzes Einfrieren fuer fette Treffer (Sekunden Echtzeit)
func hitstop(dur: float = 0.05) -> void:
	_hitstop_left = maxf(_hitstop_left, dur)
	Engine.time_scale = 0.05

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.0001)
	_time += real_dt
	if _hitstop_left > 0.0:
		_hitstop_left -= real_dt
		if _hitstop_left <= 0.0:
			Engine.time_scale = 1.0
	_trauma = maxf(_trauma - real_dt * 1.6, 0.0)
	var p := _trauma * _trauma
	var off := Vector2.ZERO
	if p > 0.0:
		off = Vector2(sin(_time * 71.0) + _rng.randf_range(-0.5, 0.5),
				cos(_time * 63.0) + _rng.randf_range(-0.5, 0.5)) * 22.0 * p
	_apply_shake(off)

var _cam3d_off := {}

func _apply_shake(off: Vector2) -> void:
	# 3D / Split-Screen: alle Camera3D in Gruppe "cameras" (oder automatisch gefunden)
	var cams := grp("cameras")
	if cams.is_empty() and (off != Vector2.ZERO or not _cam3d_off.is_empty()):
		cams = get_tree().root.find_children("*", "Camera3D", true, false)
	if not cams.is_empty():
		var o3 := off * 0.02
		for c in cams:
			if c is Camera3D and is_instance_valid(c):
				var prev: Vector2 = _cam3d_off.get(c.get_instance_id(), Vector2.ZERO)
				c.h_offset += o3.x - prev.x
				c.v_offset += o3.y - prev.y
				_cam3d_off[c.get_instance_id()] = o3
		if off == Vector2.ZERO:
			_cam3d_off.clear()
		_shake_offset = off
		return
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_2d()
	if cam:
		cam.offset += off - _shake_offset
	else:
		var t := vp.canvas_transform
		t.origin += off - _shake_offset
		vp.canvas_transform = t
	_shake_offset = off

# ---------------- Partikel ----------------

func _fx_parent() -> Node:
	var s := get_tree().current_scene
	return s if s else get_tree().root

## Konfetti-/Funken-Explosion
func burst(pos, color: Color = Color.WHITE, n: int = 12) -> void:
	if pos is Vector3:
		_fx_parent().add_child(FxBurst3D.make(pos, color, n, 1.0, false))
		return
	var b := FxBurst.new()
	b.setup(pos, color, n, 1.0)
	_fx_parent().add_child(b)

## Grosse Explosion (Chili-Tod, Boss): Ring + Feuer + Rauch + Shake
func explosion(pos, radius: float = 120.0) -> void:
	if pos is Vector3:
		var rad := radius if radius < 30.0 else radius / 40.0  # Pixel -> Meter
		for pr in get_tree().get_nodes_in_group("fx_props"):
			pr.call("blast", pos, rad)
		var par := _fx_parent()
		par.add_child(FxBurst3D.make(pos, Color(1, 0.45, 0.1), 40, rad / 1.5, false))
		par.add_child(FxBurst3D.make(pos, Color(0.35, 0.3, 0.35, 0.8), 16, rad / 2.0, true))
		var fy := floor_y(pos)
		var rp: Vector3 = Vector3(pos.x, fy + 0.05, pos.z) if pos.y - fy < 2.5 else pos
		par.add_child(FxBurst3D.ring(rp, Color(1, 0.85, 0.4), rad))
		par.add_child(FxBurst3D.flash_light(pos, Color(1, 0.6, 0.2), rad * 2.0))
		shake(0.8)
		hitstop(0.08)
		return
	var r := FxRing.new()
	r.setup(pos, Color(1, 0.85, 0.4), radius)
	_fx_parent().add_child(r)
	var b := FxBurst.new()
	b.setup(pos, Color(1, 0.45, 0.1), 40, radius / 60.0)
	_fx_parent().add_child(b)
	var s := FxBurst.new()
	s.setup(pos, Color(0.35, 0.3, 0.35, 0.8), 16, radius / 90.0, true)
	_fx_parent().add_child(s)
	shake(0.8)
	hitstop(0.08)

## Kleiner Ring, z.B. beim Hicksen oder Wasser trinken
func ring(pos, color: Color, radius: float = 40.0) -> void:
	if pos is Vector3:
		_fx_parent().add_child(FxBurst3D.ring(pos, color, radius if radius < 30.0 else radius / 40.0, 0.25))
		return
	var r := FxRing.new()
	r.setup(pos, color, radius)
	r.life = 0.25
	_fx_parent().add_child(r)

## Comic-Wort ("HICKS!", "HATSCHI!", "BURP") das hochploppt
func pop_text(pos, text: String, color: Color = Color.WHITE) -> void:
	if pos is Vector3:
		_fx_parent().add_child(FxBurst3D.pop_text(pos, text, color))
		return
	var t := FxPopText.new()
	t.setup(pos, text, color)
	_fx_parent().add_child(t)

# ---------------- Draw-Helfer ----------------
# Alle Helfer zeichnen um (0,0) des uebergebenen CanvasItems.
# Aufruf aus _draw(): Fx.draw_player(self, pid, aim, heat, squash)

## Guard gegen "Invalid polygon data, triangulation failed": nur zeichnen, wenn >= 3 endliche Punkte
## und Flaeche > 0.25 px^2 (Radius 0 / Alpha-Einblendung mit Groesse 0 / NaN / kollinear -> skip).
static func _poly(ci: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
	if pts.size() < 3 or c.a <= 0.0:
		return
	var area := 0.0
	var n := pts.size()
	for i in n:
		var a := pts[i]
		if not (is_finite(a.x) and is_finite(a.y)):
			return
		var b := pts[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	if absf(area) < 0.5:
		return
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	ci.draw_colored_polygon(pts, c)

func _outline_circle(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void:
	ci.draw_circle(p, r + 3.0, COL_OUTLINE)
	ci.draw_circle(p, r, c)

## Spielerfigur: runder Kerl mit Knarre. heat 0..1, squash 0..1 (direkt nach Hicks = 1)
func draw_player(ci: CanvasItem, pid: int, aim: Vector2, heat: float = 0.0, squash: float = 0.0, alive: bool = true) -> void:
	if heat > 1.0:
		heat /= 100.0  # 0..100 erlaubt
	var base := player_color(pid)
	var hot := base.lerp(Color(1.0, 0.15, 0.05), clampf(heat, 0.0, 1.0) * 0.8)
	if heat > 0.8:
		hot = hot.lerp(Color.WHITE, (sin(_time * 30.0) * 0.5 + 0.5) * (heat - 0.8) * 2.5)
	if not alive:
		hot = Color(0.3, 0.3, 0.3, 0.6)
	var a := aim.normalized() if aim.length() > 0.1 else Vector2.RIGHT
	var sq := 1.0 + squash * 0.35
	var wob := sin(_time * 8.0 + pid) * 0.04
	# Schatten
	ci.draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.35))
	ci.draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35))
	# Koerper (gequetscht beim Hicks)
	ci.draw_set_transform(Vector2(0, -squash * 4.0), 0.0, Vector2(sq + wob, 1.0 / sq - wob))
	_outline_circle(ci, Vector2.ZERO, 16.0, hot)
	ci.draw_circle(Vector2(-5, -6), 5.0, hot.lightened(0.35))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Augen schauen in Zielrichtung
	var eye_off := a * 4.0
	for side: float in [-1.0, 1.0]:
		var ep := Vector2(side * 6.0, -4.0) + eye_off
		ci.draw_circle(ep, 4.5, Color.WHITE)
		var pupil := 2.2 if squash < 0.5 else 1.0
		ci.draw_circle(ep + a * 1.8, pupil, COL_OUTLINE)
	# Mund: offen beim Hicks
	if squash > 0.3:
		ci.draw_circle(Vector2(0, 7) + a * 2.0, 3.0 + squash * 2.0, COL_OUTLINE)
	else:
		ci.draw_arc(Vector2(0, 5), 5.0, 0.3, PI - 0.3, 8, COL_OUTLINE, 2.0)
	# Knarre
	var gun_root := a * 14.0
	var gun_tip := a * (28.0 - squash * 6.0)
	ci.draw_line(gun_root, gun_tip, COL_OUTLINE, 9.0)
	ci.draw_line(gun_root, gun_tip, Color(0.55, 0.55, 0.65), 5.0)
	ci.draw_circle(gun_tip, 4.0, COL_OUTLINE)
	# Hitze-Dampf
	if heat > 0.5 and alive:
		for i in 3:
			var ph := fmod(_time * 1.5 + i * 0.33, 1.0)
			ci.draw_circle(Vector2(sin(_time * 3.0 + i * 2.0) * 8.0, -22.0 - ph * 18.0),
					3.0 + ph * 4.0, Color(1, 1, 1, (1.0 - ph) * 0.4 * heat))

## Hustenbaer. cough 0..1 (Aufblasen vor dem Spucken)
func draw_bear(ci: CanvasItem, cough: float = 0.0, facing: Vector2 = Vector2.RIGHT) -> void:
	var c := Color(0.55, 0.35, 0.2)
	var puff := 1.0 + cough * 0.25
	var f := facing.normalized() if facing.length() > 0.1 else Vector2.RIGHT
	ci.draw_set_transform(Vector2(0, 18), 0.0, Vector2(1.0, 0.35))
	ci.draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.35))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(puff, puff))
	_outline_circle(ci, Vector2(-14, -16), 7.0, c)
	_outline_circle(ci, Vector2(14, -16), 7.0, c)
	_outline_circle(ci, Vector2.ZERO, 22.0, c)
	ci.draw_circle(Vector2(-14, -16), 3.5, c.darkened(0.3))
	ci.draw_circle(Vector2(14, -16), 3.5, c.darkened(0.3))
	# kraenkliche gruene Wangen
	ci.draw_circle(Vector2(-11, 4), 4.0, Color(0.6, 0.8, 0.3, 0.6))
	ci.draw_circle(Vector2(11, 4), 4.0, Color(0.6, 0.8, 0.3, 0.6))
	# Augen (muede)
	for side: float in [-1.0, 1.0]:
		var ep := Vector2(side * 8.0, -5.0) + f * 3.0
		ci.draw_circle(ep, 3.0, COL_OUTLINE)
		ci.draw_line(ep + Vector2(-4, -3), ep + Vector2(4, -2), COL_OUTLINE, 2.0)
	# Schnauze
	ci.draw_circle(Vector2(0, 6) + f * 4.0, 8.0, Color(0.85, 0.7, 0.5))
	ci.draw_circle(Vector2(0, 3) + f * 5.0, 3.0, COL_OUTLINE)
	if cough > 0.2:
		ci.draw_circle(Vector2(0, 10) + f * 6.0, 2.0 + cough * 4.0, COL_OUTLINE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Hustenwolke (Projektil/Flaeche), life 0..1
func draw_cough_cloud(ci: CanvasItem, radius: float = 18.0, life: float = 1.0) -> void:
	var a := clampf(life, 0.0, 1.0)
	for i in 5:
		var ang := i * TAU / 5.0 + _time * 0.8
		var p := Vector2(cos(ang), sin(ang)) * radius * 0.45
		var col := COL_COUGH
		col.a *= a
		ci.draw_circle(p, radius * 0.6, col)
	var core := COL_COUGH.darkened(0.2)
	core.a *= a
	ci.draw_circle(Vector2.ZERO, radius * 0.5, core)

## Niesgespenst. charge 0..1 (blinzeln -> Hatschi), dashing = rammt gerade
func draw_ghost(ci: CanvasItem, charge: float = 0.0, dashing: bool = false, facing: Vector2 = Vector2.RIGHT) -> void:
	var c := Color(0.92, 0.95, 1.0, 0.92)
	var f := facing.normalized() if facing.length() > 0.1 else Vector2.RIGHT
	var bob := sin(_time * 4.0) * 3.0
	var stretch := Vector2(1.4, 0.75) if dashing else Vector2(1.0 - charge * 0.15, 1.0 + charge * 0.2)
	var rot := f.angle() if dashing else 0.0
	ci.draw_set_transform(Vector2(0, 20), 0.0, Vector2(1.0, 0.3))
	ci.draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.25))
	ci.draw_set_transform(Vector2(0, bob), rot, stretch)
	var pts := PackedVector2Array()
	for i in 13:
		var ang := PI + i * PI / 12.0
		pts.append(Vector2(cos(ang), sin(ang)) * 18.0)
	for i in 7:
		var x := 18.0 - i * 6.0
		var y := 16.0 + (4.0 if i % 2 == 0 else -2.0) + sin(_time * 10.0 + i) * 2.0
		pts.append(Vector2(x, y))
	var outline := pts.duplicate()
	outline.append(pts[0])
	_poly(ci, pts, c)
	ci.draw_polyline(outline, COL_OUTLINE, 3.0)
	# Augen: blinzeln immer schneller je naeher am Niesen
	var blink := charge > 0.3 and sin(_time * (8.0 + charge * 30.0)) > 0.3
	for side: float in [-1.0, 1.0]:
		var ep := Vector2(side * 6.0, -3.0)
		if blink or charge > 0.95:
			ci.draw_line(ep + Vector2(-4, 0), ep + Vector2(4, 0), COL_OUTLINE, 2.5)
		else:
			ci.draw_circle(ep, 3.5, COL_OUTLINE)
	# rote Nase, schwillt an
	ci.draw_circle(Vector2(0, 4), 3.0 + charge * 4.0, Color(1.0, 0.35, 0.4))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Chili-Pickup
func draw_chili(ci: CanvasItem) -> void:
	var bob := sin(_time * 4.0) * 3.0
	ci.draw_set_transform(Vector2(0, 12), 0.0, Vector2(1.0, 0.3))
	ci.draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(Vector2(0, bob), sin(_time * 2.0) * 0.3, Vector2.ONE)
	var pts := PackedVector2Array([Vector2(-4, -10), Vector2(6, -8), Vector2(9, 0), Vector2(4, 10), Vector2(-2, 14), Vector2(-3, 6), Vector2(-7, -2)])
	var ol := pts.duplicate()
	ol.append(pts[0])
	_poly(ci, pts, COL_CHILI)
	ci.draw_polyline(ol, COL_OUTLINE, 2.5)
	ci.draw_line(Vector2(0, -10), Vector2(3, -16), Color(0.3, 0.8, 0.2), 3.0)
	ci.draw_circle(Vector2(-2, -4), 2.0, Color(1, 0.7, 0.6))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Wasser-Pickup (Glas)
func draw_water(ci: CanvasItem) -> void:
	var bob := sin(_time * 4.0 + 1.0) * 3.0
	ci.draw_set_transform(Vector2(0, 12), 0.0, Vector2(1.0, 0.3))
	ci.draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(Vector2(0, bob), 0.0, Vector2.ONE)
	var glass := PackedVector2Array([Vector2(-8, -12), Vector2(8, -12), Vector2(6, 12), Vector2(-6, 12)])
	var water := PackedVector2Array([Vector2(-7, -3 + sin(_time * 5.0)), Vector2(7, -3 - sin(_time * 5.0)), Vector2(6, 11), Vector2(-6, 11)])
	_poly(ci, glass, Color(0.8, 0.9, 1.0, 0.35))
	_poly(ci, water, COL_WATER)
	var ol := glass.duplicate()
	ol.append(glass[0])
	ci.draw_polyline(ol, COL_OUTLINE, 2.5)
	ci.draw_circle(Vector2(-3, 3), 1.5, Color(1, 1, 1, 0.8))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Spieler-Projektil (Hicks-Kugel)
func draw_bullet(ci: CanvasItem, pid: int = 0, dir: Vector2 = Vector2.RIGHT) -> void:
	var c := player_color(pid)
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	ci.draw_line(-d * 12.0, Vector2.ZERO, Color(c, 0.4), 6.0)
	ci.draw_circle(Vector2.ZERO, 6.0, COL_OUTLINE)
	ci.draw_circle(Vector2.ZERO, 4.0, c.lightened(0.4))

## Arena-Boden + Wand. rect in lokalen Koordinaten
func draw_arena(ci: CanvasItem, rect: Rect2, tile: float = 64.0) -> void:
	ci.draw_rect(rect.grow(400.0), COL_BG)
	var nx := int(ceil(rect.size.x / tile))
	var ny := int(ceil(rect.size.y / tile))
	for y in ny:
		for x in nx:
			var r := Rect2(rect.position + Vector2(x, y) * tile, Vector2(tile, tile)).intersection(rect)
			ci.draw_rect(r, COL_FLOOR_A if (x + y) % 2 == 0 else COL_FLOOR_B)
	# Kruemel/Flecken fuer Charakter (deterministisch)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in 40:
		var p := rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
		ci.draw_circle(p, rng.randf_range(2.0, 6.0), Color(0.3, 0.2, 0.32, 0.6))
	# Wand
	ci.draw_rect(rect.grow(10.0), COL_OUTLINE, false, 14.0)
	ci.draw_rect(rect.grow(6.0), COL_WALL, false, 6.0)

# ---------------- 3D ----------------

var _flash_mat: StandardMaterial3D

func _flash3d(n, mat: Material = null, dur: float = 0.08) -> void:
	if not is_instance_valid(n) or not (n is Node3D):
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.albedo_color = Color(1, 1, 1, 0.85)
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Perf: Mesh-Liste pro Modell cachen (Treffer passieren sehr oft)
	var meshes: Array = n.get_meta("fx_meshes") if n.has_meta("fx_meshes") else []
	var stale := meshes.is_empty()
	if not stale:
		for m in meshes:
			if not is_instance_valid(m):
				stale = true
				break
	if stale:
		meshes = n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D:
			meshes.append(n)
		n.set_meta("fx_meshes", meshes)
	if n.get_meta("fx_flashing", false):
		return
	n.set_meta("fx_flashing", true)
	var nid: int = n.get_instance_id()
	var fm: Material = mat if mat != null else _flash_mat
	for m in meshes:
		if is_instance_valid(m):
			m.material_overlay = fm
	get_tree().create_timer(dur, true, false, true).timeout.connect(_flash3d_end.bind(nid, meshes))

func _flash3d_end(nid: int, meshes: Array) -> void:
	var nn = instance_from_id(nid)
	if nn != null and is_instance_valid(nn):
		nn.set_meta("fx_flashing", false)
	for m in meshes:
		if is_instance_valid(m):
			m.material_overlay = m.get_meta("fx_ov") if m.has_meta("fx_ov") else null   # Boss-Wut bleibt (get_meta(k, null) meckert)

## Modelle (3D). Alle stehen auf y=0 und schauen nach -Z.
## Outline-Standard: FxModels.OL_CHAR/OL_PICK/OL_PROP/OL_BOSS, Tinte FxModels.INK (Eis: INK_ICE)
func build_player(pid: int) -> Node3D: return FxModels.outline(FxModels.friend(pid, player_color(pid)), FxModels.OL_CHAR)
## Perf: haeufige Gegner-Modelle einmal bauen (Mesh-Merge + Outline kostet 5-11 ms) und dann nur klonen.
## Klone teilen Meshes/Materialien -> wer Materialien aendert (Elite/Rage), ruft vorher _unique_mats().
var _tpl := {}
## make: Name einer _mk_*-Methode (keine Lambdas)
func _cached(key: String, make: StringName) -> Node3D:
	var t = _tpl.get(key)
	if t == null or not is_instance_valid(t):
		t = call(make)
		_tpl[key] = t
	return (t as Node3D).duplicate() as Node3D

## Materialien (und ArrayMesh-Surfaces) eines geklonten Modells instanzeigen machen
## Templates vorab bauen (Spielstart), damit der erste Spawn jedes Typs nicht ruckelt
## Zusaetzlich alle uebrigen Gegner-/Boss-Modelle einmal bauen: das erste Erzeugen eines Materialtyps kompiliert
## dessen Shader (gemessen bis ~100 ms beim ersten Minz-Geist) -> passiert jetzt beim Laden statt mitten im Kampf.
const PREWARM_CACHED := ["build_bear", "build_ghost", "build_llama", "build_mole", "build_hedgehog", "build_frog", "build_grabscher",
	"build_mint_ghost", "build_zapfen_moewe", "build_knoedel", "build_popcorn_tuete"]
const PREWARM_SHADERS := ["build_diaphragm", "build_wasabi_whale", "build_eiskoenig", "build_suppenkasper", "build_grillmeister",
	"build_pretzel", "build_laternen_geist", "build_zausel", "build_rutsch_kugel", "build_kugel_kumpel", "build_scoop_buddy",
	"build_softeis_kanone", "build_softeis_blob", "build_irrlicht", "build_popcorn_korn", "build_eiszapfen", "build_spit_glob",
	"build_soup_blob", "build_doener", "build_chili", "build_water", "build_gurke"]
func prewarm() -> void:
	for b in PREWARM_CACHED + PREWARM_SHADERS:
		if not has_method(b): continue
		var m = call(b)
		if m is Node: (m as Node).free()

func _exit_tree() -> void:
	for t in _tpl.values():
		if is_instance_valid(t): t.free()
	_tpl.clear()

static func _unique_mats(root: Node3D) -> void:
	var memo := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_override:
			var k := mi.material_override.get_instance_id()
			if not memo.has(k): memo[k] = mi.material_override.duplicate()
			mi.material_override = memo[k]
		elif mi.mesh is ArrayMesh:
			var am := (mi.mesh as ArrayMesh).duplicate() as ArrayMesh
			for si in am.get_surface_count():
				var sm := am.surface_get_material(si)
				if sm: am.surface_set_material(si, sm.duplicate())
			if not FxModels._HL: mi.mesh = am

func build_bear() -> Node3D: return _cached("bear", &"_mk_bear")   # Kotz-Zombie
func _mk_bear() -> Node3D: return FxModels.outline(FxModels.zombie(1), FxModels.OL_CHAR)
func build_ghost() -> Node3D: return _cached("ghost", &"_mk_ghost")   # Poltergeist (transparent, ohne Outline)
func _mk_ghost() -> Node3D: return FxModels.spook2()   # v2: Lathe-Laken + Geister-Shader
func build_diaphragm(radius: float = 3.0) -> Node3D: return FxModels.outline(FxModels.doener_boss(radius), FxModels.OL_BOSS)   # Boss: Der untote Doenermann
## Perf: 7 Puffs -> 1 Mesh (bewegen sich nur gemeinsam), Vorlage pro Radius geklont (3 Wolken je Kotzer)
func build_cough_cloud(radius: float = 0.6) -> Node3D:
	var key := "cough_%.2f" % radius
	var t = _tpl.get(key)
	if t == null or not is_instance_valid(t):
		t = FxModels.cough_cloud(radius)
		FxModels.merge_static(t)
		_tpl[key] = t
	return (t as Node3D).duplicate() as Node3D
func build_pretzel() -> Node3D: return FxModels.outline(FxModels.pretzel(), FxModels.OL_CHAR)
func build_grillmeister() -> Node3D:
	var m := FxModels.outline(FxModels.grillmeister(), FxModels.OL_CHAR)
	var face := m.get_node_or_null("Body/Head/Face") as MeshInstance3D
	if face: face.material_override = (face.material_override as Material).duplicate() if face.material_override else null
	return m
## Suppenkasper (Kueche W4/W19): state 0 idle, 1 wurf, 2 dampf; rage 0..1
func build_suppenkasper() -> Node3D:
	var m := FxModels.suppenkasper()
	var sp := m.get_node_or_null("Body/Slime") as MeshInstance3D
	if sp and sp.material_override: sp.material_override = sp.material_override.duplicate()
	return FxModels.outline(m, FxModels.OL_CHAR)
func build_soup_blob() -> Node3D: return FxModels.outline(FxModels.soup_blob(), FxModels.OL_PICK)
func build_steam_zone(r: float = 1.8) -> Node3D: return _self_anim(FxModels.steam_zone(r), 0.0)
## Zuckerwatte-Zausel (Nachtmarkt W8/W23): tier 2 boss, 1 flocke; state 0/1/2, rage
## Laternen-Geist (Gegner 40ed6fc): Material-Duplikate pro Instanz (Glow/Lamp leuchten einzeln)
func build_laternen_geist() -> Node3D:
	var m := FxModels.outline(FxModels.laternen_geist(), FxModels.OL_CHAR)
	for nm in ["Body/Glow", "Body/Lamp"]:
		var mi := m.get_node_or_null(nm) as MeshInstance3D
		if mi and mi.material_override:
			mi.material_override = mi.material_override.duplicate()
	return m
func animate_laternen_geist(model: Node3D, state: int = 0, glow: float = 0.0) -> void:
	FxModels.animate_laternen_geist(model, state, glow, _time)
func build_irrlicht() -> Node3D: return _self_anim(FxModels.irrlicht(), 8.0)
## Blink: Funkenwolke am Start, Leuchtspur, Ring am Ziel
func blink(from: Vector3, to: Vector3, col: Color = Color(1, 0.7, 0.25)) -> void:
	var par := _fx_parent()
	par.add_child(FxBurst3D.make(from + Vector3.UP * 1.6, col, 10, 0.6, true))
	par.add_child(FxBurst3D.ring(to + Vector3.UP * 0.1, Color(col, 0.8), 1.6, 0.25))
	par.add_child(FxBurst3D.make(to + Vector3.UP * 1.6, col.lightened(0.4), 6, 0.4, false))
	if FxModels._HL:
		return
	var d := to - from
	var ln := d.length()
	if ln < 0.1:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.12, 0.12, 1.0)
	if not FxModels._HL: mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.lightened(0.3), 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mi)
	var mid := (from + to) * 0.5 + Vector3.UP * 1.6
	mi.look_at_from_position(mid, mid + d, Vector3.UP)
	mi.scale = Vector3(1, 1, ln)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.25)
	tw.tween_property(mi, "scale", Vector3(0.1, 0.1, ln), 0.25)
	tw.chain().tween_callback(mi.queue_free)

func build_popcorn_tuete() -> Node3D: return _cached("popcorn_tuete", &"_mk_popcorn_tuete")
func _mk_popcorn_tuete() -> Node3D: return FxModels.outline(FxModels.popcorn_tuete(), FxModels.OL_CHAR)
func animate_popcorn_tuete(model: Node3D, state: int = 0, fill: float = 1.0) -> void:
	FxModels.animate_popcorn_tuete(model, state, fill, _time)
func build_popcorn_korn() -> Node3D: return _self_anim(FxModels.outline(FxModels.popcorn_korn(), FxModels.OL_PICK), 9.0)
func build_rutsch_kugel() -> Node3D: return FxModels.outline(FxModels.rutsch_kugel(), 0.045, FxModels.INK_ICE)
func animate_rutsch_kugel(model: Node3D, state: int = 0, spin: float = 0.0) -> void:
	FxModels.animate_rutsch_kugel(model, state, spin, _time)
	if state != 2 or FxModels._HL or not model.is_inside_tree(): return
	var p := model.global_position
	var lp = model.get_meta("fx_lp") if model.has_meta("fx_lp") else null
	if lp == null or not (lp is Vector3): model.set_meta("fx_lp", p); return
	var d: Vector3 = p - (lp as Vector3); d.y = 0
	if d.length() < 0.7: return
	model.set_meta("fx_lp", p)
	if d.length() > 4.0: return
	_ice_trail((lp as Vector3) + d * 0.5, d)

## Zapfen-Moewe (Eisdiele): animate state 0 fliegen | 1 tell, flap 0..1; Eiszapfen (Spitze unten); Einschlag mit Frost-Ring r
func build_zapfen_moewe() -> Node3D: return _cached("zapfen_moewe", &"_mk_zapfen_moewe")
func _mk_zapfen_moewe() -> Node3D: return FxModels.outline(FxModels.zapfen_moewe(), FxModels.OL_CHAR, FxModels.INK_ICE)
func animate_zapfen_moewe(model: Node3D, state: int = 0, flap: float = 0.5) -> void:
	FxModels.animate_zapfen_moewe(model, state, flap, _time)
func build_eiszapfen() -> Node3D: return FxModels.outline(FxModels.eiszapfen(), FxModels.OL_PICK, FxModels.INK_ICE)
func zapfen_impact(pos: Vector3, r: float = 1.2) -> void:
	var par := _fx_parent()
	var gp := pos + Vector3.UP * 0.05
	par.add_child(FxBurst3D.ring(gp, Color(0.7, 0.92, 1.0, 0.95), r, 0.35))
	par.add_child(FxBurst3D.ring(gp, Color(1, 1, 1, 0.7), r * 0.55, 0.22))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.35, Color(0.75, 0.93, 1.0), 16, maxf(r * 0.7, 0.6), false))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.2, Color(0.95, 0.98, 1.0, 0.7), 6, maxf(r * 0.4, 0.4), true))
	par.add_child(FxBurst3D.flash_light(pos + Vector3.UP * 0.6, Color(0.6, 0.85, 1.0), 3.0 + r))
	shake(0.12)

var _trail: Array = []
var _trail_i := 0
var _trail_mat: StandardMaterial3D
func _ice_trail(pos: Vector3, d: Vector3) -> void:
	var mi: MeshInstance3D
	if _trail.size() < 40:
		if _trail_mat == null:
			_trail_mat = StandardMaterial3D.new()
			_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_trail_mat.vertex_color_use_as_albedo = true
		mi = MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1, 0.01, 1)
		if not FxModels._HL: mi.mesh = bm
		mi.material_override = _trail_mat.duplicate()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_parent().add_child(mi)
		_trail.append(mi)
	else:
		var v = _trail[_trail_i % 40]
		_trail_i += 1
		if not is_instance_valid(v):
			_trail.clear(); _trail_i = 0
			return
		mi = v
	var m := mi.material_override as StandardMaterial3D
	m.albedo_color = Color(1, 1, 1, 0.85)
	mi.scale = Vector3(0.9, 1, d.length() + 0.15)
	lay_on_surface(mi, pos, 0.02, atan2(d.x, d.z))
	mi.visible = true
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color", Color(0.92, 0.98, 1.0, 0.7), 0.25)
	tw.tween_interval(2.2)
	tw.tween_property(m, "albedo_color:a", 0.0, 1.2)
	tw.parallel().tween_property(mi, "scale:x", 0.4, 1.2)
func build_zausel(tier: int = 2) -> Node3D: return FxModels.outline(FxModels.zausel(tier), FxModels.OL_CHAR)
func build_sticky_cloud(r: float = 2.4) -> Node3D: return _self_anim(FxModels.sticky_cloud(r), 0.35)
## Zonen drehen/atmen selbst ("Spin"-Kind), Tween stirbt mit dem Node
func _self_anim(root: Node3D, spin: float) -> Node3D:
	if FxModels._HL: return root
	root.set_meta("spin", spin)
	root.ready.connect(_start_self_anim.bind(root), CONNECT_ONE_SHOT)
	return root
func _start_self_anim(root: Node3D) -> void:
	if not is_instance_valid(root): return
	var spin: float = root.get_meta("spin", 0.0)
	var sp := root.get_node_or_null("Spin") as Node3D
	if sp and spin > 0.0:
		var tw := root.create_tween().set_loops()
		tw.tween_property(sp, "rotation:y", TAU, TAU / spin).from(0.0)
		return
	var rim := root.get_node_or_null("Rim") as Node3D
	if rim:
		var tw2 := root.create_tween().set_loops()
		tw2.tween_property(rim, "scale", Vector3(1.05, 1, 1.05), 0.4)
		tw2.tween_property(rim, "scale", Vector3.ONE, 0.4)
## Perk gewaehlt: Saeule + Ring + Funken in Perk-Farbe
const PERK_COL := {"hicks": Color(1, 0.85, 0.2), "chili": Color(1, 0.3, 0.15), "revive": Color(0.35, 1, 0.5), "range": Color(0.72, 0.5, 1), "water": Color(0.3, 0.68, 1), "hp": Color(1, 0.38, 0.5)}
## Perk-Icon (2D, fuer Build-Karten): Fx.draw_perk_icon(ci, "hicks"|"chili"|"revive", mitte, groesse px, stufe, alpha)
func draw_perk_icon(ci: CanvasItem, id: String, c: Vector2, size: float = 64.0, level: int = 0, a: float = 1.0) -> void:
	if not (size > 1.0) or not is_finite(c.x) or not is_finite(c.y) or a <= 0.0:
		return
	var r := size * 0.5
	var col: Color = PERK_COL.get(id, Color.WHITE)
	var t := _time
	if level > 0:
		for i in 3:
			ci.draw_circle(c, r * (1.0 + 0.12 * (i + 1) + 0.04 * sin(t * 4.0 + i)), Color(col, a * 0.12 * level / (i + 1.0)))
	ci.draw_circle(c, r + 3.0, Color(COL_OUTLINE, a))
	ci.draw_circle(c, r, Color(col.darkened(0.55), a))
	ci.draw_circle(c, r * 0.86, Color(col.darkened(0.35), a))
	var ol := Color(COL_OUTLINE, a)
	match id:
		"hicks":
			var fc := c + Vector2(-r * 0.12, r * 0.12)
			ci.draw_circle(fc, r * 0.5, ol)
			ci.draw_circle(fc, r * 0.44, Color(1, 0.85, 0.2, a))
			ci.draw_circle(fc + Vector2(-r * 0.15, -r * 0.1), r * 0.06, ol)
			ci.draw_circle(fc + Vector2(r * 0.15, -r * 0.1), r * 0.06, ol)
			ci.draw_circle(fc + Vector2(0, r * 0.18), r * 0.12, Color(0.4, 0.05, 0.1, a))
			for i in 3:
				var bp := c + Vector2(r * (0.35 + 0.12 * i), -r * (0.25 + 0.2 * i)) + Vector2(0, -fmod(t * 0.4 + i * 0.33, 1.0) * r * 0.1)
				ci.draw_circle(bp, r * (0.13 - 0.03 * i) + 2.0, ol)
				ci.draw_circle(bp, r * (0.13 - 0.03 * i), Color(0.85, 0.95, 1.0, a))
		"chili":
			var pts := PackedVector2Array()
			var n := 14
			for i in n + 1:
				var u := float(i) / n
				var p := c + Vector2(lerpf(-0.45, 0.4, u) * r, (sin(u * PI * 0.9) * 0.45 - 0.15) * r)
				pts.append(p + Vector2(0, -r * (0.26 * (1.0 - u * 0.85))))
			for i in range(n, -1, -1):
				var u := float(i) / n
				var p := c + Vector2(lerpf(-0.45, 0.4, u) * r, (sin(u * PI * 0.9) * 0.45 - 0.15) * r)
				pts.append(p + Vector2(0, r * (0.26 * (1.0 - u * 0.85))))
			_poly(ci, pts, Color(1, 0.2, 0.12, a))
			ci.draw_polyline(pts, ol, 3.0, true)
			ci.draw_line(c + Vector2(-r * 0.45, -r * 0.15), c + Vector2(-r * 0.62, -r * 0.42), Color(0.3, 0.75, 0.25, a), r * 0.12)
			ci.draw_line(c + Vector2(-r * 0.2, -r * 0.3), c + Vector2(r * 0.05, -r * 0.25), Color(1, 0.7, 0.6, a * 0.8), r * 0.06)
			for i in 3:
				var fp := c + Vector2(r * (0.3 + 0.1 * i), r * (0.35 - 0.05 * i)) + Vector2(sin(t * 9.0 + i) * 2.0, 0)
				ci.draw_circle(fp, r * 0.06, Color(1, 0.7, 0.1, a * (0.5 + 0.5 * sin(t * 7.0 + i))))
		"revive":
			var s := r * 0.42 * (1.0 + 0.06 * sin(t * 6.0))
			var hc := c + Vector2(0, r * 0.05)
			var hp := PackedVector2Array()
			for i in 24:
				var u := float(i) / 24.0 * TAU
				hp.append(hc + Vector2(16.0 * pow(sin(u), 3), -(13.0 * cos(u) - 5.0 * cos(2 * u) - 2.0 * cos(3 * u) - cos(4 * u))) * s / 16.0)
			_poly(ci, hp, Color(0.35, 1, 0.5, a))
			hp.append(hp[0])
			ci.draw_polyline(hp, ol, 3.0, true)
			ci.draw_rect(Rect2(hc + Vector2(-s * 0.12, -s * 0.45), Vector2(s * 0.24, s * 0.8)), Color(1, 1, 1, a))
			ci.draw_rect(Rect2(hc + Vector2(-s * 0.4, -s * 0.17), Vector2(s * 0.8, s * 0.24)), Color(1, 1, 1, a))
		"range":
			var bolt := PackedVector2Array()
			for i in 7:
				var u := float(i) / 6.0
				bolt.append(c + Vector2(lerpf(-0.42, 0.42, u) * r, (0.16 if i % 2 == 0 else -0.16) * r * (1.0 if i % 4 < 2 else -1.0)))
			ci.draw_polyline(bolt, ol, r * 0.2, true)
			ci.draw_polyline(bolt, Color(0.95, 0.9, 1, a), r * 0.1, true)
			var ext := 0.06 * sin(t * 5.0)
			for sd: float in [-1.0, 1.0]:
				var tip := c + Vector2(sd * r * (0.68 + ext), 0)
				var tri := PackedVector2Array([tip, tip + Vector2(-sd * r * 0.2, -r * 0.16), tip + Vector2(-sd * r * 0.2, r * 0.16)])
				_poly(ci, tri, Color(0.72, 0.5, 1, a).lightened(0.3))
				tri.append(tri[0])
				ci.draw_polyline(tri, ol, 2.0, true)
		"water":
			var dc := c + Vector2(0, r * 0.08)
			var dp := PackedVector2Array()
			for i in 20:
				var u := float(i) / 19.0 * TAU
				var rr := r * 0.36
				var q := Vector2(sin(u) * rr * (1.0 - 0.75 * pow(max(0.0, cos(u)), 3)), -cos(u) * rr * 1.3)
				dp.append(dc + q + Vector2(0, -r * 0.0))
			_poly(ci, dp, Color(0.35, 0.72, 1, a))
			dp.append(dp[0])
			ci.draw_polyline(dp, ol, 3.0, true)
			ci.draw_circle(dc + Vector2(-r * 0.12, r * 0.05), r * 0.08, Color(1, 1, 1, a * 0.85))
			var w := fmod(t * 0.8, 1.0)
			ci.draw_arc(c + Vector2(0, r * 0.55), r * (0.2 + 0.4 * w), PI * 0.1, PI * 0.9, 12, Color(0.8, 0.95, 1, a * (1.0 - w)), 2.5)
			for i in 3:
				var sp := c + Vector2(r * (0.42 + 0.06 * i), -r * (0.35 - 0.25 * i)) + Vector2(0, sin(t * 3.0 + i) * 2.0)
				ci.draw_line(sp + Vector2(-r * 0.07, 0), sp + Vector2(r * 0.07, 0), Color(0.85, 0.95, 1, a), 2.0)
				ci.draw_line(sp + Vector2(0, -r * 0.07), sp + Vector2(0, r * 0.07), Color(0.85, 0.95, 1, a), 2.0)
		"hp":
			var bw := r * 1.1
			var bh := r * 0.3
			var bp0 := c + Vector2(-bw * 0.5, r * 0.12)
			ci.draw_rect(Rect2(bp0 - Vector2(3, 3), Vector2(bw + 6, bh + 6)), ol)
			ci.draw_rect(Rect2(bp0, Vector2(bw, bh)), Color(0.25, 0.05, 0.1, a))
			var fillu := 0.65 + 0.35 * (0.5 + 0.5 * sin(t * 2.5))
			ci.draw_rect(Rect2(bp0, Vector2(bw * fillu, bh)), Color(1, 0.3, 0.42, a))
			ci.draw_rect(Rect2(bp0, Vector2(bw * fillu, bh * 0.35)), Color(1, 0.7, 0.75, a * 0.7))
			var pc := c + Vector2(0, -r * 0.3)
			ci.draw_rect(Rect2(pc + Vector2(-r * 0.1 - 2, -r * 0.3 - 2), Vector2(r * 0.2 + 4, r * 0.6 + 4)), ol)
			ci.draw_rect(Rect2(pc + Vector2(-r * 0.3 - 2, -r * 0.1 - 2), Vector2(r * 0.6 + 4, r * 0.2 + 4)), ol)
			ci.draw_rect(Rect2(pc + Vector2(-r * 0.1, -r * 0.3), Vector2(r * 0.2, r * 0.6)), Color(1, 1, 1, a))
			ci.draw_rect(Rect2(pc + Vector2(-r * 0.3, -r * 0.1), Vector2(r * 0.6, r * 0.2)), Color(1, 1, 1, a))
	for i in level:
		var pp := c + Vector2((i - (level - 1) * 0.5) * r * 0.32, r * 0.98)
		ci.draw_circle(pp, r * 0.1 + 2.0, ol)
		ci.draw_circle(pp, r * 0.1, Color(col.lightened(0.3), a))

## Stufen-Glow am Spieler: Bodenring in Farbe des staerksten Perks, Groesse/Leuchten nach Summe der Stufen
var _perk_glow := {}

## Eiskoenig-Miniboss (Eisdiele W14): state 0 idle, 1 tell, 2 wurf/zauber; rage 0..1 schmilzt
func build_eiskoenig() -> Node3D:
	var m := FxModels.eiskoenig()
	var g := m.get_node_or_null("Body/ArmR/Glob") as MeshInstance3D
	if g and g.material_override: g.material_override = g.material_override.duplicate()
	return FxModels.outline(m, FxModels.OL_CHAR, FxModels.INK_ICE)
## Frost-Bodenkreis: build_freeze_circle(r), animate_freeze_circle(m, charge 0..1, frozen); freeze_burst(pos, r) beim Zufrieren
func build_freeze_circle(r: float = 2.0) -> Node3D: return FxModels.freeze_circle(r)
func animate_freeze_circle(model: Node3D, charge: float = 0.0, frozen: bool = false) -> void:
	FxModels.animate_freeze_circle(model, charge, frozen, _time)
func freeze_burst(pos: Vector3, r: float = 2.0) -> void:
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(pos, Color(0.75, 0.95, 1.0), r, 0.3))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.3, Color(0.8, 0.95, 1.0), 18, r * 0.6, false))
	shake(0.25)
## Wurst-Geschoss (Gegner sausage.gd): Laengsachse y wie CapsuleMesh, Grillstreifen
func build_sausage() -> Node3D:
	var r := Node3D.new(); r.name = "Sausage"
	var m := FxModels.toon(Color(0.72, 0.33, 0.17))
	FxModels.cyl(r, "Mid", 0.14, 0.14, 0.42, Vector3.ZERO, m)
	FxModels.sphere(r, "EndA", 0.14, Vector3(0, 0.21, 0), m)
	FxModels.sphere(r, "EndB", 0.14, Vector3(0, -0.21, 0), m)
	for i in 3:
		var g := FxModels.box(r, "Mark%d" % i, Vector3(0.3, 0.03, 0.05), Vector3(0, -0.12 + i * 0.12, -0.13), FxModels.toon(Color(0.25, 0.1, 0.05)))
		g.rotation.z = 0.5
	return FxModels.outline(r, FxModels.OL_PICK)
func build_vs_fence(size: Vector2 = Vector2(32, 20)) -> Node3D: return FxModels.outline(FxModels.vs_fence(size), FxModels.OL_PROP, FxModels.INK, false, true)
func build_vs_cover(size: Vector3 = Vector3(2, 1.4, 2)) -> Node3D: return FxModels.outline(FxModels.vs_cover(size), 0.045, FxModels.INK, false, true)
func build_doener_spiess(len: float = 11.0, arms: int = 2) -> Node3D:
	return FxModels.outline(FxModels.doener_spiess(len, arms), FxModels.OL_PROP)
func animate_doener_spiess(m, k: float = 0.0, live: bool = false) -> void:
	if is_instance_valid(m) and m is Node3D:
		FxModels.animate_doener_spiess(m, k, live, _time)
func build_platform(size: Vector3, theme: String = "kueche") -> Node3D:
	return FxModels.platform(size, theme)
func build_ramp(size: Vector3, theme: String = "kueche") -> Node3D:
	return FxModels.ramp(size, theme)
func build_stairs(run: float, h: float, width: float, theme: String = "kueche") -> Node3D:
	return FxModels.stairs_look(run, h, width, theme)
func build_bridge(length: float, h: float, width: float, theme: String = "kueche") -> Node3D:
	return FxModels.bridge_look(length, h, width, 0.3, theme)
func build_jump_pad(radius: float, theme: String = "kueche") -> Node3D:
	return FxModels.jump_pad(radius, theme)

func _pad_boost_streaks(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "PadStreaks"
	holder.position = pos
	_fx_parent().add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.9, 0.4, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.25)
	mat.emission_energy_multiplier = 3.2
	mat.disable_receive_shadows = true
	var n := 10
	for i in n:
		var ang := float(i) * TAU / float(n) + 0.1
		var rad := 0.18 + 0.12 * float(i % 3)
		var st := FxModels.box(holder, "S%d" % i, Vector3(0.06, 0.9, 0.06), Vector3(sin(ang) * rad, 0.45, cos(ang) * rad), mat)
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(holder, "position:y", pos.y + 3.6, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "scale", Vector3(0.35, 1.45, 0.35), 0.42)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tw.chain().tween_callback(holder.queue_free)

func _pad_boost_updraft(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "PadUp"
	p.position = pos + Vector3(0, 0.15, 0)
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 18
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 6.0, 0)
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 13.0
	p.particle_flag_align_y = true
	var m := BoxMesh.new()
	m.size = Vector3(0.05, 0.45, 0.05)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not FxModels._HL:
		p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.55, 1.0))
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.6, 0.15, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1.0))
	cv.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = cv
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_parent().add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(p.queue_free)
## Boss-Slam auf andere Ebene: Lichtsaeule (Ursprung Boden, Hoehe h). Ab 3 Views ohne OmniLight. Genutzt von diaphragm_boss._add_beam.
static func build_boss_beam(h: float) -> Node3D:
	return FxModels.boss_beam(h, FxBurst3D.lite())

func build_boss_target(r: float = 1.8) -> Node3D:
	return FxModels.boss_target(r)
func animate_boss_target(m, k: float = 0.0) -> void:
	if is_instance_valid(m) and m is Node3D:
		FxModels.animate_boss_target(m, k, _time)
func build_knoedel() -> Node3D: return _cached("knoedel", &"_mk_knoedel")
func _mk_knoedel() -> Node3D: return FxModels.outline(FxModels.knoedel(), 0.035)
func animate_knoedel(m, st: int = 0, k: float = 0.0) -> void:
	if is_instance_valid(m) and m is Node3D:
		FxModels.animate_knoedel(m, st, k, _time)

## Oberflaechenhoehe unter xz (Plattform/Rampe/Treppe/Bruecke), sonst 0 (Boden).
static var _gm_cache = null  # untyped: may be freed

## Hot path (Blob-Schatten pro Spieler/Frame): nur game.ground_height (enthaelt Art-Treppen/Bruecken via
## _ensure_plat_reg). Gruppen-Loop nur als Fallback ohne game/Methode.
static func height_at(xz: Vector2) -> float:
	var loop = Engine.get_main_loop()
	if not (loop is SceneTree):
		return 0.0
	var tree := loop as SceneTree
	if not is_instance_valid(_gm_cache) or not (_gm_cache as Node).is_inside_tree():
		_gm_cache = tree.get_first_node_in_group("game")
	var gm = _gm_cache
	if is_instance_valid(gm) and gm.has_method("ground_height"):
		return float(gm.ground_height(xz))
	return _height_from_group(tree, xz)

## Bodenhoehe fuer Boden-FX (Ringe, Krater, Pfuetzen, Blob-Schatten): Flaeche unter pos (unter Bruecke -> Boden).
## pos.y ~0 innerhalb eines Inselblocks (Aufrufer ohne Hoehe) -> Oberseite via ground_height. Nur lesend (Core-API).
static func floor_y(pos: Vector3) -> float:
	var loop = Engine.get_main_loop()
	if not (loop is SceneTree):
		return 0.0
	if not is_instance_valid(_gm_cache) or not (_gm_cache as Node).is_inside_tree():
		_gm_cache = (loop as SceneTree).get_first_node_in_group("game")
	var gm = _gm_cache
	if is_instance_valid(gm) and gm.has_method("surface_below"):
		if pos.y <= 0.15 and gm.has_method("solid_at") and bool(gm.solid_at(pos + Vector3.UP * 0.05)):
			return float(gm.ground_height(pos))
		return float(gm.surface_below(pos, 0.35))
	return height_at(Vector2(pos.x, pos.z))

## Flaeche unter pos: Vector4(nx, ny, nz, h). Rampen/Treppen (game.platforms ramp+run) -> geneigte Normale. Nur lesend.
static func surface_at(pos: Vector3) -> Vector4:
	var h := floor_y(pos)
	var nrm := Vector3.UP
	var gm = _gm_cache
	if h > 0.02 and is_instance_valid(gm) and "platforms" in gm:
		var p := Vector2(pos.x, pos.z)
		var arr = gm.get("platforms")
		if arr is Array:
			for pl in arr:
				if not (pl is Dictionary):
					continue
				var nd = pl.get("node")
				if nd != null and not is_instance_valid(nd):
					continue
				var rr: Rect2 = pl.get("ramp", Rect2())
				var run := float(pl.get("run", 0.0))
				if not rr.has_area() or run <= 0.0 or not rr.has_point(p):
					continue
				var ax: Vector2 = pl.get("axis", Vector2.ZERO)
				var ed: Vector2 = pl.get("edge", Vector2.ZERO)
				var top := float(pl.get("top", 0.0))
				var sh := top * clampf(1.0 - absf((p - ed).dot(ax)) / run, 0.0, 1.0)
				if absf(sh - h) < 0.05:
					var gr := top / run
					nrm = Vector3(ax.x * gr, 1.0, ax.y * gr).normalized()
					break
	return Vector4(nrm.x, nrm.y, nrm.z, h)

## Flaches Decal/Schatten auf die Flaeche unter pos legen (Hoehe + Neigung), yaw um die Flaechennormale.
## Skalierung bleibt. Aufrufer: _fx_parent-Kinder (Eltern-Transform = Identitaet) oder top_level.
static func lay_on_surface(n: Node3D, pos: Vector3, lift: float, yaw: float = 0.0) -> void:
	var sf := surface_at(pos)
	var nrm := Vector3(sf.x, sf.y, sf.z)
	var tilt := nrm.y < 0.999
	var q := Quaternion(Vector3.UP, yaw)
	if tilt:
		q = Quaternion(Vector3.UP, nrm) * q
	var sc := n.scale
	var gpos := Vector3(pos.x, sf.w + lift + (0.05 if tilt else 0.0), pos.z)
	if n.is_inside_tree():
		n.global_transform = Transform3D(Basis(q) * Basis.from_scale(sc), gpos)
	else:
		n.transform = Transform3D(Basis(q) * Basis.from_scale(sc), gpos)

## Gruppen-Abfrage ueber Inputs._group (pro Frame gecacht), sonst direkt. Ergebnis nicht veraendern.
var _inputs_node: Node = null
func grp(g: String) -> Array:
	if _inputs_node == null or not is_instance_valid(_inputs_node):
		_inputs_node = get_node_or_null("/root/Inputs")
	if _inputs_node != null and _inputs_node.has_method("_group"):
		return _inputs_node.call("_group", g)
	return get_tree().get_nodes_in_group(g)

static func _height_from_group(tree: SceneTree, xz: Vector2) -> float:
	var best := 0.0
	for n in tree.get_nodes_in_group("platforms"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		best = maxf(best, _plat_height(n, xz))
	return best

static func _plat_height(n, xz: Vector2) -> float:
	if n.has_meta("fx_kind"):
		var kind := str(n.get_meta("fx_kind"))
		if kind == "span" and n.has_meta("fx_rect") and n.has_meta("fx_top"):
			var r: Rect2 = n.get_meta("fx_rect")
			if r.has_point(xz):
				return float(n.get_meta("fx_top"))
		elif kind == "stairs" and n.has_meta("fx_edge"):
			var rr: Rect2 = n.get_meta("fx_rect")
			if rr.has_point(xz):
				var edge: Vector2 = n.get_meta("fx_edge")
				var axis: Vector2 = n.get_meta("fx_axis")
				var run := float(n.get_meta("fx_run"))
				var top := float(n.get_meta("fx_top"))
				var d := absf((xz - edge).dot(axis))
				return top * clampf(1.0 - d / maxf(run, 0.001), 0.0, 1.0)
	if n.has_meta("size") and n.has_meta("top") and n is Node3D:
		var size: Vector3 = n.get_meta("size")
		var c := Vector2(n.global_position.x, n.global_position.z)
		var pr := Rect2(c - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z))
		if pr.has_point(xz):
			return float(n.get_meta("top"))
		if n.has_meta("ramp"):
			var rp = n.get_meta("ramp")
			if rp is Dictionary and rp.has("dir"):
				# ohne welt-rect hier nicht zuverlaessig; Core.ground_height deckt das ab
				pass
	return 0.0

var _blobs: Array = []

func blob_shadow(parent: Node3D) -> Node3D:
	if not is_instance_valid(parent):
		return null
	var old = parent.get_node_or_null("FxBlob")
	if is_instance_valid(old) and old is Node3D:
		return old
	# Kontaktschatten (geteiltes Quad + Material), Neigung auf Rampen/Treppen, Groesse/Alpha nach Lufthoehe
	var sh := FxModels.contact_quad("FxBlob", 0.62, Color(1, 1, 1, 0), 0.9, 0.55)
	sh.top_level = true
	parent.add_child(sh)
	lay_on_surface(sh, parent.global_position, 0.035)
	_blobs.append([parent, sh, parent.global_position])
	return sh

func _blob_tick() -> void:
	var i := 0
	while i < _blobs.size():
		var pair = _blobs[i]
		var p = pair[0]
		var sh = pair[1]
		if not is_instance_valid(p) or not is_instance_valid(sh):
			if is_instance_valid(sh):
				sh.queue_free()
			_blobs.remove_at(i)
			continue
		var gp: Vector3 = p.global_position
		var lp: Vector3 = pair[2]
		if lp.distance_squared_to(gp) > 0.0001:
			pair[2] = gp
			var sh3 := sh as Node3D
			lay_on_surface(sh3, gp, 0.035)
			FxModels.contact_air(sh3, maxf(0.0, gp.y - (sh3.global_position.y - 0.035)))
		i += 1

# [player, pos] — letzte Position vor einem fell_out-Teleport
var _fall_last: Array = []

func _fall_cache_tick() -> void:
	var live: Array = []
	for p in grp("players"):
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		live.append(p)
		_fall_cache_write(p, (p as Node3D).global_position)
	var i := 0
	while i < _fall_last.size():
		var row = _fall_last[i]
		if not is_instance_valid(row[0]) or not live.has(row[0]):
			_fall_last.remove_at(i)
			continue
		i += 1

func _fall_cache_write(p, pos: Vector3) -> void:
	for row in _fall_last:
		if row[0] == p:
			row[1] = pos
			return
	_fall_last.append([p, pos])

func _fall_cache_pos(p) -> Vector3:
	for row in _fall_last:
		if row[0] == p:
			return row[1]
	return Vector3(INF, INF, INF)
