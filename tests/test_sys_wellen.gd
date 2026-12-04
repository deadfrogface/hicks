## Wellen-System (scripts/core/waves): gleiche Zahlen wie die Formeln in waves.gd vor dem Umbau (04.12.2026).
extends HicksTestCase

const WaveRules := preload("res://scripts/core/waves/wave_rules.gd")


func _alt_count(n: int, players: int, solo: bool) -> int:
	var ne := mini(n, 10) + int(maxi(0, n - 10) * 0.5)
	var count := 4 + int(ne * 2.5) + int((players - 1) * (2.0 + ne * 0.12))
	if solo: count = maxi(3, int(round(count * (0.8 if n < 5 else (0.65 if n < 8 else minf(1.0, 0.65 + 0.07 * (n - 7)))))))
	elif players >= 3 and n >= 6 and n < 10: count = int(round(count * (0.7 + 0.08 * (n - 6))))
	if n > 10: count = int(round(count * 0.55))
	return count


func _alt_theme(n: int, versus: bool) -> String:
	if versus: return ""
	match n % 10:
		2: return "zombies"
		3, 7: return "geister"
	return ""


func test_anzahl_wie_vorher() -> void:
	for n in range(1, 81):
		for p in range(1, 5):
			for solo: bool in [true, false]:
				check_eq(WaveRules.enemy_count(n, p, solo), _alt_count(n, p, solo), "W%d %dP solo=%s" % [n, p, solo])


func test_themen_wie_vorher() -> void:
	for n in range(0, 61):
		for vs: bool in [true, false]:
			check_eq(WaveRules.theme_for(n, vs), _alt_theme(n, vs), "Thema W%d vs=%s" % [n, vs])
	check_eq(WaveRules.themed_count(10, "geister"), int(round(10 * 0.9)), "Geister etwas weniger")
	check_eq(WaveRules.themed_count(10, "zombies"), 10, "Zombies gleich")


func test_boss_und_eskorte_wie_vorher() -> void:
	for n in range(0, 61):
		check_eq(WaveRules.is_boss_wave(n), n % 5 == 0, "Boss W%d" % n)
		if n % 5 != 0: continue
		for solo: bool in [true, false]:
			var e := WaveRules.boss_escort(n, solo)
			var want := ((0 if solo else 1) + int((n - 20) / 10)) if n >= 20 else 0
			check_eq(int(e.pretzel), want, "Brezel W%d solo=%s" % [n, solo])
			check_eq(bool(e.grillmaster), n >= 30, "Grillmeister W%d" % n)


func test_max_lebend() -> void:
	for p in range(1, 5):
		check_eq(WaveRules.max_alive(p), 8 + 4 * p, "%d Spieler" % p)
