extends "res://scripts/fx/fx_teile/fx_2.gd"
## Teil 3 von res://scripts/fx/fx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/fx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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
func animate_pretzel(model: Node3D, state: int = 0, rage: int = 0) -> void:
	FxModels.animate_pretzel(model, state, rage, _time)
func animate_grillmeister(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_grillmeister(model, state, rage, _time)
func animate_suppenkasper(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_suppenkasper(model, state, rage, _time)
func animate_zausel(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_zausel(model, state, rage, _time)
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
func animate_eiskoenig(model: Node3D, state: int = 0, rage: float = 0.0) -> void:
	FxModels.animate_eiskoenig(model, state, rage, _time)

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

func _on_player_jumped(p) -> void:
	if is_instance_valid(p) and p is Node3D:
		jump_dust((p as Node3D).global_position)
		_juice_set(p, "up")

func _on_player_landed(p, fall_speed = 0.0) -> void:
	if is_instance_valid(p) and p is Node3D:
		land_dust((p as Node3D).global_position, clampf(absf(float(fall_speed)) / 12.0, 0.4, 1.8))
		_juice_set(p, "land", clampf(absf(float(fall_speed)) / 12.0, 0.4, 1.8))
func animate_diaphragm(model: Node3D, rage: float) -> void:
	if model and model.has_meta("humanoid"):
		FxModels.animate_doener_boss(model, rage, _time)
	else:
		FxModels.animate_diaphragm(model, rage, _time)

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

## Vollbild-Blitz (CanvasLayer + ColorRect), selbst freigebend
func screen_flash(col: Color, dur := 0.5, a := 0.7) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.layer = 80
	var cr := ColorRect.new()
	cr.color = Color(col, a)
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
## "zombies": gruener Bodennebel-Overlay + Nebel-Partikel + gruenes Puls-Licht; "geister": kaltes Dimmen + Irrlichter + flackernde Arena-Lampen.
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
		var fl := 1.0
		var ph := fmod(_time * 7.3, 6.0)
		if ph < 0.18 or (ph > 2.6 and ph < 2.72) or (ph > 4.1 and ph < 4.16):
			fl = 0.25
		var dimf := lerpf(1.0, 0.7 * fl, _theme_k)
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
