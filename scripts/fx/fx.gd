extends "res://scripts/fx/fx_teile/fx_3.gd"
## Aufgeteilt in 3 Teile unter res://scripts/fx/fx_teile (Vererbungskette, Code nur verschoben).
## Autoload "Fx": Screenshake, Partikel, Hit-Flash und Draw-Helfer.
## Alles per Code, keine Assets.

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

func _physics_process(delta: float) -> void:
	_boss_arena(delta)
	_blob_tick()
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
