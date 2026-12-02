extends Node
## Teil 1 von res://scripts/game.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/game.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

signal game_over
## Combo hook for HUD: combo count (0 = combo ended) + last kill position. combo_left() = window 0..1
signal combo_changed(combo: int, pos: Vector3)
## Frost status (mint ghost cold shock): on=true start, false end. For Art/Audio.
signal frost_changed(pid: int, on: bool)
## Any pickup collected: kind "chili" / "water" / "gurke" (sour: 5 s double hiccup rate).
signal pickup(pid: int, kind: String)
## Sour state from Gurkenglas: on=true start, false end.
signal sour_changed(pid: int, on: bool)
## Koop "Hicks-Kette": 2 players hiccup < CHAIN_WINDOW apart -> lightning between them.
signal hicks_chain(a: Node, b: Node, hits: int)
## Any revive (touch, Hicks-Revive from range, wave clear). Hicks-Revive: max 1x per wave, team-wide.
signal player_revived(pid: int)
## Perks every PERK_EVERY cleared waves: perk_offer(pid, ids) -> UI/bot calls choose_perk(pid, id).
## Not chosen within PERK_TIMEOUT s -> random auto-pick. perk_chosen(pid, id, level).
signal perk_offer(pid: int, ids: Array)
signal perk_chosen(pid: int, id: String, level: int)
var _perk_wave := -1
var perk_pending := {}   # pid -> ids offered
signal hick_revive_used(pid: int)
var hick_revive_left := 1
## Every chain incl. 3er/4er: players in ring order, total hits. size() = 2..4.
signal hicks_chain_multi(players: Array, hits: int)
var _last_hick := {}   # pid -> sec
## Arena switch: "kueche" (start) -> "nachtmarkt" from W11. Art: Fx.build_arena_nachtmarkt(size) -> Node3D.
signal arena_changed(arena: String)
var arena_name := "kueche"
var _arena_node: Node3D
var chain_count := 0
signal player_spawned(player: Node)

@onready var world: Node3D = $World
var split: Control = null
var ui: Node = null
var players := {}          # pid -> player node
var waves: Node = null
var started := false
var over := false
## Perf-Zaehler (HICKS_PERF=1): us + Calls, Dump ~1 s. Aus = nur ein Bool-Check.
static var _PERF := OS.get_environment("HICKS_PERF") == "1"
static var _PF: Dictionary = {}
static var _PF_FRAMES := 0
static var _PF_T0 := 0
static func pf(name: String, us: int) -> void:
	if not _PERF: return
	if not _PF.has(name): _PF[name] = [0, 0]
	_PF[name][0] += us
	_PF[name][1] += 1
static func pf_tick() -> void:
	if not _PERF: return
	_PF_FRAMES += 1
	if _PF_T0 == 0: _PF_T0 = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _PF_T0 < 1000: return
	var bits: PackedStringArray = []
	var keys := _PF.keys()
	keys.sort()
	var f := maxi(_PF_FRAMES, 1)
	for k in keys:
		var us: int = _PF[k][0]
		var n: int = _PF[k][1]
		bits.append("%s=%.3fms/f n=%.1f" % [k, us / 1000.0 / f, float(n) / f])
		_PF[k][0] = 0
		_PF[k][1] = 0
	var loop = Engine.get_main_loop()
	var tree: SceneTree = loop if loop is SceneTree else null
	var gm = tree.get_first_node_in_group("game") if tree else null
	var w := 0
	var pn := 0
	if gm:
		var wv = gm.get("waves")
		w = int(wv.get("wave")) if wv else 0
		pn = (gm.get("platforms") as Array).size() if gm.get("platforms") is Array else 0
	var en := tree.get_nodes_in_group("enemies").size() if tree else 0
	var bu := tree.get_nodes_in_group("bullets").size() if tree else 0
	var tp := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var tph := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("PERF wave=%d frames=%d fps=%.0f proc=%.2fms phys=%.2fms en=%d bu=%d plats=%d | %s" % [w, f, Engine.get_frames_per_second(), tp, tph, en, bu, pn, ", ".join(bits)])
	_PF_FRAMES = 0
	_PF_T0 = Time.get_ticks_msec()

var pickup_timer := 2.0
var _heal_wave := -1
var _stop_until := 0
var _hs_active := false
var _hs_last := 0
var hs_skipped := 0
var combo := 0
var combo_t := 0.0
var best_combo := 0

func total_score() -> int:
	var s := 0
	for p in players.values():
		if is_instance_valid(p): s += p.score
	return s

func is_solo() -> bool:
	if versus: return false
	return Inputs.get("solo") == true or players.size() == 1

# ---------- Fx bridge: only calls Art's 3D API once it exists ----------
static func fx3d() -> bool:
	return Engine.get_main_loop().root.has_node("Fx") and Engine.get_main_loop().root.get_node("Fx").has_method("build_player")

static func fx(method: String, args: Array = []) -> Variant:
	var f: Node = Engine.get_main_loop().root.get_node_or_null("Fx")
	if f and fx3d() and f.has_method(method):
		return f.callv(method, args)
	if method == "shake":
		for c in Engine.get_main_loop().get_nodes_in_group("cameras"):
			c.set_meta("trauma", minf(1.0, float(c.get_meta("trauma", 0.0)) + float(args[0]) / 20.0))
	return null

static func color_of(pid: int) -> Color:
	var f: Node = Engine.get_main_loop().root.get_node_or_null("Fx")
	if f and f.has_method("player_color"):
		return f.player_color(pid)
	return [Color("ff5a3c"), Color("3cc8ff"), Color("ffd23c"), Color("8cff5a")][pid % 4]

## Headless (Dummy-Renderer): keine Fallback-Meshes zuweisen ("m is null" beim Freigeben).
static var HL := DisplayServer.get_name() == "headless"
static func mat(c: Color, emissive := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m

static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Daily-Seed: same arena/waves for everyone today. Set by env HICKS_DAILY=1 or Engine.set_meta("hicks_daily", true) before main.tscn loads.
var daily := false
## VERSUS (2-4P hicks duel): Engine.set_meta("hicks_versus", true) or HICKS_VERSUS=1. No enemies, pickups stay,
## bullets hit other players (VS_HIT_DMG), no revive. Last one standing wins the round, VS_WIN round wins = match.
## Signals vs_round_started(round), vs_round_won(pid, wins) (pid -1 = draw), vs_match_won(pid, wins) -> over=true (no game_over).
signal vs_round_started(round: int)
signal vs_round_won(pid: int, wins: Dictionary)
signal vs_match_won(pid: int, wins: Dictionary)
var versus := false
var vs_wins := {}
var vs_round := 0
var vs_active := false
var _vs_pending := false
## Daily modifier: one per day (from daily_seed), only in daily mode. game.daily_mod = id ("" if none),
## DAILY_MODS[id] = {name, desc} for HUD/title. Override: env HICKS_DAILY_MOD=<id>. signal daily_mod_set(id) at setup.
signal daily_mod_set(id: String)
var daily_mod := ""

static func daily_seed() -> int:
	return int(Time.get_date_string_from_system().replace("-", ""))
signal jump_pad_used(pad: Node3D, player: Node)
var jump_pads: Array = []   # Node3D, Gruppe "jump_pads", meta jump_pad=true, power (vy m/s), radius
var _live: Array = []       # platforms, einmal pro Physik-Frame gefiltert
var _live_frame := -1
var _cams: Array = []       # Split-Kameras, nicht jedes Frame per Gruppe
var platforms: Array = []   # [{rect, top, ramp, edge, axis, run, node}]
var _platform_root: Node3D

## Obere Ebene auf einer Insel: Block von Insel-Top bis top, keine Rampe. edge/axis/run = "Absprungkante"
## zur Rampenseite (fuer Bot-Routing: Rampe hoch, an die Kante, springen).
func _add_tier2(parent: Dictionary, spec: Array, theme: String) -> void:
	var base: float = parent.top
	var top: float = spec[4]
	var c := Vector2(spec[0], spec[1])
	var size := Vector3(spec[2], top - base, spec[3])
	var body := StaticBody3D.new()
	body.name = "Tier2_%d" % platforms.size()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(c.x, base, c.y)
	body.add_to_group("platforms")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	body.add_child(cs)
	var vis = fx("build_platform", [size, theme])
	if not (vis is Node3D):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		if not HL: m.mesh = bm
		m.position.y = size.y * 0.5
		m.material_override = mat(Color(0.52, 0.36, 0.62), 0.15)
		vis = m
	body.add_child(vis)
	body.set_meta("size", size)
	body.set_meta("top", top)
	body.set_meta("base", base)
	body.set_meta("tier", 2)
	body.set_meta("theme", theme)
	_platform_root.add_child(body)
	var axis: Vector2 = parent.axis
	var half := (size.x if absf(axis.x) > 0.5 else size.z) * 0.5
	platforms.append({"rect": Rect2(c - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z)), "top": top, "ramp": Rect2(), "edge": c + axis * half, "axis": axis, "run": 0.6, "node": body, "tier": 2, "parent": parent.node})

## Art haengt Eintraege per Fx._register_plat/_ensure_plat_reg an -> Doppel (gleiche node) entfernen.
var _plat_n := 0
func _live_plats() -> Array:
	var f := Engine.get_physics_frames()
	if f == _live_frame:
		return _live
	_dedupe_platforms()
	_live.clear()
	for pl in platforms:
		if not _plat_live(pl): continue
		if not pl.has("span"):
			pl["span"] = _is_span(pl)
		_live.append(pl)
	_live_frame = f
	return _live

func _dedupe_platforms() -> void:
	if platforms.size() == _plat_n: return
	_live_frame = -1
	var seen := {}
	var out: Array = []
	for pl in platforms:
		var n = pl.get("node")
		var k = n.get_instance_id() if n != null and is_instance_valid(n) else pl
		if n != null and not is_instance_valid(n): continue
		if seen.has(k): continue
		seen[k] = true
		out.append(pl)
	platforms.assign(out)
	_plat_n = platforms.size()

static func _plat_live(pl) -> bool:
	var n = pl.get("node")
	return n == null or (is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree())

## Hoehe eines Eintrags bei p (Rampe/Treppe interpoliert), -1 = nicht drueber.
static func _plat_surface(pl, p: Vector2) -> float:
	var ramp: Rect2 = pl.ramp
	if ramp.has_area() and ramp.has_point(p) and float(pl.run) > 0.0:
		var d := absf((p - pl.edge).dot(pl.axis))
		return float(pl.top) * clampf(1.0 - d / float(pl.run), 0.0, 1.0)
	if pl.rect.has_point(p): return float(pl.top)
	return -1.0

static func _is_span(pl) -> bool:
	var n = pl.get("node")
	return pl.get("bridge", false) or (n != null and is_instance_valid(n) and str(n.get_meta("fx_kind", "")) == "span")

## Oberflaechenhoehe (hoechste Plattform / Rampe / Treppe / Bruecke) unter pos (Vector3 oder Vector2 x/z), sonst 0.
## Deckt Core-Inseln + Art-Eintraege (Fx._register_plat) in game.platforms ab.
func ground_height(pos) -> float:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	var p: Vector2 = Vector2(pos.x, pos.z) if pos is Vector3 else Vector2(pos)
	var best := 0.0
	for pl in _live_plats():
		best = maxf(best, _plat_surface(pl, p))
	if _PERF: pf("ground_height", Time.get_ticks_usec() - _t0)
	return best

## Wie ground_height, aber nur Flaechen unterhalb von pos.y (+step): unter einer Bruecke -> Boden.
func surface_below(pos: Vector3, step := 0.3) -> float:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	var p := Vector2(pos.x, pos.z)
	var best := 0.0
	for pl in _live_plats():
		var h := _plat_surface(pl, p)
		if h <= pos.y + step: best = maxf(best, h)
	if _PERF: pf("surface_below", Time.get_ticks_usec() - _t0)
	return best
func ground_y(pos) -> float: return ground_height(pos)
func platform_height_at(pos) -> float: return ground_height(pos)

## Perf: Splitscreen rendert jede Schatten-Kaskade pro View. Mehr Views -> weniger Kaskaden/Distanz.
func _tune_shadows() -> void:
	var n: int = maxi(1, players.size())
	for l in world.find_children("*", "DirectionalLight3D", true, false):
		var sun := l as DirectionalLight3D
		# Nur Lichter, die von sich aus Schatten werfen (Sonne) – das Aufhelllicht "Fill" bleibt schattenlos.
		# (Frueher wurde shadow_enabled pauschal gesetzt -> Fill warf auch Schatten = doppelte Schatten-Passes.)
		if not sun.has_meta("casts"):
			sun.set_meta("casts", sun.shadow_enabled)
		if not bool(sun.get_meta("casts")):
			continue
		if Gfx.shadows(n):
			# Top-Down-Kamera: 2 Kaskaden reichen (4 Kaskaden rendern jeden Schattenwerfer 4x pro View)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 50.0 if n == 1 else 42.0
		else:
			# 3-4 Views: Echtzeit-Schatten aus (jede View rendert sonst eigene Shadow-Map), Blob-Schatten bleiben
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 35.0
		sun.shadow_enabled = Gfx.shadows(n)

static func _perk_of(p: Node, id: String) -> int:
	return p.perk(id) if p.has_method("perk") else 0

## Run stats per player (also emitted as run_stats_ready right before game_over).
## Array of {pid, kills, hicks, revives, score, perks}
signal run_stats_ready(stats: Array)
func run_stats() -> Array:
	var out := []
	for pid in players.keys():
		var p = players.get(pid)
		if not is_instance_valid(p): continue
		out.append({"pid": pid, "kills": int(p.get("kills")), "hicks": int(p.get("hicks_n")), "revives": int(p.get("revives_n")), "score": int(p.get("score")), "perks": (p.get("perks") as Dictionary).duplicate()})
	return out

func _chain_fallback(pa: Vector3, pb: Vector3, col: Color) -> void:
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.12, 0.12, maxf(pa.distance_to(pb), 0.01))
	if not HL: m.mesh = bx
	var mt := mat(col, 3.0)
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mt
	world.add_child(m)
	m.global_position = (pa + pb) * 0.5
	if pa.distance_to(pb) > 0.05: m.look_at(pb, Vector3.UP)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(0.1, 0.1, 1.0), 0.18)
	tw.tween_callback(m.queue_free)

func _hitstop_tick() -> void:
	if _hs_active and Time.get_ticks_msec() >= _stop_until:
		_hs_active = false
		Engine.time_scale = 1.0

func _process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	_hitstop_tick()
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0:
			combo = 0
			combo_changed.emit(0, Vector3.ZERO)
	_music_tick()
	if split:
		var vs = split.views
		if _cams.size() != vs.size():
			_cams.clear()
			for v in vs.values():
				if not v.camera.is_in_group("cameras"):
					v.camera.add_to_group("cameras")
				_cams.append(v.camera)
	# fallback camera shake when Art's 3D shake isn't there yet
	for c in _cams:
		if not is_instance_valid(c):
			_cams.clear()
			break
		var t: float = c.get_meta("trauma", 0.0)
		if t > 0.0:
			c.h_offset = randf_range(-1, 1) * t * t * 0.6
			c.v_offset = randf_range(-1, 1) * t * t * 0.6
			c.set_meta("trauma", maxf(0.0, t - dt * 1.8))
	if _PERF:
		pf("game._process", Time.get_ticks_usec() - _t0)
		pf_tick()

## Doener-Pickup nur, wenn jemand angeschlagen ist (< 70 % HP)
func _team_hurt() -> bool:
	for p in players.values():
		if is_instance_valid(p) and p.alive and p.hp < p.max_hp * 0.7: return true
	return false

func _has_kind(k: String) -> bool:
	for pk in get_tree().get_nodes_in_group("pickups"):
		if pk.get("kind") == k: return true
	return false

func _has_gurke() -> bool:
	for pk in get_tree().get_nodes_in_group("pickups"):
		if pk.get("kind") == "gurke": return true
	return false

func spawn(node: Node) -> void:
	world.add_child(node)

func view_rect(pid: int) -> Rect2:
	return split.rect_for(pid) if split else get_viewport().get_visible_rect()

## Same players (Inputs.devices) rejoin automatically after reload; mode (solo/coop/daily) stays.
func restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


## Bis jemand beitritt (X/Enter) laeuft die Titelmusik weiter – das Intro schaltet die Musik ab, und ohne das
## blieb es im Warte-Bildschirm still. Beim Beitritt wechselt _on_player_joined taktgenau auf "fight".
func _lobby_music() -> void:
	if not started and not over and Sfx.has_method("music_track"):
		Sfx.music_track("title")

static func is_boss(e) -> bool:
	return is_instance_valid(e) and (e.is_in_group("bosses") or "boss_phase" in e)

## Boss-Phasenwechsel (Gegner ruft game.boss_phase(self, n, pause)): Signal fuer HUD/Art/Audio,
## Hitstop, Spieler-i-frames fuer die Pause, Hazards weg, Schockwelle schiebt Spieler weg, 1 Wasser-Pickup.
signal boss_phase_changed(boss: Node, phase: int)
var boss_phase_now := 0

## Music: fight <-> boss track. Boss phases are pushed by the boss itself.
var _boss: Node = null
var _boss_on := false   # freed _boss != null is unreliable -> explicit flag
var _scan_t := 0.0
func _music_tick() -> void:
	if not started or over: return
	if Sfx.has_method("ambient_intensity"):
		Sfx.ambient_intensity(clampf(Inputs._group("enemies").size() / 16.0, 0.0, 1.0))
	if is_instance_valid(_boss) and _boss.get("dead") != true:
		return
	_scan_t -= get_process_delta_time()
	if _scan_t > 0.0: return
	_scan_t = 0.5
	var had := _boss_on
	_boss = null
	for e in Inputs._group("enemies"):
		if is_boss(e) and e.get("dead") != true:
			_boss = e
			break
	_boss_on = _boss != null
	if _boss_on and not had:
		Sfx.music_track("boss")
		Sfx.music_boss_phase(1, false)
		if Sfx.has_method("announce"): Sfx.announce("boss")
	elif not _boss_on and had:
		boss_phase_now = 0
		if Sfx.has_method("music_victory"):
			Sfx.music_victory()
			await get_tree().create_timer(3.0, false).timeout
		if not over: Sfx.music_track("fight")

## Swap arena visuals (same size/colliders). Emits arena_changed even without Art's builder, so hazards can react.
func _apply_mod(p: Node) -> void:
	match daily_mod:
		"glaskanone":
			p.max_hp *= 0.5
			p.hp = p.max_hp
			p.dmg_mul = 2.0
		"dauerhicks":
			p.hick_mul = 1.4
			p.heat_mul = 1.25
		"turbo":
			p.speed_mul = 1.25

func hick_revive_ready() -> bool:
	if versus: return false
	return hick_revive_left > 0 and not is_solo()

func use_hick_revive(p: Node) -> void:
	hick_revive_left -= 1
	fx("pop_text", [p.global_position + Vector3.UP * 2.6, "HICKS-REVIVE!", color_of(p.pid)])
	hick_revive_used.emit(p.pid)


## Game over -> waves stop spawning/counting.
func _stop_waves() -> void:
	if is_instance_valid(waves) and waves.has_method("stop"): waves.stop()

## Death/respawn feedback: FOV zoom on that player's split view (real-time tween).
func cam_zoom(pid: int, fov: float, hold: float = 0.8) -> void:
	if not split or not split.views.has(pid): return
	var cam: Camera3D = split.views[pid].camera
	var base: float = split.get("cam_fov") if split.get("cam_fov") != null else 55.0
	var tw: Tween = create_tween()
	tw.tween_property(cam, "fov", fov, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(cam, "fov", base, 0.5).set_trans(Tween.TRANS_SINE)

## Quitting mid-run still records the score (game_over screen saves the normal case).
## Quitting mid-run still records the score (game_over screen saves the normal case).
var _saved := false

## Top-5 per mode (Highscore.table("solo"/"coop"), Highscore.last_rank). Once per run.
var _hs_recorded := false
func mode_name() -> String:
	if versus: return "versus"
	return "daily" if daily else ("solo" if is_solo() else "coop")
