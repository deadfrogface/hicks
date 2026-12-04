## Level-System (scripts/core/level): gleiche Ergebnisse wie die Formeln vor dem Umbau (game.gd, 04.12.2026).
extends HicksTestCase

const LevelRules := preload("res://scripts/core/level/level_rules.gd")
const G := preload("res://scripts/game.gd")


func _alt_arena(n: int) -> String:
	return ["kueche", "nachtmarkt", "eisdiele"][(maxi(n, 1) - 1) / 5 % 3]


func _alt_daily(day_seed: int) -> String:
	var ids := G.DAILY_MODS.keys()
	ids.sort()
	return ids[(day_seed * 7 + 3) % ids.size()]


func test_arena_wie_vorher() -> void:
	for n in range(-2, 61):
		check_eq(LevelRules.arena_for_wave(n), _alt_arena(n), "Welle %d" % n)
		check_eq(G.arena_for_wave(n), _alt_arena(n), "game.gd Welle %d" % n)


func test_bodenhaftung_wie_vorher() -> void:
	check_eq(LevelRules.traction("kueche"), 1.0, "Kueche")
	check_eq(LevelRules.traction("nachtmarkt"), 1.0, "Nachtmarkt")
	check_eq(LevelRules.traction("eisdiele"), 0.22, "Eisdiele rutscht")
	check_eq(LevelRules.traction("unbekannt"), 1.0, "unbekannt = Griff")


func test_tages_modifier_wie_vorher() -> void:
	for d in 400:
		var s := 20261201 + d
		check_eq(G.daily_mod_for(s), _alt_daily(s), "Tag %d" % s)
