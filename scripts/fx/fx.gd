extends Node
## Autoload "Fx": Screenshake, Partikel, Hit-Flash und Draw-Helfer.
## Alles per Code, keine Assets.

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

func _perf_tick() -> void:
	var n := 0
	for pl in _players:
		if is_instance_valid(pl) and pl is Node3D:
			n += 1
	FxBurst3D.views = maxi(1, n)
	var lite := FxBurst3D.lite() and not FxModels._HL
	var lods := get_tree().get_nodes_in_group("fx_lod")
	FxModels.set_scenery_outlines(lite)
	var offs := get_tree().get_nodes_in_group("fx_lite_off")
	if lite != _lite or offs.size() != _off_n:
		_off_n = offs.size()
		for o in offs:
			if is_instance_valid(o) and o is Node3D:
				(o as Node3D).visible = not lite
	if lite != _lite or lods.size() != _lod_n:
		_lite = lite
		_lod_n = lods.size()
		for l in lods:
			_apply_lod(l)
	_light_budget()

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

func _light_budget() -> void:
	var live: Array = []
	for l in _blights:
		if is_instance_valid(l) and l is OmniLight3D:
			live.append(l)
	_blights = live
	var cap := Gfx.omni_budget(FxBurst3D.views, _lite)
	if cap < 0:
		for l in _blights:
			if (l as Node).has_meta("fx_boff"):
				(l as Node).remove_meta("fx_boff")
				(l as OmniLight3D).visible = true
		return
	var rows: Array = []
	for l in _blights:
		var li := l as OmniLight3D
		if not li.is_inside_tree() or not (li.visible or li.has_meta("fx_boff")):
			continue
		var best := 1e9
		for pl in _players:
			if is_instance_valid(pl) and pl is Node3D:
				best = minf(best, li.global_position.distance_squared_to((pl as Node3D).global_position))
		rows.append([best, li])
	rows.sort_custom(_cmp_first)
	for i in rows.size():
		var li2 := rows[i][1] as OmniLight3D
		if i < cap:
			if li2.has_meta("fx_boff"):
				li2.remove_meta("fx_boff")
				li2.visible = true
		elif li2.visible:
			li2.visible = false
			li2.set_meta("fx_boff", true)

# ---------------- Staub-Pool (Jump/Land, feste Node-Anzahl) ----------------
const DUST_POOL := 8
var _dustp: Array = []  # untyped: may hold freed objects
var _dustp_i := 0

## true = Pool hat uebernommen; false = Aufrufer baut selbst (headless)
func _pooled_dust(pos: Vector3, color: Color, n: int, power: float) -> bool:
	if FxModels._HL:
		return false
	_dustp = _alive(_dustp)
	if _dustp.size() < DUST_POOL:
		var np := FxBurst3D.make(Vector3.ZERO, color, 12, 0.8, true)
		if not (np is CPUParticles3D):
			np.free()  # Dummy (Budget voll), nie im Baum
			return false
		var cp := np as CPUParticles3D
		# Pool-Node zaehlt nicht gegen das Burst-Budget
		if cp.tree_exited.is_connected(FxBurst3D._dec):
			cp.tree_exited.disconnect(FxBurst3D._dec)
		FxBurst3D._dec()
		for c in cp.get_children():
			if c is Timer:
				cp.remove_child(c)
				c.queue_free()
		cp.name = "FxDust"
		cp.emitting = false
		_fx_parent().add_child(cp)
		_dustp.append(cp)
	var e := _dustp[_dustp_i % _dustp.size()] as CPUParticles3D
	_dustp_i += 1
	var amt := maxi(3, int(float(n) * (LITE_PART_SCALE if _lite else 1.0)))
	if e.amount != amt:
		e.amount = amt
	e.initial_velocity_min = 2.0 * power * 0.4
	e.initial_velocity_max = 8.0 * power * 0.4
	e.color_ramp = FxBurst3D._grad(color)
	e.global_position = pos + Vector3(0, 0.5, 0)
	e.restart()
	return true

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

func _hit_sparks(pos: Vector3, pid: int = -1) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_sparks = _alive(_sparks)
	if _sparks.size() < SPARK_POOL:
		var p := CPUParticles3D.new()
		p.name = "FxSparks"
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 1.0
		p.amount = 9
		p.lifetime = 0.3
		p.direction = Vector3.UP
		p.spread = 75.0
		p.gravity = Vector3(0, -14, 0)
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 9.0
		p.damping_min = 6.0
		p.damping_max = 10.0
		p.particle_flag_align_y = true
		var m := BoxMesh.new()
		m.size = Vector3(0.05, 0.32, 0.05)
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		m.material = mt
		if not FxModels._HL: p.mesh = m
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 0.85))
		g.add_point(0.4, Color(1, 0.75, 0.25))
		g.set_color(g.get_point_count() - 1, Color(0.9, 0.3, 0.1))
		p.color_ramp = g
		_spark_default = g
		var cv := Curve.new()
		cv.add_point(Vector2(0, 1.0))
		cv.add_point(Vector2(1, 0.0))
		p.scale_amount_curve = cv
		_fx_parent().add_child(p)
		_sparks.append(p)
	var e := _sparks[_spark_i % _sparks.size()] as CPUParticles3D
	_spark_i += 1
	if pid >= 0:
		e.color_ramp = _spark_grad(pid)
	elif _spark_default != null:
		e.color_ramp = _spark_default
	e.global_position = pos
	e.restart()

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

func _hit_mark(enemy: Node3D, pid: int) -> void:
	if FxModels._HL or not is_instance_valid(enemy):
		return
	# max. 1 Ring pro Gegner alle 0.07 s (Schrot = viele Treffer pro Frame)
	if enemy.has_meta("fx_hm_t") and _time - float(enemy.get_meta("fx_hm_t")) < 0.07:
		return
	enemy.set_meta("fx_hm_t", _time)
	_hitmarks = _alive(_hitmarks)
	if _hitmarks.size() < HITMARK_POOL:
		_hitmarks.append(_mk_hitmark())
	var h := _hitmarks[_hm_i % _hitmarks.size()] as Node3D
	_hm_i += 1
	if h.has_meta("fx_tw"):
		var old = h.get_meta("fx_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var c := player_color(pid)
	var er := 0.6
	var rr = enemy.get("radius")
	if rr is float or rr is int:
		er = clampf(float(rr), 0.4, 2.5)
	h.global_position = enemy.global_position + Vector3.UP * 0.9
	h.visible = true
	var ring := h.get_child(0) as MeshInstance3D
	var core := h.get_child(1) as MeshInstance3D
	var rm := ring.material_override as StandardMaterial3D
	var cm := core.material_override as StandardMaterial3D
	rm.albedo_color = Color(c, 0.95)
	cm.albedo_color = Color(1, 1, 0.95, 1.0)
	var r0 := er * 0.55
	var tw := h.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(er + 0.45, 1.0, er + 0.45), 0.2).from(Vector3(r0, 1.0, r0)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.2).set_delay(0.05)
	tw.tween_property(core, "scale", Vector3.ONE * 0.2, 0.09).from(Vector3.ONE * 1.0)
	tw.tween_property(cm, "albedo_color:a", 0.0, 0.09)
	tw.chain().tween_callback(_hitmark_off.bind(h))
	h.set_meta("fx_tw", tw)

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
	if not FxModels._HL: Gfx.dyn_tick(delta / maxf(Engine.time_scale, 0.0001))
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

## Weisser Treffer-Blitz. source optional (Schuetze/Projektil) -> Treffer-FX in dessen Spielerfarbe.
## Spieler-Visual -> Schadens-FX (rot-weiss, Bodenring in Spielerfarbe, Rand-Puls im eigenen View).
func hit_flash(node: Node, source = null) -> void:
	hit_squash(node)
	if node is Node3D and is_instance_valid(node):
		var hp := _hurt_player_of(node)
		if hp != null:
			_player_hurt(hp as Node3D, node as Node3D)
			return
		_flash3d(node)
		if node.is_in_group("enemies"):
			var en := node as Node3D
			var pid := _hit_pid(en, source)
			_hit_sparks(en.global_position + Vector3.UP * 0.9, pid)
			if pid >= 0:
				_hit_mark(en, pid)
		return
	if not (node is CanvasItem) or not is_instance_valid(node):
		return
	var ci := node as CanvasItem
	ci.modulate = Color(4, 4, 4, 1)
	var tw := ci.create_tween()
	tw.tween_property(ci, "modulate", Color.WHITE, 0.12)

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

## Boss "Das Zwerchfell": pulsierende Fleischkuppel. hp 0..1, rage 0..1
func draw_diaphragm(ci: CanvasItem, hp: float = 1.0, rage: float = 0.0, radius: float = 90.0) -> void:
	var pulse := 1.0 + sin(_time * (3.0 + rage * 8.0)) * (0.05 + rage * 0.07)
	var c := Color(0.85, 0.35, 0.4).lerp(Color(1.0, 0.1, 0.15), rage)
	ci.draw_set_transform(Vector2(0, radius * 0.4), 0.0, Vector2(1.0, 0.3))
	ci.draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.35))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(pulse, 1.0 / pulse))
	# Kuppel
	var pts := PackedVector2Array()
	for i in 33:
		var ang := PI + i * PI / 32.0
		var wob := sin(ang * 6.0 + _time * 4.0) * 4.0
		pts.append(Vector2(cos(ang), sin(ang) * 0.75) * (radius + wob))
	pts.append(Vector2(radius, radius * 0.2))
	pts.append(Vector2(-radius, radius * 0.2))
	var ol := pts.duplicate()
	ol.append(pts[0])
	_poly(ci, pts, c)
	ci.draw_polyline(ol, COL_OUTLINE, 5.0)
	# Muskelfasern
	for i in 9:
		var x := -radius * 0.8 + i * radius * 0.2
		var top := -sqrt(maxf(radius * radius - x * x, 0.0)) * 0.7
		ci.draw_line(Vector2(x, top + 6.0), Vector2(x * 0.8, radius * 0.15), c.darkened(0.25), 3.0)
	# grosses boeses Auge
	var look := Vector2(sin(_time * 1.3), cos(_time * 0.9)) * 8.0
	ci.draw_circle(Vector2(0, -radius * 0.35), radius * 0.22, Color.WHITE)
	ci.draw_circle(Vector2(0, -radius * 0.35) + look, radius * 0.1, COL_OUTLINE)
	ci.draw_line(Vector2(-radius * 0.3, -radius * 0.6), Vector2(radius * 0.05, -radius * 0.5 + rage * 8.0), COL_OUTLINE, 5.0)
	ci.draw_line(Vector2(radius * 0.3, -radius * 0.6), Vector2(-radius * 0.05, -radius * 0.5 + rage * 8.0), COL_OUTLINE, 5.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# HP-Balken
	var w := radius * 1.6
	ci.draw_rect(Rect2(-w / 2 - 2, radius * 0.4 - 2, w + 4, 12), COL_OUTLINE)
	ci.draw_rect(Rect2(-w / 2, radius * 0.4, w * clampf(hp, 0.0, 1.0), 8), Color(1, 0.3, 0.35))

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

## GPU-Vorlauf: Der Compatibility-Renderer kompiliert den Shader eines Materials erst beim ersten Zeichnen ->
## Haenger beim ersten Zombie/Geist/Treffer/Pickup mitten im Kampf. Hier rendert eine winzige unsichtbare Kamera
## ein paar Frames lang alle Modelle, Kugeln und Effekte (unter Sonne + Punktlicht, Treffer-Overlay), weit unter der
## Arena. Danach ist alles vorbereitet. Aufruf im Warte-Bildschirm (game._ready).
func gpu_warmup(world: Node3D) -> void:
	if FxModels._HL or world == null or not world.is_inside_tree():
		return
	var at := Vector3(0, -60, 0)
	var w := Node3D.new()
	w.name = "FxWarmup"
	w.position = at
	world.add_child(w)
	var i := 0
	var first: Node3D = null
	for b in PREWARM_CACHED + PREWARM_SHADERS + ["build_player", "build_cough_cloud", "build_ghost"]:
		if not has_method(b): continue
		var m = call(b, 0) if b == "build_player" else call(b)
		if not (m is Node3D): continue
		(m as Node3D).position = Vector3((i % 6 - 2.5) * 1.6, 0, (int(i / 6) - 2) * 1.6)
		w.add_child(m)
		if first == null: first = m
		i += 1
	# Effekte: Partikel (normal/Rauch), Ring, Comic-Text, Blitz, Schrotkugeln jeder Spielerfarbe
	w.add_child(FxBurst3D.make(Vector3(0, 0, 3), Color.WHITE, 4, 1.0, false))
	w.add_child(FxBurst3D.make(Vector3(1, 0, 3), Color.WHITE, 4, 1.0, true))
	w.add_child(FxBurst3D.ring(Vector3(-1, 0, 3), Color.WHITE, 1.0))
	w.add_child(FxBurst3D.pop_text(Vector3(0, 0, -3), "HICKS!", Color.WHITE))
	w.add_child(FxBurst3D.flash_light(Vector3(2, 0, -3), Color.WHITE, 4.0))
	for pid in 4:
		var fb := Node3D.new()
		fb.position = Vector3(-3 + pid, 0.5, -3)
		w.add_child(fb)
		fb.add_child(build_bullet(pid))
	# Punktlicht -> "omni-beleuchtete" Shader-Varianten (Laternen, Deko-Lichter) gleich mit kompilieren
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, 3, 0)
	ol.omni_range = 12.0
	ol.set_meta("keep_light", true)
	w.add_child(ol)
	if first:
		_flash3d(first)   # Treffer-Overlay-Material
	var vp := SubViewport.new()
	vp.name = "FxWarmupView"
	vp.size = Vector2i(160, 90)
	vp.world_3d = world.get_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.fov = 70.0
	vp.add_child(cam)
	world.add_child(vp)
	cam.look_at_from_position(at + Vector3(0, 9, 7), at, Vector3.UP)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(_warmup_done.bind(w, vp))

func _warmup_done(w, vp) -> void:
	if is_instance_valid(w): (w as Node).queue_free()
	if is_instance_valid(vp): (vp as Node).queue_free()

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
func build_chili() -> Node3D: return FxModels.outline(FxModels.chili(), OL_DROP)
func build_gurke() -> Node3D: return _drop_fx(FxModels.outline(FxModels.gurke(), OL_DROP_S), Color(0.45, 1.0, 0.25), 0.8)
func build_pretzel() -> Node3D: return FxModels.outline(FxModels.pretzel(), FxModels.OL_CHAR)
func animate_pretzel(model: Node3D, state: int = 0, rage: int = 0) -> void:
	FxModels.animate_pretzel(model, state, rage, _time)
func build_grillmeister() -> Node3D:
	var m := FxModels.outline(FxModels.grillmeister(), FxModels.OL_CHAR)
	var face := m.get_node_or_null("Body/Head/Face") as MeshInstance3D
	if face: face.material_override = (face.material_override as Material).duplicate() if face.material_override else null
	return m
func animate_grillmeister(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_grillmeister(model, state, rage, _time)
## Suppenkasper (Kueche W4/W19): state 0 idle, 1 wurf, 2 dampf; rage 0..1
func build_suppenkasper() -> Node3D:
	var m := FxModels.suppenkasper()
	var sp := m.get_node_or_null("Body/Slime") as MeshInstance3D
	if sp and sp.material_override: sp.material_override = sp.material_override.duplicate()
	return FxModels.outline(m, FxModels.OL_CHAR)
func animate_suppenkasper(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_suppenkasper(model, state, rage, _time)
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
func animate_zausel(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_zausel(model, state, rage, _time)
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
func _on_perk_chosen(pid: int, id: String, level: int) -> void:
	for p in _players:
		if is_instance_valid(p) and p is Node3D and p.get("pid") == pid:
			var pos := (p as Node3D).global_position
			var c: Color = PERK_COL.get(id, player_color(pid))
			var par := _fx_parent()
			par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.1, c, 1.4 + 0.3 * level, 0.45))
			par.add_child(FxBurst3D.make(pos + Vector3.UP * 1.0, c, 14 + 4 * level, 0.8, false))
			par.add_child(FxBurst3D.flash_light(pos + Vector3.UP, c, 4.0))
			return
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
func _perk_tick() -> void:
	if FxModels._HL: return
	for p in _players:
		if not (is_instance_valid(p) and p is Node3D): continue
		var pk = p.get("perks")
		if not (pk is Dictionary): continue
		var tot := 0
		var best := ""
		var bl := 0
		for k in pk:
			var l := int(pk[k])
			tot += l
			if l > bl: bl = l; best = str(k)
		var gv = _perk_glow.get(p.get_instance_id())
		var g: MeshInstance3D = gv if is_instance_valid(gv) else null
		if tot <= 0 or p.get("alive") == false:
			if g: g.visible = false
			continue
		if g == null:
			g = MeshInstance3D.new()
			var tm := TorusMesh.new(); tm.inner_radius = 0.62; tm.outer_radius = 0.7; tm.rings = 32; tm.ring_segments = 6
			if not FxModels._HL: g.mesh = tm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.material_override = m
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.position.y = 0.06
			g.scale = Vector3(1, 0.2, 1)
			(p as Node3D).add_child(g)
			_perk_glow[p.get_instance_id()] = g
		g.visible = true
		var c: Color = PERK_COL.get(best, Color.WHITE)
		var k2 := clampf(tot / 6.0, 0.15, 1.0)
		(g.material_override as StandardMaterial3D).albedo_color = Color(c, 0.5 + 0.45 * k2 * (0.75 + 0.25 * sin(_time * 5.0)))
		var sc := 1.0 + 0.08 * minf(tot, 6)
		g.scale = Vector3(sc, 0.2, sc)
		g.rotation.y = _time * (0.5 + tot * 0.3)

## Eiskoenig-Miniboss (Eisdiele W14): state 0 idle, 1 tell, 2 wurf/zauber; rage 0..1 schmilzt
func build_eiskoenig() -> Node3D:
	var m := FxModels.eiskoenig()
	var g := m.get_node_or_null("Body/ArmR/Glob") as MeshInstance3D
	if g and g.material_override: g.material_override = g.material_override.duplicate()
	return FxModels.outline(m, FxModels.OL_CHAR, FxModels.INK_ICE)
func animate_eiskoenig(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_eiskoenig(model, state, rage, _time)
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
func build_turbo() -> Node3D: return _drop_fx(FxModels.outline(FxModels.turbo(), OL_DROP_S), Color(1.0, 0.88, 0.29), 0.8)
func build_schild() -> Node3D: return _drop_fx(FxModels.schild(), Color(0.48, 0.94, 1.0), 0.8)
func build_water() -> Node3D: return FxModels.outline(FxModels.water(), OL_DROP)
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
func jump_pad_boost(pos: Vector3) -> void:
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(pos, Color(1.0, 0.85, 0.3, 0.95), 2.6, 0.38))
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.35, Color(1.0, 0.7, 0.2, 0.85), 1.7, 0.3))
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.85, Color(1.0, 0.92, 0.55, 0.7), 1.15, 0.28))
	_outlined_ring(pos + Vector3.UP * 0.05, Color(1.0, 0.82, 0.28), 2.2, 0.36)
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.2, Color(1.0, 0.85, 0.35), 22, 1.25, false))
	if not FxModels._HL:
		par.add_child(FxBurst3D.flash_light(pos, Color(1.0, 0.8, 0.3), 6.0))
		_pad_boost_streaks(pos)
		_pad_boost_updraft(pos)
	# Short rising pillar
	var holder := Node3D.new()
	holder.name = "PadBoost"
	holder.position = pos
	par.add_child(holder)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1.0, 0.85, 0.3, 0.7)
	pm.emission_enabled = true
	pm.emission = Color(1.0, 0.8, 0.2)
	pm.emission_energy_multiplier = 3.0
	pm.disable_receive_shadows = true
	var pillar := FxModels.cyl(holder, "Pillar", 0.35, 0.55, 3.2, Vector3(0, 1.6, 0), pm)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(0.15, 1.3, 0.15), 0.4).from(Vector3(1.1, 0.25, 1.1)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pm, "albedo_color:a", 0.0, 0.4).from(0.7)
	tw.chain().tween_callback(holder.queue_free)
	shake(0.22)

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

func jump_dust(pos: Vector3) -> void:
	var par := _fx_parent()
	if not _pooled_dust(pos + Vector3.UP * 0.1, Color(0.75, 0.62, 0.45), 10, 0.7):
		par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.1, Color(0.75, 0.62, 0.45), 10, 0.7, true))
	par.add_child(FxBurst3D.ring(pos, Color(0.85, 0.75, 0.55, 0.7), 1.3, 0.22))

func land_dust(pos: Vector3, strength: float = 1.0) -> void:
	var s := clampf(strength, 0.35, 2.0)
	var par := _fx_parent()
	if not _pooled_dust(pos + Vector3.UP * 0.12, Color(0.7, 0.58, 0.42), int(12.0 * s), 0.55 + 0.4 * s):
		par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.12, Color(0.7, 0.58, 0.42), int(12.0 * s), 0.55 + 0.4 * s, true))
	par.add_child(FxBurst3D.ring(pos, Color(0.8, 0.7, 0.5, 0.75), 1.1 + 1.2 * s, 0.2 + 0.1 * s))
	if s > 1.15:
		shake(0.12 * s)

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
	if parent.has_method("hick_progress"):
		_add_hick_ring(parent)
	return sh

## Hicks-Ring unter Spielern (shaders/hick_ring.gdshader): zeigt die Hicks-Ladung + PERFEKT-Fenster direkt am
## Charakter (Timing fuer das aktive Schiessen), 1 Quad pro Spieler.
var _rings: Array = []   # [player, MeshInstance3D, ShaderMaterial]
static var _ring_mesh: QuadMesh
func _add_hick_ring(p: Node3D) -> void:
	if FxModels._HL:
		return
	if _ring_mesh == null:
		_ring_mesh = QuadMesh.new()
		_ring_mesh.size = Vector2(2.1, 2.1)
		_ring_mesh.orientation = PlaneMesh.FACE_Y
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/hick_ring.gdshader")
	var pid = p.get("pid")
	sm.set_shader_parameter("col", player_color(int(pid) if pid != null else 0))
	var zone = p.get("PERFECT_AT")
	sm.set_shader_parameter("zone", float(zone) if zone != null else 0.8)
	sm.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.name = "FxHickRing"
	mi.mesh = _ring_mesh
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	p.add_child(mi)
	_rings.append([p, mi, sm])

func _ring_tick() -> void:
	var i := 0
	while i < _rings.size():
		var it: Array = _rings[i]
		if not is_instance_valid(it[0]) or not is_instance_valid(it[1]):
			if is_instance_valid(it[1]): (it[1] as Node).queue_free()
			_rings.remove_at(i)
			continue
		var p := it[0] as Node3D
		var mi := it[1] as MeshInstance3D
		var alive: bool = p.get("alive") != false and not (p.has_method("is_grabbed") and p.call("is_grabbed"))
		mi.visible = alive
		if alive:
			var blob := p.get_node_or_null("FxBlob") as Node3D
			mi.global_position = (blob.global_position if blob else p.global_position) + Vector3.UP * 0.012
			(it[2] as ShaderMaterial).set_shader_parameter("prog", float(p.call("hick_progress")))
		i += 1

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

func _on_player_jumped(p) -> void:
	if is_instance_valid(p) and p is Node3D:
		jump_dust((p as Node3D).global_position)
		_juice_set(p, "up")

func _on_player_landed(p, fall_speed = 0.0) -> void:
	if is_instance_valid(p) and p is Node3D:
		land_dust((p as Node3D).global_position, clampf(absf(float(fall_speed)) / 12.0, 0.4, 1.8))
		_juice_set(p, "land", clampf(absf(float(fall_speed)) / 12.0, 0.4, 1.8))

func _on_player_stomped(p, fall_speed = 0.0) -> void:
	if is_instance_valid(p) and p is Node3D:
		var pos: Vector3 = (p as Node3D).global_position
		stomp(pos, float(fall_speed))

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

func _on_player_fell_out(p) -> void:
	if not is_instance_valid(p) or not (p is Node3D):
		return
	var dest: Vector3 = (p as Node3D).global_position
	dest.y = height_at(Vector2(dest.x, dest.z))
	var fall: Vector3 = _fall_cache_pos(p)
	if fall.x < INF and (fall.y < dest.y - 2.0 or fall.distance_to(dest) > 2.0):
		_respawn_poof(fall)
	_respawn_arrive(dest)

func _respawn_poof(pos: Vector3) -> void:
	var y := maxf(height_at(Vector2(pos.x, pos.z)), 0.0)
	var at := Vector3(pos.x, y, pos.z)
	var par := _fx_parent()
	par.add_child(FxBurst3D.make(at + Vector3.UP * 0.2, Color(0.5, 0.42, 0.62, 0.95), 20, 1.05, true))
	par.add_child(FxBurst3D.make(at + Vector3.UP * 0.15, Color(0.85, 0.75, 1.0), 12, 0.8, false))
	par.add_child(FxBurst3D.ring(at, Color(0.7, 0.6, 0.95, 0.85), 1.5, 0.3))
	_outlined_ring(at, Color(0.75, 0.65, 1.0), 1.35, 0.32)
	if not FxModels._HL:
		par.add_child(FxBurst3D.flash_light(at, Color(0.7, 0.6, 1.0), 3.2))

func _respawn_arrive(pos: Vector3) -> void:
	var at := pos
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(at, Color(0.6, 0.92, 1.0, 0.95), 1.7, 0.32))
	par.add_child(FxBurst3D.ring(at + Vector3.UP * 0.45, Color(0.85, 0.98, 1.0, 0.7), 1.05, 0.26))
	par.add_child(FxBurst3D.make(at + Vector3.UP * 0.25, Color(0.75, 0.95, 1.0), 22, 1.15, false))
	if not FxModels._HL:
		par.add_child(FxBurst3D.flash_light(at, Color(0.7, 0.95, 1.0), 4.5))
		_respawn_sparkle(at)
	var holder := Node3D.new()
	holder.name = "RespawnBeam"
	holder.position = at
	par.add_child(holder)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.7, 0.95, 1.0, 0.7)
	pm.emission_enabled = true
	pm.emission = Color(0.55, 0.9, 1.0)
	pm.emission_energy_multiplier = 2.8
	pm.disable_receive_shadows = true
	var pillar := FxModels.cyl(holder, "Beam", 0.22, 0.38, 3.4, Vector3(0, 1.7, 0), pm)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(0.12, 1.25, 0.12), 0.45).from(Vector3(1.15, 0.2, 1.15)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pm, "albedo_color:a", 0.0, 0.45).from(0.7)
	tw.chain().tween_callback(holder.queue_free)
	shake(0.1)

func _respawn_sparkle(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "RespawnSpark"
	p.position = pos + Vector3(0, 0.2, 0)
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 16
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 28.0
	p.gravity = Vector3(0, 2.0, 0)
	p.initial_velocity_min = 2.2
	p.initial_velocity_max = 5.5
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.1
	m.radial_segments = 6
	m.rings = 3
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not FxModels._HL:
		p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.9, 1.0, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1.0))
	cv.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = cv
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_parent().add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.95)
	tw.tween_callback(p.queue_free)

## Stampfer: umrandeter Schockring, Staubwolke, Splitter, Riss, Shake nach Fallgeschwindigkeit.
func stomp(pos: Vector3, fall_speed: float = 12.0) -> void:
	pos.y = floor_y(pos)
	var s := clampf(absf(fall_speed) / 14.0, 0.6, 1.8)
	var par := _fx_parent()
	_outlined_ring(pos, Color(1.0, 0.85, 0.45), 1.75 * s, 0.36)
	_outlined_ring(pos + Vector3.UP * 0.08, Color(1.0, 0.7, 0.25), 1.2 * s, 0.24)
	par.add_child(FxBurst3D.ring(pos, Color(1.0, 0.85, 0.45, 0.9), 1.7 * s, 0.32))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.1, Color(0.62, 0.5, 0.36, 0.9), int(22.0 * s), 1.05 + 0.55 * s, true))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.16, Color(0.78, 0.66, 0.48, 0.85), int(16.0 * s), 0.85 + 0.4 * s, true))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.2, Color(0.7, 0.55, 0.38), int(10.0 * s), 0.7 + 0.35 * s, false))
	_stomp_dust_sheet(pos, 1.5 * s)
	_stomp_debris(pos, 1.2 * s)
	_stomp_crack(pos, 1.55 * (0.75 + 0.25 * s))
	shake(0.14 * s)
	if not FxModels._HL:
		par.add_child(FxBurst3D.flash_light(pos, Color(1.0, 0.85, 0.4), 3.4 + s))

func _outlined_ring(pos: Vector3, color: Color, radius: float, life: float) -> void:
	var holder := Node3D.new()
	holder.name = "OlWave"
	holder.position = pos + Vector3(0, 0.1, 0)
	holder.scale = Vector3(0.12, 1.0, 0.12)
	_fx_parent().add_child(holder)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = Color(color.r, color.g, color.b, 0.95)
	fm.emission_enabled = true
	fm.emission = color
	fm.emission_energy_multiplier = 2.2
	fm.disable_receive_shadows = true
	var wave := FxModels.torus(holder, "Wave", 0.84, 1.0, Vector3.ZERO, fm)
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.albedo_color = Color(FxModels.INK.r, FxModels.INK.g, FxModels.INK.b, 0.95)
	om.disable_receive_shadows = true
	var ink := FxModels.torus(holder, "Ink", 0.78, 1.12, Vector3.ZERO, om)
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.position.y = -0.01
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(holder, "scale", Vector3(radius, 1.0, radius), life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(fm, "albedo_color:a", 0.0, life)
	tw.tween_property(om, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(holder.queue_free)

func _stomp_dust_sheet(pos: Vector3, radius: float) -> void:
	var holder := Node3D.new()
	holder.name = "DustSheet"
	holder.position = pos + Vector3(0, 0.08, 0)
	_fx_parent().add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62, 0.52, 0.38, 0.45)
	mat.disable_receive_shadows = true
	var puff := FxModels.cyl(holder, "Puff", 0.4, 0.55, 0.18, Vector3.ZERO, mat)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(holder, "scale", Vector3(radius, 1.15, radius), 0.4).from(Vector3(0.25, 0.7, 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45).from(0.45)
	tw.chain().tween_callback(holder.queue_free)

# [node, vel, t, life, mat] — untyped, nodes can vanish
var _chunks: Array = []

func _stomp_debris(pos: Vector3, power: float) -> void:
	var cols: Array = [
		Color(0.42, 0.32, 0.22),
		Color(0.55, 0.42, 0.28),
		Color(0.32, 0.24, 0.18),
		Color(0.62, 0.5, 0.35),
	]
	var n := 8
	for i in n:
		var holder := Node3D.new()
		holder.name = "Debris%d" % i
		holder.position = pos + Vector3(0, 0.12, 0)
		_fx_parent().add_child(holder)
		var sz := Vector3(0.08 + 0.07 * float(i % 3), 0.06 + 0.05 * float((i + 1) % 3), 0.07 + 0.06 * float((i + 2) % 3))
		var col: Color = cols[i % cols.size()]
		var mat := FxModels.toon(col)
		var ch := FxModels.box(holder, "C", sz, Vector3.ZERO, mat)
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		FxModels.outline(holder, FxModels.OL_PICK, FxModels.INK, true)
		var ang := float(i) * TAU / float(n) + 0.21
		var spd := (3.4 + 1.8 * power) * (0.75 + 0.25 * float(i % 2))
		var vel := Vector3(sin(ang) * spd, 4.2 + 1.6 * power, cos(ang) * spd)
		var life := 0.55 + 0.12 * float(i % 3)
		_chunks.append([holder, vel, 0.0, life, mat])

func _chunk_tick(delta: float) -> void:
	var i := 0
	while i < _chunks.size():
		var row = _chunks[i]
		var n = row[0]
		if not is_instance_valid(n) or not (n is Node3D):
			_chunks.remove_at(i)
			continue
		row[2] = float(row[2]) + delta
		var t := float(row[2])
		var life := float(row[3])
		var vel: Vector3 = row[1]
		vel.y -= 22.0 * delta
		row[1] = vel
		(n as Node3D).position += vel * delta
		(n as Node3D).rotate_x(vel.z * 0.15 * delta)
		(n as Node3D).rotate_z(-vel.x * 0.15 * delta)
		var mat = row[4]
		if t > life * 0.55 and is_instance_valid(mat) and mat is BaseMaterial3D:
			var u := clampf((t - life * 0.55) / maxf(life * 0.45, 0.01), 0.0, 1.0)
			var bm := mat as BaseMaterial3D
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.albedo_color.a = 1.0 - u
		if t >= life:
			(n as Node3D).queue_free()
			_chunks.remove_at(i)
			continue
		i += 1

func _stomp_crack(pos: Vector3, radius: float) -> void:
	var holder := Node3D.new()
	holder.name = "StompCrack"
	holder.position = Vector3(pos.x, pos.y + 0.035, pos.z)
	_fx_parent().add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.08, 0.05, 0.04, 0.85)
	mat.disable_receive_shadows = true
	var n := 6
	for i in n:
		var ang := float(i) * TAU / float(n) + 0.18
		var len := radius * (0.55 + 0.35 * float(i % 2))
		var crack := FxModels.box(holder, "C%d" % i, Vector3(0.07, 0.02, len), Vector3(sin(ang) * len * 0.45, 0, cos(ang) * len * 0.45), mat)
		crack.rotation.y = ang
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b_ang := ang + 0.55
		var bl := len * 0.4
		var br := FxModels.box(holder, "B%d" % i, Vector3(0.05, 0.02, bl), Vector3(sin(ang) * len * 0.7 + sin(b_ang) * bl * 0.35, 0, cos(ang) * len * 0.7 + cos(b_ang) * bl * 0.35), mat)
		br.rotation.y = b_ang
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := holder.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.7).set_delay(0.28)
	tw.tween_callback(holder.queue_free)

# [player, mode, t, str]  — untyped, players can vanish
var _juice: Array = []
var _pads_vis: Array = []

func _juice_set(p, mode: String, strength: float = 1.0) -> void:
	var i := 0
	while i < _juice.size():
		var row = _juice[i]
		if not is_instance_valid(row[0]) or row[0] == p:
			if not is_instance_valid(row[0]):
				_juice.remove_at(i)
				continue
			row[1] = mode
			row[2] = 0.0
			row[3] = strength
			return
		i += 1
	_juice.append([p, mode, 0.0, strength])

func _jump_juice_tick(delta: float) -> void:
	var i := 0
	while i < _juice.size():
		var row = _juice[i]
		var p = row[0]
		if not is_instance_valid(p) or not (p is Node3D):
			_juice.remove_at(i)
			continue
		row[2] = float(row[2]) + delta
		var mode := str(row[1])
		var t := float(row[2])
		var vis = p.get("visual") if "visual" in p else null
		if not is_instance_valid(vis):
			vis = p.get_node_or_null("PlayerModel")
		if not is_instance_valid(vis) or not (vis is Node3D):
			i += 1
			continue
		var rig = (vis as Node3D).get_node_or_null("Rig")
		if not is_instance_valid(rig) or not (rig is Node3D):
			rig = vis
		var sxz := 1.0
		var sy := 1.0
		var air := false
		if "jumping" in p:
			air = bool(p.get("jumping"))
		elif p is CharacterBody3D:
			air = not (p as CharacterBody3D).is_on_floor()
		if mode == "up" or (mode != "land" and air):
			if t < 0.08:
				sxz = 1.22
				sy = 0.72
			else:
				var going_up := true
				if "velocity" in p and p.velocity is Vector3:
					going_up = p.velocity.y > 0.4
				sxz = 0.82
				sy = 1.22 if going_up else 1.08
			if not air and t > 0.1 and mode == "up":
				row[1] = "idle"
		elif mode == "land":
			var u := clampf(t / 0.22, 0.0, 1.0)
			var s := 1.0 - u
			var st := float(row[3])
			sxz = 1.0 + 0.28 * s * st
			sy = 1.0 - 0.22 * s * st
			if u >= 1.0:
				row[1] = "idle"
		else:
			sxz = 1.0
			sy = 1.0
			if t > 0.4:
				(rig as Node3D).scale = Vector3.ONE
				_juice_trail(vis as Node3D, Color.WHITE, false)
				_juice.remove_at(i)
				continue
		(rig as Node3D).scale = Vector3(sxz, sy, sxz)
		var col := Color(0.95, 0.9, 0.75)
		if "pid" in p:
			col = player_color(int(p.get("pid")))
		_juice_trail(vis as Node3D, col, air or mode == "up")
		i += 1

func _juice_trail(vis: Node3D, col: Color, on: bool) -> void:
	var tr = vis.get_node_or_null("FxAirTrail")
	if not is_instance_valid(tr):
		if not on:
			return
		var p := CPUParticles3D.new()
		p.name = "FxAirTrail"
		p.amount = 14
		p.lifetime = 0.28
		p.explosiveness = 0.0
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.18
		p.direction = Vector3(0, -1, 0)
		p.spread = 28.0
		p.gravity = Vector3(0, -2.0, 0)
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 1.1
		p.position = Vector3(0, 0.7, 0)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh := SphereMesh.new()
		mesh.radius = 0.07
		mesh.height = 0.14
		mesh.radial_segments = 6
		mesh.rings = 3
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.disable_receive_shadows = true
		mesh.material = mt
		if not FxModels._HL:
			p.mesh = mesh
		var g := Gradient.new()
		g.set_color(0, Color(col.r, col.g, col.b, 0.7))
		g.set_color(g.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
		p.color_ramp = g
		var cv := Curve.new()
		cv.add_point(Vector2(0, 1.0))
		cv.add_point(Vector2(1, 0.15))
		p.scale_amount_curve = cv
		vis.add_child(p)
		tr = p
	if tr is CPUParticles3D:
		(tr as CPUParticles3D).emitting = on

func _on_jump_pad_used(pad = null, _player = null) -> void:
	var pos := Vector3.ZERO
	if is_instance_valid(pad) and pad is Node3D:
		pos = (pad as Node3D).global_position
	jump_pad_boost(pos)

func _hook_jump_pads() -> void:
	var nodes: Array = []
	nodes.append_array(get_tree().get_nodes_in_group("jump_pads"))
	for n in get_tree().get_nodes_in_group("platforms"):
		if is_instance_valid(n) and n.has_meta("jump_pad") and bool(n.get_meta("jump_pad")):
			nodes.append(n)
	for n in nodes:
		_maybe_decor_pad(n)

func _maybe_decor_pad(n) -> void:
	if not is_instance_valid(n) or not (n is Node3D):
		return
	if n.has_meta("fx_pad_vis") and n.get_meta("fx_pad_vis"):
		return
	var existing = n.find_child("JumpPadLook", true, false)
	if is_instance_valid(existing):
		n.set_meta("fx_pad_vis", true)
		_pads_vis.append(existing)
		return
	var r := 0.9
	if n.has_meta("radius"):
		r = float(n.get_meta("radius"))
	var theme := "kueche"
	if n.has_meta("theme"):
		theme = str(n.get_meta("theme"))
	var vis := build_jump_pad(r, theme)
	var top := 0.0
	if n.has_meta("top"):
		top = float(n.get_meta("top"))
	vis.position.y = top
	n.add_child(vis)
	n.set_meta("fx_pad_vis", true)
	_pads_vis.append(vis)

func _pad_vis_tick() -> void:
	var i := 0
	while i < _pads_vis.size():
		var vis = _pads_vis[i]
		if not is_instance_valid(vis) or not (vis is Node3D):
			_pads_vis.remove_at(i)
			continue
		FxModels.animate_jump_pad(vis, _time)
		i += 1

var _tier2_vis: Array = []

## Core-Turm (pl.tower / meta tower): Welt-Dressing einmalig anhaengen (Kollision bleibt Core)
func _hook_towers() -> void:
	var gm = get_tree().get_first_node_in_group("game")
	if not is_instance_valid(gm) or not ("platforms" in gm):
		return
	var arr = gm.get("platforms")
	if not (arr is Array):
		return
	for pl in arr:
		if not (pl is Dictionary):
			continue
		var n = pl.get("node")
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var is_tower: bool = bool(pl.get("tower", false)) or (n.has_meta("tower") and bool(n.get_meta("tower")))
		if not is_tower or n.has_meta("fx_tower_dress"):
			continue
		n.set_meta("fx_tower_dress", true)
		var size: Vector3 = Vector3(4, 3.6, 4)
		if n.has_meta("size"):
			size = n.get_meta("size")
		var theme: String = "kueche"
		if n.has_meta("theme"):
			theme = str(n.get_meta("theme"))
		var rp: Dictionary = {}
		if n.has_meta("ramp") and n.get_meta("ramp") is Dictionary:
			rp = n.get_meta("ramp")
		(n as Node3D).add_child(FxModels.tower_dress(size, theme, rp))

func _hook_tier2_markers() -> void:
	var gm = get_tree().get_first_node_in_group("game")
	if not is_instance_valid(gm) or not ("platforms" in gm):
		return
	var arr = gm.get("platforms")
	if not (arr is Array):
		return
	for pl in arr:
		_maybe_dress_tier2(pl)

func _maybe_dress_tier2(pl) -> void:
	if not (pl is Dictionary):
		return
	var n = pl.get("node")
	if not is_instance_valid(n) or not (n is Node3D):
		return
	var tier := 0
	if pl.has("tier"):
		tier = int(pl["tier"])
	elif n.has_meta("tier"):
		tier = int(n.get_meta("tier"))
	if tier != 2:
		return
	if n.has_meta("fx_tier2_mark") and bool(n.get_meta("fx_tier2_mark")):
		return
	var existing = n.get_node_or_null("Tier2Mark")
	if is_instance_valid(existing) and existing is Node3D:
		n.set_meta("fx_tier2_mark", true)
		_tier2_vis.append(existing)
		return
	var size := Vector3(3.5, 1.6, 2.5)
	if n.has_meta("size"):
		size = n.get_meta("size")
	var base := 0.0
	if n.has_meta("base"):
		base = float(n.get_meta("base"))
	else:
		base = (n as Node3D).global_position.y
	var axis := Vector2(0, 1)
	if pl.has("axis") and pl["axis"] is Vector2:
		axis = pl["axis"]
	var theme := "kueche"
	if n.has_meta("theme"):
		theme = str(n.get_meta("theme"))
	var vis := FxModels.tier2_mark(size, base, axis, theme)
	n.add_child(vis)
	n.set_meta("fx_tier2_mark", true)
	_tier2_vis.append(vis)

func _tier2_vis_tick() -> void:
	var i := 0
	while i < _tier2_vis.size():
		var vis = _tier2_vis[i]
		if not is_instance_valid(vis) or not (vis is Node3D):
			_tier2_vis.remove_at(i)
			continue
		FxModels.animate_tier2_mark(vis, _time)
		i += 1

func _hook_high_picks() -> void:
	for pk in get_tree().get_nodes_in_group("pickups"):
		if not is_instance_valid(pk) or not (pk is Node3D):
			continue
		var vis = pk.get("visual") if "visual" in pk else null
		if not is_instance_valid(vis) or not (vis is Node3D):
			continue
		if vis.has_meta("fx_high_done"):
			continue
		var gp: Vector3 = (pk as Node3D).global_position
		var h := maxf(gp.y, height_at(Vector2(gp.x, gp.z)))
		if h >= 2.6:
			vis.set_meta("fx_pillar_h", 2.15)
			vis.set_meta("fx_high_done", true)
			var l = vis.get_node_or_null("PickLight")
			if is_instance_valid(l) and l is OmniLight3D:
				(l as OmniLight3D).light_energy = 3.6
				(l as OmniLight3D).omni_range = 9.0
		elif h >= 0.8:
			vis.set_meta("fx_pillar_h", 1.35)
			vis.set_meta("fx_high_done", true)
func build_doener() -> Node3D: return _drop_fx(FxModels.outline(FxModels.doener(), OL_DROP_S), Color(1.0, 0.7, 0.28), 0.9)
## Normale Kugeln: leerer Platzhalter, gezeichnet gesammelt per MultiMesh (FxBulletBatch); MEGA: volles Modell.
func build_bullet(pid: int) -> Node3D:
	var m := Node3D.new()
	m.name = "BulletModel"
	m.set_script(_bullet_proxy_script)
	m.set("color", player_color(pid))
	return m
var _bullet_proxy_script: Script = load("res://scripts/fx/bullet_proxy.gd")
var _bullet_mega_script: Script = load("res://scripts/fx/bullet_mega.gd")
## Arena inkl. Licht + WorldEnvironment, size in Metern (x, z), zentriert um den Ursprung
func build_arena(size: Vector2 = Vector2(32, 18)) -> Node3D:
	var a := FxModels.arena(size)
	_place_art_levels(a, size, "kueche")
	return a
## Ab W11 (Core tauscht die Arena): gleiche Banden/Boden, Nachtmarkt-Deko + Nachtlicht
func build_arena_nachtmarkt(size: Vector2 = Vector2(32, 18)) -> Node3D:
	var a := FxModels.arena(size)
	a.call("set_theme", "nachtmarkt", true)
	_place_art_levels(a, size, "nachtmarkt")
	return a
## Ab W21: Eisdiele (Frost-Boden, Theke, Softeis-Maschinen, Schnee)
func build_arena_eisdiele(size: Vector2 = Vector2(32, 18)) -> Node3D:
	var a := FxModels.arena(size)
	a.call("set_theme", "eisdiele", true)
	_place_art_levels(a, size, "eisdiele")
	return a
## Eisdiele-Gegner/Hazards (Gegner bindet an): Kugel-Kumpel rollt (r, flavor), Kanone (Kopf "Spin" drehen), Eisflaeche
func build_kugel_kumpel(r: float = 0.6, flavor: int = -1) -> Node3D:
	return FxModels.outline(FxModels.kugel_kumpel(r, flavor if flavor >= 0 else randi() % 6), FxModels.OL_CHAR, FxModels.INK_ICE)
func animate_kugel_kumpel(model: Node3D, roll_speed: float = 0.0, split: float = 0.0) -> void:
	FxModels.animate_kugel_kumpel(model, roll_speed, split, _time, get_physics_process_delta_time())
func build_softeis_kanone() -> Node3D: return FxModels.outline(FxModels.softeis_kanone(), FxModels.OL_CHAR, FxModels.INK_ICE)
func build_softeis_cannon() -> Node3D: return build_softeis_kanone()
func animate_softeis_cannon(model: Node3D, charge: float = 0.0) -> void: FxModels.animate_softeis_cannon(model, charge, _time)
func build_softeis_blob() -> Node3D: return FxModels.outline(FxModels.softeis_blob(), FxModels.OL_PICK, FxModels.INK_ICE)
## size: float = Radius, Vector2 = Durchmesser x/z (Gegner ice_patch.gd)
func build_ice_patch(size: Variant = 2.0) -> Node3D:
	if size is Vector2:
		var v: Vector2 = size
		var p := FxModels.ice_patch(0.5)
		p.scale = Vector3(v.x, 1.0, v.y)
		return p
	return FxModels.ice_patch(float(size))
## Kugel-Kumpel fuer scoop_buddy.gd: Modell sitzt im rollenden "ball" -> Gesicht gegenrotieren
func build_scoop_buddy(tier: int = 3, color: Color = Color(1, 0.75, 0.82)) -> Node3D:
	var r: float = [0.38, 0.55, 0.8][clampi(tier, 1, 3) - 1]
	return FxModels.outline(FxModels.kugel_kumpel(r, 0, color), FxModels.OL_CHAR, FxModels.INK_ICE)
func animate_scoop_buddy(model: Node3D, roll: float = 0.0, _tier: int = 3) -> void:
	if not is_instance_valid(model): return
	var face := model.get_node_or_null("Mouth") as Node3D
	if face: face.rotation.x = roll
func build_stall() -> Node3D: return FxModels.outline(FxModels.stall(randi() % 3), FxModels.OL_PROP, FxModels.INK, false, true)
func build_grill(size: Vector2 = Vector2(2.6, 1.6)) -> Node3D: return FxModels.outline(FxModels.grill(size), FxModels.OL_PROP, FxModels.INK, false, true)
## Core-Hook Hicks-Kette
func chain_bolt(pa: Vector3, pb: Vector3, col: Color = Color.WHITE) -> void:
	chain_lightning(pa - Vector3.UP * 0.9, pb - Vector3.UP * 0.9, -1, -1, col)

## Pro Frame aus _process aufrufen
func animate_player(model: Node3D, pid: int, heat: float, squash: float, alive: bool = true) -> void:
	if model and model.has_meta("humanoid"):
		FxModels.animate_friend(model, player_color(pid), heat, squash, alive, _time)
	else:
		FxModels.animate_player(model, player_color(pid), heat, squash, alive, _time)
func animate_ghost(model: Node3D, charge: float, dashing: bool) -> void:
	FxModels.animate_ghost(model, charge, dashing, _time)
func animate_bear(model: Node3D, cough: float) -> void:
	if model and model.has_meta("humanoid"):
		FxModels.animate_zombie(model, cough, _time)
		return
	var b := model.get_node_or_null("Body") as Node3D
	if b:
		var p := 1.0 + cough * 0.25 + sin(_time * 3.0) * 0.02
		b.scale = Vector3(p, p, p)
func animate_diaphragm(model: Node3D, rage: float) -> void:
	if model and model.has_meta("humanoid"):
		FxModels.animate_doener_boss(model, rage, _time)
	else:
		FxModels.animate_diaphragm(model, rage, _time)
func animate_pickup(model: Node3D) -> void:
	FxModels.animate_pickup(model, _time)
	# Ring + Kontaktschatten auf die echte Flaeche (Deck/Tier-2/Rampe geneigt); neu nur bei Versatz > 0,1 m
	if is_instance_valid(model) and model.is_inside_tree():
		var gp: Vector3 = model.global_position
		var at = model.get_meta("fx_fp") if model.has_meta("fx_fp") else null
		if at == null or (at as Vector3).distance_squared_to(gp) > 0.01:
			model.set_meta("fx_fp", gp)
			var g = model.get_node_or_null("Glow")
			if is_instance_valid(g) and g is Node3D:
				var g3 := g as Node3D
				var sc := g3.scale
				g3.top_level = true
				lay_on_surface(g3, gp + Vector3.UP * 0.3, 0.03)
				g3.scale = sc

## Drops: kraeftige Outline; Beam + Bodenring auch fuer seltene Drop-Typen (ohne Licht -> 4P-Budget)
const OL_DROP := 0.06
const OL_DROP_S := 0.05
func _drop_fx(m: Node3D, col: Color, s: float) -> Node3D:
	if is_instance_valid(m) and m.get_node_or_null("Glow") == null:
		FxModels._pickup_glow(m, col, s, false)
	return m

# ---- Namen, die Core nutzt (G.fx("make_*")) ----
func make_player(pid: int) -> Node3D:
	var m := build_player(pid)
	m.set_meta("pid", pid)
	return m
func make_chili() -> Node3D:
	var m := build_chili()
	m.set_script(load("res://scripts/fx/pickup_spin.gd"))
	return m
func make_water() -> Node3D:
	var m := build_water()
	m.set_script(load("res://scripts/fx/pickup_spin.gd"))
	return m
func make_bullet(pid: int) -> Node3D:
	var m := FxModels.bullet(player_color(pid))
	m.set_script(_bullet_mega_script)
	var b := m.get_node("Ball") as Node3D
	b.position.y = 0.0  # Core setzt die Hoehe selbst
	return m
## rect: Rect2 in x/z (Meter). Kantine mit Deko, ohne Licht/Env.
func make_arena(rect: Rect2) -> Node3D:
	return FxModels.cantine(rect)
func update_player(node: Node3D, heat: float, squash: float, alive: bool = true) -> void:
	if node == null or not is_instance_valid(node):
		return
	animate_player(node, int(node.get_meta("pid", 0)), heat, squash, alive)

func build_hedgehog() -> Node3D: return _cached("hedgehog", &"_mk_hedgehog")
func _mk_hedgehog() -> Node3D: return FxModels.outline(FxModels.hedgehog(), FxModels.OL_CHAR)
func animate_hedgehog(model: Node3D, rolling: bool) -> void:
	FxModels.animate_hedgehog(model, rolling, _time)
func build_frog() -> Node3D:
	return _cached("frog", &"_mk_frog")
func _mk_frog() -> Node3D:
	var m := FxModels.outline(FxModels.frog(), FxModels.OL_CHAR)
	m.scale = Vector3.ONE * 1.2  # Gegner-Radius 0.8
	return m
func build_llama() -> Node3D: return _cached("llama", &"_mk_llama")   # Spuck-Zombie
func _mk_llama() -> Node3D: return FxModels.outline(FxModels.zombie(2), FxModels.OL_CHAR)
func build_mole() -> Node3D: return _cached("mole", &"_mk_mole")
func _mk_mole() -> Node3D:
	var m := FxModels.outline(FxModels.zombie(3), FxModels.OL_CHAR)   # Grab-Zombie (kriecht aus dem Boden)
	m.set_script(load("res://scripts/fx/mole_anim.gd"))
	return m
## Grabscher (Gegner grabscher.gd): Kriech-Zombie. animate_grabscher(m, 0 kriechen|1 eingraben|2 unten|3 auftauchen|4 halten, k 0..1)
func build_grabscher() -> Node3D: return _cached("grabscher", &"_mk_grabscher")
func _mk_grabscher() -> Node3D: return FxModels.outline(FxModels.grabscher(), FxModels.OL_CHAR)
func animate_grabscher(model: Node3D, state: int = 0, k: float = 0.0) -> void:
	if model == null:
		return
	FxModels.animate_grabscher(model, state, k, _time)
	# Halten -> loslassen (Losreissen/Treffer/Zeit): Erd-Burst + kleiner Shake
	var last: int = model.get_meta("gr_last", 0)
	if last == 4 and state != 4 and model.is_inside_tree():
		grab_break(model.global_position)
	model.set_meta("gr_last", state)
	# Zerr-Feedback beim Losreissen: jeder Ruck (struggle steigt) laesst den Zombie zucken
	if state == 4 and model.is_inside_tree():
		var o: Node = model.get_parent()
		while o and not ("_struggle" in o):
			o = o.get_parent()
		if o:
			var sv: float = float(o.get("_struggle"))
			var ls: float = model.get_meta("gr_sv", 0.0)
			var jolt: float = model.get_meta("gr_jolt", 0.0)
			if sv > ls + 0.01:
				jolt = 1.0
				burst(model.global_position + Vector3.UP * 0.2, Color(0.4, 0.3, 0.2), 4)
			jolt = maxf(0.0, jolt - get_physics_process_delta_time() * 6.0)
			model.set_meta("gr_sv", sv)
			model.set_meta("gr_jolt", jolt)
			var torso := model.get_node_or_null("Rig/Hips/Torso") as Node3D
			if torso:
				torso.rotation.x += 0.35 * jolt
				torso.rotation.z += sin(_time * 40.0) * 0.15 * jolt
	else:
		model.set_meta("gr_sv", 0.0)
## Grabscher laesst los: Erdbrocken fliegen, Staubring, kurzer Shake (auch direkt aufrufbar)
func grab_break(pos: Vector3) -> void:
	var par := _fx_parent()
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.4, Color(0.42, 0.3, 0.18), 18, 1.0, false))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.3, Color(0.75, 0.65, 0.5), 8, 0.6, true))
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.05, Color(0.55, 0.4, 0.25, 0.8), 2.0, 0.35))
	shake(0.18)
## Erdriss-Ansage am Grabscher-Ziel (0.8 s): Risse wachsen aus der Mitte, Erdbrocken am Rand zittern, dann weg.
var _crack_clump_m: StandardMaterial3D
func grab_crack(pos: Vector3, r: float = 1.5) -> void:
	if FxModels._HL:
		return
	var root := Node3D.new()
	root.name = "GrabCrack"
	_fx_parent().add_child(root)
	lay_on_surface(root, pos, 0.035)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.albedo_color = Color(0.07, 0.03, 0.02, 1.0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(0.9, 0.4, 0.08, 0.5)
	if _crack_clump_m == null:
		_crack_clump_m = FxModels.toon(Color(0.36, 0.25, 0.15))
	var n := 7
	for i in n:
		var a := i * TAU / n + randf_range(-0.25, 0.25)
		var p0 := Vector2(cos(a), sin(a)) * 0.12
		var segs := [[0.12, r * 0.5, 0.0], [r * 0.5, r * 0.95, randf_range(-0.5, 0.5)]]
		for sg: Array in segs:
			var aa: float = a + float(sg[2])
			var p1 := Vector2(cos(aa), sin(aa)) * float(sg[1])
			var mid := (p0 + p1) * 0.5
			var ln := p0.distance_to(p1)
			var w := 0.13 if float(sg[0]) < 0.2 else 0.08
			var b := FxModels.box(root, "Crack", Vector3(w, 0.01, ln), Vector3(mid.x, 0.0, mid.y), cm)
			b.rotation.y = atan2(p1.x - p0.x, p1.y - p0.y)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p0 = p1
	var core := FxModels.cyl(root, "Hole", r * 0.22, r * 0.22, 0.012, Vector3.ZERO, glow)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clumps := Node3D.new()
	clumps.name = "Clumps"
	root.add_child(clumps)
	for i in 8:
		var a := i * TAU / 8.0 + randf_range(-0.2, 0.2)
		var cl := FxModels.sphere(clumps, "Clump", randf_range(0.07, 0.12), Vector3(cos(a) * r * 0.9, 0.04, sin(a) * r * 0.9), _crack_clump_m, Vector3(1.2, 0.7, 1.0))
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.scale = Vector3(0.25, 1.0, 0.25)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw2 := root.create_tween().set_loops(5)
	tw2.tween_property(clumps, "position:y", 0.06, 0.08)
	tw2.tween_property(clumps, "position:y", 0.0, 0.08)
	var tw3 := root.create_tween().set_parallel(true)
	tw3.tween_property(glow, "albedo_color:a", 0.9, 0.7)
	tw3.tween_property(cm, "albedo_color:a", 0.0, 0.25).set_delay(0.8)
	tw3.tween_property(glow, "albedo_color:a", 0.0, 0.25).set_delay(0.8)
	tw3.tween_property(clumps, "scale", Vector3(1.0, 0.01, 1.0), 0.25).set_delay(0.8)
	tw3.chain().tween_callback(root.queue_free)
## Story-Intro: Raum-Ausstattung (Lampen + Lichtkegel, Neon, Dampf, Staub, Nacht-Strasse hinter der Tuer).
## intro.gd: _stage.add_child(Fx.build_intro_dressing())
func build_intro_dressing() -> Node3D:
	var n := Node3D.new()
	n.set_script(load("res://scripts/fx/intro_dressing.gd"))
	return n
## 3D-Titelszene (eigene Kamera/Licht/Env) fuer eine SubViewport im Titel
# ---------------- UI-Looks (opt-in fuer Build) ----------------
const _UiFx := preload("res://scripts/fx/ui_fx.gd")
## Farben (ink/cream/orange/chili/gold/water/herb/panel/panel_hi + Arena a/b/accent/tile_a/tile_b)
func ui_palette(theme_name: String = "kueche") -> Dictionary: return _UiFx.palette(theme_name)
## Gemeinsames Theme (StyleBoxFlat Panel/Button/LineEdit/ProgressBar, Label-Kontur, Fallback-Font fett)
func ui_theme() -> Theme: return _UiFx.theme()
func ui_font() -> Font: return _UiFx.font()
## Shader-Hintergrund als ColorRect (full rect)
func build_menu_bg(theme_name: String = "kueche") -> ColorRect: return _UiFx.menu_bg(theme_name)
## Hintergrund hinter parent an/aus (idempotent, z.B. pro Frame in _draw/_process)
func menu_bg_set(parent: Control, on: bool, theme_name: String = "kueche") -> void: _UiFx.menu_bg_set(parent, on, theme_name)
## Ergebnis-/Pause-Grading hinter parent: mode "gameover" | "versus" (winner_pid -> Rand + Konfetti) | "pause" | "" (weg)
func ui_overlay(parent: Control, mode: String, winner_pid: int = -1) -> Control:
	return _UiFx.overlay(parent, mode, player_color(winner_pid) if winner_pid >= 0 else Color(0, 0, 0, 0))
## Logo "HICKS!" (Toon-Kontur, Extrusion, Glanz) aus _draw()
func draw_logo(ci: CanvasItem, center: Vector2, size: float = 150.0, t: float = 0.0, hic: float = 0.0, text: String = "HICKS!") -> void:
	_UiFx.draw_logo(ci, center, size, t, hic, text)

func build_title_scene() -> Node3D:
	var n := Node3D.new()
	n.name = "TitleScene"
	n.set_script(load("res://scripts/fx/title_scene.gd"))
	return n
## Boss W15 "Wasabi-Wal". animate(model, mouth 0..1, boss_phase): Maul/Sog; Dampf liest phase/steam_r vom Gegner
func build_wasabi_whale(radius: float = 3.2) -> Node3D:
	return FxModels.outline(FxModels.wasabi_whale(radius), FxModels.OL_BOSS)
func animate_wasabi_whale(model: Node3D, mouth: float = 0.0, boss_phase: int = 1) -> void:
	var steam := 0.0
	var suck := mouth
	var o: Node = model.get_parent()
	while o and not ("steam_r" in o):
		o = o.get_parent()
	if o:
		var ph: int = o.get("phase")
		var sr: float = o.get("steam_r")
		if ph == 3 or ph == 4 or sr >= 0.0:
			steam = 1.0
		if ph != 2:
			suck = minf(mouth, 0.09)
	FxModels.animate_wasabi_whale(model, suck, steam, _time, boss_phase)
func build_mint_ghost() -> Node3D: return _cached("mint_ghost", &"_mk_mint_ghost")
func _mk_mint_ghost() -> Node3D:
	var m := FxModels.outline(FxModels.mint_ghost(), FxModels.OL_CHAR)
	m.set_script(load("res://scripts/fx/mint_anim.gd"))
	return m
func animate_mint_ghost(model: Node3D) -> void:
	FxModels.animate_mint_ghost(model, _time)
func animate_mole(model: Node3D, dazed: bool) -> void:
	FxModels.animate_mole(model, dazed, _time)
	if model.has_meta("humanoid"):
		FxModels.animate_zombie(model, 0.0, _time)
func animate_llama(model: Node3D, back: float) -> void:
	if model and model.has_meta("humanoid"):
		FxModels.animate_spitter(model, back, _time)
	else:
		FxModels.animate_llama(model, back, _time)
func animate_frog(model: Node3D, open: float) -> void:
	FxModels.animate_frog(model, open, _time)

# ---------------- Revive (pollt player.alive / revive_progress) ----------------
## Umgefallen + Helfer nah: Boden-Bogen in Spielerfarbe fuellt sich (revive_progress 0..1).
## alive false->true: Lichtsaeule + aufsteigender Heiligenschein + Funken.
var _rev := {}   # instance id -> {"alive": bool, "arc": MeshInstance3D}

func _revive_tick() -> void:
	var seen := {}
	for p in _players:
		if not is_instance_valid(p) or not (p is Node3D) or not ("alive" in p):
			continue
		var id := (p as Node).get_instance_id()
		seen[id] = true
		var alive: bool = p.get("alive")
		var st: Dictionary = _rev.get(id, {"alive": alive, "arc": null})
		var prog := 0.0
		if not alive and p.has_method("revive_progress"):
			prog = clampf(float(p.call("revive_progress")), 0.0, 1.0)
		var arc := st["arc"] as MeshInstance3D
		if prog > 0.01 and not FxModels._HL:
			if not is_instance_valid(arc):
				arc = MeshInstance3D.new()
				arc.name = "ReviveArc"
				arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.albedo_color = player_color(int(p.get("pid"))).lightened(0.3)
				arc.material_override = m
				if not FxModels._HL: arc.mesh = ImmediateMesh.new()
				_fx_parent().add_child(arc)
				st["arc"] = arc
			arc.global_position = (p as Node3D).global_position + Vector3.UP * 0.06
			_arc_mesh(arc.mesh as ImmediateMesh, prog, 1.1 + sin(_time * 10.0) * 0.05)
		elif is_instance_valid(arc):
			arc.queue_free()
			st["arc"] = null
		if alive and not bool(st["alive"]):
			revive_fx(p)
		st["alive"] = alive
		_rev[id] = st
	for id in _rev.keys():
		if not seen.has(id):
			var a = _rev[id]["arc"]
			if is_instance_valid(a):
				(a as Node).queue_free()
			_rev.erase(id)

func _arc_mesh(im: ImmediateMesh, prog: float, r: float) -> void:
	if im == null:
		return   # headless: kein Mesh (Dummy-Renderer)
	im.clear_surfaces()
	var segs := maxi(2, int(40.0 * prog))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in segs + 1:
		var a := -PI * 0.5 + TAU * prog * float(i) / float(segs)
		var d := Vector3(cos(a), 0, sin(a))
		im.surface_add_vertex(d * (r - 0.12))
		im.surface_add_vertex(d * (r + 0.12))
	im.surface_end()

## Revive-Juice: Lichtsaeule + Halo steigt auf + Funken. Auch manuell: Fx.revive_fx(player)
func revive_fx(p: Node3D) -> void:
	var col := player_color(int(p.get("pid"))) if "pid" in p else Color.WHITE
	var pos := p.global_position
	ring(pos + Vector3.UP * 0.1, col.lightened(0.4), 2.2)
	burst(pos + Vector3.UP * 1.2, Color(1, 0.95, 0.7), 14)
	if FxModels._HL:
		return
	var holder := Node3D.new()
	holder.name = "ReviveFx"
	_fx_parent().add_child(holder)
	holder.global_position = pos
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col.lightened(0.2)
	var pillar := FxModels.cyl(holder, "Pillar", 0.55, 0.75, 6.0, Vector3(0, 3.0, 0), m)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := FxModels.torus(holder, "Halo", 0.32, 0.42, Vector3(0, 0.4, 0), FxModels.mat(Color(1, 0.9, 0.4), 0.3, 3.0))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(0.2, 1.0, 0.2), 0.6).from(Vector3(1.3, 0.2, 1.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6).from(0.8)
	tw.tween_property(halo, "position:y", 2.3, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(halo, "rotation:y", TAU, 0.9)
	tw.chain().tween_property(halo, "scale", Vector3.ZERO, 0.35).set_delay(0.3)
	tw.chain().tween_callback(holder.queue_free)

# ---------------- Auto-Juice (haengt sich selbst an Signale) ----------------
const DEATH_WORDS := ["PLOPP!", "BLÖRP!", "PFFT!", "HUST!", "UFF!", "SCHMATZ!"]
var _hook_t := 0.0
var _hicks_count := {}

func _physics_process(delta: float) -> void:
	_boss_arena(delta)
	_blob_tick()
	_ring_tick()
	_chunk_tick(delta)
	_burp_watch()
	_frost_tick(delta)
	_sprint_tick()
	_revive_tick()
	_perk_tick()
	_theme_tick(delta)
	_jump_juice_tick(delta)
	_pad_vis_tick()
	_tier2_vis_tick()
	_elite_tick()
	_fall_cache_tick()
	_hook_t -= delta
	if _hook_t > 0.0:
		return
	_hook_t = 0.25
	_scene_check()
	_scene_prune_tick()
	_players = grp("players").duplicate()
	_mints.clear()
	for e in grp("enemies"):
		if e is Node3D and "AURA_R" in e:
			_mints.append(e)
	for p in _players:
		if p is Node3D and p.has_signal("hiccup") and not p.is_connected("hiccup", _on_hiccup):
			p.connect("hiccup", _on_hiccup)
			if p.has_signal("powerup_changed"):
				p.connect("powerup_changed", _on_powerup.bind(p))
			if p.has_signal("died"):
				p.connect("died", _on_player_died)
		if p is Node3D and p.has_signal("jumped") and not p.is_connected("jumped", _on_player_jumped):
			p.connect("jumped", _on_player_jumped)
		if p is Node3D and p.has_signal("landed") and not p.is_connected("landed", _on_player_landed):
			p.connect("landed", _on_player_landed)
		if p is Node3D and p.has_signal("stomped") and not p.is_connected("stomped", _on_player_stomped):
			p.connect("stomped", _on_player_stomped)
		if p is Node3D and p.has_signal("fell_out") and not p.is_connected("fell_out", _on_player_fell_out):
			p.connect("fell_out", _on_player_fell_out)
		if p is Node3D and p.get_node_or_null("FxBlob") == null:
			blob_shadow(p)
		if p is Node3D and p.get_node_or_null("FxXray") == null and not FxModels._HL:
			(p as Node3D).add_child(FxModels.xray_silhouette(player_color(int(p.get("pid")) if p.get("pid") != null else 0)))
	_ensure_plat_reg()
	_perf_tick()
	_hook_jump_pads()
	_hook_tier2_markers()
	_hook_towers()
	_hook_high_picks()
	var gm := get_tree().get_first_node_in_group("game")
	if gm and gm.has_signal("perk_chosen") and not gm.is_connected("perk_chosen", _on_perk_chosen):
		gm.connect("perk_chosen", _on_perk_chosen)
	if gm and gm.has_signal("arena_changed") and not gm.is_connected("arena_changed", _on_arena_changed):
		gm.connect("arena_changed", _on_arena_changed.bind(gm))
	if gm and "daily_mod" in gm and str(gm.get("daily_mod")) != "" and (str(gm.get("daily_mod")) != _daily_id or (not FxModels._HL and not is_instance_valid(_daily_layer))):
		_on_daily_mod(str(gm.get("daily_mod")))
	if _daily_id == "nachtschicht": _night_lamps()
	if gm and gm.has_signal("vs_round_won") and not gm.is_connected("vs_round_won", _on_vs_round_won):
		gm.connect("vs_round_won", _on_vs_round_won)
	if gm and gm.has_signal("vs_match_won") and not gm.is_connected("vs_match_won", _on_vs_match_won):
		gm.connect("vs_match_won", _on_vs_match_won)
	var wv := get_tree().get_first_node_in_group("waves")
	_theme_check_end(wv)
	if wv and wv.has_signal("boss_spawned") and not wv.is_connected("boss_spawned", _on_boss_spawned):
		wv.connect("boss_spawned", _on_boss_spawned)
	if gm and gm.has_signal("boss_phase_changed") and not gm.is_connected("boss_phase_changed", _on_game_boss_phase):
		gm.connect("boss_phase_changed", _on_game_boss_phase)
	if gm and gm.has_signal("jump_pad_used") and not gm.is_connected("jump_pad_used", _on_jump_pad_used):
		gm.connect("jump_pad_used", _on_jump_pad_used)
	for b in grp("bosses"):
		if b is Node3D and b.has_signal("phase_changed") and not b.is_connected("phase_changed", _on_boss_phase):
			b.connect("phase_changed", _on_boss_phase.bind(b))
	for e in grp("enemies"):
		if e is Node3D and e.has_signal("died") and not e.is_connected("died", _on_enemy_died):
			e.connect("died", _on_enemy_died)
		if e is Node3D and (e.has_meta("elite") or e.is_in_group("elites")) and not e.has_meta("fx_elite"):
			var em = e.get("model")
			if em is Node3D:
				e.set_meta("fx_elite", true)
				_unique_mats(em as Node3D)
				FxModels.outline(em, 0.06, Color(1.0, 0.8, 0.15), true)
				if e.has_meta("gold_elite"):
					_gold_up(em as Node3D)

## Koop "Hicks-Kette": zackiger Blitz zwischen zwei Spielern (Positionen oder Nodes), Farben der beiden pids.
## 3x neu gezackt in 0.27 s, Funken an beiden Enden, kleiner Shake. Core ruft: Fx.chain_lightning(a, b, pid_a, pid_b)
func chain_lightning(a, b, pid_a: int = 0, pid_b: int = 1, col: Color = Color.WHITE) -> void:
	var pa: Vector3 = (a as Node3D).global_position if a is Node3D else a
	var pb: Vector3 = (b as Node3D).global_position if b is Node3D else b
	pa.y += 0.9
	pb.y += 0.9
	var ca := player_color(pid_a) if pid_a >= 0 else col
	var cb := player_color(pid_b) if pid_b >= 0 else col
	burst(pa, ca.lightened(0.4), 10)
	burst(pb, cb.lightened(0.4), 10)
	ring(pa, ca, 1.4)
	ring(pb, cb, 1.4)
	shake(0.18)
	_spawn_bolt(pa, pb, ca, cb)

## Core-Hook 3er/4er-Kette: pts = Array von Vector3/Node3D (Spieler), geschlossener Dreieck/Viereck-Blitz
## + leuchtende Flaeche, Ringe an allen Ecken, Mitte-Explosion. Fx.chain_poly(pts, col)
func chain_poly(pts: Array, col: Color = Color.WHITE, bolts := true) -> void:
	var ps: Array[Vector3] = []
	for p in pts:
		if p is Node3D and is_instance_valid(p):
			ps.append((p as Node3D).global_position + Vector3.UP * 0.9)
		elif p is Vector3:
			ps.append(p as Vector3)
	var n := ps.size()
	if n < 2:
		return
	var c := Vector3.ZERO
	for p: Vector3 in ps:
		c += p
		ring(p, col, 1.6)
		burst(p, col.lightened(0.4), 8)
	c /= float(n)
	burst(c, col.lightened(0.5), 14 + n * 4)
	ring(c, col.lightened(0.3), 2.0 + n)
	shake(0.2 + 0.06 * n)
	for i in (n if bolts else 0):
		if n == 2 and i == 1:
			break
		_spawn_bolt(ps[i], ps[(i + 1) % n], col, col.lightened(0.2))
	if FxModels._HL or n < 3:
		return
	var fill := MeshInstance3D.new()
	fill.name = "ChainFill"
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		for v: Vector3 in [c, ps[i], ps[(i + 1) % n]]:
			im.surface_set_color(Color(col.r, col.g, col.b, 0.35))
			im.surface_add_vertex(Vector3(v.x, 0.08, v.z))
	im.surface_end()
	if not FxModels._HL: fill.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	fill.material_override = m
	_fx_parent().add_child(fill)
	var tw := fill.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45).from(1.0)
	tw.tween_callback(fill.queue_free)

func _spawn_bolt(pa: Vector3, pb: Vector3, ca: Color, cb: Color) -> void:
	if FxModels._HL:
		return
	var holder := Node3D.new()
	holder.name = "ChainBolt"
	_fx_parent().add_child(holder)
	var segs := clampi(int(pa.distance_to(pb) / 0.7), 4, 24)
	var bolts: Array[MeshInstance3D] = []
	for k in 2:   # Kern (weiss) + Huelle (Farbverlauf)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if k == 1 else BaseMaterial3D.BLEND_MODE_MIX
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		holder.add_child(mi)
		bolts.append(mi)
	var tw := holder.create_tween()
	for step in 3:
		tw.tween_callback(_bolt_mesh.bind(bolts, pa, pb, segs, ca, cb))
		tw.tween_interval(0.09)
	tw.tween_callback(holder.queue_free)

func _bolt_mesh(bolts: Array[MeshInstance3D], pa: Vector3, pb: Vector3, segs: int, ca: Color, cb: Color) -> void:
	var pts: Array[Vector3] = []
	var dir := (pb - pa)
	var side := dir.cross(Vector3.UP).normalized()
	for i in segs + 1:
		var f := float(i) / segs
		var off := 0.0 if i == 0 or i == segs else randf_range(-0.45, 0.45) * sin(f * PI)
		pts.append(pa + dir * f + side * off + Vector3.UP * randf_range(-0.15, 0.15) * sin(f * PI))
	for k in bolts.size():
		var w := 0.06 if k == 0 else 0.22
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in pts.size():
			var f := float(i) / segs
			var col := Color(1, 1, 1, 1) if k == 0 else ca.lerp(cb, f) * Color(1, 1, 1, 0.8)
			im.surface_set_color(col)
			im.surface_add_vertex(pts[i] - side * w + Vector3.UP * w * 0.5)
			im.surface_set_color(col)
			im.surface_add_vertex(pts[i] + side * w - Vector3.UP * w * 0.5)
		im.surface_end()
		if not FxModels._HL: bolts[k].mesh = im

func _on_hiccup(p: Node) -> void:
	if not (p is Node3D) or not is_instance_valid(p):
		return
	var p3 := p as Node3D
	var col := player_color(int(p.get("pid")) if p.get("pid") != null else 0)
	var muzzle := p3.find_child("Muzzle", true, false) as Node3D
	var mpos := muzzle.global_position if muzzle else p3.global_position + Vector3.UP * 0.5
	var par := _fx_parent()
	par.add_child(FxBurst3D.flash_light(mpos - Vector3.UP, col.lightened(0.5), 4.0))
	par.add_child(FxBurst3D.make(mpos - Vector3.UP * 0.5, col.lightened(0.3), 6, 0.5, false))
	par.add_child(FxBurst3D.ring(p3.global_position, Color(1, 1, 1, 0.6), 1.2, 0.2))
	_hicks_bubbles(p3.global_position + Vector3.UP * 0.9, col)
	var id := p.get_instance_id()
	_hicks_count[id] = int(_hicks_count.get(id, 0)) + 1
	if _hicks_count[id] % 4 == 1:
		pop_text(p3.global_position, "HICKS!", col)
	cam_punch(int(p.get("pid")) if p.get("pid") != null else 0, 0.06)
	_outline_pulse(p.get("visual") as Node3D, col)
	var av = p.get("aim")
	var aim: Vector3 = av if av is Vector3 else Vector3.FORWARD
	_recoil(p.get("visual") as Node3D, aim)
	_muzzle_cone(p3.global_position + aim * 0.9 + Vector3.UP * 0.9, aim, col)

## Mini-Boss-Wut (Gegner ruft Fx.rage(enemy) unter 40 % HP): roter Rand, Dampfring, Ruck
func rage(e: Node) -> void:
	if not (e is Node3D) or not is_instance_valid(e):
		return
	var e3 := e as Node3D
	var em = e.get("model")
	if em is Node3D and not e.has_meta("fx_rage"):
		e.set_meta("fx_rage", true)
		_unique_mats(em as Node3D)
		FxModels.outline(em, 0.07, Color(1, 0.15, 0.1), true)
		var m3 := em as Node3D
		var s0 := m3.scale
		m3.scale = s0 * 1.25
		m3.create_tween().tween_property(m3, "scale", s0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_fx_parent().add_child(FxBurst3D.ring(e3.global_position + Vector3.UP * 0.1, Color(1, 0.25, 0.1, 0.9), 5.0, 0.4))
	screen_flash(Color(1, 0.1, 0.05), 0.25, 0.25)

## Gold-Elite (meta gold_elite, ab W12): Shader-Goldrand statt flachem Rand + Bodenaura + Funkeln
var _gold_mat: ShaderMaterial
var _gold_aura_mat: StandardMaterial3D
func _gold_up(em: Node3D) -> void:
	if _gold_mat == null:
		_gold_mat = ShaderMaterial.new()
		_gold_mat.shader = load("res://shaders/gold_rim.gdshader")
		_gold_aura_mat = StandardMaterial3D.new()
		_gold_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_gold_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_gold_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_gold_aura_mat.albedo_color = Color(1, 0.75, 0.15, 0.5)
	for n in em.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mats: Array = []
		if mi.material_override is BaseMaterial3D:
			mats.append(mi.material_override)
		elif mi.mesh is ArrayMesh:
			for si in mi.mesh.get_surface_count():
				mats.append(mi.mesh.surface_get_material(si))
		for m in mats:
			if m is BaseMaterial3D and (m as BaseMaterial3D).next_pass is StandardMaterial3D:
				var np := (m as BaseMaterial3D).next_pass as StandardMaterial3D
				if np.albedo_color.is_equal_approx(Color(1.0, 0.8, 0.15)):
					(m as BaseMaterial3D).next_pass = _gold_mat
	if FxModels._HL:
		return
	var aura := FxModels.torus(em, "GoldAura", 0.75, 0.95, Vector3(0, 0.05, 0), _gold_aura_mat)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.create_tween().set_loops().tween_property(aura, "rotation:y", TAU, 2.5).from(0.0)
	var p := CPUParticles3D.new()
	p.amount = 8
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.8
	p.emission_ring_inner_radius = 0.5
	p.emission_ring_height = 0.0
	p.direction = Vector3.UP
	p.spread = 10.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	var sm := SphereMesh.new(); sm.radius = 0.05; sm.height = 0.1; sm.radial_segments = 4; sm.rings = 2
	sm.material = _gold_aura_mat
	if not FxModels._HL: p.mesh = sm
	var cv := Curve.new(); cv.add_point(Vector2(0, 1)); cv.add_point(Vector2(1, 0))
	p.scale_amount_curve = cv
	p.position = Vector3(0, 0.1, 0)
	em.add_child(p)

## Gold-Stampfer-Ansage (0.6 s): Goldscheibe waechst bis r, pulsiert
func elite_tell(e: Node, r: float = 2.8) -> void:
	if FxModels._HL or not (e is Node3D) or not is_instance_valid(e):
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.01; cm.radial_segments = 24; cm.rings = 1
	if not FxModels._HL: mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.8, 0.15, 0.15)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(e as Node3D).add_child(mi)
	mi.position = Vector3(0, 0.04, 0)
	mi.scale = Vector3(0.1, 1, 0.1)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(r, 1, r), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(m, "albedo_color:a", 0.45, 0.6)
	tw.chain().tween_callback(mi.queue_free)

## Gold-Stampfer: Doppelring, Goldfunken, Staub
func elite_stomp(pos: Vector3, r: float = 2.8) -> void:
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.08, Color(1, 0.85, 0.2, 1), r, 0.35))
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.08, Color(1, 1, 0.8, 0.8), r * 0.6, 0.25))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.3, Color(1, 0.8, 0.2), 14, 0.9, true))
	par.add_child(FxBurst3D.flash_light(pos + Vector3.UP, Color(1, 0.8, 0.3), 5.0))

## VERSUS: Rundensieg (Saeule, Ring, Konfetti, Blitz in Spielerfarbe), Match-Sieg (+ victory, Kronen-Ring, Zeitlupe)
func _vs_player(pid: int) -> Node3D:
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p) and p.get("pid") == pid:
			return p as Node3D
	return null
func _on_vs_round_won(pid: int, _wins: Dictionary) -> void:
	if pid < 0:
		screen_flash(Color(0.6, 0.6, 0.65), 0.4, 0.4)
		return
	var col := player_color(pid)
	screen_flash(col, 0.5, 0.45)
	shake(0.3)
	var p := _vs_player(pid)
	if p:
		var pos := p.global_position
		_fx_parent().add_child(FxBurst3D.ring(pos + Vector3.UP * 0.1, Color(col, 0.9), 4.0, 0.5))
		_fx_parent().add_child(FxBurst3D.make(pos + Vector3.UP, col.lightened(0.3), 24, 1.0, false))
		confetti(pos, 50)
		pop_text(pos + Vector3.UP * 2.8, "RUNDE!", col)
func _on_vs_match_won(pid: int, _wins: Dictionary) -> void:
	var col := player_color(maxi(pid, 0))
	screen_flash(Color.WHITE, 0.8, 0.9)
	shake(0.6)
	victory(5.0)
	var p := _vs_player(pid)
	if p:
		var pos := p.global_position
		for i in 3:
			get_tree().create_timer(0.25 * i, true, false, true).timeout.connect(_vs_ring.bind(pos, col, 3.0 + i * 3.0))
		pop_text(pos + Vector3.UP * 3.2, "SIEGER!", col)
	Engine.time_scale = 0.35
	get_tree().create_timer(0.6, true, false, true).timeout.connect(_vs_slowmo_end)
func _vs_ring(pos: Vector3, col: Color, r: float) -> void:
	_fx_parent().add_child(FxBurst3D.ring(pos + Vector3.UP * 0.1, Color(col, 0.9), r, 0.6))
	_fx_parent().add_child(FxBurst3D.ring(pos + Vector3.UP * 0.12, Color(1, 0.85, 0.2, 0.8), r * 0.7, 0.5))
func _vs_slowmo_end() -> void:
	Engine.time_scale = 1.0

## Rueckstoss: Modell kickt entgegen der Zielrichtung, federt zurueck (nur x/z, y gehoert Core)
func _recoil(v: Node3D, aim: Vector3) -> void:
	if v == null or not is_instance_valid(v):
		return
	if v.has_meta("rc_tw"):
		var old = v.get_meta("rc_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	v.position.x = -aim.x * 0.22
	v.position.z = -aim.z * 0.22
	var tw := v.create_tween().set_parallel(true)
	tw.tween_property(v, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "position:z", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	v.set_meta("rc_tw", tw)

## Muendungs-Kegel: 1 gepoolter Kegel pro Spieler, entlang aim gestreckt, 0.09 s
var _muzzles := {}
func _muzzle_cone(pos: Vector3, aim: Vector3, col: Color) -> void:
	if FxModels._HL:
		return
	var key := col.to_html()
	var mi = _muzzles.get(key)
	if not is_instance_valid(mi):
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0; cm.bottom_radius = 0.38; cm.height = 1.0; cm.radial_segments = 8; cm.rings = 1
		if not FxModels._HL: m.mesh = cm
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.albedo_color = Color(col.lightened(0.6), 0.9)
		m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_parent().add_child(m)
		_muzzles[key] = m
		mi = m
	var c3 := mi as MeshInstance3D
	var dir := Vector3(aim.x, 0, aim.z).normalized()
	if dir == Vector3.ZERO:
		dir = Vector3.FORWARD
	c3.global_position = pos + dir * 0.45
	c3.global_basis = Basis(dir.cross(Vector3.UP).normalized(), -dir, -Vector3.UP).orthonormalized()
	c3.scale = Vector3(1.2, 0.9, 1.2)
	c3.visible = true
	var mt2 := c3.material_override as StandardMaterial3D
	mt2.albedo_color.a = 0.9
	var tw := c3.create_tween().set_parallel(true)
	tw.tween_property(c3, "scale", Vector3(0.3, 1.4, 0.3), 0.09)
	tw.tween_property(mt2, "albedo_color:a", 0.0, 0.09)

## Outline-Puls beim Hicksen: eigene Outline-Kopie pro Spieler, kurz dick + Spielerfarbe
func _outline_pulse(v: Node3D, col: Color) -> void:
	if v == null or not is_instance_valid(v):
		return
	var om: StandardMaterial3D = v.get_meta("fx_ol") if v.has_meta("fx_ol") else null
	if om == null:
		for n in v.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if not (mi.mesh is ArrayMesh) or mi.material_override != null:
				continue
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si) as BaseMaterial3D
				if sm and sm.next_pass is StandardMaterial3D:
					if om == null:
						om = (sm.next_pass as StandardMaterial3D).duplicate()
						om.set_meta("base_c", om.albedo_color)
						om.set_meta("base_w", om.grow_amount)
					sm.next_pass = om
		if om == null:
			return
		v.set_meta("fx_ol", om)
	var bc: Color = om.get_meta("base_c")
	var bw: float = om.get_meta("base_w")
	if om.has_meta("tw"):
		var old: Tween = om.get_meta("tw")
		if old and old.is_valid():
			old.kill()
	om.albedo_color = col.lightened(0.5)
	om.grow_amount = bw * 2.6
	var tw := v.create_tween().set_parallel(true)
	tw.tween_property(om, "albedo_color", bc, 0.18)
	tw.tween_property(om, "grow_amount", bw, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	om.set_meta("tw", tw)

## Kamera-Punch: kurzer FOV-Kick der Kamera dieses Spielers
func cam_punch(pid: int, amt: float = 0.06) -> void:
	var inp := get_node_or_null("/root/Inputs")
	var cam: Camera3D = null
	if inp and inp.has_method("camera_of"):
		cam = inp.camera_of(pid)
	if cam == null or not is_instance_valid(cam) or cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return
	var base: float = cam.get_meta("fx_fov", cam.fov)
	cam.set_meta("fx_fov", base)
	var tw0: Tween = cam.get_meta("fx_tw") if cam.has_meta("fx_tw") else null
	if tw0 and tw0.is_valid():
		tw0.kill()
	cam.fov = base * (1.0 - amt)
	var tw: Tween = cam.create_tween()
	tw.tween_property(cam, "fov", base, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cam.set_meta("fx_tw", tw)

## Treffer-Squash: Modell kurz platt druecken und federnd zurueck
func hit_squash(node: Node, amt: float = 0.3) -> void:
	if not (node is Node3D) or not is_instance_valid(node):
		return
	var m: Node3D = null
	if node.get("model") is Node3D:
		m = node.get("model")
	elif node is CollisionObject3D:
		for c in node.get_children():
			if c is Node3D and String(c.name).findn("model") >= 0:
				m = c
				break
	else:
		m = node as Node3D
	if m == null or not is_instance_valid(m):
		return
	if not m.has_meta("fx_scale"):
		m.set_meta("fx_scale", m.scale)
	var base: Vector3 = m.get_meta("fx_scale")
	var tw0: Tween = m.get_meta("fx_sq") if m.has_meta("fx_sq") else null
	if tw0 and tw0.is_valid():
		tw0.kill()
	m.scale = base * Vector3(1.0 + amt, 1.0 - amt, 1.0 + amt)
	var tw: Tween = m.create_tween()
	tw.tween_property(m, "scale", base, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	m.set_meta("fx_sq", tw)

## Konfetti-Regen (Boss-Tod)
func confetti(pos: Vector3, n: int = 120) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = n
	p.lifetime = 2.5
	p.position = pos + Vector3.UP * 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3(0, -6.0, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.particle_flag_rotate_y = true
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.1)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = mt
	if not FxModels._HL: p.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	g.colors = PackedColorArray([Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 0.9, 0.4), Color(0.3, 0.6, 1), Color(0.9, 0.4, 1)])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = g
	_fx_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.5, true, false, true).timeout.connect(p.queue_free)

func _on_enemy_died(e: Node) -> void:
	if not (e is Node3D) or not is_instance_valid(e):
		return
	var e3 := e as Node3D
	var big := float(e.get("radius")) if e.get("radius") != null else 0.6
	if big > 1.5:
		explosion(e3.global_position, big * 2.0)
		pop_text(e3.global_position + Vector3.UP * big, "BESIEGT!", Color(1, 0.9, 0.3))
		confetti(e3.global_position)
		get_tree().create_timer(0.4, true, false, true).timeout.connect(confetti.bind(e3.global_position + Vector3(2, 0, -1), 80))
		return
	_fx_parent().add_child(FxBurst3D.ring(e3.global_position, Color(1, 0.9, 0.5, 0.8), big * 2.5, 0.25))
	var ec = e.get("color")
	var col: Color = ec if ec is Color else Color(1, 0.6, 0.4)
	_fx_parent().add_child(FxBurst3D.make(e3.global_position + Vector3.UP * big, col, 10, 0.7, false))
	_splat(e3.global_position, col, big * 1.3)
	if randf() < 0.5:
		pop_text(e3.global_position, DEATH_WORDS[randi() % DEATH_WORDS.size()], Color(1, 0.95, 0.8))
	shake(0.12)
	hitstop(0.025)

## Boden-Klecks beim Tod in Gegnerfarbe, gepoolt (max 24), verblasst
var _splats: Array = []
var _splat_i := 0
func _splat(pos: Vector3, col: Color, r: float) -> void:
	if FxModels._HL: return
	var mi: MeshInstance3D
	if _splats.size() < 24:
		mi = MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.5; cm.bottom_radius = 0.5; cm.height = 0.01; cm.radial_segments = 10; cm.rings = 1
		if not FxModels._HL: mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_parent().add_child(mi)
		_splats.append(mi)
	else:
		var v = _splats[_splat_i % 24]
		_splat_i += 1
		if not is_instance_valid(v):
			_splats.clear(); _splat_i = 0
			return
		mi = v
	var m2 := mi.material_override as StandardMaterial3D
	m2.albedo_color = Color(col.darkened(0.15), 0.55)
	mi.global_position = Vector3(pos.x, 0.025 + randf() * 0.01, pos.z)
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(r * 0.3, 1, r * 0.3)
	mi.visible = true
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(r * 1.1, 1, r * 0.9), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.0)
	tw.tween_property(m2, "albedo_color:a", 0.0, 1.5)

const ARENA_COL := {"kueche": Color(1, 0.85, 0.5), "nachtmarkt": Color(1, 0.6, 0.2), "eisdiele": Color(0.55, 0.88, 1)}

## Vollbild-Blitz (CanvasLayer + ColorRect), selbst freigebend
## Fotosensitivitaet: hoechstens 1 Vollbild-Blitz pro 0.6 s, max. 45 % Deckkraft (kein Aufschaukeln zu Flackern)
var _sflash_ms := -10000
var _sflash_rect = null   # untyped: kann frei werden
func screen_flash(col: Color, dur := 0.5, a := 0.7) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec()
	a = minf(a, 0.45)
	if now - _sflash_ms < 600:
		# Zu dicht: nicht neu aufblitzen (kein Flackern), aber den laufenden Blitz umfaerben/verlaengern
		if is_instance_valid(_sflash_rect):
			var r := _sflash_rect as ColorRect
			r.color = Color(col, maxf(r.color.a, a * 0.5))
			var tw2 := r.create_tween()
			tw2.tween_property(r, "color:a", 0.0, dur).set_ease(Tween.EASE_OUT)
		return
	_sflash_ms = now
	var layer := CanvasLayer.new()
	layer.layer = 80
	var cr := ColorRect.new()
	cr.color = Color(col, a)
	_sflash_rect = cr
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cr)
	get_tree().root.add_child(layer)
	var tw := cr.create_tween()
	tw.tween_property(cr, "color:a", 0.0, dur).set_ease(Tween.EASE_OUT)
	tw.tween_callback(layer.queue_free)

## Arena-Wechsel: Farbblitz, neue Arena federt aus dem Boden, Ring+Burst in der Mitte
func _on_arena_changed(arena: String, gm: Node) -> void:
	var col: Color = ARENA_COL.get(arena, Color.WHITE)
	screen_flash(col, 0.7, 0.85)
	shake(0.45)
	var an = gm.get("_arena_node")
	if an is Node3D and is_instance_valid(an):
		var a3 := an as Node3D
		a3.scale = Vector3(1.04, 0.05, 1.04)
		var tw := a3.create_tween()
		tw.tween_property(a3, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		var c := a3.global_position + Vector3.UP * 0.2
		_fx_parent().add_child(FxBurst3D.ring(c, Color(col, 0.9), 22.0, 0.6))
		_fx_parent().add_child(FxBurst3D.make(c + Vector3.UP, col, 30, 1.2, false))

## Boss-Intro: Dreifach-Shake (steigend), dunkler Blitz, Bodenring, Modell plopt auf
func _on_boss_spawned(b: Node) -> void:
	if not (b is Node3D):
		return
	var b3 := b as Node3D
	screen_flash(Color(0.08, 0.0, 0.12), 0.9, 0.6)
	for i in 3:
		get_tree().create_timer(0.18 * i + 0.05, true, false, true).timeout.connect(shake.bind(0.3 + 0.2 * i))
	get_tree().create_timer(0.45, true, false, true).timeout.connect(_boss_ring.bind(b3))
	var bm = b.get("model")
	if bm is Node3D and is_instance_valid(bm):
		var m3 := bm as Node3D
		var s0 := m3.scale
		m3.scale = s0 * Vector3(1.3, 0.2, 1.3)
		var tw := m3.create_tween()
		tw.tween_property(m3, "scale", s0, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _boss_ring(b) -> void:
	if not is_instance_valid(b):
		return
	var p := (b as Node3D).global_position + Vector3.UP * 0.15
	_fx_parent().add_child(FxBurst3D.ring(p, Color(1, 0.3, 0.5, 0.9), 9.0, 0.5))
	_fx_parent().add_child(FxBurst3D.ring(p, Color(1, 0.9, 0.4, 0.7), 5.0, 0.35))

func _on_player_died(p: Node) -> void:
	if p is Node3D and is_instance_valid(p):
		pop_text((p as Node3D).global_position, "UAAH!", Color(1, 0.4, 0.3))
		shake(0.5)

## Boss-Phasen: Ringwelle + Licht, P2 Saug-Wirbel, P3 Staub von der Decke
## game.boss_phase_changed(boss, n) (Core) - gleiche Wirkung wie boss.phase_changed, pro Boss+Phase nur einmal.
func _on_game_boss_phase(boss = null, n = 0) -> void:
	if is_instance_valid(boss):
		_on_boss_phase(int(n), boss)

func _on_boss_phase(n: int, b) -> void:
	if not is_instance_valid(b) or not (b is Node3D):
		return
	var b3 := b as Node3D
	if int(b3.get_meta("fx_phase", 1)) >= n:
		return   # schon gezeigt (Boss-Signal UND game-Signal)
	b3.set_meta("fx_phase", n)
	_boss_phase_big(b3, n)
	if FxModels._HL:
		return
	if n == 2 and b3.get_node_or_null("FxVortex") == null:
		b3.add_child(_vortex())
	if n >= 3 and b3.get_node_or_null("FxDust") == null:
		var d := _dust()
		b3.add_child(d)
		d.top_level = true
		d.global_position = Vector3(0, 7.0, 0)

func _vortex() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "FxVortex"
	p.amount = 90
	p.lifetime = 1.2
	p.position = Vector3(0, 0.6, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 9.0
	p.emission_ring_inner_radius = 6.0
	p.emission_ring_height = 0.5
	p.direction = Vector3.UP
	p.spread = 10.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.3
	p.radial_accel_min = -14.0
	p.radial_accel_max = -9.0
	p.tangential_accel_min = 6.0
	p.tangential_accel_max = 9.0
	var m := BoxMesh.new()
	m.size = Vector3(0.06, 0.06, 0.5)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not FxModels._HL: p.mesh = m
	p.particle_flag_align_y = true
	var g := Gradient.new()
	g.set_color(0, Color(0.8, 0.95, 1, 0))
	g.add_point(0.3, Color(0.85, 0.95, 1, 0.7))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = g
	return p

func _dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "FxDust"
	p.amount = 140
	p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(28, 0.2, 16)
	p.direction = Vector3.DOWN
	p.spread = 15.0
	p.gravity = Vector3(0, -4.0, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	var m := BoxMesh.new()
	m.size = Vector3(0.12, 0.12, 0.12)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	if not FxModels._HL: p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(0.75, 0.65, 0.5, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.42, 0.35, 0))
	p.color_ramp = g
	return p

## Hicks-Blasen in Spielerfarbe, steigen aus dem Kopf (Pool, restart statt neu bauen)
var _bubble_mesh: SphereMesh
var _bubble_pool: Array = []  # untyped: may hold freed objects
var _bubble_i := 0
func _bubble_emitter() -> CPUParticles3D:
	if _bubble_mesh == null:
		_bubble_mesh = SphereMesh.new()
		_bubble_mesh.radius = 0.09
		_bubble_mesh.height = 0.18
		_bubble_mesh.radial_segments = 8
		_bubble_mesh.rings = 4
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bubble_mesh.material = mt
	_bubble_pool = _alive(_bubble_pool)
	if _bubble_pool.size() < 8:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.85
		p.amount = 12
		p.lifetime = 0.8
		if not FxModels._HL: p.mesh = _bubble_mesh
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.25
		p.direction = Vector3.UP
		p.spread = 40.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 3.2
		p.gravity = Vector3(0, 1.0, 0)
		p.damping_min = 1.0
		p.damping_max = 2.0
		p.tangential_accel_min = -3.0
		p.tangential_accel_max = 3.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.6))
		cv.add_point(Vector2(0.7, 1.4))
		cv.add_point(Vector2(0.85, 1.7))
		cv.add_point(Vector2(1, 0.0))
		p.scale_amount_curve = cv
		p.color_ramp = Gradient.new()
		_fx_parent().add_child(p)
		_bubble_pool.append(p)
		return p
	_bubble_i = (_bubble_i + 1) % _bubble_pool.size()
	return _bubble_pool[_bubble_i] as CPUParticles3D

func _hicks_bubbles(pos: Vector3, col: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := _bubble_emitter()
	p.global_position = pos
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.add_point(0.35, col.lightened(0.4))
	g.set_color(g.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	p.restart()

# ---------------- Pfefferminz-Frost am Spieler ----------------
var _mints: Array = []
var _frost := {}   # player instance id -> [amount, shell MeshInstance3D, snow CPUParticles3D]
## Sprint: Staubwolken an den Fuessen + Speedlines in Spielerfarbe (lazy pro Spieler, 1 Emitter)
var _sprint := {}
func _sprint_tick() -> void:
	if FxModels._HL:
		return
	for p in _players:
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		var on: bool = p.get("sprinting") == true
		var id: int = p.get_instance_id()
		var em: CPUParticles3D = _sprint.get(id) as CPUParticles3D
		if em == null or not is_instance_valid(em):
			if not on:
				continue
			em = _sprint_emitter(int(p.get("pid")) if p.get("pid") != null else 0)
			(p as Node3D).add_child(em)
			_sprint[id] = em
		em.emitting = on
	for p in _players:
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		var sour: bool = p.get("sour_t") != null and float(p.get("sour_t")) > 0.0
		var sid: int = -p.get_instance_id()
		var se: CPUParticles3D = _sprint.get(sid) as CPUParticles3D
		if se == null or not is_instance_valid(se):
			if not sour:
				continue
			se = _sour_emitter()
			(p as Node3D).add_child(se)
			_sprint[sid] = se
		se.emitting = sour

## Sauer (Gurkenglas): gelbgruene Saeure-Tropfen spritzen vom Kopf
func _sour_emitter() -> CPUParticles3D:
	var e := _sprint_emitter(0)
	e.name = "SourFx"
	e.amount = 12
	e.lifetime = 0.6
	e.position = Vector3(0, 1.3, 0)
	e.spread = 50.0
	e.initial_velocity_min = 1.5
	e.initial_velocity_max = 2.5
	e.gravity = Vector3(0, -6.0, 0)
	e.damping_min = 0.0
	e.damping_max = 0.3
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 1.0, 0.2, 0.95))
	g.set_color(1, Color(0.4, 0.85, 0.15, 0.0))
	e.color_ramp = g
	var m := e.mesh as SphereMesh
	if m:
		m.radius = 0.07
		m.height = 0.18
	return e

func _sprint_emitter(pid: int) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.name = "SprintDust"
	e.amount = 16
	e.lifetime = 0.45
	e.local_coords = false
	e.position = Vector3(0, 0.12, 0)
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = 0.25
	e.direction = Vector3.UP
	e.spread = 60.0
	e.initial_velocity_min = 0.4
	e.initial_velocity_max = 1.2
	e.gravity = Vector3(0, 0.6, 0)
	e.damping_min = 2.0
	e.damping_max = 3.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 1.4))
	e.scale_amount_curve = sc
	var g := Gradient.new()
	var c := player_color(pid)
	g.set_color(0, Color(0.95, 0.88, 0.75, 0.75))
	g.add_point(0.4, Color(c.r, c.g, c.b, 0.5))
	g.set_color(g.get_point_count() - 1, Color(c.r, c.g, c.b, 0.0))
	e.color_ramp = g
	var m := SphereMesh.new()
	m.radius = 0.13
	m.height = 0.26
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	if not FxModels._HL: e.mesh = m
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e

func _frost_tick(dt: float) -> void:
	if _mints.is_empty() and _frost.is_empty():
		var any := false
		for p in _players:
			if is_instance_valid(p) and float(p.get("frost_t") if p.get("frost_t") != null else 0.0) > 0.0:
				any = true
		if not any:
			return
	for p in _players:
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		var p3 := p as Node3D
		var inside := false
		for m in _mints:
			if is_instance_valid(m) and not bool(m.get("dead")):
				var dx: float = (m as Node3D).global_position.x - p3.global_position.x
				var dz: float = (m as Node3D).global_position.z - p3.global_position.z
				var r: float = float(m.get("AURA_R"))
				if dx * dx + dz * dz < r * r:
					inside = true
					break
		var frozen: bool = p3.get("frost_t") != null and float(p3.get("frost_t")) > 0.0
		inside = inside or frozen
		var id: int = p3.get_instance_id()
		var st: Array = _frost.get(id, [])
		if st.is_empty():
			if not inside:
				continue
			st = [0.0, _frost_shell(p3), null]
			_frost[id] = st
		var a: float = st[0]
		a = move_toward(a, (1.6 if frozen else 1.0) if inside else 0.0, dt * (4.0 if frozen else (1.2 if inside else 0.6)))
		st[0] = a
		var shell := st[1] as MeshInstance3D
		if is_instance_valid(shell):
			shell.visible = a > 0.02
			var sm := shell.material_override as StandardMaterial3D
			sm.albedo_color.a = 0.32 * minf(a, 1.0) + (0.2 if a > 1.0 else 0.0)
			var s := 0.9 + a * 0.15 + sin(_time * 7.0) * 0.02
			shell.scale = Vector3(s, s, s)
			var sn := shell.get_node_or_null("Snow") as CPUParticles3D
			if sn:
				sn.emitting = a > 0.3
		if a <= 0.0 and not inside:
			if is_instance_valid(shell):
				shell.queue_free()
			_frost.erase(id)

func _frost_shell(p: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "FxFrost"
	if DisplayServer.get_name() != "headless":
		var sm := SphereMesh.new()
		sm.radius = 0.75
		sm.height = 1.5
		sm.radial_segments = 16
		sm.rings = 8
		if not FxModels._HL: mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.7, 0.95, 1.0, 0.0)
	m.rim_enabled = true
	m.cull_mode = BaseMaterial3D.CULL_BACK
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.75, 0)
	p.add_child(mi)
	if DisplayServer.get_name() != "headless":
		var sn := CPUParticles3D.new()
		sn.name = "Snow"
		sn.amount = 8
		sn.lifetime = 0.8
		sn.local_coords = false
		sn.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sn.emission_sphere_radius = 0.6
		sn.direction = Vector3.UP
		sn.initial_velocity_min = 0.3
		sn.initial_velocity_max = 0.8
		sn.gravity = Vector3(0, -0.5, 0)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.06, 0.06)
		var bmt := StandardMaterial3D.new()
		bmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmt.albedo_color = Color(0.9, 1.0, 1.0)
		bm.material = bmt
		if not FxModels._HL: sn.mesh = bm
		sn.emitting = false
		mi.add_child(sn)
	return mi

# ---------------- Restart-Hygiene ----------------
var _scene_id := 0
var _scene_prune := 0
## Fx ist Autoload: bei reload_current_scene haengen Registry/Dicts noch an der alten Szene
func _scene_check() -> void:
	var cs := get_tree().current_scene
	var sid: int = cs.get_instance_id() if cs else 0
	if sid == _scene_id:
		return
	_scene_id = sid
	_scene_prune = 4   # alte Szene wird verzoegert freigegeben -> ein paar Ticks nachpruenen
	_prune_ids(_hicks_count)
	_prune_ids(_dash_prev)
	_prune_ids(_cam3d_off)

func _scene_prune_tick() -> void:
	if _scene_prune <= 0:
		return
	_scene_prune -= 1
	FxModels.prune_scenery()
	_prune_ids(_hicks_count)
	_prune_ids(_dash_prev)
	_prune_ids(_cam3d_off)

func _prune_ids(d: Dictionary) -> void:
	for id in d.keys():
		if not is_instance_id_valid(int(id)):
			d.erase(id)

# ---------------- Burp-Dash ----------------
var _players: Array = []
var _dash_prev := {}
func _burp_watch() -> void:
	for p in _players:
		if not is_instance_valid(p) or not (p is Node3D) or p.get("dash_t") == null:
			continue
		var d: float = p.get("dash_t")
		var id: int = p.get_instance_id()
		var prev: float = _dash_prev.get(id, 0.0)
		_dash_prev[id] = d
		if d > prev + 0.05:
			var v: Vector3 = p.get("vel") if p.get("vel") is Vector3 else Vector3.ZERO
			burp_cloud((p as Node3D).global_position, v)

var _burp_mesh: SphereMesh
## Gruene Ruelps-Wolke hinter dem Dash: dicke Gasballen, wachsen, driften nach hinten, verblassen
func burp_cloud(pos: Vector3, dash_vel: Vector3) -> void:
	if _burp_mesh == null:
		_burp_mesh = SphereMesh.new()
		_burp_mesh.radius = 0.22
		_burp_mesh.height = 0.4
		_burp_mesh.radial_segments = 8
		_burp_mesh.rings = 4
		var mt := StandardMaterial3D.new()
		mt.vertex_color_use_as_albedo = true
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.roughness = 1.0
		mt.emission_enabled = true
		mt.emission = Color(0.25, 0.4, 0.05)
		_burp_mesh.material = mt
	_fx_parent().add_child(FxBurst3D.ring(pos + Vector3.UP * 0.15, Color(0.75, 1.0, 0.4, 0.85), 2.2, 0.3))
	for pr in get_tree().get_nodes_in_group("fx_props"):
		pr.call("blast", pos, 1.3)
	if DisplayServer.get_name() == "headless":
		return
	var back := -dash_vel.normalized() if dash_vel.length() > 0.1 else Vector3.BACK
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.7
	p.amount = 14
	p.lifetime = 0.9
	p.local_coords = false
	if not FxModels._HL: p.mesh = _burp_mesh
	p.position = pos + Vector3.UP * 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = back + Vector3.UP * 0.3
	p.spread = 35.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.3))
	cv.add_point(Vector2(0.3, 1.2))
	cv.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = cv
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 1.0, 0.45, 0.9))
	g.add_point(0.5, Color(0.6, 0.85, 0.3, 0.6))
	g.set_color(g.get_point_count() - 1, Color(0.45, 0.6, 0.25, 0.0))
	p.color_ramp = g
	_fx_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(1.3, true, false, true).timeout.connect(p.queue_free)

## Lache am Boden (Prop zerbrochen), verblasst nach ~4 s
func prop_puddle(pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	if DisplayServer.get_name() != "headless":
		var cm := CylinderMesh.new()
		cm.top_radius = 1.2
		cm.bottom_radius = 1.2
		cm.height = 0.02
		cm.radial_segments = 16
		cm.rings = 1
		if not FxModels._HL: mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.roughness = 0.1
	m.metallic_specular = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(0.2, 1, 0.2)
	lay_on_surface(mi, pos, 0.025)
	_fx_parent().add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_property(m, "albedo_color:a", 0.0, 1.0)
	tw.tween_callback(mi.queue_free)

# ---------------- Maulwurf-Krater ----------------
var _crater_mat: StandardMaterial3D
## Erdkrater + Erdbrocken-Fontaene beim Eingraben/Auftauchen. big=true beim Auftauchen.
func mole_crater(pos: Vector3, big: bool = false) -> void:
	var par := _fx_parent()
	var root := Node3D.new()
	lay_on_surface(root, pos, 0.03, randf() * TAU)
	par.add_child(root)
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 1.0
	mt.albedo_color = Color(1, 1, 1, 1)
	var hl := DisplayServer.get_name() == "headless"
	var hole := MeshInstance3D.new()
	if not hl:
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0 if big else 0.8
		cm.bottom_radius = cm.top_radius
		cm.height = 0.02
		cm.radial_segments = 14
		cm.rings = 1
		if not FxModels._HL: hole.mesh = cm
	var hm := StandardMaterial3D.new()
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.albedo_color = Color(0.22, 0.14, 0.08, 0.95)
	hm.roughness = 1.0
	hole.material_override = hm
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hole)
	var rim := Color(0.48, 0.33, 0.2)
	var n := 9 if big else 7
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		var r := (1.0 if big else 0.8) + randf_range(-0.05, 0.15)
		var b := MeshInstance3D.new()
		if not hl:
			var bm := BoxMesh.new()
			var sz := randf_range(0.22, 0.38)
			bm.size = Vector3(sz, sz * 0.6, sz)
			if not FxModels._HL: b.mesh = bm
		hm = mt.duplicate()
		hm.albedo_color = rim.darkened(randf_range(0.0, 0.25))
		b.material_override = hm
		b.position = Vector3(cos(a) * r, 0.06, sin(a) * r)
		b.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)
	root.scale = Vector3(0.3, 1, 0.3)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.5)
	tw.tween_property(root, "scale", Vector3(0.01, 0.2, 0.01), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	if hl:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 22 if big else 14
	p.lifetime = 0.9
	p.position = Vector3(pos.x, 0.3, pos.z)
	var m := BoxMesh.new()
	m.size = Vector3(0.14, 0.14, 0.14)
	m.material = _dirt_mat()
	if not FxModels._HL: p.mesh = m
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0 if big else 5.0
	p.gravity = Vector3(0, -18, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.38, 0.22))
	g.set_color(g.get_point_count() - 1, Color(0.35, 0.24, 0.14))
	p.color_ramp = g
	par.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2, true, false, true).timeout.connect(p.queue_free)
	par.add_child(FxBurst3D.make(Vector3(pos.x, 0.4, pos.z), Color(0.7, 0.6, 0.48, 0.7), 8, 0.9, true))
	shake(0.25 if big else 0.12)

func _dirt_mat() -> StandardMaterial3D:
	if _crater_mat == null:
		_crater_mat = StandardMaterial3D.new()
		_crater_mat.vertex_color_use_as_albedo = true
		_crater_mat.roughness = 1.0
	return _crater_mat

# ---------------- Lama-Spucke ----------------
const SPIT_COL := Color(0.72, 0.95, 0.5)

## Spuckbatzen (r ~0.3) mit Glanz + Tropfen-Schweif. Selbst positionieren.
func build_spit_glob() -> Node3D:
	var root := Node3D.new()
	root.name = "SpitGlob"
	var body := FxModels.sphere(root, "Glob", 0.3, Vector3.ZERO, FxModels.toon(SPIT_COL), Vector3(1.0, 0.85, 1.15))
	FxModels.sphere(body, "Shine", 0.09, Vector3(-0.12, 0.14, -0.1), FxModels.mat(Color(1, 1, 1), 0.1, 0.6))
	FxModels.outline(root, FxModels.OL_PICK)
	if DisplayServer.get_name() != "headless":
		var p := CPUParticles3D.new()
		p.name = "Trail"
		p.amount = 14
		p.lifetime = 0.45
		p.local_coords = false
		p.gravity = Vector3(0, -6, 0)
		p.initial_velocity_min = 0.0
		p.initial_velocity_max = 0.4
		var m := SphereMesh.new()
		m.radius = 0.08
		m.height = 0.16
		m.radial_segments = 6
		m.rings = 3
		m.material = FxModels.toon(SPIT_COL.darkened(0.1))
		if not FxModels._HL: p.mesh = m
		var cv := Curve.new()
		cv.add_point(Vector2(0, 1.0))
		cv.add_point(Vector2(1, 0.1))
		p.scale_amount_curve = cv
		root.add_child(p)
	return root

## Wabbel-Pfuetze (Radius r). Ausblenden mit set_spit_puddle_fade(node, 0..1)
func build_spit_puddle(r: float = 1.3) -> Node3D:
	var root := Node3D.new()
	root.name = "SpitPuddle"
	var mi := MeshInstance3D.new()
	mi.name = "Slime"
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2.2, r * 2.2)
	if DisplayServer.get_name() != "headless":
		mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/slime_puddle.gdshader")
	sm.set_shader_parameter("seed", randf() * 100.0)
	mi.material_override = sm
	mi.position.y = 0.035
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root

func set_spit_puddle_fade(node: Node3D, f: float) -> void:
	var mi := node.get_node_or_null("Slime") as MeshInstance3D if node else null
	if mi and mi.material_override is ShaderMaterial:
		(mi.material_override as ShaderMaterial).set_shader_parameter("fade", clampf(f, 0.0, 1.0))
	# einmalig (bzw. nach Versatz > 0,1 m) auf Flaeche legen: Deck/Tier-2 Hoehe, Rampe geneigt
	if mi and node.is_inside_tree():
		var gp := node.global_position
		if not mi.has_meta("fx_fp") or (mi.get_meta("fx_fp") as Vector3).distance_squared_to(gp) > 0.01:
			mi.set_meta("fx_fp", gp)
			mi.top_level = true
			lay_on_surface(mi, gp + Vector3.UP * 0.3, 0.035)

## Platsch beim Aufschlag: Tropfen-Fontaene, Ring, Wort
func spit_splash(pos: Vector3) -> void:
	var par := _fx_parent()
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.2, SPIT_COL, 16, 0.9, false))
	par.add_child(FxBurst3D.ring(pos, Color(SPIT_COL.r, SPIT_COL.g, SPIT_COL.b, 0.8), 2.0, 0.25))
	if randf() < 0.35:
		pop_text(pos, ["PLATSCH!", "SPUCK!", "IHHH!"][randi() % 3], SPIT_COL.lightened(0.3))
	shake(0.08)

# ---------------- Sieg ----------------
## Sieges-Konfetti: 3D ueber jedem Spieler + 2D-Regen ueber den ganzen Screen (dur s)
func victory(dur: float = 6.0) -> void:
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p):
			confetti((p as Node3D).global_position, 90)
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.name = "FxVictory"
	get_tree().root.add_child(layer)
	var vp := get_viewport().get_visible_rect().size
	var p2 := CPUParticles2D.new()
	p2.position = Vector2(vp.x / 2.0, -20)
	p2.amount = 220
	p2.lifetime = 4.0
	p2.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p2.emission_rect_extents = Vector2(vp.x / 2.0, 10)
	p2.direction = Vector2.DOWN
	p2.spread = 25.0
	p2.gravity = Vector2(0, 120)
	p2.initial_velocity_min = 60.0
	p2.initial_velocity_max = 180.0
	p2.angular_velocity_min = -360.0
	p2.angular_velocity_max = 360.0
	p2.angle_min = 0.0
	p2.angle_max = 360.0
	p2.scale_amount_min = 4.0
	p2.scale_amount_max = 9.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	g.colors = PackedColorArray([Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 0.9, 0.4), Color(0.3, 0.6, 1), Color(0.9, 0.4, 1)])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p2.color_initial_ramp = g
	layer.add_child(p2)
	p2.emitting = true
	var tm := get_tree().create_timer(dur, true, false, true)
	tm.timeout.connect(_stop_emit.bind(p2))
	get_tree().create_timer(dur + p2.lifetime + 0.2, true, false, true).timeout.connect(layer.queue_free)

## Versus-Power-up am Spieler: Schild-Blase / Turbo-Funken.
var _shield_mat: StandardMaterial3D
func _on_powerup(kind: String, on: bool, p: Node) -> void:
	if not (p is Node3D) or not is_instance_valid(p): return
	var pn := p as Node3D
	var pos := pn.global_position + Vector3.UP * 0.7
	var col := Color(1.0, 0.85, 0.15) if kind == "turbo" else Color(0.45, 0.95, 1.0)
	var tag := "FxTurbo" if kind == "turbo" else "FxShield"
	var old = pn.get_node_or_null(tag)
	if on:
		ring(pos, col, 3.0)
		burst(pos, col, 10)
		if old != null or FxModels._HL: return
		if kind == "schild":
			if _shield_mat == null:
				_shield_mat = StandardMaterial3D.new()
				_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_shield_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				_shield_mat.albedo_color = Color(0.3, 0.75, 1.0, 0.35)
				_shield_mat.cull_mode = BaseMaterial3D.CULL_FRONT
			var b := MeshInstance3D.new()
			b.name = tag
			var sm := SphereMesh.new(); sm.radius = 0.85; sm.height = 1.7; sm.radial_segments = 20; sm.rings = 10
			if not FxModels._HL: b.mesh = sm
			b.material_override = _shield_mat
			b.position = Vector3.UP * 0.7
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pn.add_child(b)
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector3(1.06, 0.96, 1.06), 0.35).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "scale", Vector3(0.97, 1.04, 0.97), 0.35).set_trans(Tween.TRANS_SINE)
		else:
			var pt := CPUParticles3D.new()
			pt.name = tag
			pt.amount = 18
			pt.lifetime = 0.35
			pt.local_coords = false
			pt.position = Vector3.UP * 0.3
			pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			pt.emission_sphere_radius = 0.35
			pt.direction = Vector3.UP
			pt.spread = 30.0
			pt.initial_velocity_min = 0.5
			pt.initial_velocity_max = 1.5
			pt.gravity = Vector3.ZERO
			pt.scale_amount_min = 0.6
			pt.scale_amount_max = 1.0
			var qm := BoxMesh.new(); qm.size = Vector3(0.08, 0.08, 0.3)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = col
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			qm.material = m
			if not FxModels._HL: pt.mesh = qm
			pn.add_child(pt)
	else:
		if old != null and is_instance_valid(old):
			(old as Node).queue_free()
		if kind == "schild":
			burst(pos, col, 14)
			ring(pos, Color(0.85, 1.0, 1.0), 4.0)
		else:
			burst(pos, col, 6)

## Freed-safe filter (no typed lambda params: crash on Windows/AMD with freed objects)
static func _alive(a: Array) -> Array:
	var out: Array = []
	for v in a:
		if is_instance_valid(v): out.append(v)
	return out

## --- Tages-Mod-Visuals ---
const DAILY_OVERLAY := {"eiszeit": 0, "nachtschicht": 1, "turbo": 2, "glaskanone": 3, "dauerhicks": 4, "gurkenregen": 5}
var _daily_id := ""
var _daily_layer: CanvasLayer
var _daily_rain: CPUParticles3D
func _on_daily_mod(id: String) -> void:
	_daily_id = id
	if FxModels._HL: return
	if is_instance_valid(_daily_layer): _daily_layer.queue_free()
	_daily_layer = CanvasLayer.new()
	_daily_layer.layer = 5
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/daily_overlay.gdshader")
	sm.set_shader_parameter("mode", int(DAILY_OVERLAY.get(id, 4)))
	rect.material = sm
	_daily_layer.add_child(rect)
	_fx_parent().add_child(_daily_layer)
	var fade := rect.create_tween()
	rect.modulate.a = 0.0
	fade.tween_property(rect, "modulate:a", 1.0, 1.2)
	if is_instance_valid(_daily_rain): _daily_rain.queue_free()
	_daily_rain = null
	if id == "eiszeit" or id == "gurkenregen":
		_daily_rain = _weather(id == "gurkenregen")
		_fx_parent().add_child(_daily_rain)
		var gm := get_tree().get_first_node_in_group("game")
		var ar = gm.get_script().get_script_constant_map().get("ARENA") if gm and gm.get_script() else null
		if ar is Rect2:
			_daily_rain.global_position = Vector3((ar as Rect2).get_center().x, 9, (ar as Rect2).get_center().y)

func _weather(pickles: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "DailyWeather"
	p.amount = 60 if pickles else 140
	p.lifetime = 3.0 if pickles else 5.0
	p.preprocess = p.lifetime
	p.position = Vector3(0, 9, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(30, 0.5, 17)
	p.direction = Vector3.DOWN
	p.spread = 8.0
	p.gravity = Vector3(0, -2.0, 0) if pickles else Vector3(0.3, -0.4, 0)
	p.initial_velocity_min = 1.5 if pickles else 0.6
	p.initial_velocity_max = 2.5 if pickles else 1.2
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if pickles:
		var cm := CylinderMesh.new(); cm.top_radius = 0.16; cm.bottom_radius = 0.16; cm.height = 0.04; cm.radial_segments = 8; cm.rings = 1
		m.albedo_color = Color(0.45, 0.78, 0.25)
		cm.material = m
		if not FxModels._HL: p.mesh = cm
		p.particle_flag_rotate_y = true
	else:
		var sp := SphereMesh.new(); sp.radius = 0.05; sp.height = 0.1; sp.radial_segments = 4; sp.rings = 2
		m.albedo_color = Color(1, 1, 1, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sp.material = m
		if not FxModels._HL: p.mesh = sp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Nachtschicht: jede Figur traegt eine warme Kopflampe (1 OmniLight pro Spieler)
func _night_lamps() -> void:
	if FxModels._HL: return
	for p in _players:
		if not (p is Node3D) or not is_instance_valid(p): continue
		var pn := p as Node3D
		if pn.get_node_or_null("FxLamp") != null: continue
		var l := OmniLight3D.new()
		l.name = "FxLamp"
		l.position = Vector3(0, 1.6, 0)
		l.light_color = Color(1.0, 0.85, 0.6)
		l.light_energy = 1.6
		l.omni_range = 5.5
		l.shadow_enabled = false
		pn.add_child(l)

## Partikel-Emitter stoppen (Timer-Callback, gebunden statt Lambda)
func _stop_emit(p) -> void:
	if is_instance_valid(p) and p is CPUParticles3D:
		(p as CPUParticles3D).emitting = false

## --- Themen-Wellen (waves.gd ruft Fx.theme_wave(theme) bei Wellenstart; Signal theme_wave wird NICHT zusaetzlich verbunden) ---
## "zombies": gruener Bodennebel-Overlay + Nebel-Partikel + gruenes Puls-Licht; "geister": kaltes Dimmen + Irrlichter + ruhig gedimmte Arena-Lampen.
## Endet, sobald waves.wave_theme wechselt (naechste normale Welle) oder die Wellen-Node verschwindet.
var _theme := ""
var _theme_layer: CanvasLayer
var _theme_mat: ShaderMaterial
var _theme_nodes: Array = []     # Partikel/Licht (untypisiert, koennen mit der Szene verschwinden)
var _theme_lights: Array = []    # [Light3D, basis_energie]
var _theme_k := 0.0
var _theme_target := 0.0
var _theme_pulse_l = null
func theme_wave(theme: String) -> void:
	# Banner-Text kommt vom HUD-Schild (liest waves.wave_theme); hier nur Atmosphaere + kleiner Shake.
	# Fx.theme_wave muss existieren, damit waves.gd seinen Fallback-pop_text weiter auslaesst.
	var r := _arena_rect()
	var c := r.get_center()
	shake(0.25)
	if theme != "zombies" and theme != "geister":
		return
	if theme == _theme:
		_theme_target = 1.0
		return
	_theme_end(true)
	_theme = theme
	_theme_target = 1.0
	if FxModels._HL:
		return
	_theme_layer = CanvasLayer.new()
	_theme_layer.name = "ThemeWaveLayer"
	_theme_layer.layer = 4   # unter dem Tages-Mod-Overlay (5) und dem HUD
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_theme_mat = ShaderMaterial.new()
	_theme_mat.shader = load("res://shaders/theme_overlay.gdshader")
	_theme_mat.set_shader_parameter("mode", 0 if theme == "zombies" else 1)
	_theme_mat.set_shader_parameter("strength", 0.0)
	rect.material = _theme_mat
	_theme_layer.add_child(rect)
	_fx_parent().add_child(_theme_layer)
	var par := _fx_parent()
	var pc := _theme_particles(theme == "zombies", r)
	par.add_child(pc)
	_theme_nodes.append(pc)
	var l := OmniLight3D.new()
	l.name = "ThemePulse"
	l.light_color = Color(0.45, 1.0, 0.3) if theme == "zombies" else Color(0.5, 0.55, 1.0)
	l.light_energy = 0.0
	l.omni_range = maxf(r.size.x, r.size.y) * 0.8
	l.omni_attenuation = 0.6
	l.shadow_enabled = false
	par.add_child(l)
	l.global_position = Vector3(c.x, 7.0, c.y)
	_theme_nodes.append(l)
	_theme_pulse_l = l
	_theme_lights.clear()
	if theme == "geister":
		var sc := get_tree().current_scene
		if sc:
			for n in sc.find_children("*", "Light3D", true, false):
				if (n is OmniLight3D or n is DirectionalLight3D) and str(n.get_path()).find("/Arena") >= 0:
					_theme_lights.append([n, (n as Light3D).light_energy])

func _arena_rect() -> Rect2:
	var gm := get_tree().get_first_node_in_group("game")
	var ar = gm.get_script().get_script_constant_map().get("ARENA") if gm and gm.get_script() else null
	return ar if ar is Rect2 else Rect2(-30, -17, 60, 34)

## Sofort (hard) oder weich ausblenden; Lampen bekommen ihre Basis-Helligkeit zurueck
func _theme_end(hard := false) -> void:
	_theme_target = 0.0
	if not hard and _theme != "":
		for n in _theme_nodes:
			if is_instance_valid(n) and n is CPUParticles3D: (n as CPUParticles3D).emitting = false
		return
	_theme_restore_lights()
	for n in _theme_nodes:
		if is_instance_valid(n): (n as Node).queue_free()
	_theme_nodes.clear()
	if is_instance_valid(_theme_layer): _theme_layer.queue_free()
	_theme_layer = null
	_theme_mat = null
	_theme_pulse_l = null
	_theme = ""
	_theme_k = 0.0

func _theme_restore_lights() -> void:
	for it: Array in _theme_lights:
		if is_instance_valid(it[0]): (it[0] as Light3D).light_energy = float(it[1])
	_theme_lights.clear()

## pro Frame: Ein-/Ausblenden, Puls, Flackern; Ende pruefen (im Hook-Takt)
func _theme_tick(delta: float) -> void:
	if _theme == "":
		return
	_theme_k = move_toward(_theme_k, _theme_target, delta * (0.8 if _theme_target > 0.0 else 0.6))
	if _theme_target <= 0.0 and _theme_k <= 0.0:
		_theme_end(true)
		return
	var nacht := 0.55 if _daily_id == "nachtschicht" else 1.0   # nicht doppelt abdunkeln
	var pulse := 0.5 + 0.5 * sin(_time * (2.2 if _theme == "zombies" else 1.3))
	if _theme_mat:
		_theme_mat.set_shader_parameter("strength", _theme_k * nacht)
		_theme_mat.set_shader_parameter("pulse", pulse)
	if is_instance_valid(_theme_pulse_l):
		(_theme_pulse_l as OmniLight3D).light_energy = _theme_k * (0.25 + 0.45 * pulse) * (1.0 if _theme == "zombies" else 0.5)
	if _theme == "geister":
		# Ruhiges Abdunkeln statt Lampen-Flackern: frueher fielen ALLE Arena-Lichter (inkl. Sonne) ~3-4x pro
		# Sekunde auf 25 % -> Vollbild-Flackern im fuer Fotosensitivitaet kritischen Bereich (3-30 Hz).
		# Jetzt nur ein sehr langsames, sanftes "Atmen" (+-4 %, ~0.1 Hz).
		var dimf := lerpf(1.0, 0.72 + 0.04 * sin(_time * 0.6), _theme_k)
		for it: Array in _theme_lights:
			if is_instance_valid(it[0]): (it[0] as Light3D).light_energy = float(it[1]) * dimf

func _theme_check_end(wv: Node) -> void:
	if _theme == "" or _theme_target <= 0.0:
		return
	if wv == null or not ("wave_theme" in wv) or str(wv.get("wave_theme")) != _theme:
		_theme_end(false)

func _theme_particles(zombies: bool, r: Rect2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "ThemeMist" if zombies else "ThemeWisps"
	p.position = Vector3(r.get_center().x, 0.25 if zombies else 1.2, r.get_center().y)
	p.amount = 56 if zombies else 48
	p.lifetime = 4.0 if zombies else 5.0
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(r.size.x * 0.5, 0.1 if zombies else 0.8, r.size.y * 0.5)
	p.direction = Vector3(1, 0.1, 0) if zombies else Vector3.UP
	p.spread = 180.0 if zombies else 30.0
	p.gravity = Vector3(0, 0.02, 0) if zombies else Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.15 if zombies else 0.2
	p.initial_velocity_max = 0.45 if zombies else 0.6
	var m := SphereMesh.new()
	m.radius = 1.15 if zombies else 0.13
	m.height = m.radius * (0.6 if zombies else 2.0)
	m.radial_segments = 8
	m.rings = 4
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not zombies:
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.disable_receive_shadows = true
	m.material = mt
	if not FxModels._HL: p.mesh = m
	var g := Gradient.new()
	if zombies:
		g.set_color(0, Color(0.5, 0.85, 0.25, 0.0))
		g.add_point(0.4, Color(0.45, 0.8, 0.2, 0.24))
		g.set_color(g.get_point_count() - 1, Color(0.4, 0.7, 0.2, 0.0))
	else:
		g.set_color(0, Color(0.6, 0.7, 1.0, 0.0))
		g.add_point(0.3, Color(0.75, 0.85, 1.0, 0.9))
		g.set_color(g.get_point_count() - 1, Color(0.6, 0.5, 1.0, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.6))
	cv.add_point(Vector2(1, 1.4 if zombies else 0.4))
	p.scale_amount_curve = cv
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Phasenwechsel-Wumms: Schockwellen-Ringe + Burst, rot/orange Blitzlicht, Bildschirm-Blitz mit Chroma, starker Shake,
## Boss bleibt fuer den Rest des Kampfes "wuetend" (rotes Rand-Gluehen als material_overlay + Dampf-Ventile).
func _boss_phase_big(b3: Node3D, n: int) -> void:
	var par := _fx_parent()
	var pos := b3.global_position
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.1, Color(1.0, 0.45, 0.15, 0.9), 18.0, 0.8))
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.3, Color(1.0, 0.2, 0.1, 0.8), 10.0, 0.5))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 2.0, Color(1.0, 0.4, 0.15), 28, 1.6, false))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 1.0, Color(0.5, 0.45, 0.42), 14, 1.2, true))
	par.add_child(FxBurst3D.flash_light(pos + Vector3.UP * 4.0, Color(1.0, 0.35, 0.1), 16.0))
	shake(0.9)
	if FxModels._HL:
		return
	_phase_flash()
	var m = b3.get("model")
	var root: Node3D = b3
	if is_instance_valid(m) and m is Node3D:
		root = m
	_boss_enrage(root, n)

func _phase_flash() -> void:
	var cl := CanvasLayer.new()
	cl.name = "PhaseFlash"
	cl.layer = 6
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/phase_flash.gdshader")
	sm.set_shader_parameter("strength", 1.0)
	rect.material = sm
	cl.add_child(rect)
	_fx_parent().add_child(cl)
	var tw := cl.create_tween()
	tw.tween_property(sm, "shader_parameter/strength", 0.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(cl.queue_free)

var _rage_mat: ShaderMaterial = null

func _boss_enrage(root: Node3D, n: int) -> void:
	if _rage_mat == null:
		_rage_mat = ShaderMaterial.new()
		_rage_mat.shader = load("res://shaders/boss_rage.gdshader")
	var mat := _rage_mat.duplicate() as ShaderMaterial
	mat.set_shader_parameter("intensity", 0.9 if n <= 2 else 1.2)
	mat.set_shader_parameter("rage_color", Color(1.0, 0.3, 0.06) if n <= 2 else Color(1.0, 0.1, 0.05))
	mat.set_shader_parameter("speed", 4.0 + float(n) * 1.5)
	for gi in root.find_children("*", "MeshInstance3D", true, false):
		(gi as MeshInstance3D).material_overlay = mat
		(gi as MeshInstance3D).set_meta("fx_ov", mat)
	if root.get_node_or_null("FxRageSteam") == null:
		root.add_child(_rage_steam())

func _rage_steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "FxRageSteam"
	p.amount = 36
	p.lifetime = 1.1
	p.position = Vector3(0, 2.6, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 1.6
	p.emission_ring_inner_radius = 1.0
	p.emission_ring_height = 0.2
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.damping_min = 1.0
	p.damping_max = 2.0
	var m := SphereMesh.new()
	m.radius = 0.28
	m.height = 0.56
	m.radial_segments = 8
	m.rings = 4
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.disable_receive_shadows = true
	m.material = mt
	if not FxModels._HL:
		p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.5, 0.3, 0.0))
	g.add_point(0.15, Color(1.0, 0.55, 0.4, 0.55))
	g.set_color(g.get_point_count() - 1, Color(0.85, 0.8, 0.8, 0.0))
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = cv
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Extra-Ebenen (Treppe + Bruecke) mit Collision layer 1, Gruppe "platforms".
## Core baut die Inseln+Rampen; Art ergaenzt begehbare Wege an den Raendern (Mitte bleibt frei).
func _place_art_levels(arena: Node3D, size: Vector2, theme: String) -> void:
	if OS.get_environment("HICKS_VERSUS") == "1" or OS.get_environment("HICKS_NO_LEVELS") == "1":
		return
	var loop = Engine.get_main_loop()
	if loop is SceneTree:
		var gm = (loop as SceneTree).get_first_node_in_group("game")
		if is_instance_valid(gm) and gm.get("versus"):
			return
	var old = arena.get_node_or_null("ArtLevels")
	if is_instance_valid(old):
		old.queue_free()
	var root := Node3D.new()
	root.name = "ArtLevels"
	arena.add_child(root)
	# H=1.7, Steigung ~28 Grad (tan 28 ~ 0.53) -> run >= 3.2
	var h := 1.7
	var width := 2.4
	var span := 12.0
	var stair_run := 3.4
	var thick := 0.3
	if theme == "nachtmarkt":
		# Sued-Bruecke, Treppen nach +Z (zur Mitte)
		var z := -size.y * 0.5 + 3.2
		_add_bridge_span(root, Vector3(0, 0, z), span, h, width, thick, theme, 0.0)
		_add_stairs_body(root, Vector3(-span * 0.5, 0, z), stair_run, h, width, theme, Vector2(0, 1))
		_add_stairs_body(root, Vector3(span * 0.5, 0, z), stair_run, h, width, theme, Vector2(0, 1))
	elif theme == "eisdiele":
		# Ost-Steg, Treppen nach -X (zur Mitte)
		var x := size.x * 0.5 - 3.4
		_add_bridge_span(root, Vector3(x, 0, 0), span, h, width, thick, theme, PI / 2.0)
		_add_stairs_body(root, Vector3(x, 0, -span * 0.5), stair_run, h, width, theme, Vector2(-1, 0))
		_add_stairs_body(root, Vector3(x, 0, span * 0.5), stair_run, h, width, theme, Vector2(-1, 0))
	else:
		# Kueche: Nord-Bruecke, Treppen nach -Z (zur Mitte)
		var z := size.y * 0.5 - 3.2
		_add_bridge_span(root, Vector3(0, 0, z), span, h, width, thick, theme, 0.0)
		_add_stairs_body(root, Vector3(-span * 0.5, 0, z), stair_run, h, width, theme, Vector2(0, -1))
		_add_stairs_body(root, Vector3(span * 0.5, 0, z), stair_run, h, width, theme, Vector2(0, -1))

func _add_bridge_span(root: Node3D, pos: Vector3, length: float, h: float, width: float, thick: float, theme: String, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = "ArtBridge"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = yaw
	body.add_to_group("platforms")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, thick, width)
	cs.shape = bs
	cs.position.y = h - thick * 0.5
	body.add_child(cs)
	var vis := FxModels.bridge_look(length, h, width, thick, theme)
	body.add_child(vis)
	var hx := length * 0.5
	var hz := width * 0.5
	var c := Vector2(pos.x, pos.z)
	# yaw 0: span along X; yaw 90: along Z
	var rect := Rect2(c - Vector2(hx if absf(yaw) < 0.1 else hz, hz if absf(yaw) < 0.1 else hx), Vector2(length if absf(yaw) < 0.1 else width, width if absf(yaw) < 0.1 else length))
	body.set_meta("fx_kind", "span")
	body.set_meta("fx_rect", rect)
	body.set_meta("fx_top", h)
	body.set_meta("size", Vector3(rect.size.x, h, rect.size.y))
	body.set_meta("top", h)
	root.add_child(body)
	_register_plat(rect, h, Rect2(), Vector2.ZERO, Vector2.ZERO, 0.0, body)

func _add_stairs_body(root: Node3D, top_pos: Vector3, run: float, h: float, width: float, theme: String, inward: Vector2) -> void:
	# top_pos = Anschluss an die Bruecke; inward zeigt zur Arena-Mitte (Treppe steigt entgegen inward? 
	# Treppe geht von Boden (top_pos + inward * run) hoch zur Bruecke (top_pos).
	# Local +X = bergab? stairs_look: x=0 am unteren Ende? 
	# stairs_look steps start at x=step_run/2 (first step), growing +X. So local +X is up toward the top? 
	# First step is lowest at small x, last step at x near run is highest. So +X is uphill, x=0 is bottom.
	# We want x=run at the bridge (top_pos), x=0 at the bottom toward the center (inward).
	# So body origin at BOTTOM = top_pos + inward.normalized() * run, rotation so local +X points back to the bridge ( -inward ).
	var dir := inward.normalized()
	var bottom := Vector3(top_pos.x + dir.x * run, 0, top_pos.z + dir.y * run)
	var yaw := atan2(-dir.x, -dir.y)  # local +X = -inward (towards bridge). rotation.y: local -Z is forward; we need local +X in world.
	# Node3D.rotation.y: local +X world = (cos y, 0, -sin y)? Godot Y rotation: +X goes to (cos y, 0, -sin y).
	# We want local +X = -inward = (-dir.x, 0, -dir.y).
	# cos y = -dir.x, -sin y = -dir.y => sin y = dir.y, yaw = atan2(dir.y, -dir.x)
	yaw = atan2(dir.y, -dir.x)
	var body := StaticBody3D.new()
	body.name = "ArtStairs"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = bottom
	body.rotation.y = yaw
	body.add_to_group("platforms")
	var steps := maxi(2, int(ceil(h / 0.22)))
	var rise := h / float(steps)
	var step_run := run / float(steps)
	for i in steps:
		var y := rise * float(i + 1)
		var x := step_run * (float(i) + 0.5)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(step_run, y, width)
		cs.shape = bs
		cs.position = Vector3(x, y * 0.5, 0)
		body.add_child(cs)
	var vis := FxModels.stairs_look(run, h, width, theme)
	body.add_child(vis)
	# height meta: edge = TOP (bridge), axis = inward (down the stairs), run, top
	var edge := Vector2(top_pos.x, top_pos.z)
	var axis := dir
	# bounding rect of stairs footprint
	var a := Vector2(bottom.x, bottom.z)
	var b := edge
	var perp := Vector2(-axis.y, axis.x) * (width * 0.5)
	var rect := Rect2(a, Vector2.ZERO).expand(b)
	rect = Rect2(rect.position, rect.size).grow(0.05)
	# expand by width
	rect = Rect2(a - perp, Vector2.ZERO).expand(a + perp).expand(b - perp).expand(b + perp)
	body.set_meta("fx_kind", "stairs")
	body.set_meta("fx_rect", rect)
	body.set_meta("fx_edge", edge)
	body.set_meta("fx_axis", axis)
	body.set_meta("fx_run", run)
	body.set_meta("fx_top", h)
	body.set_meta("top", h)
	root.add_child(body)
	_register_plat(rect, h, rect, edge, axis, run, body)

func _ensure_plat_reg() -> void:
	var loop = Engine.get_main_loop()
	if not (loop is SceneTree):
		return
	var tree := loop as SceneTree
	for n in tree.get_nodes_in_group("platforms"):
		if not is_instance_valid(n) or not n.has_meta("fx_kind") or n.get_meta("fx_reg", false):
			continue
		n.set_meta("fx_reg", true)
		var rect: Rect2 = n.get_meta("fx_rect") if n.has_meta("fx_rect") else Rect2()
		var top := float(n.get_meta("fx_top", 0.0))
		var edge: Vector2 = n.get_meta("fx_edge") if n.has_meta("fx_edge") else Vector2.ZERO
		var axis: Vector2 = n.get_meta("fx_axis") if n.has_meta("fx_axis") else Vector2.ZERO
		var run := float(n.get_meta("fx_run", 0.0))
		var ramp := rect if str(n.get_meta("fx_kind")) == "stairs" else Rect2()
		_register_plat(rect, top, ramp, edge, axis, run, n)

func _register_plat(rect: Rect2, top: float, ramp: Rect2, edge: Vector2, axis: Vector2, run: float, node: Node) -> void:
	var loop = Engine.get_main_loop()
	if not (loop is SceneTree):
		return
	var gm = (loop as SceneTree).get_first_node_in_group("game")
	if not is_instance_valid(gm) or not ("platforms" in gm):
		return
	var arr = gm.get("platforms")
	if arr is Array:
		arr.append({"rect": rect, "top": top, "ramp": ramp, "edge": edge, "axis": axis, "run": run, "node": node})

# ---------------- Welt-Eliten (world_elite.gd, Gegner) ----------------
## Hooks: world_elite_mark(host, kind, color) ersetzt deren Fallback-Krone; elite_<kind>_tell(host, d) / elite_<kind>(pos, d)
## kommen ZUSAETZLICH zu deren Hazard-Marker + pop_text/ring/burst. d = {"dir": Vector3, "targets": Array[Vector3], "t": Ansagezeit}.
## Eigene Visuals haengen an _fx_parent (nicht an Gegner-Markern, nicht in "hazards") und raeumen sich pro Tick selbst auf:
## Ansage endet, sobald Wirt/Elite weg ist oder elite.state != 1 (Akt, Abbruch, Boss-Phasenwechsel).
const ELITE_ICE := Color(0.55, 0.9, 1.0)
var _elite_tells: Array = []   # [vis, host, elite, kind, t0, dur]
var _elite_marks: Array = []   # [crown, ring, host]
var _elite_mesh := {}

func _elite_unshaded(c: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.disable_receive_shadows = true
	m.render_priority = 1
	return m

func _elite_mi(parent: Node3D, nm: String, key: String, m: Material) -> MeshInstance3D:
	if not _elite_mesh.has(key):
		var mesh: Mesh = null
		match key:
			"torus":
				var t := TorusMesh.new()
				t.inner_radius = 0.9
				t.outer_radius = 1.0
				t.rings = 40
				t.ring_segments = 4
				mesh = t
			"torus_fat":
				var t2 := TorusMesh.new()
				t2.inner_radius = 0.84
				t2.outer_radius = 1.06
				t2.rings = 40
				t2.ring_segments = 4
				mesh = t2
			"disc":
				var c := CylinderMesh.new()
				c.top_radius = 1.0
				c.bottom_radius = 1.0
				c.height = 0.02
				c.radial_segments = 32
				c.rings = 1
				mesh = c
			_:
				var b := BoxMesh.new()
				b.size = Vector3.ONE
				mesh = b
		_elite_mesh[key] = mesh
	var mi := MeshInstance3D.new()
	mi.name = nm
	if not FxModels._HL:
		mi.mesh = _elite_mesh[key]
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _elite_of(host) -> Node:
	if not is_instance_valid(host) or not (host is Node):
		return null
	for c in (host as Node).get_children():
		if c.has_method("steer") and c.get("state") != null and c.get("kind") != null:
			return c
	return null

## Dauer-Kennzeichen: Krone in Weltfarbe + Emblem (Nudelholz/Boeller/Eiskristall) + Bodenreif am Wirt.
func world_elite_mark(host, kind: String = "walze", color: Color = Color.WHITE) -> void:
	if not is_instance_valid(host) or not (host is Node3D):
		return
	var h := host as Node3D
	var vis = h.get("visual")
	var anchor: Node3D = vis as Node3D if vis is Node3D and is_instance_valid(vis) else h
	if anchor.get_node_or_null("FxEliteCrown") != null:
		return
	var r := 0.7
	var rr = h.get("radius")
	if rr is float or rr is int:
		r = float(rr)
	var crown := Node3D.new()
	crown.name = "FxEliteCrown"
	crown.position = Vector3(0, r * 2.0 + 0.5, 0)
	crown.scale = Vector3.ONE * 1.3
	var gold := FxModels.mat(color.lerp(Color(1, 0.85, 0.3), 0.35), 0.35, 1.2)
	var band := FxModels.cyl(crown, "Band", 0.38, 0.34, 0.16, Vector3.ZERO, gold)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 5:
		var a := float(i) * TAU / 5.0
		var sp := FxModels.cyl(crown, "Spike%d" % i, 0.0, 0.09, 0.26, Vector3(cos(a) * 0.32, 0.2, sin(a) * 0.32), gold)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var em := FxModels.mat(color, 0.3, 2.2)
	match kind:
		"walze":
			var pin := FxModels.cyl(crown, "Pin", 0.08, 0.08, 0.62, Vector3(0, 0.3, 0), FxModels.mat(Color(0.85, 0.62, 0.38), 0.7))
			pin.rotation.z = PI / 2
			for sx: float in [-1.0, 1.0]:
				var hd := FxModels.cyl(crown, "Grip", 0.035, 0.035, 0.16, Vector3(sx * 0.38, 0.3, 0), em)
				hd.rotation.z = PI / 2
		"boeller":
			FxModels.cyl(crown, "Cracker", 0.09, 0.09, 0.3, Vector3(0, 0.34, 0), em)
			FxModels.cyl(crown, "Fuse", 0.015, 0.015, 0.14, Vector3(0.03, 0.55, 0), FxModels.mat(Color(0.2, 0.15, 0.1)))
			FxModels.sphere(crown, "Spark", 0.05, Vector3(0.04, 0.63, 0), FxModels.mat(Color(1, 0.9, 0.4), 0.2, 3.0))
		_:
			for k in 3:
				var bar := FxModels.box(crown, "Ice%d" % k, Vector3(0.06, 0.42, 0.06), Vector3(0, 0.36, 0), em)
				bar.rotation.z = float(k) * PI / 3.0
	FxModels.outline(crown, FxModels.OL_CHAR, FxModels.INK, true)
	anchor.add_child(crown)
	var ring := Node3D.new()
	ring.name = "FxEliteRing"
	ring.position = Vector3(0, 0.05, 0)
	h.add_child(ring)
	var ink := _elite_mi(ring, "Under", "torus_fat", _elite_unshaded(Color(FxModels.INK, 0.55)))
	ink.scale = Vector3(r + 0.35, 1.0, r + 0.35)
	var rim := _elite_mi(ring, "Rim", "torus", _elite_unshaded(Color(color, 0.85)))
	rim.scale = Vector3(r + 0.35, 1.0, r + 0.35)
	_elite_marks.append([crown, ring, h])

## ---- Ansagen ----
func elite_walze_tell(host, d = {}) -> void:
	_elite_tell(host, "walze", d)
func elite_boeller_tell(host, d = {}) -> void:
	_elite_tell(host, "boeller", d)
func elite_frost_tell(host, d = {}) -> void:
	_elite_tell(host, "frost", d)

func _elite_tell(host, kind: String, d) -> void:
	if FxModels._HL or not is_instance_valid(host) or not (host is Node3D):
		return
	var dd: Dictionary = d if d is Dictionary else {}
	var h := host as Node3D
	var dur := float(dd.get("t", 0.8))
	var col: Color = Color(1.0, 0.25, 0.15) if kind == "walze" else (Color(1.0, 0.6, 0.1) if kind == "boeller" else ELITE_ICE)
	var root := Node3D.new()
	root.name = "FxEliteTell"
	_fx_parent().add_child(root)
	var hp := h.global_position
	root.global_position = Vector3(hp.x, hp.y + 0.07, hp.z)
	match kind:
		"walze":
			var dir: Vector3 = dd.get("dir", Vector3.FORWARD)
			dir.y = 0.0
			if dir.length() < 0.01:
				dir = Vector3.FORWARD
			var ln := 16.0 * 0.45 + 0.8
			var lane := Node3D.new()
			lane.name = "Lane"
			root.add_child(lane)
			lane.look_at(lane.global_position + dir.normalized(), Vector3.UP)
			var und := _elite_mi(lane, "Under", "box", _elite_unshaded(Color(FxModels.INK, 0.5)))
			und.scale = Vector3(1.6, 0.01, ln + 0.2)
			und.position = Vector3(0, -0.01, -ln * 0.5)
			for sx: float in [-1.0, 1.0]:
				var rail := _elite_mi(lane, "Rail", "box", _elite_unshaded(Color(col.lightened(0.2), 0.95)))
				rail.scale = Vector3(0.12, 0.02, ln)
				rail.position = Vector3(sx * 0.68, 0.01, -ln * 0.5)
			var fill := _elite_mi(lane, "Fill", "box", _elite_unshaded(Color(col, 0.6)))
			fill.scale = Vector3(1.24, 0.015, 0.01)
			for k in 3:
				for sx2: float in [-1.0, 1.0]:
					var ch := _elite_mi(lane, "Chev", "box", _elite_unshaded(Color(1, 0.95, 0.85, 0.9)))
					ch.scale = Vector3(0.1, 0.02, 0.55)
					ch.position = Vector3(sx2 * 0.2, 0.02, -ln * (0.3 + 0.25 * k))
					ch.rotation.y = -sx2 * 0.7
			root.set_meta("fx_len", ln)
		"boeller":
			var tg = dd.get("targets", [])
			if tg is Array:
				for i in (tg as Array).size():
					var tp = tg[i]
					if not (tp is Vector3):
						continue
					var mk := Node3D.new()
					mk.name = "Bomb%d" % i
					root.add_child(mk)
					mk.global_position = (tp as Vector3) + Vector3.UP * 0.07
					_elite_ring_marker(mk, 1.7, col)
		_:
			_elite_ring_marker(root, 3.4, col)
	_elite_tells.append([root, h, _elite_of(h), kind, _time, maxf(dur, 0.1)])

## Hoher Kontrast: dunkler Unterring + heller Rand + wachsende Fuellung (Countdown bis Ausloesung)
func _elite_ring_marker(parent: Node3D, r: float, col: Color) -> void:
	# Ebenen-treue Shader-Marke (Ink-Saum + heller Rand + wachsende Fuellung), 1 Quad pro Flaeche
	var hz := FxModels.hazard_marker(r, col, 1.0, 1.4)
	hz.name = "Hz"
	parent.add_child(hz)
	parent.set_meta("fx_r", r)
	FxModels.hazard_k(hz, 0.0)

func _elite_tick() -> void:
	if _elite_tells.is_empty() and _elite_marks.is_empty():
		return
	var i := 0
	while i < _elite_tells.size():
		var row: Array = _elite_tells[i]
		var vis = row[0]
		var h = row[1]
		var el = row[2]
		var k := (_time - float(row[4])) / float(row[5])
		var alive: bool = is_instance_valid(vis) and is_instance_valid(h) and (h as Node).is_inside_tree() and h.get("dead") != true
		if alive and el != null:
			alive = is_instance_valid(el) and el.get("state") == 1
		if not alive or k > 1.15:
			if is_instance_valid(vis):
				(vis as Node).queue_free()
			_elite_tells.remove_at(i)
			continue
		_elite_tell_upd(vis as Node3D, h as Node3D, str(row[3]), clampf(k, 0.0, 1.0))
		i += 1
	var j := 0
	while j < _elite_marks.size():
		var mr: Array = _elite_marks[j]
		if not is_instance_valid(mr[0]) or not is_instance_valid(mr[2]):
			if is_instance_valid(mr[1]):
				(mr[1] as Node).queue_free()
			_elite_marks.remove_at(j)
			continue
		var cr := mr[0] as Node3D
		cr.rotation.y = _time * 1.6
		# Bodenring auf Flaeche (Deck/Rampe geneigt), nur bei Versatz > 0,1 m
		if is_instance_valid(mr[1]):
			var rg := mr[1] as Node3D
			var hp: Vector3 = (mr[2] as Node3D).global_position
			if not rg.has_meta("fx_fp") or (rg.get_meta("fx_fp") as Vector3).distance_squared_to(hp) > 0.01:
				rg.set_meta("fx_fp", hp)
				rg.top_level = true
				lay_on_surface(rg, hp + Vector3.UP * 0.3, 0.05)
		var hv = (mr[2] as Node).get("dead")
		if hv == true and is_instance_valid(mr[1]):
			(mr[1] as Node3D).visible = false
		j += 1

func _elite_tell_upd(vis: Node3D, h: Node3D, kind: String, k: float) -> void:
	var blink := 0.6 + 0.4 * absf(sin(k * (8.0 + 22.0 * k)))
	if kind == "walze":
		var lane := vis.get_node_or_null("Lane") as Node3D
		if lane == null:
			return
		var ln := float(vis.get_meta("fx_len", 8.0))
		var fill := lane.get_node_or_null("Fill") as MeshInstance3D
		if fill:
			fill.scale.z = maxf(0.01, ln * k)
			fill.position = Vector3(0, 0.005, -ln * k * 0.5)
		for c in lane.get_children():
			if String(c.name).begins_with("Rail") and c is MeshInstance3D:
				((c as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = blink
		return
	if kind == "frost":
		var hp := h.global_position
		vis.global_position = Vector3(hp.x, vis.global_position.y, hp.z)
	var holders: Array = [vis] if vis.has_meta("fx_r") else vis.get_children()
	for hd in holders:
		var hn := hd as Node3D
		if hn == null:
			continue
		var hz = hn.get_node_or_null("Hz")
		if is_instance_valid(hz):
			FxModels.hazard_k(hz, k)
			continue
		var r := float(hn.get_meta("fx_r", 1.0))
		var f := hn.get_node_or_null("Fill") as MeshInstance3D
		if f:
			var s := maxf(0.05, r * k)
			f.scale = Vector3(s, 1.0, s)
			(f.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.3 * k
		var e := hn.get_node_or_null("Edge") as MeshInstance3D
		if e:
			(e.material_override as StandardMaterial3D).albedo_color.a = blink

## ---- Aktionen ----
func elite_walze(pos: Vector3, d = {}) -> void:
	if FxModels._HL:
		return
	var dd: Dictionary = d if d is Dictionary else {}
	var dir: Vector3 = dd.get("dir", Vector3.FORWARD)
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var col := Color(1.0, 0.25, 0.15)
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(pos + Vector3.UP * 0.08, Color(1, 0.85, 0.7, 0.9), 1.9, 0.25))
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.1, Color(0.75, 0.62, 0.45), 12, 0.9, true))
	# Staubschleppe entlang des Sturmlaufs (1 Emitter, folgt per Tween), Aufprall am Ende
	var p := CPUParticles3D.new()
	p.name = "FxWalzeTrail"
	p.amount = 12 if FxBurst3D.lite() else 22
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	if not FxModels._HL: p.mesh = FxBurst3D._mesh(true, 0.7)
	p.scale_amount_curve = FxBurst3D._curve(true)
	p.color_ramp = FxBurst3D._grad(Color(0.78, 0.66, 0.5, 0.85))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("fx_budgeted", true)
	par.add_child(p)
	p.global_position = pos + Vector3.UP * 0.3
	var end := pos + dir * (16.0 * 0.45)
	var tw := p.create_tween()
	tw.tween_property(p, "global_position", end + Vector3.UP * 0.3, 0.45)
	tw.tween_callback(_walze_impact.bind(p, end, col))
	tw.tween_interval(0.7)
	tw.tween_callback(p.queue_free)

func _walze_impact(p, end: Vector3, col: Color) -> void:
	if is_instance_valid(p) and p is CPUParticles3D:
		(p as CPUParticles3D).emitting = false
	var par := _fx_parent()
	par.add_child(FxBurst3D.ring(end + Vector3.UP * 0.08, Color(col, 0.9), 2.2, 0.3))
	par.add_child(FxBurst3D.make(end + Vector3.UP * 0.2, Color(0.8, 0.68, 0.5), 14, 1.1, true))
	_hit_sparks(end + Vector3.UP * 0.6)
	shake(0.15)

func elite_boeller(pos: Vector3, d = {}) -> void:
	if FxModels._HL:
		return
	var dd: Dictionary = d if d is Dictionary else {}
	var tg = dd.get("targets", [])
	if not (tg is Array):
		return
	var par := _fx_parent()
	for tp in tg:
		if not (tp is Vector3):
			continue
		var at := tp as Vector3
		par.add_child(FxBurst3D.make(at + Vector3.UP * 0.4, Color(1.0, 0.55, 0.1), 24, 1.1, false))
		par.add_child(FxBurst3D.make(at + Vector3.UP * 0.5, Color(1.0, 0.95, 0.4), 10, 1.4, false))
		par.add_child(FxBurst3D.make(at + Vector3.UP * 0.3, Color(0.3, 0.27, 0.3, 0.8), 8, 0.8, true))
		par.add_child(FxBurst3D.flash_light(at, Color(1.0, 0.6, 0.2), 4.5))
		_scorch(at, 1.5)

func _scorch(at: Vector3, r: float) -> void:
	var sc := Node3D.new()
	sc.name = "FxScorch"
	_fx_parent().add_child(sc)
	sc.global_position = at + Vector3.UP * 0.035
	var m := _elite_unshaded(Color(0.08, 0.05, 0.05, 0.45))
	var mi := _elite_mi(sc, "Disc", "disc", m)
	mi.scale = Vector3(r, 1.0, r)
	var tw := sc.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 1.4).set_delay(0.6)
	tw.tween_callback(sc.queue_free)

func elite_frost(pos: Vector3, d = {}) -> void:
	if FxModels._HL:
		return
	var par := _fx_parent()
	par.add_child(FxBurst3D.make(pos + Vector3.UP * 0.4, Color(0.85, 0.97, 1.0), 16, 1.2, false))
	var holder := Node3D.new()
	holder.name = "FxFrostNova"
	par.add_child(holder)
	holder.global_position = pos + Vector3.UP * 0.05
	var frost := _elite_unshaded(Color(0.8, 0.95, 1.0, 0.55))
	var disc := _elite_mi(holder, "Frost", "disc", frost)
	disc.scale = Vector3(0.5, 1.0, 0.5)
	var shard_m := FxModels.mat(Color(0.75, 0.93, 1.0), 0.1, 0.9)
	var n := 7 if FxBurst3D.lite() else 10
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(3.4, 1.0, 3.4), 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(frost, "albedo_color:a", 0.0, 0.7).set_delay(0.35)
	for i in n:
		var a := float(i) * TAU / float(n) + randf_range(-0.15, 0.15)
		var sh := MeshInstance3D.new()
		sh.name = "Shard%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.13
		cm.height = randf_range(0.5, 0.85)
		cm.radial_segments = 4
		cm.rings = 1
		if not FxModels._HL:
			sh.mesh = cm
		sh.material_override = shard_m
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(sh)
		var out := Vector3(cos(a), 0, sin(a))
		sh.position = out * 0.4
		sh.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
		sh.scale = Vector3.ONE * 0.2
		tw.tween_property(sh, "position", out * randf_range(2.2, 3.2) + Vector3.UP * 0.2, 0.25).set_ease(Tween.EASE_OUT)
		tw.tween_property(sh, "scale", Vector3.ONE, 0.18)
		tw.tween_property(sh, "scale", Vector3.ZERO, 0.3).set_delay(0.55)
	tw.chain().tween_callback(holder.queue_free)
