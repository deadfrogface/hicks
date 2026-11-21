extends Node3D
## Wellensystem. In game.gd einfach instanzieren (scenes/enemies/waves.tscn) und
## optional `arena` setzen. Gegner landen als Geschwister in get_parent() bzw. `spawn_parent`.
## Signale: wave_started(n), wave_cleared(n), boss_spawned(boss)
class_name Waves

signal wave_started(n: int)
signal wave_cleared(n: int)
signal boss_spawned(boss: Node)
signal enemy_killed(enemy: Node, score: int)
## Themen-Wellen (W2/12/22.. ZOMBIE-HORDE, W3/7/13/17.. GEISTERSTUNDE): theme_wave(n, "zombies"|"geister")
## HUD/Art/Audio: wave_theme lesen oder Signal nutzen. Sfx: wave_zombies, wave_geister. Fx.theme_wave(theme) optional.
signal theme_wave(n: int, theme: String)
var wave_theme := ""

const BEAR := preload("res://scenes/enemies/cough_bear.tscn")
const GHOST := preload("res://scenes/enemies/sneeze_ghost.tscn")
const BOSS := preload("res://scenes/enemies/diaphragm_boss.tscn")
const HEDGEHOG := preload("res://scenes/enemies/fart_hedgehog.tscn")
const FROG := preload("res://scenes/enemies/yawn_frog.tscn")
const LLAMA := preload("res://scenes/enemies/spit_llama.tscn")
const MOLE := preload("res://scenes/enemies/burp_mole.tscn")
const WHALE := preload("res://scenes/enemies/wasabi_whale.tscn")
const PRETZEL := preload("res://scenes/enemies/pretzel.tscn")
const GRILLMASTER := preload("res://scenes/enemies/grill_master.tscn")
const MINT := preload("res://scenes/enemies/mint_ghost.tscn")
const GRILL := preload("res://scripts/enemies/grill_plate.gd")
const STALL := preload("res://scripts/enemies/market_stall.gd")
const SCOOP := preload("res://scenes/enemies/scoop_buddy.tscn")
const LANTERN := preload("res://scenes/enemies/lantern_ghost.tscn")
const RUTSCH := preload("res://scenes/enemies/rutsch_kugel.tscn")
const GRABSCHER := preload("res://scenes/enemies/grabscher.tscn")
const KNOEDEL := preload("res://scenes/enemies/knoedel.tscn")
const MOEWE := preload("res://scenes/enemies/zapfen_moewe.tscn")
const VS_HAZ := preload("res://scripts/enemies/vs_hazard.gd")
const POPCORN := preload("res://scenes/enemies/popcorn_bag.tscn")
const EISKOENIG := preload("res://scenes/enemies/eiskoenig.tscn")
const SUPPENKASPER := preload("res://scenes/enemies/suppenkasper.tscn")
const ZAUSEL := preload("res://scenes/enemies/zausel.tscn")
var _scoop_tier := 3
const ICE := preload("res://scripts/enemies/ice_patch.gd")
const CANNON := preload("res://scripts/enemies/softeis_cannon.gd")
const WORLD_ELITE := preload("res://scripts/enemies/world_elite.gd")
## Welt-Elite je Arena (ab W6): Wirt-Typen + Variante (siehe world_elite.gd)
const WE_HOSTS := {"kueche": ["bear", "hedgehog"], "nachtmarkt": ["popcorn", "lantern", "bear", "hedgehog"], "eisdiele": ["rutsch", "bear", "frog"]}
const WE_KIND := {"kueche": "walze", "nachtmarkt": "boeller", "eisdiele": "frost"}
const NODE_CAP := 1500   # ab hier keine neuen Gegner (Perf), ausser es leben < 4

@export var arena := Rect2(-18, -12, 36, 24)  # XZ-Bereich in Metern
@export var autostart := false
@export var pause_between := 2.5
var spawn_parent: Node = null

var wave := 0
var to_spawn: Array = []
var spawn_timer := 0.0
var gap := 0.0
var running := false
var _cleared_wave := -1   # wave_cleared nur 1x pro Welle
var stall_t := 6.0
var pending := 0   # angekuendigte, noch nicht gespawnte Gegner
@export var telegraph := 0.7

func _ready() -> void:
	add_to_group("waves")
	call_deferred("_vs_hazard")
	if autostart:
		call_deferred("start")

## VERSUS: Eiszapfen-Regen anhaengen (aus in Coop).
func _vs_hazard() -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null or g.get("versus") != true: return
	for c in get_children():
		if c.get_script() == VS_HAZ: return
	add_child(VS_HAZ.new())

func start() -> void:
	if not is_inside_tree():
		call_deferred("start")
		return
	var g := get_tree().get_first_node_in_group("game")
	if g:
		var consts: Dictionary = g.get_script().get_script_constant_map() if g.get_script() else {}
		for k in ["ARENA3", "ARENA"]:
			if consts.has(k) and consts[k] is Rect2:
				arena = consts[k]
				break
	if arena.size.x > 200.0:  # alter 2D-Pixelwert -> Default in Metern
		arena = Rect2(-18, -12, 36, 24)
		if spawn_parent == null and g.get("world"): spawn_parent = g.world
	running = true
	gap = 1.0
	var sw := OS.get_environment("HICKS_WAVE")   # Test-Hook: Startwelle
	if sw.is_valid_int() and int(sw) > 1: wave = int(sw) - 1
	_cleared_wave = wave   # Startwelle zaehlt nicht als geklaert

func stop() -> void:
	running = false
	pending = 0
	to_spawn.clear()

func _target() -> Node:
	return spawn_parent if spawn_parent else get_parent()

func is_solo() -> bool:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.has_method("is_solo"): return g.is_solo()
	return player_count() == 1

func player_count() -> int:
	return maxi(1, get_tree().get_nodes_in_group("players").size() + get_tree().get_nodes_in_group("downed").size())

func max_alive() -> int:
	return 8 + 4 * player_count()

func alive_enemies() -> int:
	return get_tree().get_nodes_in_group("enemies").size()

func _process(delta: float) -> void:
	if not running: return
	var g := get_tree().get_first_node_in_group("game")
	if g and g.get("over") == true:
		running = false
		to_spawn.clear()
		return
	_market(delta)
	_eisdiele()
	if to_spawn.size() > 0:
		spawn_timer -= delta
		if spawn_timer <= 0 and alive_enemies() + pending < max_alive() and (alive_enemies() < 4 or get_tree().get_node_count() < NODE_CAP):
			var first: String = to_spawn.pop_front()
			var at := _announce(first)
			# Rudel: normale Gegner kommen zu 2-3 nebeneinander (Ansage gleichzeitig) -> echte Gruppen statt Einzelgaenger
			var pack := 1
			if not SOLO_KINDS.has(first) and at != Vector3.INF:
				var want := 1 + (1 if randf() < 0.35 + wave * 0.06 else 0) + (1 if player_count() >= 3 and randf() < 0.6 else 0)
				while pack < want and to_spawn.size() > 0 and not SOLO_KINDS.has(String(to_spawn[0])) \
						and alive_enemies() + pending < max_alive():
					var off := Vector2(1.7, 0.0).rotated(TAU * pack / 3.0 + randf() * 0.5)
					_announce(to_spawn.pop_front(), _pack_point(at, off))
					pack += 1
			# Takt: mehr Spieler = schneller nachlegen; Rudel zaehlt anteilig
			var pfac := 1.0 + 0.2 * (player_count() - 1)
			spawn_timer = maxf(0.2, 0.65 - wave * 0.03 - maxi(0, wave - 3) * 0.05) * (1.0 + 0.6 * (pack - 1)) / pfac
		return
	_straggler(delta)
	if alive_enemies() == 0 and pending == 0:
		if wave > 0 and _cleared_wave != wave:
			_cleared_wave = wave
			wave_cleared.emit(wave)
		gap -= delta
		if gap <= -(pause_between * (0.5 if is_solo() else 1.0)) or wave == 0 and gap <= 0:
			_begin_wave(wave + 1)

## Nachzuegler (kein Boss): ist nur noch 1-2 Gegner uebrig und nichts mehr im Spawn, nach 20 s meta "straggler"
## (enemy_base zieht ihn zum Spieler, kein Rueckzug), nach 35 s zusaetzlich 4 %/s HP-Verlust -> Welle haengt nie.
var _strag_t := 0.0
func _straggler(delta: float) -> void:
	var es := get_tree().get_nodes_in_group("enemies")
	var lim := 2 if wave <= 10 else 4   # W11+: Rest-Trupp frueher heranziehen (Ziel <=2,5 min/Welle)
	if es.size() == 0 or es.size() > lim or pending > 0 or wave % 5 == 0:
		_strag_t = 0.0
		return
	_strag_t += delta
	if _strag_t < (20.0 if wave <= 10 else 12.0): return
	for e in es:
		if not is_instance_valid(e) or e.get("dead") == true: continue
		if not e.has_meta("straggler"): e.set_meta("straggler", true)
		if _strag_t >= (35.0 if wave <= 10 else 25.0) and e.has_method("take_damage") and e.get("max_hp") != null:
			e.hp -= float(e.max_hp) * 0.04 * delta
			if e.hp <= 0.0 and e.has_method("die"): e.die()

## Nachtmarkt: 2 Grillplatten liegen fest, Marktstaende kippen alle 5-8 s neben Spielern um.
func _market(delta: float) -> void:
	if not _is_market():
		for h in get_tree().get_nodes_in_group("market_hazards"): h.queue_free()
		return
	if get_tree().get_nodes_in_group("market_hazards").is_empty() or not _has_grill():
		var c := arena.get_center()
		for sx in [-1.0, 1.0]:
			var g: Node3D = GRILL.new()
			g.position = Vector3(c.x + sx * arena.size.x * 0.28, 0.0, c.y + sx * arena.size.y * 0.18)
			_target().add_child(g)
	if alive_enemies() == 0: return
	stall_t -= delta
	if stall_t > 0.0: return
	stall_t = randf_range(5.0, 8.0) * (1.3 if is_solo() else 1.0)
	var ps := get_tree().get_nodes_in_group("players")
	if ps.is_empty(): return
	var p: Node3D = ps.pick_random()
	var off := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(2.5, 4.0)
	var pos := Vector3(p.global_position.x, 0.0, p.global_position.z) + off
	var a := arena.grow(-1.5)
	pos.x = clampf(pos.x, a.position.x, a.end.x)
	pos.z = clampf(pos.z, a.position.y, a.end.y)
	var st: Node3D = STALL.new()
	st.position = pos
	_target().add_child(st)
	# kippt Richtung Spieler
	var to := Vector3(p.global_position.x - pos.x, 0.0, p.global_position.z - pos.z)
	if to.length() > 0.1: st.look_at(pos + to, Vector3.UP)

func _is_market() -> bool:
	return _arena() == "nachtmarkt"

func _arena_for(n: int) -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.has_method("arena_for_wave"): return g.arena_for_wave(n)
	return ["kueche", "nachtmarkt", "eisdiele"][int(maxi(0, n - 1) / 5) % 3]

## Kugel-Kumpel in bestimmter Stufe (Eiskoenig-Wurf), normal skaliert.
func spawn_scoop(at: Vector3, tier := 3) -> Node:
	_scoop_tier = tier
	var e := _spawn("scoop", at)
	_scoop_tier = 3
	return e

func _arena() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.get("arena_name") != null: return g.arena_name
	# Fallback ohne game: Rotation alle 5 Wellen kueche/nachtmarkt/eisdiele
	return ["kueche", "nachtmarkt", "eisdiele"][int(maxi(0, wave - 1) / 5) % 3]

## Eisdiele: 3 feste Eisflaechen + 2 Softeis-Kanonen am Rand (nur hier).
func _eisdiele() -> void:
	var here := _arena() == "eisdiele"
	var have := get_tree().get_nodes_in_group("eis_hazards")
	if not here:
		for h in have: h.queue_free()
		return
	if not have.is_empty(): return
	var c := arena.get_center()
	for k in [Vector2(-0.3, -0.2), Vector2(0.3, 0.22), Vector2(0.0, 0.05)]:
		var ip: Node3D = ICE.new()
		ip.size = Vector2(randf_range(3.5, 4.8), randf_range(2.2, 3.2))
		ip.position = Vector3(c.x + k.x * arena.size.x, 0.0, c.y + k.y * arena.size.y)
		ip.rotation.y = randf() * PI
		_target().add_child(ip)
	for sx in [-1.0, 1.0]:
		var cn: Node3D = CANNON.new()
		cn.position = Vector3(c.x + sx * (arena.size.x * 0.5 - 1.0), 0.0, c.y - sx * arena.size.y * 0.25)
		if is_solo(): cn.interval = Vector2(5.5, 8.0)
		_target().add_child(cn)

## Fremd erzeugte Gegner (z.B. Kugel-Kumpel-Teilung) ins Wellensystem haengen.
func adopt(e: Node3D) -> void:
	e.died.connect(_on_died)
	_target().add_child(e)

func _has_grill() -> bool:
	for h in get_tree().get_nodes_in_group("market_hazards"):
		if h.get_script() == GRILL: return true
	return false

func _begin_wave(n: int) -> void:
	wave = n
	gap = 0.0
	var players := maxi(1, get_tree().get_nodes_in_group("players").size())
	to_spawn.clear()
	# W11-14: mit 50 % darf 1 Elite dieser Welle oben auf dem Turmdeck spawnen (Test: HICKS_DECK_ELITE=1 -> immer)
	_deck_elite = 1 if n >= 11 and n <= 15 and n % 5 != 0 and not versus_mode() and (randf() < 0.5 or OS.get_environment("HICKS_DECK_ELITE") == "1") else 0
	if n % 5 == 0:
		to_spawn.append("boss")
		# Endlos ab W20: Boss bekommt Eskorte (Brezel-Trupps, ab W30 Grillmeister)
		if n >= 20:
			for i in (0 if is_solo() else 1) + int((n - 20) / 10): to_spawn.append("pretzel")
			if n >= 30: to_spawn.append("grillmaster")
	else:
		# Endlos ab W11: Anzahl waechst nur noch halb so schnell, dafuer zaeher/haerter/mehr Elites
		var ne := mini(n, 10) + int(maxi(0, n - 10) * 0.5)
		var count := 4 + int(ne * 2.5) + int((players - 1) * (2.0 + ne * 0.12))
		if is_solo(): count = maxi(4, int(round(count * (1.0 if n < 5 else (0.65 if n < 8 else minf(1.0, 0.65 + 0.07 * (n - 7)))))))   # W8+ sanft statt Sprung 0.65->1.0
		elif players >= 3 and n >= 6 and n < 10: count = int(round(count * (0.7 + 0.08 * (n - 6))))   # 3-4P: Nachtmarkt-Einstieg W6-9 weicher (QA: GO W6-7, Ziel W8-10)
		if n > 10: count = int(round(count * 0.55))   # W11+: weniger, dafuer zaeher/schneller (Ziel <=2,5 min/Welle)
		wave_theme = _theme_for(n)
		if wave_theme == "geister": count = int(round(count * 0.9))
		for i in count:
			to_spawn.append(_theme_kind(n) if wave_theme != "" else _pick_kind(n))
		# Mini-Bosse je Arena in der 4. Welle des 5er-Blocks (W9 Grillmeister, W14 Eiskoenig, ...)
		if (n - 1) % 5 == 3:
			var ar := _arena_for(n)
			if ar == "nachtmarkt" and n >= 9: to_spawn.insert(mini(3, to_spawn.size()), "grillmaster")
			elif ar == "eisdiele": to_spawn.insert(mini(3, to_spawn.size()), "eiskoenig")
			elif ar == "kueche": to_spawn.insert(mini(3, to_spawn.size()), "suppenkasper")
		# Nachtmarkt 3. Welle: Zuckerwatte-Zausel (W8, W23, ...)
		elif (n - 1) % 5 == 2 and _arena_for(n) == "nachtmarkt":
			to_spawn.insert(mini(3, to_spawn.size()), "zausel")
		# Turm-Posten ab W3: genau 1 Fernkaempfer oben auf dem Turmdeck (nicht Versus/Boss, nur mit Turm)
		if n >= 3 and not versus_mode() and not _tower().is_empty():
			to_spawn.insert(mini(2, to_spawn.size()), "perch")
	if n % 5 == 0: wave_theme = ""
	spawn_timer = 0.3
	if wave_theme != "": _announce_theme(n)
	var sx := get_node_or_null("/root/Sfx")
	if sx and sx.has_method("music_wave"): sx.music_wave(n)
	if n % 5 != 0 and sx and sx.has_method("announce"): sx.announce("wave", n)
	wave_started.emit(n)

func _theme_for(n: int) -> String:
	if versus_mode(): return ""
	match n % 10:
		2: return "zombies"
		3, 7: return "geister"
	return ""

func versus_mode() -> bool:
	var g := get_tree().get_first_node_in_group("game")
	return g != null and g.get("versus") == true

## Themen-Mix: Zombies = Kotz-Zombie/Grabscher (+Maulwurf ab W5), Geister = Poltergeist/Laterne/Minzgeist; 20 % normal.
func _theme_kind(n: int) -> String:
	if randf() < 0.2: return _pick_kind(n)
	var r := randf()
	if wave_theme == "zombies":
		if _arena() == "kueche" and r < 0.4: return "grabscher"
		if n >= 5 and r < 0.55: return "mole"
		return "bear"
	if _arena() == "nachtmarkt" and r < 0.3: return "lantern"
	if n >= 7 and r < 0.45: return "mint"
	return "ghost"

func _announce_theme(n: int) -> void:
	theme_wave.emit(n, wave_theme)
	var txt := "ZOMBIE-HORDE!" if wave_theme == "zombies" else "GEISTERSTUNDE!"
	var col := Color(0.55, 0.85, 0.4) if wave_theme == "zombies" else Color(0.8, 0.9, 1.0)
	var c := arena.get_center()
	var fx := get_node_or_null("/root/Fx")
	if fx:
		if fx.has_method("theme_wave"): fx.theme_wave(wave_theme)
		elif fx.has_method("pop_text"): fx.pop_text(Vector3(c.x, 3.0, c.y), txt, col)
	var sx := get_node_or_null("/root/Sfx")
	if sx and sx.has_method("play"): sx.play("wave_" + wave_theme)

## Ebenen aktiv (Core: game.platforms nicht leer; aus in Versus/HICKS_NO_LEVELS)
func _has_levels() -> bool:
	var g := get_tree().get_first_node_in_group("game")
	return g != null and "platforms" in g and not g.platforms.is_empty()

func _pick_kind(n: int) -> String:
	var w := {"bear": 1.0, "ghost": clampf(0.25 + n * 0.08, 0.25, 0.8)}
	if n >= 3: w["hedgehog"] = clampf(0.2 + (n - 3) * 0.08, 0.2, 0.6)
	if n >= 4: w["frog"] = clampf(0.2 + (n - 4) * 0.06, 0.2, 0.5)
	if n >= 4: w["llama"] = clampf(0.15 + (n - 4) * 0.06, 0.15, 0.5)
	if n >= 5: w["mole"] = clampf(0.15 + (n - 5) * 0.05, 0.15, 0.4) * (0.6 if is_solo() else 1.0)
	if n >= 8: w["mint"] = clampf(0.12 + (n - 8) * 0.04, 0.12, 0.35) * (0.6 if is_solo() else 1.0)
	if _arena() == "nachtmarkt": w["popcorn"] = (clampf(0.3 + (n - 6) * 0.03, 0.3, 0.5) * 0.6 if is_solo() else clampf(0.15 + (n - 6) * 0.06, 0.15, 0.5))
	if _arena() == "nachtmarkt": w["lantern"] = (clampf(0.3 + (n - 6) * 0.03, 0.3, 0.5) * 0.6 if is_solo() else clampf(0.15 + (n - 6) * 0.06, 0.15, 0.5))
	if _arena() == "eisdiele": w["rutsch"] = clampf(0.3 + (n - 11) * 0.03, 0.3, 0.5) * (0.6 if is_solo() else 1.0)
	if _arena() == "eisdiele": w["moewe"] = clampf(0.25 + (n - 11) * 0.025, 0.25, 0.45) * (0.6 if is_solo() else 1.0)
	if _arena() == "eisdiele": w["scoop"] = clampf(0.3 + (n - 11) * 0.03, 0.3, 0.5) * (0.6 if is_solo() else 1.0)
	if _arena() == "kueche" and n >= 2: w["grabscher"] = clampf(0.25 + (n - 2) * 0.04, 0.25, 0.45) * (0.6 if is_solo() else 1.0)
	if n >= 3 and _has_levels(): w["knoedel"] = clampf(0.15 + (n - 3) * 0.04, 0.15, 0.4) * (0.6 if is_solo() else 1.0)
	if n >= (6 if is_solo() else 7): w["pretzel"] = clampf(0.1 + (n - 6) * 0.03, 0.1, 0.3) * (0.5 if is_solo() else 1.0)
	var total := 0.0
	for k in w: total += w[k]
	var r := randf() * total
	for k in w:
		r -= w[k]
		if r <= 0: return k
	return "bear"

## Gameplay: Gegner tauchen meist im Ring 9-15 m um einen lebenden Spieler auf (mit Boden-Ansage), statt nur am
## Arena-Rand (60 x 34 m) -> vorher war ~60 % der Zeit kein Gegner in Reichweite ("Geh-Simulator").
const NEAR_SPAWN_CHANCE := 0.7
func _near_point() -> Vector3:
	var ps: Array = []
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p) and p.get("alive") != false: ps.append(p)
	if ps.is_empty(): return Vector3.INF
	var g := get_tree().get_first_node_in_group("game")
	var a := arena.grow(-1.5)
	for i in 12:
		var p: Node3D = ps.pick_random()
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var c2 := Vector2(p.global_position.x, p.global_position.z) + dir * randf_range(9.0, 15.0)
		if not a.has_point(c2): continue
		var c := Vector3(c2.x, 0.0, c2.y)
		if g and g.has_method("solid_at") and g.solid_at(c + Vector3.UP * 0.3): continue
		var ok := true
		for q in ps:
			if Vector2(q.global_position.x - c.x, q.global_position.z - c.z).length() < 7.0: ok = false; break
		if ok: return c
	return Vector3.INF

## Waehrend der Ansage kann ein Spieler auf den Spawn-Punkt zugelaufen sein: unter 4 m wird der Punkt vom
## naechsten Spieler weg auf 5 m geschoben (innerhalb der Arena), damit niemand ohne Vorwarnung Kontaktschaden bekommt.
func _push_from_players(pos: Vector3) -> Vector3:
	var a := arena.grow(-1.0)
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("alive") == false: continue
		var d := Vector2(pos.x - p.global_position.x, pos.z - p.global_position.z)
		if d.length() < 4.0:
			var dir := d.normalized() if d.length() > 0.05 else Vector2.RIGHT.rotated(randf() * TAU)
			var np := Vector2(p.global_position.x, p.global_position.z) + dir * 5.0
			if not a.has_point(np): np = Vector2(p.global_position.x, p.global_position.z) - dir * 5.0
			np = Vector2(clampf(np.x, a.position.x, a.end.x), clampf(np.y, a.position.y, a.end.y))
			return Vector3(np.x, pos.y, np.y)
	return pos

func _edge_point() -> Vector3:
	if randf() < NEAR_SPAWN_CHANCE:
		var np := _near_point()
		if np != Vector3.INF: return np
	# nicht direkt neben einem Spieler spawnen
	var best := Vector3.ZERO
	var best_d := -1.0
	var g := get_tree().get_first_node_in_group("game")
	var need := 7.0 if player_count() <= 2 else 6.0
	for i in 16:
		var v := _edge2()
		var c := Vector3(v.x, 0.0, v.y)
		if g and g.has_method("solid_at") and g.solid_at(c + Vector3.UP * 0.3): continue   # nicht in Plattformen
		var md := INF
		for p in get_tree().get_nodes_in_group("players"):
			if p is Node3D and is_instance_valid(p) and p.get("alive") != false:
				md = minf(md, Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length())
		if md >= need: return c
		if md > best_d:
			best_d = md
			best = c
	if best_d >= 0.0: return best
	var v2 := _edge2()
	return Vector3(v2.x, 0.0, v2.y)

func _edge2() -> Vector2:
	var side := randi() % 4
	match side:
		0: return Vector2(randf_range(arena.position.x, arena.end.x), arena.position.y + 1.0)
		1: return Vector2(randf_range(arena.position.x, arena.end.x), arena.end.y - 1.0)
		2: return Vector2(arena.position.x + 1.0, randf_range(arena.position.y, arena.end.y))
		_: return Vector2(arena.end.x - 1.0, randf_range(arena.position.y, arena.end.y))

## Diese Gegner kommen nie im Rudel (Bosse, Mini-Bosse, Turm-Posten)
const SOLO_KINDS := ["boss", "perch", "grillmaster", "eiskoenig", "suppenkasper", "zausel"]

## Platz fuer ein Rudel-Mitglied neben at (in der Arena, nicht in Plattformen), sonst INF -> eigener Punkt
func _pack_point(at: Vector3, off: Vector2) -> Vector3:
	var g := get_tree().get_first_node_in_group("game")
	var a := arena.grow(-1.2)
	for k in 3:
		var c := at + Vector3(off.x, 0.0, off.y).rotated(Vector3.UP, k * 1.1)
		if not a.has_point(Vector2(c.x, c.z)): continue
		if g and g.has_method("solid_at") and g.solid_at(c + Vector3.UP * 0.3): continue
		return c
	return Vector3.INF

## Bodenmarker + Puff, dann erst Gegner spawnen (faire Ansage). Gibt den Spawn-Punkt zurueck (Boss/sofort: INF).
func _announce(kind: String, at := Vector3.INF) -> Vector3:
	var pos := at if at != Vector3.INF else _edge_point()
	if kind == "perch":
		var tw := _tower()
		if tw.is_empty(): kind = _pick_kind(wave)   # Turm weg (Arenawechsel): normaler Spawn
		else:
			var r: Rect2 = tw.rect.grow(-1.0)
			var top: float = tw.top
			pos = Vector3(randf_range(r.position.x, r.end.x), top, randf_range(r.position.y, r.end.y))
	if kind == "boss" or telegraph <= 0.0:
		_spawn(kind, pos)
		return Vector3.INF
	pending += 1
	var col: Color = {"bear": Color(0.7, 0.5, 0.3), "ghost": Color(0.85, 0.9, 1.0), "hedgehog": Color(0.6, 0.45, 0.2), "frog": Color(0.4, 0.9, 0.4), "llama": Color(0.95, 0.9, 0.7), "mole": Color(0.5, 0.35, 0.25), "mint": Color(0.55, 1.0, 0.8), "pretzel": Color(0.75, 0.5, 0.2), "grillmaster": Color(1, 0.5, 0.2), "scoop": Color(1, 0.75, 0.82), "eiskoenig": Color(0.6, 0.9, 1.0), "suppenkasper": Color(1, 0.65, 0.3), "zausel": Color(1, 0.6, 0.85), "lantern": Color(1, 0.7, 0.25), "popcorn": Color(0.95, 0.3, 0.3), "rutsch": Color(0.7, 0.9, 1.0), "moewe": Color(0.92, 0.95, 1.0), "grabscher": Color(0.5, 0.65, 0.4), "knoedel": Color(0.93, 0.82, 0.55)}.get(kind, Color.WHITE)
	var fx := get_node_or_null("/root/Fx")
	if fx and fx.has_method("ring"): fx.ring(pos + Vector3.UP * 0.05, col, 1.2)
	get_tree().create_timer(telegraph * 0.5).timeout.connect(_tel_ring.bind(pos, col))
	get_tree().create_timer(telegraph).timeout.connect(_tel_spawn.bind(kind, pos, col))
	return pos

## Bound methods statt Lambdas: Verbindung faellt beim Freigeben automatisch weg.
func _on_died(en) -> void:
	enemy_killed.emit(en, en.score if is_instance_valid(en) else 0)

func _tel_ring(pos: Vector3, col: Color) -> void:
	var fx := get_node_or_null("/root/Fx")
	if fx and fx.has_method("ring"): fx.ring(pos + Vector3.UP * 0.05, col, 1.2)

func _tel_spawn(kind: String, pos: Vector3, col: Color) -> void:
	pending = maxi(0, pending - 1)
	if not running or not is_inside_tree(): return
	pos = _push_from_players(pos)
	_spawn(kind, pos)
	var fx := get_node_or_null("/root/Fx")
	if fx and fx.has_method("burst"): fx.burst(pos + Vector3.UP * 0.5, col, 10)

## Turmdeck der aktuellen Arena (Core: game.platforms-Eintrag mit tower=true), sonst {}.
func _tower() -> Dictionary:
	var g := get_tree().get_first_node_in_group("game")
	if g == null or not ("platforms" in g): return {}
	for pl in g.platforms:
		if pl.get("tower", false) and is_instance_valid(pl.get("node")): return pl
	return {}

## Turm-Fernkaempfer je Welt: Kueche/Eisdiele Spuck-Lama (Bogenschuss nach unten), Nachtmarkt Laternen-Geist.
const PERCH_KIND := {"kueche": "llama", "nachtmarkt": "lantern", "eisdiele": "llama"}

var _deck_elite := 0
func _spawn(kind: String, at = null) -> Node:
	var perch_r := Rect2()
	var perch_t := 0.0
	if kind == "perch":
		var tw := _tower()
		kind = PERCH_KIND.get(_arena(), "llama")
		if not tw.is_empty() and at is Vector3:
			perch_r = tw.rect
			at = Vector3(at.x, float(tw.top) + 0.05, at.z)
	var e: Node3D
	match kind:
		"boss":
			var lv := int(wave / 5)
			e = (WHALE if lv >= 3 and lv % 2 == 1 else BOSS).instantiate()
			e.level = int(wave / 5)
			e.dmg_mult = (0.7 if wave < 10 else 0.9) if is_solo() else (0.5 if wave < 10 and player_count() >= 3 else 1.0)
			e.player_scale = 0.7 if is_solo() else 1.0 + (0.75 if player_count() <= 2 else 1.17) * (player_count() - 1)   # QA: 4P-Bots killten W5-Boss in ~8 s, Ziel 4P >=45 s
			e.spawner = self
			var c := arena.get_center()
			e.position = Vector3(c.x, 0.0, c.y - arena.size.y * 0.3)
		"ghost":
			e = GHOST.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"hedgehog":
			e = HEDGEHOG.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"frog":
			e = FROG.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"llama":
			e = LLAMA.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"pretzel":
			e = PRETZEL.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"grillmaster":
			e = GRILLMASTER.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.8 if is_solo() else 1.0
		"popcorn":
			e = POPCORN.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"moewe":
			e = MOEWE.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.7 if is_solo() else 1.0
		"rutsch":
			e = RUTSCH.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"grabscher":
			e = GRABSCHER.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.7 if is_solo() else 1.0
		"lantern":
			e = LANTERN.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"scoop":
			e = SCOOP.instantiate()
			e.spawner = self
			if _scoop_tier == 2: e.set_tier(2, 6.0, 3.4, 0.8)
			elif _scoop_tier == 1: e.set_tier(1, 2.7, 4.25, 0.6)
			e.position = at if at is Vector3 else _edge_point()
		"zausel":
			e = ZAUSEL.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.7 if is_solo() else 1.0
			e.spawner = self
		"suppenkasper":
			e = SUPPENKASPER.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.7 if is_solo() else 1.0
		"eiskoenig":
			e = EISKOENIG.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.8 if is_solo() else 1.0
			e.spawner = self
		"mint":
			e = MINT.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		"knoedel":
			e = KNOEDEL.instantiate()
			e.position = at if at is Vector3 else _edge_point()
			e.dmg_mult = 0.7 if is_solo() else 1.0
		"mole":
			e = MOLE.instantiate()
			e.position = at if at is Vector3 else _edge_point()
		_:
			e = BEAR.instantiate()
			e.position = at if at is Vector3 else _edge_point()
	var pc := player_count()
	var hp_scale := (1.0 + wave * 0.12 + maxi(0, wave - 3) * 0.07) * (0.8 if is_solo() else 1.0 + (pc - 1) * 0.08)
	hp_scale *= 1.0 + (mini(wave, 20) - 10 if wave > 10 else 0) * 0.1 + maxi(0, wave - 20) * 0.05
	if is_solo(): hp_scale *= 1.0 + clampi(wave - 7, 0, 4) * 0.2   # Solo-Ziel GO W9-11; ab W11 kein Extra-Zuwachs (sonst Zaeh-Stillstand)
	e.arena = arena
	if kind != "boss":
		e.max_hp *= hp_scale
		e.speed *= minf(1.0 + wave * 0.03, 1.5)
		var dw := mini(wave, 20) + int(maxi(0, wave - 20) * 0.3)   # Endlos: Schaden waechst ab W20 langsamer
		e.contact_damage *= (1.0 + maxi(0, dw - 3) * 0.1 + maxi(0, dw - 10) * 0.05) * ((0.75 if wave < 8 else 1.2) if is_solo() else 1.0)
		if wave > 10:   # W11+: Druck ueber Schaden/Tempo, je Gegner etwas zaeher
			e.contact_damage *= 1.0 + mini(wave - 10, 5) * 0.06
			e.max_hp *= 1.1
			e.speed *= 1.12
		if kind in ["grillmaster", "eiskoenig", "suppenkasper", "zausel"]: e.max_hp *= 0.6 if is_solo() else 1.0
		var wek := _world_elite_roll(kind)
		if wek != "": _make_world_elite(e, wek)
		# Elite ab Welle 6: groesser, zaeher, haerter
		elif not kind in ["grillmaster", "eiskoenig", "suppenkasper", "zausel"] and wave >= (8 if is_solo() else 6) and randf() < clampf(0.08 + (wave - 6) * 0.03, 0.0, minf(0.5, 0.3 + maxi(0, wave - 10) * 0.04)) * (2.5 if kind == "llama" and wave >= 7 else (0.0 if kind == "llama" else 1.0)):
			e.max_hp *= 2.2
			e.contact_damage *= 1.5
			e.score = int(e.score * 3)
			e.set_meta("elite", true)
			e.add_to_group("elites")
			# Gold-Elite ab W12: +50 % HP, Extra-Move (enemy_base._elite_tick)
			if wave >= 12:
				e.max_hp *= 1.5
				e.set_meta("gold_elite", true)
			var sx := get_node_or_null("/root/Sfx")
			if sx: sx.play("elite_spawn", e.position)
	if _deck_elite > 0 and not perch_r.has_area() and e.has_meta("elite") and kind != "pretzel" and wave % 5 != 0:
		var tw := _tower()
		if not tw.is_empty():
			_deck_elite -= 1
			perch_r = tw.rect
			perch_t = 6.0
			var r: Rect2 = tw.rect.grow(-minf(float(e.get("radius")) + 0.3, 1.6))
			var top: float = tw.top
			e.position = Vector3(randf_range(r.position.x, r.end.x), top + 0.05, randf_range(r.position.y, r.end.y))
			var fx := get_node_or_null("/root/Fx")
			if fx and fx.has_method("ring"): fx.ring(e.position + Vector3.UP * 0.05, Color(1, 0.85, 0.3), 1.4)
	if perch_r.has_area():
		e.set("perch", perch_r)
		e.set("perch_t", perch_t)
		e.set_meta("perched", true)
	e.died.connect(_on_died)
	_target().add_child(e)
	if e.has_meta("elite") and e.get("visual") is Node3D:
		e.visual.scale *= 1.35
	if kind == "pretzel": _pretzel_squad(e)
	if kind == "boss": boss_spawned.emit(e)
	return e

func spawn_minions(at: Vector3, n: int) -> void:
	var many := player_count() >= 3
	if many:
		n = mini(n, maxi(0, 4 - get_tree().get_nodes_in_group("boss_adds").size()))
	for i in n:
		var e: Node3D = (GHOST if i % 2 == 0 else BEAR).instantiate()
		e.arena = arena
		e.position = Vector3(at.x, 0.0, at.z) + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / n) * 4.0
		e.died.connect(_on_died)
		_target().add_child(e)
		e.add_to_group("boss_adds")
		if many:
			e.contact_damage *= 0.6
			e.max_hp *= 0.75
			e.hp = minf(e.hp, e.max_hp)

## Brezel-Bande: 2 Kumpel mit gleichen Werten neben den ersten setzen.
func _pretzel_squad(lead: Node3D) -> void:
	var sq: Array = [lead]
	lead.squad = sq
	for i in 2:
		var m: Node3D = PRETZEL.instantiate()
		m.squad = sq
		sq.append(m)
		m.arena = arena
		m.position = lead.position + Vector3.RIGHT.rotated(Vector3.UP, i * PI + 0.5) * 1.2
		m.max_hp = lead.max_hp
		m.speed = lead.speed
		m.contact_damage = lead.contact_damage
		m.score = lead.score
		if lead.has_meta("elite"):
			m.set_meta("elite", true)
			m.add_to_group("elites")
		m.died.connect(_on_died)
		_target().add_child(m)
		if m.has_meta("elite") and m.get("visual") is Node3D:
			m.visual.scale *= 1.35

## Welt-Elite wuerfeln: ab W6, nur Wirt-Typen der aktuellen Arena, ~10 % (+0,5 %/Welle, max 14 %), solo x0.6,
## gleichzeitig max 1 (1-2P) bzw. 2 (3-4P). Test: HICKS_WE=1 -> 60 %.
func _world_elite_roll(kind: String) -> String:
	if wave < 6 or versus_mode(): return ""
	var ar := _arena()
	if not WE_HOSTS.has(ar) or not kind in WE_HOSTS[ar]: return ""
	if get_tree().get_nodes_in_group("world_elites").size() >= (2 if player_count() >= 3 else 1): return ""
	var ch := minf(0.10 + (wave - 6) * 0.005, 0.14) * (0.6 if is_solo() else 1.0)
	if OS.get_environment("HICKS_WE") == "1": ch = 0.6
	return WE_KIND[ar] if randf() < ch else ""

func _make_world_elite(e: Node3D, wek: String) -> void:
	e.max_hp *= 1.9
	e.score = int(e.score * 3)
	e.set_meta("elite", true)
	e.set_meta("world_elite", wek)
	e.add_to_group("elites")
	e.add_to_group("world_elites")
	var c: Node = WORLD_ELITE.new()
	c.kind = wek
	c.dmg_mult = 0.7 if is_solo() else 1.0
	c.name = "WorldElite"
	e.add_child(c)
	e.set("world_elite", c)
	var sx := get_node_or_null("/root/Sfx")
	if sx: sx.play("elite_spawn", e.position)
	if OS.get_environment("HICKS_WE_LOG") == "1": print("WORLD_ELITE spawn ", wek, " w", wave, " ", e.name)
