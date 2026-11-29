extends Node
## HICKS! core (3D + splitscreen). Owned by Core.
## World: Y up, ground y=0, arena x -30..30, z -17..17 (ARENA is a Rect2 in x/z).
## Groups: "players", "enemies", "pickups", "cameras" (SplitScreen cams).
## Physics layers: 1 world, 2 players, 4 enemies.
## Enemies: Node3D, func take_damage(dmg, source), var radius. Distances in x/z.

const HighscoreScript := preload("res://scripts/highscore.gd")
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
const PERK_EVERY := 3
const PERK_TIMEOUT := 8.0
const PERK_MAX := 4   # per perk; maxed perks are not offered again
const PERKS := {
	"hicks": {"name": "HICKS-RATE", "desc": "+12% schneller hicksen"},
	"chili": {"name": "CHILI-DAUER", "desc": "Chili-Tempo haelt 35% laenger"},
	"revive": {"name": "REVIVE-SPEED", "desc": "+35% schneller wiederbeleben"},
	"range": {"name": "KETTEN-REICHWEITE", "desc": "+25% Hicks-Ketten-Reichweite"},
	"water": {"name": "WASSER-KUEHLUNG", "desc": "Wasser kuehlt 30% mehr"},
	"hp": {"name": "MAX-HP", "desc": "+20 max. HP"},
}
var _perk_wave := -1
var perk_pending := {}   # pid -> ids offered
signal hick_revive_used(pid: int)
var hick_revive_left := 1
## Every chain incl. 3er/4er: players in ring order, total hits. size() = 2..4.
signal hicks_chain_multi(players: Array, hits: int)
const CHAIN_BONUS := 50   # per player: 50*(n-2)*n -> x3 = 150, x4 = 400
const CHAIN_WINDOW := 0.2
const CHAIN_DMG := 5.0
const CHAIN_WIDTH := 0.9
const CHAIN_RANGE := 20.0
var _last_hick := {}   # pid -> sec
## Arena switch: "kueche" (start) -> "nachtmarkt" from W11. Art: Fx.build_arena_nachtmarkt(size) -> Node3D.
signal arena_changed(arena: String)
## Arena rotation every ARENA_EVERY waves: kueche W1-5, nachtmarkt W6-10, eisdiele W11-15, cyclic.
const ARENA_CYCLE := ["kueche", "nachtmarkt", "eisdiele"]
const ARENA_EVERY := 5
static func arena_for_wave(n: int) -> String:
	return ARENA_CYCLE[(maxi(n, 1) - 1) / ARENA_EVERY % ARENA_CYCLE.size()]
## Rutsch-Physik: 1.0 = grip, lower = slides (player vel lerp rate *= traction). Hazards: player.slip(dur, t).
const TRACTION := {"kueche": 1.0, "nachtmarkt": 1.0, "eisdiele": 0.22}
func arena_traction() -> float:
	return float(TRACTION.get(arena_name, 1.0))
var arena_name := "kueche"
var _arena_node: Node3D
var chain_count := 0
signal player_spawned(player: Node)

const ARENA := Rect2(-30, -17, 60, 34)
const ARENA3 := ARENA   # x, z, width, depth in meters (for waves.gd)
const PlayerScript := preload("res://scripts/player.gd")
const PickupScript := preload("res://scripts/pickup.gd")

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
## Solo mode: with exactly 1 player there is no coop revive, so you get extra lives.
const SOLO_LIVES := 2
const SOLO_WAVE_HEAL := 0.10
var _heal_wave := -1
var solo_lives := SOLO_LIVES
## Short freeze-frame for impact. Real-time timer, nested calls keep the longest.
## Budget: small hitstops (kills, revive) share a refilling real-time budget + min gap,
## so many kills never stack into a stutter. force=true (death, boss kill, explode) always plays.
const HS_GAP := 0.25          # s real time between non-forced hitstops
const HS_REFILL := 0.12       # budget seconds per real second
const HS_MAX := 0.3
var _stop_until := 0
var _hs_active := false
var _hs_budget := HS_MAX
var _hs_last := 0
var hs_skipped := 0
func hitstop(dur: float = 0.06, scale: float = 0.05, force: bool = false) -> void:
	var now := Time.get_ticks_msec()
	if not force:
		_hs_budget = minf(HS_MAX, _hs_budget + float(now - _hs_last) / 1000.0 * HS_REFILL)
		if now < _stop_until + int(HS_GAP * 1000.0) and _hs_last > 0:
			hs_skipped += 1
			return
		dur = minf(dur, _hs_budget)
		if dur < 0.015:
			hs_skipped += 1
			return
		_hs_budget -= dur
		_hs_last = now
	var until := now + int(dur * 1000.0)
	if until <= _stop_until: return
	_stop_until = until
	_hs_active = true
	Engine.time_scale = minf(scale, Engine.time_scale) if Engine.time_scale < 1.0 else scale
	# reset happens in _hitstop_tick (timer + ms rounding could leave it stuck)

## Combo: kills within COMBO_WINDOW chain up (shared across players, infection chains count).
const COMBO_WINDOW := 1.6
var combo := 0
var combo_t := 0.0
var best_combo := 0
func add_combo(pos: Vector3) -> int:
	combo += 1
	combo_t = COMBO_WINDOW
	best_combo = maxi(best_combo, combo)
	combo_changed.emit(combo, pos)
	if randf() < 0.015 and not _has_gurke(): spawn_pickup.call_deferred("gurke", pos)
	if combo >= 2 and Sfx.has_method("play_combo_tick"): Sfx.play_combo_tick(combo)
	if combo >= 3:
		Sfx.play_combo(mini(combo - 2, 5), pos)
		fx("pop_text", [pos + Vector3.UP * 2.6, "%dx COMBO" % combo, Color("ffe14a")])
	return (combo - 1) * 5   # bonus points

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
const VS_WIN := 3
const VS_HIT_DMG := 20.0
const VS_ROUND_GAP := 3.0
const VS_START_DELAY := 2.0
var versus := false
## Versus arena: smaller play_rect (VS_RECT) with fence + cover blocks (VS_COVER, block bullets + players).
## art hooks (optional): fx("build_vs_fence",[VS_RECT.size]) at VS_RECT center, fx("build_vs_cover",[Vector3 size]) per block.
## Versus power-ups (pickup kinds): "turbo" (+45 % speed 6 s), "schild" (blocks next hit, 8 s). art: build_turbo/build_schild.
const VS_RECT := Rect2(-16, -10, 32, 20)
const VS_COVER := [Rect2(-8, -5, 2, 2), Rect2(6, -5, 2, 2), Rect2(-8, 3, 2, 2), Rect2(6, 3, 2, 2), Rect2(-2, -0.6, 4, 1.2)]
const VS_POWERUPS := ["turbo", "schild"]
var play_rect := ARENA
var vs_wins := {}
var vs_round := 0
var vs_active := false
var _vs_pending := false
## Daily modifier: one per day (from daily_seed), only in daily mode. game.daily_mod = id ("" if none),
## DAILY_MODS[id] = {name, desc} for HUD/title. Override: env HICKS_DAILY_MOD=<id>. signal daily_mod_set(id) at setup.
signal daily_mod_set(id: String)
const DAILY_MODS := {
	"eiszeit": {"name": "EISZEIT", "desc": "Immer Eisdiele: alles rutscht"},
	"nachtschicht": {"name": "NACHTSCHICHT", "desc": "Immer Nachtmarkt"},
	"glaskanone": {"name": "GLASKANONE", "desc": "Halbe HP, doppelter Schaden"},
	"dauerhicks": {"name": "DAUERHICKS", "desc": "Hicks 40 % öfter, Chili heizt mehr"},
	"turbo": {"name": "TURBO", "desc": "Alle 25 % schneller"},
	"gurkenregen": {"name": "GURKENREGEN", "desc": "Viele Gurkengläser, kein Wasser"},
}
var daily_mod := ""
static func daily_mod_for(day_seed: int) -> String:
	var ids := DAILY_MODS.keys()
	ids.sort()
	return ids[(day_seed * 7 + 3) % ids.size()]

static func daily_seed() -> int:
	return int(Time.get_date_string_from_system().replace("-", ""))

func _ready() -> void:
	add_to_group("game")
	daily = OS.get_environment("HICKS_DAILY") == "1" or bool(Engine.get_meta("hicks_daily", false))
	versus = OS.get_environment("HICKS_VERSUS") == "1" or bool(Engine.get_meta("hicks_versus", false))
	if not versus and Fx.has_method("prewarm"): Fx.prewarm()   # Gegner-Templates vorab (kein Ruckler beim 1. Spawn)
	_lobby_music.call_deferred()
	if Fx.has_method("gpu_warmup"): Fx.gpu_warmup.call_deferred(world)   # Shader-Vorlauf im Warte-Bildschirm
	if daily:
		seed(daily_seed())
		var env_mod := OS.get_environment("HICKS_DAILY_MOD")
		daily_mod = env_mod if DAILY_MODS.has(env_mod) else daily_mod_for(daily_seed())
		_announce_mod.call_deferred()
	_build_world()
	split = SplitScreen.new()
	split.world_root = world
	add_child(split)
	Inputs.player_joined.connect(_on_player_joined)
	if Inputs.has_signal("player_left"):
		Inputs.player_left.connect(_on_player_left)
	if Inputs.has_signal("recenter"):
		Inputs.recenter.connect(recenter_cam)
	game_over.connect(_stop_waves)
	if ResourceLoader.exists("res://scenes/enemies/waves.tscn"):
		var w: Node = load("res://scenes/enemies/waves.tscn").instantiate()
		if w is Node3D:   # 2D leftovers would break the 3D world
			waves = w
			waves.set("arena", ARENA)
			waves.set("spawn_parent", world)
			world.add_child(waves)
			if waves.has_signal("wave_cleared"):
				waves.wave_cleared.connect(_on_wave_cleared)
			if waves.has_signal("wave_started"):
				waves.wave_started.connect(_on_wave_started)
				var sw := OS.get_environment("HICKS_WAVE")   # test start wave -> matching arena right away
				if sw.is_valid_int() and int(sw) > 1: set_arena.call_deferred(arena_for_wave(int(sw)))
		else:
			w.free()
	if ResourceLoader.exists("res://scenes/ui/ui.tscn"):
		ui = load("res://scenes/ui/ui.tscn").instantiate()
		add_child(ui)
	if ClassDB.class_exists("ScreenFx") or ResourceLoader.exists("res://scripts/fx/screen_fx.gd"):
		add_child(load("res://scripts/fx/screen_fx.gd").new())
	for pid in Inputs.devices:
		_on_player_joined(pid)
	if OS.get_environment("HICKS_AUTOJOIN") == "1" and players.is_empty():
		Inputs.join_device(-1)

func _build_world() -> void:
	var art_arena = fx("build_arena", [ARENA.size])
	if art_arena != null:
		art_arena.position = Vector3(ARENA.get_center().x, 0, ARENA.get_center().y)
		world.add_child(art_arena)
		_arena_node = art_arena
	else:
		_fallback_arena()
	_colliders()
	if versus: _vs_arena()
	build_levels(arena_name)

func _fallback_arena() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.08, 0.06, 0.1)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.5, 0.65)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	world.add_child(sun)
	var arena := Node3D.new()
	if true:
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = ARENA.size
		if not HL: ground.mesh = pm
		ground.material_override = mat(Color(0.22, 0.16, 0.28))
		ground.position = Vector3(ARENA.get_center().x, 0, ARENA.get_center().y)
		arena.add_child(ground)
		var wall_c := Color(1, 0.4, 0.6)
		for side in 4:
			var w := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var horiz := side < 2
			bm.size = Vector3(ARENA.size.x + 1, 1.2, 0.5) if horiz else Vector3(0.5, 1.2, ARENA.size.y + 1)
			if not HL: w.mesh = bm
			w.material_override = mat(wall_c, 0.6)
			match side:
				0: w.position = Vector3(ARENA.get_center().x, 0.6, ARENA.position.y - 0.25)
				1: w.position = Vector3(ARENA.get_center().x, 0.6, ARENA.end.y + 0.25)
				2: w.position = Vector3(ARENA.position.x - 0.25, 0.6, ARENA.get_center().y)
				3: w.position = Vector3(ARENA.end.x + 0.25, 0.6, ARENA.get_center().y)
			arena.add_child(w)
	world.add_child(arena)

func _vs_arena() -> void:
	play_rect = VS_RECT
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.name = "VsCover"
	var c := VS_RECT.get_center()
	var fence = fx("build_vs_fence", [VS_RECT.size])
	if fence is Node3D:
		fence.position = Vector3(c.x, 0, c.y)
		world.add_child(fence)
	else:
		for side in 4:
			var horiz := side < 2
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(VS_RECT.size.x + 0.6, 0.7, 0.3) if horiz else Vector3(0.3, 0.7, VS_RECT.size.y + 0.6)
			if not HL: m.mesh = bm
			m.material_override = mat(Color("ffd23a"), 0.8)
			var zz := [VS_RECT.position.y - 0.15, VS_RECT.end.y + 0.15]
			var xx := [VS_RECT.position.x - 0.15, VS_RECT.end.x + 0.15]
			m.position = Vector3(c.x, 0.35, zz[side]) if horiz else Vector3(xx[side - 2], 0.35, c.y)
			world.add_child(m)
	for r in VS_COVER:
		var size := Vector3(r.size.x, 1.4, r.size.y)
		var pos := Vector3(r.get_center().x, 0.7, r.get_center().y)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		body.add_child(cs)
		var v = fx("build_vs_cover", [size])
		if not (v is Node3D):
			v = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = size
			if not HL: v.mesh = bm
			v.material_override = mat(Color(0.55, 0.3, 0.6))
			v.position = pos
		else:
			v.position = Vector3(pos.x, 0, pos.z)
		world.add_child(v)
	world.add_child(body)

## True if a point (x/z) is inside a versus cover block.
func cover_hit(pos: Vector3, r := 0.0) -> bool:
	if not versus: return false
	for c in VS_COVER:
		if c.grow(r).has_point(Vector2(pos.x, pos.z)): return true
	return false

## --- Ebenen (Core): Plattform-Inseln + Rampen pro Arena. Boden bleibt offen (Gegner laufen drumherum/Rampe hoch).
## Jede Plattform: StaticBody3D (layer 1), Gruppe "platforms", meta size (Vector3, Boden-Mitte = Node-Origin),
## top (float), theme (arena), ramp {dir "+x"/"-x"/"+z"/"-z", run, width, height}. Art: Fx.build_platform(size, theme),
## optional Fx.build_ramp(Vector3(run, h, width), theme) (Keil, steile Seite bei local x=0, faellt nach +X ab).
## Gegner-KI: game.ground_height(pos) / ground_y(pos) / platform_height_at(pos) -> Hoehe der Oberflaeche unter pos.
## Levels v2: optional 7. Feld = obere Ebene [x, z, breite, tiefe, top] (nur per Sprung von Ebene 1, Diff <= 1.9 m).
const PLATFORM_LAYOUTS := {   # [x, z, breite(x), tiefe(z), hoehe, rampen-richtung, (ebene2)]
	"kueche": [[-17.0, -9.0, 8.0, 5.0, 2.0, "+z", [-19.0, -10.25, 3.5, 2.5, 3.8]], [17.0, 9.0, 8.0, 5.0, 1.6, "-z", [19.0, 10.25, 3.5, 2.5, 3.5]], [0.0, -11.0, 7.0, 4.0, 2.0, "+z"], [-21.0, 10.0, 6.0, 4.0, 1.2, "+x"]],
	"nachtmarkt": [[-17.0, 9.0, 8.0, 5.0, 2.0, "-z", [-19.0, 10.25, 3.5, 2.5, 3.8]], [0.0, 11.0, 7.0, 4.0, 2.0, "-z"], [17.0, -9.0, 8.0, 5.0, 1.6, "+z", [19.0, -10.25, 3.5, 2.5, 3.5]], [22.0, 10.0, 5.0, 4.0, 1.2, "-x"], [-22.0, -10.0, 5.0, 4.0, 1.2, "+z"]],
	"eisdiele": [[-15.0, -10.0, 6.0, 5.0, 2.0, "+z"], [0.0, -12.0, 6.0, 4.0, 2.0, "+z"], [15.0, -10.0, 6.0, 5.0, 1.4, "+z"], [-15.0, 10.0, 6.0, 5.0, 1.4, "-z"], [15.0, 10.0, 6.0, 5.0, 1.6, "-z", [15.0, 11.25, 3.5, 2.5, 3.5]]],
}
## Bruecken zwischen zwei gleich hohen Inseln: [x0, z0, x1, z1, breite, top] (achsparallel). Darunter frei (Unterkante top-0.3).
const BRIDGE_LAYOUTS := {
	"kueche": [[-13.0, -10.25, -3.5, -10.25, 2.0, 2.0]],
	"nachtmarkt": [[-13.0, 10.25, -3.5, 10.25, 2.0, 2.0]],
	"eisdiele": [[-12.0, -11.25, -3.0, -11.25, 2.0, 2.0]],
}
## +1 Vertikalelement pro Welt: Turm ueber den 2 m-Inseln (3.6 m Deck, Rampe vom Boden).
## [x, z, breite, tiefe, hoehe, rampen-richtung] — erreichbar zu Fuss, Sprung von 2 m (~2.5 m Apex) oder Polster (4.5 m).
const TOWER_LAYOUTS := {
	"kueche": [12.0, 0.0, 4.0, 4.0, 3.6, "+x"],       # Mid-Ost, Rampe nach +X (weg von Mitte/Polster)
	"nachtmarkt": [-12.0, 0.0, 4.0, 4.0, 3.6, "-x"],  # Mid-West, Rampe nach -X
	"eisdiele": [0.0, 8.0, 4.0, 4.0, 3.6, "+x"],      # Nord-Mitte, Rampe nach +X (nicht ueber Ursprung)
}

## Sprungpolster am Boden: [x, z]. Spieler drauf -> Abschuss auf ~JUMP_PAD_HEIGHT m. Gegner nicht.
const PAD_LAYOUTS := {
	"kueche": [[-10.0, 5.0], [10.0, -5.0]],
	"nachtmarkt": [[10.0, 4.0], [-10.0, -5.0]],
	"eisdiele": [[-8.0, 3.0], [8.0, -3.0]],
}
const JUMP_PAD_RADIUS := 0.9
const JUMP_PAD_HEIGHT := 4.5
signal jump_pad_used(pad: Node3D, player: Node)
var jump_pads: Array = []   # Node3D, Gruppe "jump_pads", meta jump_pad=true, power (vy m/s), radius
var _live: Array = []       # platforms, einmal pro Physik-Frame gefiltert
var _live_frame := -1
var _cams: Array = []       # Split-Kameras, nicht jedes Frame per Gruppe
const RAMP_SLOPE := 2.2   # Rampenlaenge pro m Hoehe (~24 Grad)
const RAMP_W := 3.0
var platforms: Array = []   # [{rect, top, ramp, edge, axis, run, node}]
var _platform_root: Node3D
const BRIDGE_THICK := 0.3

func build_levels(arena: String) -> void:
	if is_instance_valid(_platform_root): _platform_root.queue_free()
	_platform_root = null
	jump_pads.clear()
	_live_frame = -1
	_live.clear()
	# Art-Treppen/Bruecken (Fx._register_plat) der aktuellen Arena behalten, alles andere raus
	platforms = platforms.filter(func(pl): return _plat_live(pl) and is_instance_valid(_arena_node) and _arena_node.is_ancestor_of(pl.node))
	if versus or OS.get_environment("HICKS_NO_LEVELS") == "1": return
	_platform_root = Node3D.new()
	_platform_root.name = "Levels"
	world.add_child(_platform_root)
	for spec in PLATFORM_LAYOUTS.get(arena, PLATFORM_LAYOUTS["kueche"]):
		_add_platform(spec, arena)
		if spec.size() > 6: _add_tier2(platforms[platforms.size() - 1], spec[6], arena)
	for b in BRIDGE_LAYOUTS.get(arena, []): _add_bridge(b, arena)
	var tw = TOWER_LAYOUTS.get(arena)
	if tw: _add_tower(tw, arena)
	for pd in PAD_LAYOUTS.get(arena, []): _add_jump_pad(Vector2(pd[0], pd[1]), arena)
	_lift_bodies()

## Turm: gleiche Geometrie wie eine Insel (Block + Rampe vom Boden), als "Tower" markiert.
func _add_tower(spec: Array, theme: String) -> void:
	_add_platform(spec, theme)
	var pl: Dictionary = platforms[platforms.size() - 1]
	pl["tower"] = true
	var n = pl.get("node")
	if n != null and is_instance_valid(n):
		n.name = "Tower"
		n.set_meta("tower", true)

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

## Bruecke (Steg) zwischen zwei Inseln, Plattenstaerke 0.3, darunter frei. meta fx_kind "span" (wie Art-Bruecken).
func _add_bridge(spec: Array, theme: String) -> void:
	var a := Vector2(spec[0], spec[1])
	var b := Vector2(spec[2], spec[3])
	var w: float = spec[4]
	var top: float = spec[5]
	var length := a.distance_to(b)
	var along_x := absf(b.x - a.x) >= absf(b.y - a.y)
	var c := (a + b) * 0.5
	var body := StaticBody3D.new()
	body.name = "Bridge%d" % platforms.size()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(c.x, 0, c.y)
	body.rotation.y = 0.0 if along_x else PI / 2
	body.add_to_group("platforms")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length + 0.6, BRIDGE_THICK, w)   # 0.3 m in die Inseln hinein, keine Fuge
	cs.shape = bs
	cs.position.y = top - BRIDGE_THICK * 0.5
	body.add_child(cs)
	var vis = fx("build_bridge", [length, top, w, theme])
	if not (vis is Node3D):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(length, BRIDGE_THICK, w)
		if not HL: m.mesh = bm
		m.position.y = top - BRIDGE_THICK * 0.5
		m.material_override = mat(Color(0.62, 0.45, 0.3))
		vis = m
	body.add_child(vis)
	var rect := Rect2(c - (Vector2(length, w) if along_x else Vector2(w, length)) * 0.5, Vector2(length, w) if along_x else Vector2(w, length))
	body.set_meta("size", Vector3(rect.size.x, top, rect.size.y))
	body.set_meta("top", top)
	body.set_meta("theme", theme)
	body.set_meta("bridge", true)
	body.set_meta("fx_kind", "span")
	body.set_meta("fx_rect", rect)
	body.set_meta("fx_top", top)
	body.set_meta("fx_reg", true)   # Core registriert selbst (kein Doppel durch Fx._ensure_plat_reg)
	_platform_root.add_child(body)
	platforms.append({"rect": rect, "top": top, "ramp": Rect2(), "edge": c, "axis": Vector2.ZERO, "run": 0.0, "node": body, "bridge": true})

## Sprungpolster: kein Collider (Gegner laufen drueber), Abschuss in _pads_tick.
func _add_jump_pad(c: Vector2, theme: String) -> void:
	var pad := Node3D.new()
	pad.name = "JumpPad%d" % jump_pads.size()
	pad.position = Vector3(c.x, 0, c.y)
	pad.add_to_group("jump_pads")
	pad.set_meta("jump_pad", true)
	pad.set_meta("power", sqrt(2.0 * PlayerScript.GRAVITY * JUMP_PAD_HEIGHT))
	pad.set_meta("radius", JUMP_PAD_RADIUS)
	pad.set_meta("theme", theme)
	var vis = fx("build_jump_pad", [JUMP_PAD_RADIUS, theme])
	if not (vis is Node3D):
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = JUMP_PAD_RADIUS
		cm.bottom_radius = JUMP_PAD_RADIUS * 1.1
		cm.height = 0.12
		if not HL: m.mesh = cm
		m.position.y = 0.06
		m.material_override = mat(Color("ffe14a"), 1.6)
		vis = m
	pad.add_child(vis)
	_platform_root.add_child(pad)
	jump_pads.append(pad)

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

func _pads_tick() -> void:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	_dedupe_platforms()
	if jump_pads.is_empty(): return
	for pad in jump_pads:
		if not is_instance_valid(pad): continue
		var r: float = float(pad.get_meta("radius", JUMP_PAD_RADIUS))
		var power: float = float(pad.get_meta("power", 14.7))
		var py: float = pad.global_position.y + 0.25
		for p in players.values():
			if not is_instance_valid(p) or not p.alive or p.global_position.y > py: continue
			var d := dist_xz(p.global_position, pad.global_position)
			if p.pad_lock == pad:
				if d > r + 0.4: p.pad_lock = null   # Polster verlassen -> wieder scharf
				continue
			if not p.is_on_floor() or d > r: continue   # erst landen (Stampfer), dann Abschuss
			if p.launch(power):
				p.pad_lock = pad
				jump_pad_used.emit(pad, p)
				fx("burst", [pad.global_position + Vector3.UP * 0.3, Color("ffe14a"), 10])
	if _PERF: pf("pads_tick", Time.get_ticks_usec() - _t0)

func _add_platform(spec: Array, theme: String) -> void:
	var c := Vector2(spec[0], spec[1])
	var size := Vector3(spec[2], spec[4], spec[3])
	var h := size.y
	var dir: String = spec[5]
	var body := StaticBody3D.new()
	body.name = "Platform%d" % platforms.size()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(c.x, 0, c.y)
	body.add_to_group("platforms")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = h * 0.5
	body.add_child(cs)
	var vis = fx("build_platform", [size, theme])
	if not (vis is Node3D):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		if not HL: m.mesh = bm
		m.position.y = h * 0.5
		m.material_override = mat(Color(0.42, 0.32, 0.5))
		vis = m
	body.add_child(vis)
	# Rampe: Keil an der Plattformkante, faellt nach aussen ab
	var axis := (Vector2(1, 0) if dir.ends_with("x") else Vector2(0, 1)) * (1.0 if dir.begins_with("+") else -1.0)
	var along_x := absf(axis.x) > 0.5
	var half_ext := (size.x if along_x else size.z) * 0.5
	var w := minf(RAMP_W, size.z if along_x else size.x)
	var run := h * RAMP_SLOPE
	var yaw := 0.0
	match dir:
		"-x": yaw = PI
		"+z": yaw = -PI / 2
		"-z": yaw = PI / 2
	var rs := CollisionShape3D.new()
	var cp := ConvexPolygonShape3D.new()
	cp.points = PackedVector3Array([Vector3(0, 0, -w / 2), Vector3(0, 0, w / 2), Vector3(0, h, -w / 2), Vector3(0, h, w / 2), Vector3(run, 0, -w / 2), Vector3(run, 0, w / 2)])
	rs.shape = cp
	rs.position = Vector3(axis.x * half_ext, 0, axis.y * half_ext)
	rs.rotation.y = yaw
	body.add_child(rs)
	var holder := Node3D.new()
	holder.name = "Ramp"
	holder.position = rs.position
	holder.rotation.y = yaw
	var rv = fx("build_ramp", [Vector3(run, h, w), theme])
	if not (rv is Node3D):
		var rm := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.left_to_right = 0.0
		pm.size = Vector3(run, h, w)
		if not HL: rm.mesh = pm
		rm.position = Vector3(run * 0.5, h * 0.5, 0)
		rm.material_override = mat(Color(0.5, 0.38, 0.58))
		rv = rm
	holder.add_child(rv)
	body.add_child(holder)
	body.set_meta("size", size)
	body.set_meta("top", h)
	body.set_meta("theme", theme)
	body.set_meta("ramp", {"dir": dir, "run": run, "width": w, "height": h})
	_platform_root.add_child(body)
	var edge := c + axis * half_ext
	var perp := Vector2(absf(axis.y), absf(axis.x)) * (w * 0.5)
	var far := edge + axis * run
	var rr := Rect2(edge - perp, Vector2.ZERO).expand(edge + perp).expand(far - perp).expand(far + perp)
	platforms.append({"rect": Rect2(c - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z)), "top": h, "ramp": rr, "edge": edge, "axis": axis, "run": run, "node": body})

## Neue Plattformen (Arena-Wechsel): niemand steckt drin -> auf die Oberflaeche heben.
func _lift_bodies() -> void:
	for grp in ["players", "downed", "enemies", "pickups"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node3D and is_instance_valid(n):
				if solid_at(n.global_position + Vector3.UP * 0.05):
					n.global_position.y = ground_height(n.global_position) + 0.05
	_lock_pads_under_players()

## Wer beim Bau/Respawn schon auf einem Polster steht, wird nicht sofort abgeschossen.
func _lock_pads_under_players() -> void:
	for p in players.values():
		if not is_instance_valid(p): continue
		p.set("pad_lock", null)
		for pad in jump_pads:
			if is_instance_valid(pad) and dist_xz(p.global_position, pad.global_position) <= float(pad.get_meta("radius", JUMP_PAD_RADIUS)) + 0.4:
				p.set("pad_lock", pad)

## Sicherer Punkt nahe pos: in der Arena, nicht in fester Geometrie, nicht auf einem Polster; y = Oberflaeche.
func safe_point(pos: Vector3, r := 0.6) -> Vector3:
	var p := clamp_to_arena(pos, r + 0.2)
	for pad in jump_pads:
		if not is_instance_valid(pad): continue
		var pr: float = float(pad.get_meta("radius", JUMP_PAD_RADIUS)) + r + 0.3
		var d := Vector2(p.x - pad.global_position.x, p.z - pad.global_position.z)
		if d.length() < pr:
			d = (d.normalized() if d.length() > 0.05 else Vector2(1, 0)) * pr
			p = clamp_to_arena(Vector3(pad.global_position.x + d.x, 0, pad.global_position.z + d.y), r + 0.2)
	p.y = ground_height(p) + 0.05   # ueber einer Insel/Bruecke: oben drauf (nie im Block)
	return p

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

## Steckt pos in fester Geometrie (Inselblock, Rampen-/Treppenkeil, Brueckenplatte)? Fuer Schuesse.
func solid_at(pos: Vector3) -> bool:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	var p := Vector2(pos.x, pos.z)
	for pl in _live_plats():
		var h := _plat_surface(pl, p)
		if h <= 0.0 or pos.y >= h: continue
		if pl.get("span", false) and pos.y < h - BRIDGE_THICK - 0.05: continue   # unter der Bruecke frei
		if _PERF: pf("solid_at", Time.get_ticks_usec() - _t0)
		return true
	if _PERF: pf("solid_at", Time.get_ticks_usec() - _t0)
	return false
func ground_y(pos) -> float: return ground_height(pos)
func platform_height_at(pos) -> float: return ground_height(pos)

## Zufallspunkt oben auf einer Plattform (Belohnung fuers Springen); ohne Plattformen random_point().
## tier: 0 = alle flachen Flaechen, 1 = nur Ebene 1 (+Bruecken), 2 = nur obere Ebene. Treppen/Rampen nie.
func platform_point(margin := 0.8, tier := 0) -> Vector3:
	var pool := platforms.filter(func(pl): return _plat_live(pl) and not (pl.ramp.has_area() and pl.ramp == pl.rect) and (tier == 0 or int(pl.get("tier", 1)) == tier))
	if pool.is_empty(): return random_point(2.0) if tier != 2 else platform_point(margin, 1)
	var pl: Dictionary = pool.pick_random()
	var r: Rect2 = pl.rect.grow(-margin)
	return Vector3(randf_range(r.position.x, r.end.x), pl.top, randf_range(r.position.y, r.end.y))

func _colliders() -> void:
	# invisible colliders, independent of Art's visuals (layer 1 = world)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var c := ARENA.get_center()
	for spec in [[Vector3(c.x, -0.5, c.y), Vector3(ARENA.size.x + 4, 1, ARENA.size.y + 4)],
			[Vector3(c.x, 1.5, ARENA.position.y - 0.5), Vector3(ARENA.size.x + 2, 3, 1)],
			[Vector3(c.x, 1.5, ARENA.end.y + 0.5), Vector3(ARENA.size.x + 2, 3, 1)],
			[Vector3(ARENA.position.x - 0.5, 1.5, c.y), Vector3(1, 3, ARENA.size.y + 2)],
			[Vector3(ARENA.end.x + 0.5, 1.5, c.y), Vector3(1, 3, ARENA.size.y + 2)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[1]
		cs.shape = bs
		cs.position = spec[0]
		body.add_child(cs)
	world.add_child(body)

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

func _on_player_joined(pid: int) -> void:
	if players.has(pid) or over:
		return
	var p := CharacterBody3D.new()
	p.set_script(PlayerScript)
	p.pid = pid
	p.color = color_of(pid)
	p.position = Vector3(-3.0 + 2.0 * pid, 0, 0)
	p.name = "Player%d" % pid
	players[pid] = p
	world.add_child(p)
	_apply_mod(p)
	_tune_shadows.call_deferred()
	p.died.connect(_on_player_died)
	p.hiccup.connect(_on_hiccup)
	player_spawned.emit(p)
	if not started:
		started = true
		Sfx.music(true, "fight")
		if Sfx.has_method("ambient"): Sfx.ambient(true)
		if waves and waves.has_method("start") and not versus:
			waves.start()
	if versus:
		vs_wins[pid] = int(vs_wins.get(pid, 0))
		if vs_active: p.die()   # joined mid-round: waits for next round
		elif players.size() >= 2 and not _vs_pending:
			_vs_pending = true
			get_tree().create_timer(VS_START_DELAY, false).timeout.connect(_vs_start_round)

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

func _on_hiccup(p: Node) -> void:
	if not is_instance_valid(p) or not p.alive: return
	var now := Time.get_ticks_msec() / 1000.0
	var grp: Array = []
	for o in get_tree().get_nodes_in_group("players"):
		if o == p or not o.alive: continue
		if now - float(_last_hick.get(o.pid, -9.0)) <= CHAIN_WINDOW and dist_xz(o.global_position, p.global_position) <= CHAIN_RANGE * (1.0 + 0.25 * maxi(_perk_of(o, "range"), _perk_of(p, "range"))):
			grp.append(o)
	_last_hick[p.pid] = now
	if grp.is_empty(): return
	grp.append(p)
	_chain(grp)

## 2 players: one bolt. 3/4: ring (triangle/square) + everything inside, KETTE x3/x4, bonus score each.
func _chain(grp: Array) -> void:
	var n := grp.size()
	var c := Vector3.ZERO
	for q in grp: c += q.global_position
	c /= n
	if n >= 3:
		grp.sort_custom(func(x, y): return atan2(x.global_position.z - c.z, x.global_position.x - c.x) < atan2(y.global_position.z - c.z, y.global_position.x - c.x))
	var poly := PackedVector2Array()
	for q in grp: poly.append(Vector2(q.global_position.x, q.global_position.z))
	var edges := 1 if n == 2 else n
	var dmg := chain_damage() * (1.0 + 0.25 * (n - 2))
	var hits := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e): continue
		var ep := Vector2(e.global_position.x, e.global_position.z)
		var er: float = float(e.get("radius")) if e.get("radius") != null else 0.6
		var who: Node = null
		for i in edges:
			var pa: Vector2 = poly[i]
			var seg: Vector2 = poly[(i + 1) % n] - pa
			var t := clampf((ep - pa).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
			if (ep - pa).distance_to(seg * t) <= CHAIN_WIDTH + er:
				who = grp[i] if t < 0.5 else grp[(i + 1) % n]
				break
		if who == null and n >= 3 and Geometry2D.is_point_in_polygon(ep, poly):
			who = grp[0]
		if who:
			who.deal(e, dmg)
			hits += 1
	chain_count += 1
	var col: Color = color_of(grp[0].pid)
	for q in grp: col = col.lerp(color_of(q.pid), 0.5)
	col = col.lightened(0.4)
	if n >= 3 and fx3d() and Fx.has_method("chain_poly"):
		fx("chain_poly", [grp.duplicate(), col])
		edges = 0
	for i in edges:
		var pa: Vector3 = grp[i].global_position + Vector3.UP
		var pb: Vector3 = grp[(i + 1) % n].global_position + Vector3.UP
		if fx3d() and Fx.has_method("chain_bolt"):
			fx("chain_bolt", [pa, pb, col])
		else:
			_chain_fallback(pa, pb, col)
	var txt := "KETTE!" if n == 2 else "KETTE x%d!" % n
	if n >= 3:
		var bonus := CHAIN_BONUS * (n - 2) * n
		for q in grp: q.score += bonus
		txt += " +%d" % bonus
		fx("burst", [c + Vector3.UP, col, 24])
	fx("pop_text", [c + Vector3.UP * 2.5, txt, Color("fff27a")])
	hicks_chain.emit(grp[0], grp[n - 1], hits)
	hicks_chain_multi.emit(grp, hits)

## Scales with endless HP (+10 %/wave from W11) so the chain stays worth it.
func chain_damage() -> float:
	var w: int = int(waves.get("wave")) if waves and waves.get("wave") != null else 1
	return CHAIN_DMG * pow(1.1, maxi(0, w - 10))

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

func _on_player_died(p: Node) -> void:
	if versus:
		_vs_check.call_deferred()
		return
	var last := get_tree().get_nodes_in_group("players").is_empty()
	var a := get_tree().get_nodes_in_group("players")
	if a.size() == 1 and not is_solo() and Sfx.has_method("announce"):
		Sfx.announce("last_player", a[0].pid)
	var final := last and not (is_solo() and solo_lives > 0)
	cam_zoom(p.pid, 34.0, 1.0 if not final else 2.0)
	hitstop(0.7 if not final else 1.6, 0.3 if not final else 0.2, true)
	if is_solo() and solo_lives > 0:
		solo_lives -= 1
		Sfx.play("life_lost", p, p.pid)
		if Inputs.has_method("rumble_event"): Inputs.rumble_event(p.pid, "life_lost")
		await get_tree().create_timer(2.0, false).timeout
		if is_instance_valid(p) and not p.alive and not over:
			p.revive()
			p.hp = p.max_hp
			p.heat = 0.0
			p.invuln = 1.25
		return
	if final:
		await get_tree().create_timer(1.6, true, false, true).timeout
	else:
		await get_tree().process_frame
	if get_tree().get_nodes_in_group("players").is_empty() and not over:
		over = true
		Engine.time_scale = 1.0
		_record_highscore()
		game_over.emit()
		if Sfx.has_method("ambient"): Sfx.ambient(false)
		if Sfx.has_method("music_game_over"): Sfx.music_game_over()
		else: Sfx.music(false)
		if HighscoreScript.last_rank >= 0 and Sfx.has_method("music_highscore"): Sfx.music_highscore()

func _vs_spawn_pos(i: int, n: int) -> Vector3:
	var a := TAU * float(i) / float(maxi(n, 1)) + PI
	var c := ARENA.get_center()
	return Vector3(c.x + cos(a) * 7.0, 0, c.y + sin(a) * 5.0)

func _vs_start_round() -> void:
	_vs_pending = false
	if over or players.size() < 2: return
	vs_round += 1
	var ids := players.keys()
	ids.sort()
	for i in ids.size():
		var p = players.get(ids[i])
		if not is_instance_valid(p): continue
		if not p.alive: p.revive()
		p.hp = p.max_hp
		if p.has_method("reset_hicks"): p.reset_hicks()
		p.invuln = 1.0
		p.turbo_t = 0.0
		p.shield_t = 0.0
		p.global_position = _vs_spawn_pos(i, ids.size())
	for b in get_tree().get_nodes_in_group("bullets"): b.queue_free()
	vs_active = true
	vs_round_started.emit(vs_round)
	fx("pop_text", [Vector3(ARENA.get_center().x, 3.0, ARENA.get_center().y), "RUNDE %d!" % vs_round, Color("fff27a")])

func _vs_check() -> void:
	if not vs_active or over: return
	var alive := get_tree().get_nodes_in_group("players")
	if alive.size() > 1: return
	vs_active = false
	var w: int = alive[0].pid if alive.size() == 1 else -1
	if w >= 0: vs_wins[w] = int(vs_wins.get(w, 0)) + 1
	vs_round_won.emit(w, vs_wins.duplicate())
	if w >= 0 and vs_wins[w] >= VS_WIN:
		over = true
		Engine.time_scale = 1.0
		vs_match_won.emit(w, vs_wins.duplicate())
		Sfx.music(false)
		return
	_vs_pending = true
	get_tree().create_timer(VS_ROUND_GAP, false).timeout.connect(_vs_start_round)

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

func _physics_process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	if over:
		if ui == null:
			for pid in players:
				if Inputs.pressed(pid, "confirm"):
					restart()
		return
	if not started:
		return
	_pads_tick()
	pickup_timer -= dt
	if pickup_timer <= 0.0:
		pickup_timer = randf_range(3.5, 6.5)
		if get_tree().get_nodes_in_group("pickups").size() < (3 if is_solo() else 5):
			var r := randf()
			if versus and r < 0.3:
				spawn_pickup(VS_POWERUPS.pick_random(), random_point(2.0))
				return
			if daily_mod == "gurkenregen":
				spawn_pickup("gurke" if r < 0.3 and not _has_gurke() else "chili", random_point(2.0))
				return
			if r >= 0.05 and r < 0.15 and _team_hurt() and not _has_kind("doener"):
				spawn_pickup("doener", random_point(2.0))
				return
			# ~35 % oben auf einer Plattform: Springen lohnt sich
			var rp := randf()   # ~12 % Bonus ganz oben (Ebene 2), ~35 % auf Ebene 1, Rest Boden
			var at := platform_point(0.6, 2) if rp < PICKUP_ON_TIER2 else (platform_point() if rp < PICKUP_ON_TIER2 + PICKUP_ON_PLATFORM else random_point(2.0))
			spawn_pickup("gurke" if r < 0.05 and not _has_gurke() else ("chili" if r < 0.55 else "water"), at)
	if _PERF: pf("game._physics_process", Time.get_ticks_usec() - _t0)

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

const PICKUP_ON_PLATFORM := 0.35
const PICKUP_ON_TIER2 := 0.12
func spawn_pickup(kind: String, pos: Vector3) -> Node:
	var k := Node3D.new()
	k.set_script(PickupScript)
	k.kind = kind
	if not versus: pos.y = surface_below(pos, 0.6) if pos.y > 0.05 else (ground_height(pos) if solid_at(pos) else 0.0)   # auf Plattform liegen, nicht drin
	k.position = pos
	world.add_child(k)
	return k

func spawn(node: Node) -> void:
	world.add_child(node)

func random_point(margin := 2.0) -> Vector3:
	var r := play_rect.grow(-margin)
	for _i in 8:
		var p := Vector3(randf_range(r.position.x, r.end.x), 0, randf_range(r.position.y, r.end.y))
		if not cover_hit(p, 0.8):
			p.y = 0.0 if not solid_at(p + Vector3.UP * 0.05) else ground_height(p)
			return p
	return Vector3(r.get_center().x, 0, r.end.y - 1.0)

func clamp_to_arena(pos: Vector3, r := 0.0) -> Vector3:
	var a := play_rect.grow(-r)
	return Vector3(clampf(pos.x, a.position.x, a.end.x), pos.y, clampf(pos.z, a.position.y, a.end.y))

func view_rect(pid: int) -> Rect2:
	return split.rect_for(pid) if split else get_viewport().get_visible_rect()

## Same players (Inputs.devices) rejoin automatically after reload; mode (solo/coop/daily) stays.
func restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_hs_active = false
		_stop_until = 0        # pause cancels hitstop/slowmo, menu runs at real speed
		Engine.time_scale = 1.0
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		Sfx.music(false)
		Engine.time_scale = 1.0
		if started and not over:
			save_score()   # quit mid-run still counts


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
const BOSS_PHASE_PUSH := 7.0
var boss_phase_now := 0
func boss_phase(boss: Node, n: int, pause: float = 1.2) -> void:
	if over: return
	boss_phase_now = n
	hitstop(0.2, 0.08, true)
	var bp: Vector3 = boss.global_position if is_instance_valid(boss) else Vector3.ZERO
	for p in players.values():
		if not is_instance_valid(p) or not p.alive: continue
		p.invuln = maxf(p.invuln, pause + 0.3)
		var d: Vector3 = (p.global_position - bp) * Vector3(1, 0, 1)
		if d.length() < 9.0:
			p.vel += (d.normalized() if d.length() > 0.01 else Vector3.FORWARD) * BOSS_PHASE_PUSH
	for h in get_tree().get_nodes_in_group("hazards"):
		if is_instance_valid(h): h.queue_free()
	if n >= 2 and not _has_kind("water"):
		spawn_pickup("water", random_point(3.0))
	boss_phase_changed.emit(boss, n)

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


## Koop: downed players stand up again when a wave is cleared.
func _on_wave_started(n: int) -> void:
	set_arena(arena_for_wave(n))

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

func _announce_mod() -> void:
	daily_mod_set.emit(daily_mod)
	if daily_mod in ["eiszeit", "nachtschicht"]: set_arena("kueche")
	var c := ARENA.get_center()
	fx("pop_text", [Vector3(c.x, 3.0, c.y), "TAGES-CHALLENGE: " + str(DAILY_MODS[daily_mod].name), Color("7af0ff")])

func set_arena(arena: String) -> void:
	if daily_mod == "eiszeit": arena = "eisdiele"
	elif daily_mod == "nachtschicht": arena = "nachtmarkt"
	if arena == arena_name: return
	var node = fx("build_arena_" + arena, [ARENA.size])
	if node is Node3D:
		if is_instance_valid(_arena_node): _arena_node.queue_free()
		node.position = Vector3(ARENA.get_center().x, 0, ARENA.get_center().y)
		world.add_child(node)
		_arena_node = node
	arena_name = arena
	build_levels(arena)
	arena_changed.emit(arena)
	_tune_shadows.call_deferred()   # neue Arena-Lichter: Fill ohne Schatten, Kaskaden nach Spielerzahl

func hick_revive_ready() -> bool:
	if versus: return false
	return hick_revive_left > 0 and not is_solo()

func use_hick_revive(p: Node) -> void:
	hick_revive_left -= 1
	fx("pop_text", [p.global_position + Vector3.UP * 2.6, "HICKS-REVIVE!", color_of(p.pid)])
	hick_revive_used.emit(p.pid)

func _on_wave_cleared(_n: int = 0) -> void:
	hick_revive_left = 1
	if _n > 0 and _n % PERK_EVERY == 0 and _n != _perk_wave:
		_perk_wave = _n   # max 1 offer per wave, even if wave_cleared fires repeatedly
		offer_perks()
	for p in get_tree().get_nodes_in_group("downed"):
		if is_instance_valid(p) and not p.alive and p.has_method("revive"):
			p.revive()
			p.hp = maxf(p.hp, p.max_hp * 0.5)
	for p in players.values():
		if is_instance_valid(p): p.set("downs", 0)
	# 1P balancing: small heal per cleared wave (bot sims lost ~20 hp/wave W2-5 with no recovery)
	if is_solo() and _n != _heal_wave:
		_heal_wave = _n
		for p in players.values():
			if is_instance_valid(p) and p.alive: p.hp = minf(p.max_hp, p.hp + p.max_hp * SOLO_WAVE_HEAL)


## Game over -> waves stop spawning/counting.
func _stop_waves() -> void:
	if is_instance_valid(waves) and waves.has_method("stop"): waves.stop()

func offer_perks() -> void:
	for pid in players.keys():
		if perk_pending.has(pid): continue
		var p = players.get(pid)
		if not is_instance_valid(p): continue
		var ids: Array = PERKS.keys().filter(func(id): return _perk_of(p, id) < PERK_MAX)
		if ids.is_empty(): continue
		ids.shuffle()
		ids = ids.slice(0, 3)   # 1 aus 3
		perk_pending[pid] = ids
		perk_offer.emit(pid, ids)
		get_tree().create_timer(PERK_TIMEOUT, false).timeout.connect(_perk_timeout.bind(pid, ids))

func _perk_timeout(pid: int, ids: Array) -> void:
	if perk_pending.get(pid) == ids: choose_perk(pid, ids[randi() % ids.size()])

func choose_perk(pid: int, id: String) -> bool:
	if not perk_pending.has(pid) or not PERKS.has(id): return false
	perk_pending.erase(pid)
	var p = players.get(pid)
	if not is_instance_valid(p) or not p.has_method("add_perk"): return false
	var lvl: int = p.add_perk(id)
	fx("pop_text", [p.global_position + Vector3.UP * 2.6, PERKS[id].name + (" " + str(lvl) if lvl > 1 else "") + "!", color_of(pid)])
	perk_chosen.emit(pid, id, lvl)
	return true

## Death/respawn feedback: FOV zoom on that player's split view (real-time tween).
func cam_zoom(pid: int, fov: float, hold: float = 0.8) -> void:
	if not split or not split.views.has(pid): return
	var cam: Camera3D = split.views[pid].camera
	var base: float = split.get("cam_fov") if split.get("cam_fov") != null else 55.0
	var tw: Tween = create_tween()
	tw.tween_property(cam, "fov", fov, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(cam, "fov", base, 0.5).set_trans(Tween.TRANS_SINE)

## R3 recenter: snap that player's split cam onto him, reset FOV + tilt.
## Camera focus: player position clamped into play_rect shrunk by CAM_MARGIN, so edge views show arena
## instead of void (player then sits off-center but stays in view). Use for follow-cam targets.
const CAM_MARGIN := Vector2(7.0, 4.5)
const CAM_JUMP_FOLLOW := 0.35
func cam_focus(pos: Vector3) -> Vector3:
	var _t0 := Time.get_ticks_usec() if _PERF else 0
	var r := play_rect.grow_individual(-CAM_MARGIN.x, -CAM_MARGIN.y, -CAM_MARGIN.x, -CAM_MARGIN.y)
	if r.size.x <= 0.0: r = Rect2(play_rect.get_center().x, r.position.y, 0, r.size.y)
	if r.size.y <= 0.0: r = Rect2(r.position.x, play_rect.get_center().y, r.size.x, 0)
	# Hoehe: Plattform-Ebene voll, Sprungbogen nur gedaempft (kein Kamera-Hopsen bei jedem Hicks)
	var gy := surface_below(pos)
	var y := lerpf(gy, pos.y, CAM_JUMP_FOLLOW) if pos.y >= gy else pos.y
	var out := Vector3(clampf(pos.x, r.position.x, r.end.x), y, clampf(pos.z, r.position.y, r.end.y))
	if _PERF: pf("cam_focus", Time.get_ticks_usec() - _t0)
	return out

func recenter_cam(pid: int) -> void:
	if not split or not split.views.has(pid): return
	var p = players.get(pid)
	if not is_instance_valid(p): return
	var cam: Camera3D = split.views[pid].camera
	var off: Vector3 = split.get("cam_offset") if split.get("cam_offset") != null else Vector3(0, 14, 9)
	cam.fov = split.get("cam_fov") if split.get("cam_fov") != null else 55.0
	cam.global_position = cam_focus(p.global_position) + off
	cam.look_at(cam.global_position - off, Vector3.UP)
	cam.h_offset = 0.0
	cam.v_offset = 0.0

func on_revived(p: Node) -> void:
	if not is_instance_valid(p): return
	cam_zoom(p.pid, 66.0, 0.15)
	hitstop(0.25, 0.4)
	fx("pop_text", [p.global_position + Vector3.UP * 2.4, "HICKS!" if not is_solo() else "NOCHMAL!", color_of(p.pid)])
	fx("burst", [p.global_position + Vector3.UP, color_of(p.pid), 16])

## Quitting mid-run still records the score (game_over screen saves the normal case).
## Quitting mid-run still records the score (game_over screen saves the normal case).
var _saved := false
func save_score() -> void:
	if _saved or over: return
	_saved = true
	_record_highscore()

## Top-5 per mode (Highscore.table("solo"/"coop"), Highscore.last_rank). Once per run.
var _hs_recorded := false
func mode_name() -> String:
	if versus: return "versus"
	return "daily" if daily else ("solo" if is_solo() else "coop")
func combo_left() -> float:
	return clampf(combo_t / COMBO_WINDOW, 0.0, 1.0) if combo > 0 else 0.0
func _record_highscore() -> void:
	if versus: return
	if _hs_recorded or not started: return
	_hs_recorded = true
	run_stats_ready.emit(run_stats())
	var w: int = int(waves.get("wave")) if waves and waves.get("wave") != null else 0
	HighscoreScript.record(mode_name(), total_score(), w, best_combo, players.size())
	# Hut-Freischaltungen (lebenslange Statistik)
	var run := {"kills": 0, "perfects": 0, "best_wave": w, "max_multi": 0}
	for p in players.values():
		if not is_instance_valid(p): continue
		run.kills += int(p.get("kills"))
		run.perfects += int(p.get("perfect_count"))
		run.max_multi = maxi(run.max_multi, int(p.get("best_multi")))
	Unlocks.record_run(run)


## Hot-leave: remove the player node unless it is the last one.
func _on_player_left(pid: int) -> void:
	if not players.has(pid) or players.size() <= 1: return
	var p: Node = players[pid]
	players.erase(pid)
	_tune_shadows.call_deferred()
	if is_instance_valid(p):
		p.remove_from_group("players")
		p.remove_from_group("downed")
		fx("burst", [p.global_position + Vector3.UP, color_of(pid), 12])
		p.queue_free()
	await get_tree().process_frame
	if versus and not over:
		if players.size() < 2:
			var w: int = players.keys()[0] if players.size() == 1 else -1
			vs_active = false
			over = true
			vs_match_won.emit(w, vs_wins.duplicate())
			Sfx.music(false)
		else: _vs_check()
		return
	if started and not over and get_tree().get_nodes_in_group("players").is_empty():
		over = true
		_record_highscore()
		game_over.emit()
		if Sfx.has_method("ambient"): Sfx.ambient(false)
		if Sfx.has_method("music_game_over"): Sfx.music_game_over()
		else: Sfx.music(false)
		if HighscoreScript.last_rank >= 0 and Sfx.has_method("music_highscore"): Sfx.music_highscore()
