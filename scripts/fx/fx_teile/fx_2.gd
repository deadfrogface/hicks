extends "res://scripts/fx/fx_teile/fx_1.gd"
## Teil 2 von res://scripts/fx/fx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/fx/fx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

func build_chili() -> Node3D: return FxModels.outline(FxModels.chili(), OL_DROP)
func build_gurke() -> Node3D: return _drop_fx(FxModels.outline(FxModels.gurke(), OL_DROP_S), Color(0.45, 1.0, 0.25), 0.8)
func build_turbo() -> Node3D: return _drop_fx(FxModels.outline(FxModels.turbo(), OL_DROP_S), Color(1.0, 0.88, 0.29), 0.8)
func build_schild() -> Node3D: return _drop_fx(FxModels.schild(), Color(0.48, 0.94, 1.0), 0.8)
func build_water() -> Node3D: return FxModels.outline(FxModels.water(), OL_DROP)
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

func _on_player_stomped(p, fall_speed = 0.0) -> void:
	if is_instance_valid(p) and p is Node3D:
		var pos: Vector3 = (p as Node3D).global_position
		stomp(pos, float(fall_speed))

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
