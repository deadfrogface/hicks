extends CharacterBody3D
## HICKS player (3D, CharacterBody3D with gravity). Owned by Core.
## The gun ONLY fires on a hiccup. R2 chili = faster hiccups + heat, L2 water = cools + slower.
## Heat 100 => boom (area damage, death). O = burp dash.
signal hiccup(player: Node)
signal died(player: Node)

const G := preload("res://scripts/game.gd")
const BulletScript := preload("res://scripts/bullet.gd")
const InfectScript := preload("res://scripts/infect.gd")
const SPEED := 8.0
const DASH_SPEED := 22.0
const DASH_TIME := 0.18
const DASH_CD := 0.8
const HICK_MIN := 0.6
const HICK_MAX := 2.0
const BOOM_RADIUS := 6.0
const BURP_RADIUS := 2.2
const GRAVITY := 24.0
const BULLET_DMG := 2.5   # enemies take 2-3 hits so hicks can spread
const HOP_VEL := 5.0
## Sprung (Inputs-Action "jump", X | Leertaste): ~2.5 m hoch -> Plattformen bis 2 m. Coyote + Puffer je 0.1 s.
## Kurz tippen = niedriger (held-Check), Fallen mit FALL_MUL schneller. Nicht im Griff. Dash bleibt horizontal.
signal jumped(player: Node)
signal landed(player: Node, fall_speed: float)
## Stampfer: Landung nach >= STOMP_MIN_H m Fallhoehe (Gipfel - Landepunkt, Polster zaehlen mit) -> AoE auf Gegner.
## Sfx haengt sich selbst an stomped (kein direkter Sfx.stomp-Aufruf, sonst doppelt).
signal stomped(player: Node, fall_speed: float)
## Aus der Arena gefallen (y < FALL_RESPAWN_Y) -> zurueckgesetzt. Audio/Art koennen sich anhaengen.
signal fell_out(player: Node)
const STOMP_MIN_H := 2.6   # nur von Plattform/Pad, nicht flacher Sprung (2.43)
const STOMP_R := 1.6
const STOMP_DY := 1.2
## Balance (Gegner-HP 3-7 x Wellen-Skala ~1.1-4): 6+3/m -> 2.6 m 13.8, Ebene 2 (3.8 m) 17.4, Polster (4.5 m) 19.5
## = ca. 1.5-2 volle Schrotsalven (7x1.35). Boss: x0.6, max 4 % max_hp pro Stampfer. CD 1.5 s pro Spieler.
const STOMP_DMG := 6.0
const STOMP_DMG_M := 3.0
const STOMP_CD := 1.5
const STOMP_BOSS_MUL := 0.6
const STOMP_BOSS_CAP := 0.04
var _stomp_cd := 0.0
const STOMP_KNOCK := 6.0
var _peak_y := 0.0
var last_fall_h := 0.0
const JUMP_VEL := 11.0
const FALL_MUL := 1.35
const JUMP_CUT := 2.2      # extra Gravitation wenn jump losgelassen und noch steigend
const COYOTE := 0.1
const JUMP_BUF := 0.1
const FALL_RESPAWN_Y := -5.0
var _coyote := 0.0
var _jump_buf := 0.0
var _air_t := 0.0
var _has_jump := false
var jumping := false
## Schrotflinte (Coop/Solo): Schrote pro Hicks, Gesamtstreuung (rad), Schaden/Rueckstoss pro Schrot
const PELLETS := 7
const PELLET_SPREAD := 0.42
const PELLET_DMG := 1.35
const PELLET_KNOCK := 2.2
## Doener: heilt, ist aber scharf (Hitze + Tempo)
const DOENER_HEAL := 35.0
## 1P: Schrot reicht weiter + etwas staerker (Bot-Sim skill 0.5 starb sonst schon in W3)
const SOLO_PELLET_RANGE := 1.25
const SOLO_PELLET_DMG := 1.15

var pid := 0
var color := Color.WHITE
var radius := 0.6
var hp := 100.0
var max_hp := 100.0
var heat := 0.0            # 0..100
var max_heat := 100.0
var tempo := 1.0           # >1 faster hiccups (chili), <1 slower (water)
var chilis := 1
var waters := 1
var alive := true
var dead := false
var aim := Vector3(1, 0, 0)   # x/z
var vel := Vector3.ZERO
var hick_timer := 1.0
var hick_interval := 1.0
var squash := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var invuln := 0.0
var visual: Node3D
var score := 0
var kills := 0
## Run stats (game.run_stats()): hiccup shots fired, teammates revived.
var hicks_n := 0
var revives_n := 0
var _streak := 0
var _streak_t := 0.0
## Combo-Hicks: 3 hiccups within MEGA_WINDOW -> next salvo is a MEGA-HICKS (piercing, big)
const MEGA_WINDOW := 2.6
const MEGA_DMG := 7.0
var _hick_times: Array[float] = []
var mega_count := 0
var _now := 0.0
## Overheat feedback state
var _heat_lvl := 0          # 0 ok, 1 >=70 HEISS, 2 >=90 GLEICH PLATZT'S
var _steam_t := 0.0
## Frost: cold shock slows 20 % for 1.5 s. game.frost_changed(pid, on).
const FROST_SLOW := 0.8
## Zuckerwatte: sticky(dur) -> -35% move speed (stacks with frost by min-duration, not multiplier).
const STICKY_SLOW := 0.65
var sticky_t := 0.0
func sticky(dur := 1.0) -> void:
	if not alive: return
	sticky_t = maxf(sticky_t, dur)
## Sprint (L3, Inputs "sprint"): +40 % speed while moving, costs 8 heat/s.
const SPRINT_MUL := 1.4
const SPRINT_HEAT := 8.0
const ITEM_CD := 0.2
var item_cd := 0.0
var sprinting := false
var frost_t := 0.0
## Gurkenglas: sour_t > 0 -> double hiccup rate.
var sour_t := 0.0
## Versus power-ups: powerup("turbo"|"schild"). turbo_t > 0 -> +45 % speed; shield_t > 0 -> next hit is blocked.
signal powerup_changed(kind: String, on: bool)
const TURBO_MUL := 1.45
var turbo_t := 0.0
## Daily modifiers (game._apply_mod): bullet dmg, hiccup rate, chili heat gain, move speed multipliers.
var dmg_mul := 1.0
var hick_mul := 1.0
var heat_mul := 1.0
var speed_mul := 1.0
var shield_t := 0.0
var revive_t := 0.0        # coop: alive teammate stands close -> revive
const REVIVE_TIME := 2.0
const REVIVE_RANGE := 1.8
## Coop: every extra down in the same wave makes the next revive slower (reset on wave clear)
const REVIVE_STEP := 0.75
const REVIVE_MAX := 4.25
var downs := 0
## Perks (game.choose_perk): level per id. hicks: hiccup rate, chili: tempo decay slower, revive: helping speed.
var perks := {"hicks": 0, "chili": 0, "revive": 0, "range": 0, "water": 0, "hp": 0}
func add_perk(id: String) -> int:
	perks[id] = int(perks.get(id, 0)) + 1
	if id == "hp":
		max_hp += HP_PERK
		hp = minf(hp + HP_PERK, max_hp)
	return perks[id]
const HP_PERK := 20.0
func perk(id: String) -> int:
	return int(perks.get(id, 0))

func revive_time() -> float:
	return minf(REVIVE_MAX, REVIVE_TIME + REVIVE_STEP * maxi(0, downs - 1))

func _ready() -> void:
	add_to_group("players")
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = radius
	cs.height = 1.6
	col.shape = cs
	col.position.y = 0.8
	add_child(col)
	collision_layer = 2      # players
	collision_mask = 1 | 4   # world + enemies
	visual = G.fx("build_player", [pid])
	if visual == null:
		visual = _fallback_visual()
	add_child(visual)
	_next_hiccup()
	invuln = 1.0
	if is_inside_tree():
		_game_ref = get_tree().get_first_node_in_group("game")
	var acts = Inputs.get("ACTIONS")
	_has_jump = acts is Array and acts.has("jump")

func _jump_pressed() -> bool:
	return _has_jump and Inputs.pressed(pid, "jump")

func _jump_held() -> bool:
	return _has_jump and Inputs.has_method("held") and Inputs.held(pid, "jump")

## Hoehe der Oberflaeche unter mir (Plattform/Rampe), 0 = Boden.
func ground_height() -> float:
	return _game_ref.ground_height(global_position) if is_instance_valid(_game_ref) and _game_ref.has_method("ground_height") else 0.0

func is_airborne() -> bool:
	return not is_on_floor()

## Modell neu bauen (z. B. Hut im Pausemenue gewechselt)
func rebuild_visual() -> void:
	var nv = G.fx("build_player", [pid])
	if nv == null: return
	if is_instance_valid(visual):
		nv.transform = visual.transform
		remove_child(visual)
		visual.queue_free()
	visual = nv
	add_child(visual)
	G.fx("burst", [global_position + Vector3.UP * 2.0, color, 10])

func _fallback_visual() -> Node3D:
	var v := Node3D.new()
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = 1.6
	if not G.HL: body.mesh = cap
	body.position.y = 0.8
	body.material_override = G.mat(color)
	v.add_child(body)
	var gun := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.2, 0.8)
	if not G.HL: gun.mesh = bm
	gun.position = Vector3(0, 0.9, -0.7)
	gun.material_override = G.mat(Color.WHITE)
	v.add_child(gun)
	for s in [-1, 1]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		if not G.HL: eye.mesh = sm
		eye.position = Vector3(0.22 * s, 1.25, -0.5)
		eye.material_override = G.mat(Color.WHITE, 0.5)
		v.add_child(eye)
	return v

func _next_hiccup() -> void:
	hick_interval = randf_range(HICK_MIN, HICK_MAX) / tempo / (2.0 if sour_t > 0.0 else 1.0) / (1.0 + 0.12 * perk("hicks")) / hick_mul
	hick_timer = hick_interval

func hick_progress() -> float:
	return clampf(1.0 - hick_timer / maxf(hick_interval, 0.01), 0.0, 1.0)

func powerup(kind: String) -> void:
	if kind == "turbo": turbo_t = 6.0
	elif kind == "schild": shield_t = 8.0
	else: return
	powerup_changed.emit(kind, true)
	Sfx.play("powerup_" + kind, self, pid)

func add_item(kind: String) -> void:
	if kind == "chili": chilis = mini(chilis + 1, 9)
	else: waters = mini(waters + 1, 9)
	Sfx.play("hit", self, pid)

## Rutsch-Physik: arena traction (game.arena_traction()) * hazard slip. slip(dur, t) e.g. ice patch: slip(0.3, 0.15).
var slip_t := 0.0
var slip_k := 1.0
var _game_ref: Node
func slip(dur: float = 0.3, t: float = 0.15) -> void:
	slip_t = maxf(slip_t, dur)
	slip_k = t
## Current effective traction (1 = normal grip), updated every physics frame. Read by Input (bots/rumble).
var traction := 1.0
func _update_traction() -> void:
	if not is_instance_valid(_game_ref): _game_ref = get_tree().get_first_node_in_group("game")
	var k: float = _game_ref.arena_traction() if _game_ref and _game_ref.has_method("arena_traction") else 1.0
	if slip_t > 0.0: k = minf(k, slip_k)
	traction = k

func _physics_process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec() if G._PERF else 0
	if slip_t > 0.0: slip_t -= dt
	_update_traction()
	Sfx.set_heat(pid, heat / max_heat if alive else 0.0)
	if not alive:
		_fall_only(dt)
		_downed(dt)
		if G._PERF: G.pf("player._physics", Time.get_ticks_usec() - _t0)
		return
	if has_meta("grabbed_by") and not is_instance_valid(get_meta("grabbed_by")): clear_grab()
	var grabbed := is_grabbed()
	if _was_grabbed and not grabbed:
		invuln = maxf(invuln, GRAB_IFRAMES)   # i-frames nach Losreissen/Loslassen
	_was_grabbed = grabbed
	var game := _game_ref if is_instance_valid(_game_ref) else get_tree().get_first_node_in_group("game")
	if game and not is_instance_valid(_game_ref): _game_ref = game
	var mv: Vector3 = Inputs.get_move3(pid)
	var a3: Vector3 = Inputs.get_aim3(pid)
	a3.y = 0.0
	mv.y = 0.0
	if a3.length() > 0.1: aim = a3.normalized()
	elif mv.length() > 0.1: aim = mv.normalized()
	item_cd -= dt
	if item_cd <= 0.0:   # one item per ITEM_CD, water wins a same-frame press
		if Inputs.pressed(pid, "water") and waters > 0:
			drink_water()
			item_cd = ITEM_CD
		elif Inputs.pressed(pid, "chili") and chilis > 0:
			eat_chili()
			item_cd = ITEM_CD
	dash_cd -= dt
	if not grabbed and Inputs.pressed(pid, "dash") and dash_cd <= 0.0:
		burp_dash(mv if mv.length() > 0.1 else aim)
	if dash_t > 0.0:
		dash_t -= dt
	else:
		sprinting = mv.length() > 0.2 and Inputs.has_method("held") and Inputs.held(pid, "sprint")
		if sprinting: heat += SPRINT_HEAT * dt
		vel = vel.lerp(mv * SPEED * speed_mul * (FROST_SLOW if frost_t > 0.0 else 1.0) * (STICKY_SLOW if sticky_t > 0.0 else 1.0) * (SPRINT_MUL if sprinting else 1.0) * (TURBO_MUL if turbo_t > 0.0 else 1.0), clampf(dt * 12.0 * traction, 0, 1))
	velocity.x = vel.x
	velocity.z = vel.z
	var on_floor := is_on_floor()
	_coyote = COYOTE if on_floor else _coyote - dt
	_jump_buf = JUMP_BUF if _jump_pressed() else _jump_buf - dt
	if _jump_buf > 0.0 and _coyote > 0.0 and not grabbed:
		_do_jump()
	var gmul := 1.0
	if velocity.y < 0.0: gmul = FALL_MUL
	elif jumping and _has_jump and not _jump_held(): gmul = JUMP_CUT
	velocity.y -= GRAVITY * gmul * dt
	var vy_before := velocity.y
	move_and_slide()
	if position.y < 0.0 and position.y > FALL_RESPAWN_Y:
		position.y = 0.0
		velocity.y = maxf(velocity.y, 0.0)
	vel.x = velocity.x
	vel.z = velocity.z
	if game: position = game.clamp_to_arena(position, radius)
	_air_tick(dt, vy_before)
	if not grabbed:   # im Griff: Hicks-Timer pausiert, kein Schuss
		hick_timer -= dt
	if hick_timer <= 0.0:
		do_hiccup()
	elif not grabbed and Inputs.pressed(pid, "fire"):
		_provoke()
	tempo = move_toward(tempo, 1.0, dt * 0.08 / (1.0 + 0.35 * perk("chili")))
	heat = maxf(0.0, heat - dt * (1.5 if tempo <= 1.0 else 0.0))
	heat += dt * maxf(0.0, tempo - 1.0) * 4.0 * heat_mul
	if heat >= 100.0:
		explode()
		if G._PERF: G.pf("player._physics", Time.get_ticks_usec() - _t0)
		return
	_now += dt
	if turbo_t > 0.0:
		turbo_t -= dt
		if turbo_t <= 0.0: powerup_changed.emit("turbo", false)
	if shield_t > 0.0:
		shield_t -= dt
		if shield_t <= 0.0: powerup_changed.emit("schild", false)
	if sour_t > 0.0:
		sour_t -= dt
		if sour_t <= 0.0: _sour_set(false)
	if sticky_t > 0.0: sticky_t -= dt
	if frost_t > 0.0:
		frost_t -= dt
		if Sfx.has_method("set_frost"): Sfx.set_frost(pid, 1.0, self)
		if frost_t <= 0.0: _frost_set(false)
	_overheat_fx(dt)
	invuln -= dt
	_streak_t -= dt
	if _streak_t <= 0.0: _streak = 0
	squash = move_toward(squash, 0.0, dt * 4.0)
	_update_visual()
	if G._PERF: G.pf("player._physics", Time.get_ticks_usec() - _t0)

func _update_visual() -> void:
	if not visual: return
	visual.rotation.y = atan2(-aim.x, -aim.z)   # models face -Z
	if G.fx3d():
		G.fx("animate_player", [visual, pid, heat, squash, alive])
	else:
		visual.scale = Vector3(1.0 + squash * 0.25, 1.0 - squash * 0.2, 1.0 + squash * 0.25)
		visual.visible = invuln <= 0.0 or fmod(invuln, 0.12) > 0.06 or not alive

func eat_chili() -> void:
	chilis -= 1
	tempo = minf(tempo + 0.6, 3.5)
	heat += 22.0 * heat_mul
	hick_timer = minf(hick_timer, 0.25)
	Sfx.play("chili", self, pid)
	G.fx("burst", [global_position + Vector3.UP, Color("ff4020"), 10])
	_rum("chili")

func eat_doener() -> void:
	hp = minf(max_hp, hp + DOENER_HEAL)
	heat = minf(heat + 12.0 * heat_mul, 95.0)
	tempo = minf(tempo + 0.25, 3.5)
	Sfx.play("chili", self, pid)
	G.fx("burst", [global_position + Vector3.UP, Color("ffb347"), 14])
	G.fx("pop_text", [global_position + Vector3.UP * 2.4, "SCHARF DÖNER! +%d" % int(DOENER_HEAL), Color("ffb347")])
	_rum("chili")

func drink_water() -> void:
	_rum("water")
	waters -= 1
	heat = maxf(0.0, heat - 40.0 * (1.0 + 0.3 * perk("water")))
	tempo = maxf(tempo - 0.5, 0.45)
	Sfx.play("water", self, pid)
	G.fx("burst", [global_position + Vector3.UP, Color("40a0ff"), 10])

func burp_dash(dir: Vector3) -> void:
	dash_cd = DASH_CD
	dash_t = DASH_TIME
	invuln = maxf(invuln, DASH_TIME + 0.1)
	vel = dir.normalized() * DASH_SPEED
	Sfx.play("burp", self, pid)
	G.fx("burst", [global_position - dir * 0.5 + Vector3.UP, Color(0.7, 1.0, 0.5), 8])
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and G.dist_xz(e.global_position, global_position) < BURP_RADIUS:
			deal(e, 4.0)

func _sfx(n: String, alt: String) -> void:
	var ok: bool = "_bank" in Sfx and Sfx.get("_bank") is Dictionary and Sfx.get("_bank").has(n)
	Sfx.play(n if ok else alt, self, pid)

func _rum2(ev: String, alt: String) -> void:
	var pats = Inputs.get("RUMBLE_PATTERNS")
	_rum(ev if pats is Dictionary and pats.has(ev) else alt)

## Heat >= 70: steam puffs, warning text, rumble ticks; >= 90 faster + shake + water hint.
func _overheat_fx(dt: float) -> void:
	var lvl := 2 if heat >= 90.0 else (1 if heat >= 70.0 else 0)
	if lvl > _heat_lvl:
		var top := global_position + Vector3.UP * 2.2
		if lvl == 1:
			G.fx("pop_text", [top, "HEISS!", Color("ff8030")])
		else:
			G.fx("pop_text", [top, "GLEICH PLATZT'S!" if waters <= 0 else "L2 WASSER!", Color("ff3020")])
			G.fx("shake", [4.0])
		_sfx("overheat", "chili")
		_rum2("overheat", "chili")
	_heat_lvl = lvl
	if lvl == 0: return
	_steam_t -= dt
	if _steam_t <= 0.0:
		_steam_t = 0.35 if lvl == 1 else 0.14
		G.fx("burst", [global_position + Vector3(randf_range(-0.3, 0.3), 2.0, randf_range(-0.3, 0.3)), Color(1, 1, 1, 0.8) if lvl == 1 else Color("ffb080"), 3 if lvl == 1 else 5])
		if lvl == 2:
			_rum2("overheat_tick", "shot")

## Aktiv schiessen ("Hicks provozieren", Taste fire): ab FIRE_MIN Ladung des Hicks-Rings sofort hicksen.
## Kurz vor dem natuerlichen Hicks (ab PERFECT_AT) = PERFEKT: +50 % Schaden, +2 Schrot. Zu frueh: nur ein Pfft.
const FIRE_MIN := 0.35
const PERFECT_AT := 0.8
const PROVOKE_HEAT := 5.0
const PERFECT_COOL := 4.0
var _perfect := false
var perfect_count := 0
var _fizzle_t := 0.0
func _provoke() -> void:
	var pr := hick_progress()
	if pr < FIRE_MIN:
		if _now - _fizzle_t > 0.35:
			_fizzle_t = _now
			G.fx("burst", [global_position + aim * 0.8 + Vector3.UP * 1.0, Color(0.85, 0.85, 0.8, 0.7), 3])
		return
	_perfect = pr >= PERFECT_AT
	if _perfect:
		perfect_count += 1
		heat = maxf(0.0, heat - PERFECT_COOL)   # Timing wird belohnt
		G.fx("pop_text", [global_position + Vector3.UP * 2.9, "PERFEKT!", Color("ffe14a")])
		G.fx("shake", [5.0])
		if is_instance_valid(_game_ref) and _game_ref.has_method("hitstop"): _game_ref.hitstop(0.04)
	else:
		heat += PROVOKE_HEAT * heat_mul         # Spammen heizt auf -> Wasser/Ueberhitzung als Preis
	do_hiccup()
	_perfect = false

func do_hiccup() -> void:
	_next_hiccup()
	_hick_times.append(_now)
	while _hick_times.size() > 0 and _now - _hick_times[0] > MEGA_WINDOW:
		_hick_times.pop_front()
	var mega := _hick_times.size() >= 3
	if mega:
		_hick_times.clear()
		mega_count += 1
	squash = 1.0
	if is_on_floor():
		velocity.y = HOP_VEL
	# Schrotflinte: Schrotgarbe mit Streuung, kurzer Reichweite und Rueckstoss auf Gegner.
	# Versus behaelt die schmale 3er-Salve (sonst One-Shot).
	var vs: bool = is_instance_valid(_game_ref) and _game_ref.get("versus") == true
	var solo: bool = not vs and is_instance_valid(_game_ref) and _game_ref.has_method("is_solo") and _game_ref.is_solo()
	var n := (3 + int(heat / 34.0)) if vs else (PELLETS + int(heat / 34.0) * 2 + (2 if _perfect else 0))
	var spread := 0.22 if vs else PELLET_SPREAD
	var base := atan2(aim.x, aim.z)
	var muzzle := global_position + aim * (radius + 0.45) + Vector3(0, 1.05, 0)
	var slope := aim_slope(muzzle, vs)
	for i in n:
		var b := Node3D.new()
		b.set_script(BulletScript)
		var ang := base + (i - (n - 1) / 2.0) * spread / maxf(1.0, n - 1) * 2.0
		if not vs: ang += randf_range(-0.05, 0.05)
		b.vel = Vector3(sin(ang), slope, cos(ang)) * (randf_range(20.0, 23.0) if vs else randf_range(19.0, 26.0))
		b.position = muzzle
		b.color = color.lightened(0.3)
		b.shooter = self
		b.dmg = (BULLET_DMG if vs else PELLET_DMG * (SOLO_PELLET_DMG if solo else 1.0)) * dmg_mul * (1.5 if _perfect else 1.0)
		b.pid = pid
		if not vs:
			b.life = randf_range(0.42, 0.55) * (SOLO_PELLET_RANGE if solo else 1.0)
			b.radius = 0.24
			b.knock = PELLET_KNOCK * (1.7 if _perfect else 1.0)
			b.falloff = true
		get_parent().add_child(b)
	G.fx("burst", [muzzle, Color(1.0, 0.75, 0.3), 6])
	G.fx("ring", [muzzle - Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.4, 0.8), 1.2])
	if mega: _mega_shot()
	if dash_t <= 0.0: vel -= aim * (9.0 if mega else 5.5)   # no recoil mid-dash
	hicks_n += 1
	hiccup.emit(self)
	Sfx.play("hicks", self, pid)
	Sfx.play("shot", self, pid)
	G.fx("shake", [3.0])
	_rum("hicks")

const KNOCK := 9.0
const IFRAMES := 0.7
func take_damage(dmg: float, source = null) -> void:
	if not alive or invuln > 0.0:
		return
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null   # freed shooter/enemy
	if shield_t > 0.0:
		shield_t = 0.0
		invuln = IFRAMES
		powerup_changed.emit("schild", false)
		G.fx("burst", [global_position + Vector3.UP, Color("7af0ff"), 10])
		Sfx.play("shield_break", self, pid)
		return
	hp -= dmg
	invuln = IFRAMES
	var push := Vector3.ZERO
	if source is Vector3:
		push = Vector3(source.x, 0, source.z)
	elif source is Node3D and is_instance_valid(source) and source != self:
		push = (global_position - source.global_position) * Vector3(1, 0, 1)
		push = push.normalized() * KNOCK if push.length() > 0.01 else Vector3.ZERO
	vel += push.limit_length(KNOCK * 1.5)
	if is_on_floor() and push != Vector3.ZERO:
		velocity.y = HOP_VEL * 0.6
	G.fx("hit_flash", [visual, source])
	G.fx("shake", [5.0])
	Sfx.play("hit", self, pid)
	_rum("hit")
	if hp <= 0.0:
		die()

func _mega_shot() -> void:
	var b := Node3D.new()
	b.set_script(BulletScript)
	b.position = global_position + aim * (radius + 0.4) + Vector3(0, 0.9, 0)
	b.vel = (aim + Vector3(0, aim_slope(b.position, is_instance_valid(_game_ref) and _game_ref.get("versus") == true), 0)) * 26.0
	b.color = color.lightened(0.6)
	b.shooter = self
	b.dmg = MEGA_DMG
	b.pid = pid
	b.radius = 0.55
	b.pierce = 4
	b.life = 1.4
	b.mega = true
	get_parent().add_child(b)
	var top := global_position + Vector3.UP * 2.4
	G.fx("pop_text", [top, "MEGA-HICKS!", color.lightened(0.4)])
	G.fx("burst", [global_position + aim + Vector3.UP, color.lightened(0.5), 16])
	G.fx("shake", [7.0])
	_sfx("mega_hicks", "burp")
	_rum2("mega_hicks", "burp")

func explode() -> void:
	if not alive: return
	Sfx.play("explode", self, pid)
	G.fx("shake", [16.0])
	var gm0 = get_tree().get_first_node_in_group("game")
	if gm0 and gm0.has_method("hitstop"): gm0.hitstop(0.25, 0.1, true)
	G.fx("explosion", [global_position, BOOM_RADIUS])
	_rum("explode")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and G.dist_xz(e.global_position, global_position) < BOOM_RADIUS:
			deal(e, 80.0)
	for p in get_tree().get_nodes_in_group("players"):
		if p != self and G.dist_xz(p.global_position, global_position) < BOOM_RADIUS:
			p.take_damage(25.0, self)
	die()

## Heat multiplier for hicks kills: <50% x1, 50-80% x2, >=80% x3
func heat_mult() -> int:
	return 3 if heat >= 80.0 else (2 if heat >= 50.0 else 1)

## All player damage to enemies goes through here so kills get credited.
func deal(e: Node, dmg: float) -> void:
	if not is_instance_valid(e) or not e.has_method("take_damage"):
		return
	var was_alive: bool = e.is_in_group("enemies")
	e.take_damage(dmg, self)
	if was_alive and (not is_instance_valid(e) or e.is_queued_for_deletion() or not e.is_in_group("enemies") or e.get("dead") == true or (e.get("hp") != null and float(e.get("hp")) <= 0.0)):
		var m := heat_mult()
		var base: int = int(e.get("score")) if is_instance_valid(e) and e.get("score") != null else 10
		score += base * m
		kills += 1
		_rum("kill")
		_streak += 1
		_streak_t = 0.6
		_multi_kill(e)
		var boss_kill := G.is_boss(e)
		if _streak >= 3 or boss_kill:
			var gm = get_tree().get_first_node_in_group("game")
			if gm and gm.has_method("hitstop"): gm.hitstop(0.18 if boss_kill else 0.05, 0.05, boss_kill)
		if m > 1 and is_instance_valid(e):
			G.fx("pop_text", [e.global_position + Vector3.UP * 2.0, "x%d!" % m, Color("ff6020")])
		var gc = get_tree().get_first_node_in_group("game")
		if gc and gc.has_method("add_combo"):
			score += gc.add_combo(e.global_position if is_instance_valid(e) else global_position)
	elif was_alive and is_instance_valid(e):
		InfectScript.apply(e, self)

## Mehrfach-Kill in einer Salve (Fenster 0.6 s = Schrot-Flugzeit): Ansage + Bonus, ab 3 Bildschirm-Wackeln.
var best_multi := 0
const MULTI_NAMES := ["", "", "DOPPEL!", "DREIFACH!", "VIERFACH!", "MASSAKER!"]
const MULTI_COLS := ["", "", "9fe8ff", "7dff7a", "ffb020", "ff4a4a"]
func _multi_kill(e: Node) -> void:
	if _streak < 2:
		return
	var k := mini(_streak, 5)
	best_multi = maxi(best_multi, _streak)
	var bonus := 25 * (_streak - 1) * _streak   # 2: 50, 3: 150, 4: 300, 5: 500 ...
	score += bonus
	var at: Vector3 = (e as Node3D).global_position if is_instance_valid(e) and e is Node3D else global_position
	# ueber der Combo-Anzeige (2.6 m), Ton kommt schon von game.add_combo
	G.fx("pop_text", [at + Vector3.UP * 3.5, "%s +%d" % [MULTI_NAMES[k], bonus], Color(MULTI_COLS[k])])
	if k >= 3: G.fx("shake", [2.0 + k])

## Koop "Hicks-Revive": teammate within HICK_REVIVE_RANGE aims at me and keeps hiccuping
## -> fills the same revive bar from range (2 s). Team-wide max 1x per wave (game.hick_revive_ready()).
const HICK_REVIVE_RANGE := 8.0
const HICK_REVIVE_TIME := 2.0
var _hick_revive := false
func _hicking_at_me(q: Node) -> bool:
	var d: Vector3 = global_position - q.global_position
	d.y = 0.0
	if d.length() > HICK_REVIVE_RANGE or d.length() < 0.01: return false
	if q.aim.dot(d.normalized()) < 0.9: return false
	var ht: Array = q.get("_hick_times")
	return ht != null and not ht.is_empty() and float(q.get("_now")) - float(ht[-1]) < 1.0

var _reviver: Node
func _downed(dt: float) -> void:
	if is_instance_valid(_game_ref) and _game_ref.get("versus") == true: return
	var helper := false
	var ranged := false
	var rate := 1.0
	var game := _game_ref if is_instance_valid(_game_ref) else get_tree().get_first_node_in_group("game")
	for q in Inputs._group("players"):
		if G.dist_xz(q.global_position, global_position) < REVIVE_RANGE:
			helper = true
			_reviver = q
			if q.has_method("perk"): rate = maxf(rate, 1.0 + 0.35 * q.perk("revive"))
		elif game and game.has_method("hick_revive_ready") and game.hick_revive_ready() and _hicking_at_me(q):
			ranged = true
			if not helper: _reviver = q
	if (helper or ranged) and not (game and game.over):
		revive_t += dt * rate
		_hick_revive = ranged and not helper
		if revive_t >= (revive_time() if helper else HICK_REVIVE_TIME):
			if _hick_revive and game and game.has_method("use_hick_revive"): game.use_hick_revive(self)
			if is_instance_valid(_reviver) and _reviver != self: _reviver.revives_n += 1
			revive()
	else:
		revive_t = maxf(0.0, revive_t - dt)

func revive_progress() -> float:
	return revive_t / (HICK_REVIVE_TIME if _hick_revive else revive_time())

func revive() -> void:
	_rum("revive")
	if Sfx.has_method("announce"): Sfx.announce("revive", pid)
	alive = true
	dead = false
	hp = max_hp * 0.4
	heat = 0.0
	tempo = 1.0
	revive_t = 0.0
	reset_hicks()
	invuln = 1.5
	vel = Vector3.ZERO
	velocity = Vector3.ZERO
	add_to_group("players")
	remove_from_group("downed")
	_hick_revive = false
	var gm := get_tree().get_first_node_in_group("game")
	if gm and gm.has_signal("player_revived"): gm.player_revived.emit(pid)
	if visual:
		visual.rotation.x = 0.0
		visual.position.y = 0.0
	var gr = get_tree().get_first_node_in_group("game") if is_inside_tree() else null
	if gr and gr.has_method("on_revived"): gr.on_revived.call_deferred(self)
	Sfx.play("burp", self, pid)
	G.fx("burst", [global_position + Vector3.UP, color, 20])
	_rum("burp")

## Fresh hiccup state after revive/respawn: no stale mega chain, short grace before first hick.
## Grabscher-Griff loesen (stale meta/group wenn der Grabscher ohne die() verschwindet)
const GRAB_IFRAMES := 0.8
var _was_grabbed := false
func is_grabbed() -> bool:
	return is_in_group("grabbed")

func clear_grab() -> void:
	if has_meta("grabbed_by"):
		var gb = get_meta("grabbed_by")
		if is_instance_valid(gb) and gb.has_method("_release"): gb._release()
		if has_meta("grabbed_by"): remove_meta("grabbed_by")
	if is_in_group("grabbed"): remove_from_group("grabbed")

func _do_jump() -> void:
	velocity.y = JUMP_VEL
	_jump_buf = 0.0
	_coyote = 0.0
	jumping = true
	squash = 0.6
	jumped.emit(self)
	_rum("jump")
	G.fx("burst", [global_position + Vector3.UP * 0.1, Color(1, 1, 1, 0.7), 5])

## Sprungpolster (game._pads_tick): vertikaler Abschuss, kein Jump-Cut, nicht im Griff. true = abgeschossen.
var _launch_cd := 0.0
const LAUNCH_CD := 1.0
## Polster-Sperre: nach Abschuss erst wieder, wenn der Spieler das Polster verlassen hat (kein Dauer-Trampolin).
var pad_lock: Node = null
func launch(vy: float) -> bool:
	if not alive or is_grabbed() or _launch_cd > 0.0: return false
	_launch_cd = LAUNCH_CD
	_peak_y = global_position.y
	velocity.y = vy
	_jump_buf = 0.0
	_coyote = 0.0
	jumping = false
	squash = 0.8
	jumped.emit(self)
	_rum("jump")
	return true

func _air_tick(dt: float, vy: float) -> void:
	if _launch_cd > 0.0: _launch_cd -= dt
	if _stomp_cd > 0.0: _stomp_cd -= dt
	if is_on_floor():
		if _air_t > 0.2:
			last_fall_h = _peak_y - global_position.y
			landed.emit(self, -vy)
			squash = clampf(-vy / 14.0, 0.3, 1.0)
			_rum("land")
			if last_fall_h >= STOMP_MIN_H and _stomp_cd <= 0.0: _stomp(last_fall_h, -vy)
		_air_t = 0.0
		jumping = false
		_peak_y = global_position.y
	else:
		_air_t += dt
		_peak_y = maxf(_peak_y, global_position.y)
	if global_position.y < FALL_RESPAWN_Y: _fall_respawn()

func _stomp(h: float, fall_speed: float) -> void:
	var _t0 := Time.get_ticks_usec() if G._PERF else 0
	_stomp_cd = STOMP_CD
	stomped.emit(self, fall_speed)
	var dmg := (STOMP_DMG + STOMP_DMG_M * h) * dmg_mul
	var at := global_position
	var hit := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e): continue
		var er = e.get("radius")
		if G.dist_xz(e.global_position, at) > STOMP_R + (float(er) if er != null else 0.6): continue   # Rand-Abstand (Bosse r 3)
		if absf(e.global_position.y - at.y) > STOMP_DY: continue
		var out: Vector3 = (e.global_position - at) * Vector3(1, 0, 1)
		var d := dmg
		if G.is_boss(e):
			var mh = e.get("max_hp")
			d = minf(dmg * STOMP_BOSS_MUL, (float(mh) if mh != null else 200.0) * STOMP_BOSS_CAP)
		deal(e, d)
		hit += 1
		if is_instance_valid(e) and e.get("knockback") is Vector3:
			var km = e.get("knock_mult")
			e.knockback += (out.normalized() if out.length() > 0.05 else aim) * STOMP_KNOCK * (float(km) if km != null else 1.0)
	G.fx("ring", [at + Vector3.UP * 0.05, Color(1.0, 0.9, 0.6, 0.9), STOMP_R])
	G.fx("shake", [3.0 + h])
	if hit > 0 and is_instance_valid(_game_ref) and _game_ref.has_method("hitstop"): _game_ref.hitstop(0.04, 0.1)
	if G._PERF: G.pf("stomp", Time.get_ticks_usec() - _t0)

## Aus der Arena gefallen (Bug/Physik-Tunnel): zurueck auf einen sicheren Punkt (game.safe_point), kein Schaden.
## Griff/Dash/Polster-Flug enden, kurze i-frames, Kamera springt mit. Downed bleibt downed.
func _fall_respawn() -> void:
	clear_grab()
	var p := global_position
	if is_instance_valid(_game_ref) and _game_ref.has_method("safe_point"): p = _game_ref.safe_point(p, radius)
	else:
		if is_instance_valid(_game_ref) and _game_ref.has_method("clamp_to_arena"): p = _game_ref.clamp_to_arena(p, radius)
		p.y = 0.05
	global_position = p
	velocity = Vector3.ZERO
	vel = Vector3.ZERO
	dash_t = 0.0
	jumping = false
	_jump_buf = 0.0
	_coyote = 0.0
	_air_t = 0.0
	_peak_y = global_position.y
	if alive: invuln = maxf(invuln, 1.0)
	fell_out.emit(self)
	if is_instance_valid(_game_ref) and _game_ref.has_method("recenter_cam"): _game_ref.recenter_cam(pid)

## Downed: nur fallen (z. B. auf Plattform-Kante umgekippt), keine Steuerung.
func _fall_only(dt: float) -> void:
	velocity = Vector3(0, velocity.y - GRAVITY * dt, 0)
	move_and_slide()
	if global_position.y < FALL_RESPAWN_Y: _fall_respawn()

## Hoehen-Zielhilfe: naechstes Ziel im Zielkegel (12 m, ~25 Grad) auf anderer Hoehe -> vy/vxz fuer Schuesse.
const AIM_CONE := 0.9
const AIM_RANGE := 12.0
func aim_slope(from: Vector3, vs := false) -> float:
	var best := AIM_RANGE
	var dy := 0.0
	for e in Inputs._group("players" if vs else "enemies"):
		if not is_instance_valid(e) or not (e is Node3D) or e == self: continue
		var d: Vector3 = e.global_position - from
		var dxz := Vector2(d.x, d.z)
		var l := dxz.length()
		if l < 0.5 or l >= best: continue
		if Vector2(aim.x, aim.z).dot(dxz / l) < AIM_CONE: continue
		var er = e.get("radius")
		var cy: float = e.global_position.y + (0.9 if vs else (float(er) if er != null else 0.6))
		best = l
		dy = (cy - from.y) / l
	return clampf(dy, -0.7, 0.7) if absf(dy * best) > 0.6 else 0.0

func reset_hicks() -> void:
	clear_grab()
	_hick_times.clear()
	tempo = 1.0
	heat = 0.0
	_heat_lvl = 0
	dash_t = 0.0
	dash_cd = 0.0
	item_cd = 0.0
	_jump_buf = 0.0
	jumping = false
	_next_hiccup()
	hick_timer = maxf(hick_timer, 0.8)

func die() -> void:
	clear_grab()
	if sour_t > 0.0: _sour_set(false)
	if frost_t > 0.0: _frost_set(false)
	sticky_t = 0.0
	if not alive: return
	_rum("downed")
	downs += 1
	alive = false
	dead = true
	hp = 0.0
	remove_from_group("players")
	add_to_group("downed")
	died.emit(self)
	if visual:
		visual.rotation.x = PI / 2   # flat on the floor
		visual.position.y = 0.3
		visual.visible = true


func _rum(ev: String) -> void:
	if Inputs.has_method("rumble_event"):
		Inputs.rumble_event(pid, ev)

func frost(dur := 1.5) -> void:
	if not alive: return
	var was := frost_t > 0.0
	frost_t = maxf(frost_t, dur)
	if not was: _frost_set(true)

func _frost_set(on: bool) -> void:
	if not on: frost_t = 0.0
	var g := get_tree().get_first_node_in_group("game") if is_inside_tree() else null
	if g and g.has_signal("frost_changed"): g.frost_changed.emit(pid, on)

func sour(dur := 5.0) -> void:
	if not alive: return
	var was := sour_t > 0.0
	sour_t = maxf(sour_t, dur)
	hick_timer = minf(hick_timer, hick_timer * 0.5)
	if not was:
		_sour_set(true)
		var g := get_tree().get_first_node_in_group("game")
		if g: g.fx("pop_text", [global_position + Vector3.UP * 2.4, "SAUER!", Color("6ad13a")])

func _sour_set(on: bool) -> void:
	if not on: sour_t = 0.0
	var g := get_tree().get_first_node_in_group("game") if is_inside_tree() else null
	if g and g.has_signal("sour_changed"): g.sour_changed.emit(pid, on)
