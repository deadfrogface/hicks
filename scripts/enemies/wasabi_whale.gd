extends "res://scripts/enemies/enemy_base.gd"
## Wasabi-Wal (Boss ab W15, dann jede 2. Boss-Welle): schwimmt durch die Arena.
## Angriffe (je 0,6 s Ansage + Ducken): SOG (zieht Spieler ins scharfe Maul),
## FONTAENE (Wasabi-Batzen aus dem Blasloch), ab P2 DAMPF (verdampft 1 Wasser,
## +25 Hitze, Dampfring), ab P2 ABTAUCHEN (taucht unter, Schatten folgt, Einschlag).
## Hooks: Fx.build_wasabi_whale(), Fx.animate_wasabi_whale(model, mouth, phase)
## Sfx: whale_spawn/whale_suck(loop)/whale_spout/whale_steam/whale_dive/whale_crash/whale_die
const Glob := preload("res://scripts/enemies/spit_glob.gd")
signal phase_changed(n: int)
enum P { SWIM, TELL, SUCK, SPOUT, STEAM, DIVE, CRASH }
const TELL_TIME := 0.85
var phase := P.SWIM
var tell_next := P.SWIM
var ptimer := 1.5
var level := 3
var player_scale := 1.0
var dmg_mult := 1.0
var spawner: Node = null
var boss_name := "DER WASABI-WAL"
var boss_phase := 1
var phase_pause := 0.0
var tell_label: Label3D
var bar: Label3D
var shadow: MeshInstance3D
var steam_r := -1.0
var steam_ring: MeshInstance3D
var _steam_hit := {}
var _tick := 0.0
var mouth := 0.0
var swim_dir := Vector3.RIGHT
var dive_to := Vector3.ZERO
var body: Node3D

func _init() -> void:
	max_hp = 200.0
	speed = 2.2
	radius = 3.2
	contact_damage = 1.5
	color = Color(0.45, 0.75, 0.3)
	score = 900

func _ready() -> void:
	add_to_group("bosses")
	knock_mult = 0.03
	max_hp = (500.0 + 100.0 * maxi(0, level - 3)) * player_scale
	super()
	collision_mask = 1
	_make_bar()
	sfx("whale_spawn")
	sfx("boss")
	fx_shake(14.0)
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 7.0, "WASABI-WAL!", Color(0.6, 1, 0.3)])

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_wasabi_whale"):
		model.reparent(body)
	else:
		part(sphere(radius), Vector3(0, radius * 0.8, 0), color, Vector3(1.0, 0.7, 1.6), body)
		part(sphere(radius * 0.8), Vector3(0, radius * 0.55, -radius * 0.9), color.lightened(0.35), Vector3(1.0, 0.5, 0.9), body)
		var tail := CylinderMesh.new(); tail.top_radius = 0.1; tail.bottom_radius = radius * 0.5; tail.height = radius
		var tm := part(tail, Vector3(0, radius * 0.8, radius * 1.9), color.darkened(0.2), Vector3(1, 1, 0.3), body)
		tm.rotation.x = PI / 2
		for x in [-1.0, 1.0]:
			part(sphere(0.35), Vector3(x * radius * 0.7, radius * 1.05, -radius * 0.9), Color.WHITE, Vector3.ONE, body)
			part(sphere(0.18), Vector3(x * radius * 0.72, radius * 1.05, -radius * 1.15), Color.BLACK, Vector3.ONE, body)
		part(sphere(0.4), Vector3(0, radius * 1.4, 0.2), Color(0.3, 0.55, 0.2), Vector3(1, 0.3, 1), body)
	shadow = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 3.5; cm.bottom_radius = 3.5; cm.height = 0.04
	if not FxModels._HL: shadow.mesh = cm
	shadow.material_override = mat(Color(0.1, 0.3, 0.05, 0.45), true)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.top_level = true
	shadow.visible = false
	add_child(shadow)
	steam_ring = MeshInstance3D.new()
	var tm2 := TorusMesh.new(); tm2.inner_radius = 0.9; tm2.outer_radius = 1.0; tm2.rings = 48
	if not FxModels._HL: steam_ring.mesh = tm2
	steam_ring.material_override = mat(Color(0.9, 1.0, 0.9, 0.6), true)
	steam_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam_ring.top_level = true
	steam_ring.visible = false
	add_child(steam_ring)

func _make_bar() -> void:
	bar = Label3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.position = Vector3(0, radius * 2.3, 0)
	bar.font_size = 64
	bar.pixel_size = 0.01
	bar.modulate = Color(0.6, 1, 0.3)
	bar.outline_size = 12
	add_child(bar)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	if phase == P.DIVE: return   # untergetaucht
	super.take_damage(amount, source)
	if not dead: sfx("whale_hit")
	_check_boss_phase()

func _check_boss_phase() -> void:
	var want := 1
	if hp < max_hp * 0.66: want = 2
	if hp < max_hp * 0.33: want = 3
	if want <= boss_phase or dead: return
	boss_phase = want
	phase_pause = 0.8
	call_al("Sfx", "loop_stop", [self])
	phase = P.SWIM
	ptimer = 1.0
	if tell_label: tell_label.visible = false
	fx_shake(20.0)
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 7.5, "PHASE %d!" % boss_phase, Color(0.6, 1, 0.3)])
	call_al("Sfx", "music_boss_phase", [boss_phase])
	sfx("boss")
	phase_changed.emit(boss_phase)
	if boss_phase == 3 and spawner and spawner.has_method("spawn_minions"):
		spawner.spawn_minions(global_position, 2 + level / 2)

func _physics_process(delta: float) -> void:
	contact_damage = 0.0 if phase in [P.DIVE, P.CRASH] else 1.5 * dmg_mult
	super(delta)
	_update_steam(delta)

func think(delta: float) -> Vector3:
	if phase_pause > 0.0:
		phase_pause -= delta
		return Vector3.ZERO
	ptimer -= delta
	var p := nearest_player()
	match phase:
		P.SWIM:
			mouth = move_toward(mouth, 0.0, delta * 2.0)
			if p:
				var to := flat(p.global_position - global_position)
				# kreist um die Spieler, 7-11 m Abstand
				var tang := to.normalized().cross(Vector3.UP)
				var want := tang + to.normalized() * (0.8 if to.length() > 11.0 else (-0.6 if to.length() < 7.0 else 0.0))
				swim_dir = swim_dir.lerp(want.normalized(), delta * 1.5).normalized()
			if ptimer <= 0.0: _next_attack()
			return swim_dir * speed * (1.0 + 0.2 * (boss_phase - 1))
		P.TELL:
			if fmod(ptimer, 0.15) < delta: flash = 0.08
			if tell_label: tell_label.scale = Vector3.ONE * (1.0 + 0.3 * (1.0 - ptimer / TELL_TIME))
			if ptimer <= 0.0:
				if tell_label: tell_label.visible = false
				_start(tell_next)
			return Vector3.ZERO
		P.SUCK:
			mouth = move_toward(mouth, 1.0, delta * 4.0)
			var face := flat(Vector3.FORWARD.rotated(Vector3.UP, visual.rotation.y))
			var mpos := global_position + face * radius
			_tick -= delta
			for pl in alive_players():
				var d := flat(mpos - pl.global_position)
				if pl is CharacterBody3D:
					pl.velocity += d.normalized() * (45.0 + 15.0 * boss_phase) * delta
				if d.length() < 2.4 and _tick <= 0.0:
					hurt_player(pl, 0.8 * dmg_mult, self)
					call_al("Fx", "pop_text", [pl.global_position + Vector3.UP * 2.0, "SCHARF!", Color(0.6, 1, 0.3)])
			if _tick <= 0.0: _tick = 0.5
			if ptimer <= 0.0: _end_attack()
			return Vector3.ZERO
		P.SPOUT:
			if ptimer <= 0.0: _end_attack()
			return Vector3.ZERO
		P.STEAM:
			if ptimer <= 0.0: _end_attack()
			return Vector3.ZERO
		P.DIVE:
			# unter Wasser: Schatten folgt dem Ziel, dann Einschlag
			# letzte 0,55 s: Ziel fest (fair ausweichbar), Schatten waechst
			if p and ptimer > 0.55: dive_to = dive_to.lerp(flat(p.global_position), delta * 2.0)
			shadow.global_position = Vector3(dive_to.x, ground_at(dive_to) + 0.03, dive_to.z)
			var sk := 1.0 + 0.35 * clampf(1.0 - ptimer / 0.55, 0.0, 1.0)
			shadow.scale = Vector3(sk, 1.0, sk)
			shadow.visible = fmod(ptimer, 0.2) > 0.05 or ptimer > 0.8
			if ptimer <= 0.0: _crash()
			return Vector3.ZERO
		P.CRASH:
			if ptimer <= 0.0: _end_attack()
			return Vector3.ZERO
	return Vector3.ZERO

func _next_attack() -> void:
	var opts := [P.SUCK, P.SPOUT, P.SPOUT]
	if boss_phase >= 2: opts += [P.STEAM, P.DIVE]
	if boss_phase >= 3: opts += [P.DIVE, P.SUCK]
	_tell(opts.pick_random())

func _tell(ph: int) -> void:
	tell_next = ph
	phase = P.TELL
	ptimer = TELL_TIME
	var txt := "!"
	var col := Color(0.6, 1, 0.3)
	match ph:
		P.SUCK: txt = "<< SOG >>"
		P.SPOUT: txt = "PFFT!"
		P.STEAM:
			txt = "~ DAMPF ~"
			col = Color(0.9, 1, 0.9)
		P.DIVE: txt = "BLUBB..."
	if tell_label == null:
		tell_label = Label3D.new()
		tell_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tell_label.position = Vector3(0, radius * 2.8, 0)
		tell_label.font_size = 96
		tell_label.pixel_size = 0.012
		tell_label.outline_size = 16
		tell_label.no_depth_test = true
		add_child(tell_label)
	tell_label.text = txt
	tell_label.modulate = col
	tell_label.visible = true
	sfx("hicks")

func _start(ph: int) -> void:
	phase = ph
	match ph:
		P.SUCK:
			ptimer = 2.2
			_tick = 0.0
			call_al("Sfx", "loop_start", ["whale_suck", self, 2.2])
		P.SPOUT:
			ptimer = 0.9
			_spout()
		P.STEAM:
			ptimer = 1.2
			_steam()
		P.DIVE:
			ptimer = 1.6
			var p := nearest_player()
			dive_to = flat(p.global_position) if p else flat(global_position)
			sfx("whale_dive")
			fx_burst(Color(0.5, 0.8, 1.0), 16)

func _end_attack() -> void:
	phase = P.SWIM
	ptimer = randf_range(0.9, 1.5) - 0.2 * (boss_phase - 1)

func _spout() -> void:
	sfx("whale_spout")
	var n := 2 + boss_phase
	var targets := alive_players()
	for i in n:
		var tp: Vector3
		if targets.size() > 0 and i < targets.size():
			tp = flat(targets[i].global_position)
			if targets[i] is CharacterBody3D: tp += flat(targets[i].velocity) * 0.5
		else:
			tp = flat(global_position) + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(4.0, 10.0)
		var a := arena.grow(-1.0)
		tp.x = clampf(tp.x, a.position.x, a.end.x)
		tp.z = clampf(tp.z, a.position.y, a.end.y)
		var g := Glob.new()
		g.from = global_position + Vector3.UP * radius * 1.5
		g.to = tp
		g.flight = clampf(flat(tp - global_position).length() / 12.0, 0.7, 1.3)
		g.damage = 1.0 * dmg_mult
		get_parent().add_child(g)

func _steam() -> void:
	sfx("whale_steam")
	fx_shake(8.0)
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 6.0, "VERDAMPFT!", Color(0.9, 1, 0.9)])
	for pl in alive_players():
		if pl.get("waters") != null and pl.waters > 0: pl.waters -= 1
		if pl.get("heat") != null: pl.heat = minf(pl.heat + 25.0, 99.0)
	steam_r = radius
	_steam_hit.clear()
	steam_ring.visible = true

func _update_steam(delta: float) -> void:
	if steam_r < 0.0: return
	steam_r += 9.0 * delta
	var gy := ground_at(global_position)
	steam_ring.global_position = Vector3(global_position.x, gy + 0.3, global_position.z)
	steam_ring.scale = Vector3(steam_r, 2.0, steam_r)
	for pl in alive_players():
		if _steam_hit.has(pl): continue
		var d := flat(pl.global_position - global_position).length()
		if absf(d - steam_r) < 0.8 and absf(pl.global_position.y - gy) < 1.5:
			_steam_hit[pl] = true
			hurt_player(pl, 1.0 * dmg_mult, self)
	if steam_r > 13.0:
		steam_r = -1.0
		steam_ring.visible = false

func _crash() -> void:
	phase = P.CRASH
	ptimer = 0.9
	shadow.visible = false
	var a := arena.grow(-radius)
	dive_to.x = clampf(dive_to.x, a.position.x, a.end.x)
	dive_to.z = clampf(dive_to.z, a.position.y, a.end.y)
	global_position = Vector3(dive_to.x, 0.0, dive_to.z)
	for pl in alive_players():
		if flat(pl.global_position - global_position).length() < 3.8:
			hurt_player(pl, 2.0 * dmg_mult, self)
	sfx("whale_crash")
	fx_shake(22.0)
	call_al("Inputs", "rumble_event_all", ["boss_stomp", 0.8])
	call_al("Fx", "ring", [global_position + Vector3.UP * 0.1, Color(0.6, 1, 0.3), 160.0])
	fx_burst(Color(0.5, 0.8, 1.0), 24)

func die() -> void:
	call_al("Sfx", "loop_stop", [self])
	fx_shake(25.0)
	for i in 4: fx_burst(Color(0.6, 1, 0.3), 30)
	call_al("Fx", "explosion", [global_position, 6.0])
	call_al("Inputs", "rumble_event_all", ["boss_die"])
	sfx("whale_die")
	sfx("explode")
	super()

func animate(delta: float) -> void:
	var sink := 0.0
	if phase == P.DIVE: sink = 1.0
	body.position.y = lerpf(body.position.y, -radius * 2.2 * sink + sin(t * 1.5) * 0.15, delta * (8.0 if sink > 0 else 5.0))
	body.visible = body.position.y > -radius * 2.0
	var s := 1.0
	var sy := 1.0
	if phase == P.TELL:
		var w := 1.0 - clampf(ptimer / TELL_TIME, 0.0, 1.0)
		s = 1.0 + 0.12 * w
		sy = 1.0 - 0.2 * w
	body.scale = Vector3(s, sy, s)
	if phase == P.SUCK and not model:
		body.rotation.x = -0.15 * mouth
	else:
		body.rotation.x = lerpf(body.rotation.x, 0.0, 0.2)
	fx_anim("animate_wasabi_whale", [mouth, boss_phase])
	if bar:
		var n := int(20.0 * hp / max_hp)
		bar.text = "WASABI-WAL\n" + "|".repeat(n) + ".".repeat(20 - n)
