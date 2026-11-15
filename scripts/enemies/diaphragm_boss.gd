extends "res://scripts/enemies/enemy_base.gd"
## Boss "Der untote Dönermann": riesiger Zombie-Imbisswirt mit Dönerspieß (Modell: FxModels.doener_boss).
## Phasen: KRAMPF (Schockwellen-Ringe am Boden), EINATMEN (saugt Spieler an), AUSATMEN (Wolkenfaecher), Minions.
const Cloud := preload("res://scripts/enemies/cough_cloud.gd")
const Tray := preload("res://scripts/enemies/falling_tray.gd")

signal phase_changed(n: int)
enum P { IDLE, SPASM, INHALE, EXHALE, SPAWN, SLAM, TELL }
const TELL_TIME := 0.85
var tell_next := P.IDLE
var tell_label: Label3D
var phase := P.IDLE
var ptimer := 2.0
var rings: Array = []  # [radius, hit_set, MeshInstance3D]
var pulse := 0.0
var level := 1
var player_scale := 1.0
var dmg_mult := 1.0   # Solo 0.7 (setzt waves.gd)
var spawner: Node = null
var membrane: MeshInstance3D
var mouth: MeshInstance3D
var bar: Label3D
var slam_from := Vector3.ZERO
var slam_to := Vector3.ZERO
var slam_hop := 0.0
const SLAM_TIME := 1.1
var boss_name := "DER UNTOTE DÖNERMANN"
var boss_phase := 1        # 1: Krampf, 2: Saug-Phase, 3: Kantinen-Beben
var quake_cd := 2.0
var phase_pause := 0.0
var _mark: Node3D = null   # Slam-Zielmarke am Boden (bleibt bis zum Einschlag)
var _mark_mat: StandardMaterial3D

func _init() -> void:
	max_hp = 60.0
	speed = 1.4
	radius = 3.0
	contact_damage = 1.5
	color = Color(0.55, 0.7, 0.4)
	score = 500

func _ready() -> void:
	add_to_group("bosses")
	knock_mult = 0.05
	max_hp = (150.0 + 80.0 * (level - 1)) * player_scale
	super()
	collision_mask = 1
	sfx("boss")
	fx_shake(12.0)

func build_visual() -> void:
	if use_model("build_diaphragm", [radius]):
		_make_bar()
		return
	membrane = part(sphere(radius), Vector3(0, radius * 0.7, 0), color, Vector3(1.4, 0.7, 1.0))
	for i in 7:
		var rib := part(BoxMesh.new(), Vector3(-2.7 + i * 0.9, radius * 0.7, 0), color.lightened(0.25), Vector3(0.15, radius * 1.3, radius * 1.9))
		rib.rotation.z = (i - 3) * 0.08
	part(sphere(0.5), Vector3(-1.0, radius * 1.1, radius * 0.85), Color.WHITE)
	part(sphere(0.5), Vector3(1.0, radius * 1.1, radius * 0.85), Color.WHITE)
	part(sphere(0.25), Vector3(-1.0, radius * 1.1, radius * 0.85 + 0.4), Color.BLACK)
	part(sphere(0.25), Vector3(1.0, radius * 1.1, radius * 0.85 + 0.4), Color.BLACK)
	mouth = part(sphere(0.5), Vector3(0, radius * 0.5, radius * 0.95), Color(0.25, 0.02, 0.05))
	_make_bar()

func _make_bar() -> void:
	bar = Label3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.position = Vector3(0, radius * 2.2, 0)
	bar.font_size = 64
	bar.pixel_size = 0.01
	bar.modulate = Color(1, 0.4, 0.5)
	bar.outline_size = 12
	add_child(bar)

func think(delta: float) -> Vector3:
	_check_boss_phase()
	if phase_pause > 0.0:
		phase_pause -= delta
		pulse = 1.0
		return Vector3.ZERO
	if boss_phase >= 3: _quake(delta)
	ptimer -= delta
	pulse = maxf(pulse - delta * 3.0, 0.0)
	_update_rings(delta)
	_update_mark()
	var p := nearest_player()
	var move := to_player(p).normalized() * speed if p else Vector3.ZERO
	match phase:
		P.IDLE:
			if ptimer <= 0: _next_phase()
			return move
		P.TELL:
			# Ansage: Boss blinkt, Symbol ueber dem Kopf, dann Angriff
			pulse = 0.5 + 0.5 * sin(ptimer * 40.0)
			if fmod(ptimer, 0.15) < delta: flash = 0.08
			if tell_label:
				tell_label.visible = true
				tell_label.scale = Vector3.ONE * (1.0 + 0.3 * (1.0 - ptimer / TELL_TIME))
			if ptimer <= 0:
				if tell_label: tell_label.visible = false
				_start_phase(tell_next)
			return Vector3.ZERO
		P.SPASM:
			if ptimer <= 0:
				_next_phase()
			elif fmod(ptimer, ring_interval()) < delta:
				_spawn_ring()
			return Vector3.ZERO
		P.INHALE:
			for pl in alive_players():
				var pull := flat(global_position - pl.global_position).normalized()
				if pl is CharacterBody3D:
					pl.velocity += pull * (40.0 if boss_phase < 2 else 70.0) * delta
				else:
					pl.global_position += pull * 4.0 * delta
			if ptimer <= 0:
				phase = P.EXHALE
				ptimer = 0.6
				sfx("burp")
				fx_shake(10.0)
				for i in 16:
					var c := Cloud.new()
					var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0 + t)
					c.vel = d * 9.0
					c.life = 2.5
					get_parent().add_child(c)
					c.global_position = global_position + d * radius + Vector3.UP
			return Vector3.ZERO
		P.EXHALE:
			if ptimer <= 0: _next_phase()
			return Vector3.ZERO
		P.SPAWN:
			if ptimer <= 0: _next_phase()
			return move * 0.5
		P.SLAM:
			# Der Dönermann springt auf einen Spieler und knallt auf den Boden.
			var k := clampf(1.0 - ptimer / SLAM_TIME, 0.0, 1.0)
			var pos := slam_from.lerp(slam_to, k)
			global_position = Vector3(pos.x, global_position.y, pos.z)
			slam_hop = sin(k * PI) * 5.0
			visual.position.y = slam_hop
			if ptimer <= 0:
				visual.position.y = 0.0
				slam_hop = 0.0
				fx_shake(18.0)
				call_al("Fx", "explosion", [global_position, 4.0])
				call_al("Inputs", "rumble_event_all", ["boss_stomp"])
				call_al("Fx", "pop_text", [global_position + Vector3.UP * 7.0, "GRAAAH!", Color(0.7, 1, 0.4)])
				sfx("explode")
				for pl in alive_players():
					if to_player(pl).length() < radius + 1.5:
						hurt_player(pl, (1.5) * dmg_mult, self)
				_clear_mark()
				_spawn_ring()
				if boss_phase >= 3: _spawn_ring_delayed(0.25)
				_next_phase()
			return Vector3.ZERO
	return move

func _physics_process(delta: float) -> void:
	contact_damage = 0.0 if phase == P.SLAM else 1.5 * dmg_mult
	super(delta)

func _check_boss_phase() -> void:
	var want := 1
	if hp < max_hp * 0.66: want = 2
	if hp < max_hp * 0.33: want = 3
	if want <= boss_phase: return
	boss_phase = want
	phase_pause = 1.2
	phase = P.IDLE
	if tell_label: tell_label.visible = false
	ptimer = 0.5
	visual.position.y = 0.0
	fx_shake(20.0)
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 7.5, "PHASE %d!" % boss_phase, Color(1, 0.3, 0.4)])
	call_al("Sfx", "music_boss_phase", [boss_phase])
	sfx("boss")
	phase_changed.emit(boss_phase)
	if boss_phase == 2:
		phase_pause = 0.6
		_tell(P.INHALE)   # sofort alle ansaugen

func _quake(delta: float) -> void:
	quake_cd -= delta
	if quake_cd > 0: return
	quake_cd = randf_range(2.2, 3.2) + 0.3 * maxi(0, alive_players().size() - 1)
	fx_shake(10.0)
	sfx("explode")
	call_al("Inputs", "rumble_event_all", ["boss_stomp", 0.6])
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 7.0, "BEBEN!", Color(1, 0.8, 0.3)])
	var targets := alive_players()
	var n := (1 if targets.size() <= 1 else 1) + targets.size()
	for i in n:
		var tr := Tray.new()
		var c: Vector3
		if targets.size() > 0 and i < targets.size():
			var tp: Node3D = targets[i % targets.size()]
			c = tp.global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
		else:
			c = Vector3(randf_range(arena.position.x, arena.end.x), 0, randf_range(arena.position.y, arena.end.y))
		c.x = clampf(c.x, arena.position.x + 1, arena.end.x - 1)
		c.z = clampf(c.z, arena.position.y + 1, arena.end.y - 1)
		c.y = 0.0
		tr.fall_time = randf_range(0.9, 1.4)
		tr.damage *= dmg_mult
		get_parent().add_child(tr)
		tr.global_position = c

func rage() -> float:
	return clampf(1.0 - hp / max_hp, 0.0, 1.0)

func ring_interval() -> float:
	return 0.6 if boss_phase < 3 else 0.35

func _spawn_ring_delayed(d: float) -> void:
	get_tree().create_timer(d).timeout.connect(_ring_if_alive)

func _ring_if_alive() -> void:
	if not dead: _spawn_ring()

func _next_phase() -> void:
	var opts := [P.SPASM, P.SPASM, P.SPAWN]
	if boss_phase >= 2: opts += [P.INHALE, P.INHALE, P.SLAM]
	if boss_phase >= 3: opts += [P.SLAM, P.SPASM]
	_tell(opts.pick_random())

## Angriff 0,6 s vorher ansagen.
func _tell(ph: int) -> void:
	tell_next = ph
	phase = P.TELL
	ptimer = TELL_TIME
	var txt := "!"
	var col := Color(1, 0.3, 0.3)
	match ph:
		P.SPASM:
			txt = "((!))"
			call_al("Fx", "ring", [Vector3(global_position.x, 0.1, global_position.z), Color(1, 0.5, 0.6), radius + 1.0])
		P.INHALE:
			txt = "<< SAUG >>"
			col = Color(0.5, 0.8, 1)
		P.SPAWN:
			txt = "+ + +"
			col = Color(0.6, 1, 0.5)
		P.SLAM:
			txt = "HICKS!?"
			_lock_slam_target()
	if tell_label == null:
		tell_label = Label3D.new()
		tell_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tell_label.position = Vector3(0, radius * 2.7, 0)
		tell_label.font_size = 96
		tell_label.pixel_size = 0.012
		tell_label.outline_size = 16
		tell_label.no_depth_test = true
		add_child(tell_label)
	tell_label.text = txt
	tell_label.modulate = col
	tell_label.visible = true
	sfx("hicks")

func _lock_slam_target() -> void:
	slam_from = global_position
	var tp := nearest_player()
	slam_to = Vector3(tp.global_position.x, 0, tp.global_position.z) if tp else global_position
	var a := arena.grow(-radius)
	slam_to.x = clampf(slam_to.x, a.position.x, a.end.x)
	slam_to.z = clampf(slam_to.z, a.position.y, a.end.y)
	call_al("Fx", "ring", [slam_to + Vector3.UP * 0.1, Color(1, 0.2, 0.3), radius + 1.5])
	_make_mark()

## Slam-Telegraph: rote Scheibe am Zielpunkt, fuellt sich bis zur Landung, blinkt schneller.
## Hook (optional): Fx.build_boss_target(r) -> Node3D, Fx.animate_boss_target(m, k 0..1)
func _make_mark() -> void:
	_clear_mark()
	var r := radius + 1.5
	var f := al("Fx")
	if f and f.has_method("build_boss_target"):
		var v = f.build_boss_target(r)
		if v is Node3D: _mark = v
	if _mark == null:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.02; cm.radial_segments = 32
		mi.mesh = cm
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.albedo_color = Color(1, 0.2, 0.3, 0.3)
		_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = _mark_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark = mi
	_mark.top_level = true
	add_child(_mark)
	_mark.global_position = Vector3(slam_to.x, 0.04, slam_to.z)

func _update_mark() -> void:
	if _mark == null or not is_instance_valid(_mark): return
	var k := 0.0
	if phase == P.TELL: k = 0.35 * (1.0 - clampf(ptimer / TELL_TIME, 0.0, 1.0))
	elif phase == P.SLAM: k = 0.35 + 0.65 * clampf(1.0 - ptimer / SLAM_TIME, 0.0, 1.0)
	else:
		_clear_mark()
		return
	var sc := 0.25 + 0.75 * k
	_mark.scale = Vector3(sc, 1.0, sc)
	if _mark_mat: _mark_mat.albedo_color.a = 0.2 + 0.4 * absf(sin(t * (6.0 + 18.0 * k)))
	fx_anim_on(_mark, k)

func fx_anim_on(m: Node3D, k: float) -> void:
	var f := al("Fx")
	if f and f.has_method("animate_boss_target") and _mark_mat == null: f.animate_boss_target(m, k)

func _clear_mark() -> void:
	if _mark and is_instance_valid(_mark): _mark.queue_free()
	_mark = null
	_mark_mat = null

func _start_phase(ph: int) -> void:
	phase = ph
	match phase:
		P.SPASM: ptimer = 2.4
		P.INHALE: ptimer = 1.8
		P.SLAM:
			ptimer = SLAM_TIME
			slam_from = global_position
			call_al("Fx", "ring", [slam_to + Vector3.UP * 0.1, Color(1, 0.2, 0.3), radius + 1.5])
		P.SPAWN:
			ptimer = 1.2
			if spawner and spawner.has_method("spawn_minions"):
				spawner.spawn_minions(global_position, 2 + level)

func _spawn_ring() -> void:
	pulse = 1.0
	sfx("hicks")
	fx_shake(6.0)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 48
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.5, 0.6, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.top_level = true
	add_child(mi)
	mi.global_position = Vector3(global_position.x, 0.2, global_position.z)
	rings.append([radius, {}, mi])

func _update_rings(delta: float) -> void:
	for r in rings:
		r[0] += 10.0 * delta
		var mi: MeshInstance3D = r[2]
		mi.scale = Vector3(r[0], 1.0, r[0])
		mi.material_override.albedo_color.a = clampf(1.0 - r[0] / 30.0, 0.0, 0.8)
		for pl in alive_players():
			if r[1].has(pl): continue
			var d := flat(pl.global_position - mi.global_position).length()
			if absf(d - r[0]) < 0.5 and pl.global_position.y < 1.0:
				r[1][pl] = true
				hurt_player(pl, (0.7) * dmg_mult, self)
	for r in rings:
		if r[0] >= 30.0: r[2].queue_free()
	rings = rings.filter(func(r): return r[0] < 30.0)

func die() -> void:
	_clear_mark()
	fx_shake(25.0)
	for i in 4: fx_burst(Color(1, 0.4, 0.5), 30)
	call_al("Fx", "explosion", [global_position, 6.0])
	call_al("Inputs", "rumble_event_all", ["boss_die"])
	sfx("explode")
	super()

func animate(_delta: float) -> void:
	var s := 1.0 + pulse * 0.25 + sin(t * 3.0) * 0.05
	if phase == P.INHALE: s += 0.3 * (1.0 - ptimer / 1.8)
	var sy := 1.0 / sqrt(s)
	if phase == P.TELL:
		# Wind-up: Boss duckt sich, bevor der Angriff kommt (Slam lehnt Richtung Ziel)
		var w := 1.0 - clampf(ptimer / TELL_TIME, 0.0, 1.0)
		s *= 1.0 + 0.18 * w
		sy *= 1.0 - 0.3 * w
		if tell_next == P.SLAM:
			var d := flat(slam_to - global_position)
			if d.length() > 0.1: visual.rotation.y = lerp_angle(visual.rotation.y, face_angle(d), 0.3)
			visual.rotation.x = -0.25 * w
	else:
		visual.rotation.x = lerpf(visual.rotation.x, 0.0, 0.3)
	visual.scale = Vector3(s, sy, s)
	if model:
		fx_anim("animate_diaphragm", [clampf(pulse + (0.5 if hp < max_hp * 0.5 else 0.0), 0.0, 1.0)])
	else:
		mouth.scale = Vector3.ONE * (2.5 if phase in [P.INHALE, P.EXHALE] else 1.0)
	var n := int(20.0 * hp / max_hp)
	bar.text = "DÖNERMANN\n" + "|".repeat(n) + ".".repeat(20 - n)
