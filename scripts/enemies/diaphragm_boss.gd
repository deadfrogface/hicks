extends "res://scripts/enemies/enemy_base.gd"
## Boss "Der untote Dönermann": riesiger Zombie-Imbisswirt mit Dönerspieß (Modell: FxModels.doener_boss).
## Phasen: KRAMPF (Schockwellen-Ringe am Boden), EINATMEN (saugt Spieler an), AUSATMEN (Wolkenfaecher), Minions.
const Cloud := preload("res://scripts/enemies/cough_cloud.gd")
const Tray := preload("res://scripts/enemies/falling_tray.gd")

signal phase_changed(n: int)
enum P { IDLE, SPASM, INHALE, EXHALE, SPAWN, SLAM, TELL, SPIESS }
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
## Phase 2+: Doenerspiess-Rotation. 2 (P3: 3) Spiess-Arme drehen um den Boss, Luecken zum Durchlaufen.
## Hooks (optional): Fx.build_doener_spiess(len, arms) -> Node3D, Fx.animate_doener_spiess(m, k 0..1, live bool)
## Sfx: boss_spiess (Start), boss_spiess_hit
const SPIESS_LEN := 11.0
const SPIESS_TIME := 3.4
var spiess: Node3D = null
var _spiess_mats: Array = []
var spiess_ang := 0.0
var spiess_dir := 1.0
var spiess_arms := 2
var _spiess_cd := {}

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
	max_hp = (260.0 + 110.0 * (level - 1)) * player_scale   # vorher 150+80: W5-Boss lag in 3-4 s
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
	# Die HUD-Bossleiste zeigt Name + HP bereits; die alte 3D-Textleiste ragte gross durchs Bild -> aus.
	bar.visible = false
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
			if tell_next == P.SPIESS: _update_spiess(1.0 - clampf(ptimer / TELL_TIME, 0.0, 1.0), false)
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
		P.SPIESS:
			var spd := (1.25 if boss_phase < 3 else 1.6) * spiess_dir
			spiess_ang += spd * delta
			_update_spiess(1.0 - clampf(ptimer / SPIESS_TIME, 0.0, 1.0), true)
			_spiess_hits(delta)
			if ptimer <= 0:
				_clear_spiess()
				_next_phase()
			return Vector3.ZERO
		P.SLAM:
			# Der Dönermann springt auf einen Spieler und knallt auf den Boden.
			var k := clampf(1.0 - ptimer / SLAM_TIME, 0.0, 1.0)
			var pos := slam_from.lerp(slam_to, k)
			global_position = Vector3(pos.x, lerpf(slam_from.y, slam_to.y, k), pos.z)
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
				var slam_hit: Array = []
				for pl in alive_players():
					if to_player(pl).length() < radius + 1.5 and absf(pl.global_position.y - global_position.y) < 1.6:
						hurt_player(pl, (1.5) * dmg_mult, self)
						slam_hit.append(pl)
				if level >= 2: _deck_stoss(slam_hit)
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
	_clear_spiess()
	_clear_mark()
	ptimer = 0.5
	visual.position.y = 0.0
	fx_shake(20.0)
	call_al("Sfx", "music_boss_phase", [boss_phase])   # "PHASE n!" macht HUD (boss_phase_changed)
	sfx("boss")
	if boss_phase == 2:
		phase_pause = 0.6
		_tell(P.SPIESS)   # Phase 2 eroeffnet mit der Doenerspiess-Rotation
	phase_changed.emit(boss_phase)
	var g := get_tree().get_first_node_in_group("game")
	if g and g.has_method("boss_phase"): g.boss_phase(self, boss_phase, phase_pause)

func _quake(delta: float) -> void:
	quake_cd -= delta
	if quake_cd > 0: return
	quake_cd = randf_range(2.2, 3.2) + 0.3 * maxi(0, alive_players().size() - 1)
	fx_shake(10.0)
	sfx("explode")
	call_al("Inputs", "rumble_event_all", ["boss_stomp", 0.6])
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 7.0, "BEBEN!", Color(1, 0.8, 0.3)])
	var targets := alive_players()
	var n := targets.size() + (1 if targets.size() <= 2 else 0)   # 3-4P: ein Tablett pro Spieler, kein Extra
	for i in n:
		var tr := Tray.new()
		var c: Vector3
		var ty := 0.0
		if targets.size() > 0 and i < targets.size():
			var tp: Node3D = targets[i % targets.size()]
			ty = tp.global_position.y
			c = tp.global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
		else:
			c = Vector3(randf_range(arena.position.x, arena.end.x), 0, randf_range(arena.position.y, arena.end.y))
		c.x = clampf(c.x, arena.position.x + 1, arena.end.x - 1)
		c.z = clampf(c.z, arena.position.y + 1, arena.end.y - 1)
		c.y = ground_at(Vector3(c.x, ty + 0.3, c.z), true)   # Ebene des Ziels (unter Bruecke = Boden, Etage 2 = oben)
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
	if boss_phase >= 2: opts += [P.INHALE, P.SLAM, P.SPIESS, P.SPIESS]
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
		P.SPIESS:
			txt = "~ SPIESS ~"
			col = Color(1, 0.65, 0.2)
			spiess_dir = 1.0 if randf() < 0.5 else -1.0
			spiess_arms = 2 if boss_phase < 3 else 3
			var np := nearest_player()
			# Start quer zum naechsten Spieler, damit der erste Treffer nicht sofort kommt
			var pd := flat(to_player(np)) if np else Vector3.FORWARD
			spiess_ang = atan2(-pd.x, -pd.z) + PI / (2.0 * spiess_arms) * 1.0
			_make_spiess()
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
	slam_to = tp.global_position + Vector3.UP * 0.3 if tp else global_position
	slam_to.y = ground_at(slam_to, true)
	var a := arena.grow(-radius)
	slam_to.x = clampf(slam_to.x, a.position.x, a.end.x)
	slam_to.z = clampf(slam_to.z, a.position.y, a.end.y)
	call_al("Fx", "ring", [slam_to + Vector3.UP * 0.1, Color(1, 0.2, 0.3), radius + 1.5])
	_make_mark()
	# Ziel auf anderer Ebene (Etage/Bruecke): Lichtsaeule + "!!" ueber dem Ziel, 0,25 s laengere Ansage
	if absf(slam_to.y - global_position.y) > 1.0:
		_add_beam()
		call_al("Fx", "pop_text", [slam_to + Vector3.UP * 3.0, "!! HICKS !!", Color(1, 0.3, 0.3)])
		ptimer += 0.25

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
		if not FxModels._HL: mi.mesh = cm
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.albedo_color = Color(1, 0.2, 0.3, 0.3)
		_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = _mark_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark = mi
	_mark.top_level = true
	add_child(_mark)
	_mark.global_position = Vector3(slam_to.x, slam_to.y + 0.04, slam_to.z)

## Rote Lichtsaeule am Slam-Ziel (Kind der Marke, verschwindet mit ihr). Hook optional: Fx.build_boss_beam(h) -> Node3D
func _add_beam() -> void:
	if _mark == null or not is_instance_valid(_mark): return
	var h := 7.0
	var f := al("Fx")
	if f and f.has_method("build_boss_beam"):
		var v = f.build_boss_beam(h)
		if v is Node3D:
			v.name = "Beam"
			_mark.add_child(v)
			return
	var mi := MeshInstance3D.new()
	mi.name = "Beam"
	var cm := CylinderMesh.new(); cm.top_radius = 0.05; cm.bottom_radius = 0.45; cm.height = h; cm.radial_segments = 12
	if not FxModels._HL: mi.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 0.25, 0.3, 0.35)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = h * 0.5
	_mark.add_child(mi)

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
	var beam := _mark.get_node_or_null("Beam")
	if beam: beam.scale = Vector3(1.0 / sc, 1.0, 1.0 / sc) * (1.0 + 0.25 * sin(t * 14.0))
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
		P.SPIESS:
			ptimer = SPIESS_TIME
			_spiess_cd.clear()
			sfx("boss_spiess")
			fx_shake(8.0)
			call_al("Inputs", "rumble_event_all", ["boss_stomp", 0.4])
		P.SPAWN:
			ptimer = 1.2
			if spawner and spawner.has_method("spawn_minions"):
				spawner.spawn_minions(global_position, 2 + level)

## Deck-Stoss (Boss-Wellen ab W10): jeder Slam erschuettert die Tuerme. Spieler oben auf einem Turmdeck
## (Core: game.platforms tower=true) bekommen 0,6 s Vorwarnung (Fx.ring auf Deckhoehe), wer dann noch
## oben steht, kriegt Schaden wie ein Ring-Treffer. Turm-Camping ist nicht sicher.
const DECK_WARN := 0.6
func _deck_stoss(skip: Array) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null or not ("platforms" in g): return
	for pl in g.platforms:
		if not pl.get("tower", false) or not is_instance_valid(pl.get("node")): continue
		var rect: Rect2 = pl.rect
		var top: float = pl.top
		var any := false
		for p in alive_players():
			if p in skip: continue
			if _on_deck(p, rect, top): any = true
		if not any: continue
		var c := rect.get_center()
		var at := Vector3(c.x, top + 0.08, c.y)
		var rr := rect.size.length() * 0.5
		call_al("Fx", "ring", [at, Color(1, 0.25, 0.3), rr])
		call_al("Fx", "pop_text", [at + Vector3.UP * 2.5, "BEBEN!", Color(1, 0.4, 0.3)])
		get_tree().create_timer(DECK_WARN * 0.5).timeout.connect(_deck_ring.bind(at, rr))
		get_tree().create_timer(DECK_WARN).timeout.connect(_deck_hit.bind(rect, top, skip.map(func(s): return s.get_instance_id())))

static func _on_deck(p: Node3D, rect: Rect2, top: float) -> bool:
	return rect.grow(0.3).has_point(Vector2(p.global_position.x, p.global_position.z)) and absf(p.global_position.y - top) < 1.0

func _deck_ring(at: Vector3, rr: float) -> void:
	if not dead: call_al("Fx", "ring", [at, Color(1, 0.25, 0.3), rr])

func _deck_hit(rect: Rect2, top: float, skip_ids: Array) -> void:
	if dead or not is_inside_tree(): return
	var c := rect.get_center()
	call_al("Fx", "burst", [Vector3(c.x, top + 0.3, c.y), Color(1, 0.5, 0.6), 16])
	fx_shake(4.0)
	for p in alive_players():
		var id: int = p.get_instance_id()
		if id in skip_ids or not _on_deck(p, rect, top): continue
		hurt_player(p, (0.7) * dmg_mult, self)

func _spawn_ring() -> void:
	pulse = 1.0
	sfx("hicks")
	fx_shake(6.0)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 48
	var mi := MeshInstance3D.new()
	if not FxModels._HL: mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.5, 0.6, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.top_level = true
	add_child(mi)
	mi.global_position = Vector3(global_position.x, global_position.y + 0.2, global_position.z)
	rings.append([radius, {}, mi])

func _update_rings(delta: float) -> void:
	rings = rings.filter(func(r): return is_instance_valid(r[2]))
	for r in rings:
		r[0] += 10.0 * delta
		var mi: MeshInstance3D = r[2]
		mi.scale = Vector3(r[0], 1.0, r[0])
		mi.material_override.albedo_color.a = clampf(1.0 - r[0] / 30.0, 0.0, 0.8)
		for pl in alive_players():
			if r[1].has(pl): continue
			var d := flat(pl.global_position - mi.global_position).length()
			if absf(d - r[0]) < 0.5 and absf(pl.global_position.y - mi.global_position.y) < 1.0:
				r[1][pl] = true
				hurt_player(pl, (0.7) * dmg_mult, self)
	for r in rings:
		if r[0] >= 30.0: r[2].queue_free()
	rings = rings.filter(func(r): return r[0] < 30.0)

func _make_spiess() -> void:
	_clear_spiess()
	var f := al("Fx")
	if f and f.has_method("build_doener_spiess"):
		var v = f.build_doener_spiess(SPIESS_LEN, spiess_arms)
		if v is Node3D: spiess = v
	if spiess == null:
		spiess = Node3D.new()
		for i in spiess_arms:
			var arm := MeshInstance3D.new()
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.85, 0.5, 0.2, 0.25)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if DisplayServer.get_name() != "headless":
				var bm := BoxMesh.new()
				bm.size = Vector3(1.0, 0.5, SPIESS_LEN - radius * 0.6)
				if not FxModels._HL: arm.mesh = bm
				arm.material_override = m
			arm.rotation.y = i * TAU / spiess_arms
			arm.position = Vector3.FORWARD.rotated(Vector3.UP, arm.rotation.y) * (radius * 0.6 + (SPIESS_LEN - radius * 0.6) * 0.5) + Vector3.UP * 0.8
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spiess.add_child(arm)
			_spiess_mats.append(m)
	spiess.top_level = true
	add_child(spiess)
	_update_spiess(0.0, false)

func _update_spiess(k: float, live: bool) -> void:
	if spiess == null or not is_instance_valid(spiess): return
	spiess.global_position = Vector3(global_position.x, global_position.y, global_position.z)
	spiess.rotation.y = spiess_ang
	for m in _spiess_mats:
		var mm: StandardMaterial3D = m
		mm.albedo_color.a = (0.85 if live else 0.15 + 0.35 * absf(sin(t * (8.0 + 16.0 * k))))
	var f := al("Fx")
	if _spiess_mats.is_empty() and f and f.has_method("animate_doener_spiess"): f.animate_doener_spiess(spiess, k, live)

func _spiess_hits(delta: float) -> void:
	for key in _spiess_cd.keys():
		_spiess_cd[key] -= delta
	var fwd0 := Vector3.FORWARD.rotated(Vector3.UP, spiess_ang)
	for pl in alive_players():
		if not is_instance_valid(pl): continue
		if _spiess_cd.get(pl, 0.0) > 0.0: continue
		if pl.global_position.y > global_position.y + 1.6: continue
		var d := flat(pl.global_position - global_position)
		for i in spiess_arms:
			var fwd := fwd0.rotated(Vector3.UP, i * TAU / spiess_arms)
			var along := d.dot(fwd)
			if along < radius * 0.6 or along > SPIESS_LEN: continue
			if (d - fwd * along).length() < 0.9:
				_spiess_cd[pl] = 0.8
				hurt_player(pl, 0.8 * dmg_mult, self)
				if pl is CharacterBody3D:
					var side := fwd.rotated(Vector3.UP, -PI / 2.0 * spiess_dir)
					pl.velocity += side * 9.0
				sfx("boss_spiess_hit")
				break

func _clear_spiess() -> void:
	if spiess and is_instance_valid(spiess): spiess.queue_free()
	spiess = null
	_spiess_mats.clear()

func die() -> void:
	_clear_spiess()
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
