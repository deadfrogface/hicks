## Kernregeln aus game.gd: Arena-Wechsel, Daily-Modifier, Konstanten für andere Module.
extends HicksTestCase

const G := preload("res://scripts/game.gd")


func test_arena_wechselt_alle_5_wellen() -> void:
	check_eq(G.arena_for_wave(1), "kueche", "Welle 1")
	check_eq(G.arena_for_wave(5), "kueche", "Welle 5")
	check_eq(G.arena_for_wave(6), "nachtmarkt", "Welle 6")
	check_eq(G.arena_for_wave(11), "eisdiele", "Welle 11")
	check_eq(G.arena_for_wave(16), "kueche", "Welle 16 beginnt von vorn")
	check_eq(G.arena_for_wave(0), "kueche", "Welle 0 wie Welle 1")


func test_daily_modifier_fest_pro_tag() -> void:
	for seed_v: int in [20270101, 20270209, 20270430]:
		var a := G.daily_mod_for(seed_v)
		check(G.DAILY_MODS.has(a), "Modifier %s existiert" % a)
		check_eq(G.daily_mod_for(seed_v), a, "gleicher Tag, gleicher Modifier")
	var seen := {}
	for d in 30:
		seen[G.daily_mod_for(20270101 + d)] = true
	check(seen.size() >= 2, "Modifier wechseln ueber die Tage")


func test_abstand_xz() -> void:
	check(is_equal_approx(G.dist_xz(Vector3(0, 5, 0), Vector3(3, -2, 4)), 5.0), "Hoehe zaehlt nicht")
	check_eq(G.flat(Vector3(1, 2, 3)), Vector2(1, 3), "flat nimmt x/z")


func test_konstanten_per_reflexion_lesbar() -> void:
	# hud.gd, title.gd, waves.gd, fx.gd und sfx.gd lesen diese über get_script_constant_map() –
	# sie müssen deshalb in game.gd selbst stehen (nicht in game_teile/).
	var sc: Script = load("res://scripts/game.gd")
	var m: Dictionary = sc.get_script_constant_map()
	for k: String in ["ARENA", "ARENA3", "DAILY_MODS", "VS_WIN", "VS_ROUND_GAP", "VS_START_DELAY", "PERK_TIMEOUT"]:
		check(m.has(k), "game.gd-Konstante %s direkt lesbar" % k)
	check(m.get("ARENA") is Rect2, "ARENA ist Rect2")


func test_perks_vollstaendig() -> void:
	check(G.PERKS.size() >= 6, "mindestens 6 Perks")
	for id: String in G.PERKS:
		var p: Dictionary = G.PERKS[id]
		check(p.has("name") and p.has("desc"), "Perk %s hat Name und Text" % id)
