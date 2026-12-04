## Spieler-System (scripts/core/player): gleiche Werte wie die Formeln in player.gd vor dem Umbau (04.12.2026).
extends HicksTestCase

const PR := preload("res://scripts/core/player/player_rules.gd")


func test_schluckauf_takt_wie_vorher() -> void:
	check_eq(PR.num("hick_min"), 0.6, "min")
	check_eq(PR.num("hick_max"), 2.0, "max")
	for roll: float in [0.6, 1.1, 2.0]:
		for tempo: float in [0.45, 1.0, 3.5]:
			for sour: bool in [true, false]:
				for pk in 5:
					for mul: float in [1.0, 1.4]:
						var alt := roll / tempo / (2.0 if sour else 1.0) / (1.0 + 0.12 * pk) / mul
						check_eq(PR.hick_interval(roll, tempo, sour, pk, mul), alt, "Takt %s/%s/%s/%d/%s" % [roll, tempo, sour, pk, mul])


func test_wiederbeleben_und_hitze_wie_vorher() -> void:
	for d in range(0, 8):
		check_eq(PR.revive_time(d), minf(4.25, 2.0 + 0.75 * maxi(0, d - 1)), "Revive downs=%d" % d)
	for h: float in [0.0, 49.9, 50.0, 79.9, 80.0, 100.0]:
		check_eq(PR.heat_mult(h), 3 if h >= 80.0 else (2 if h >= 50.0 else 1), "Hitze %s" % h)


func test_essen_trinken_wie_vorher() -> void:
	for tempo: float in [0.45, 1.0, 3.2, 3.5]:
		for heat: float in [0.0, 40.0, 90.0]:
			for hm: float in [1.0, 1.4]:
				var c := PR.eat_chili(tempo, heat, hm, 0.9)
				check_eq(c.tempo, minf(tempo + 0.6, 3.5), "Chili Tempo")
				check_eq(c.heat, heat + 22.0 * hm, "Chili Hitze")
				check_eq(c.hick_timer, 0.25, "Chili Hicks sofort")
				var d := PR.eat_doener(50.0, 100.0, tempo, heat, hm)
				check_eq(d.hp, minf(100.0, 50.0 + 35.0), "Doener HP")
				check_eq(d.heat, minf(heat + 12.0 * hm, 95.0), "Doener Hitze")
				check_eq(d.tempo, minf(tempo + 0.25, 3.5), "Doener Tempo")
			for pw in 4:
				var w := PR.drink_water(tempo, heat, pw)
				check_eq(w.heat, maxf(0.0, heat - 40.0 * (1.0 + 0.3 * pw)), "Wasser Hitze")
				check_eq(w.tempo, maxf(tempo - 0.5, 0.45), "Wasser Tempo")


func test_items_powerups_perks() -> void:
	check_eq(PR.item_cap(), 9, "max 9 Items")
	check_eq(PR.powerup_time("turbo"), 6.0, "Turbo 6 s")
	check_eq(PR.powerup_time("schild"), 8.0, "Schild 8 s")
	check_eq(PR.powerup_time("x"), 0.0, "unbekannt")
	check_eq(PR.num("perk_hp"), 20.0, "HP-Perk")
