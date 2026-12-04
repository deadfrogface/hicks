## Sammel-System (scripts/core/pickups): gleiche Wirkung, Farben und Modelle wie pickup.gd vor dem Umbau (04.12.2026).
extends HicksTestCase

const PR := preload("res://scripts/core/pickups/pickup_rules.gd")
const KINDS := ["chili", "water", "gurke", "doener", "turbo", "schild", "unbekannt"]


func _alt_effect(kind: String) -> String:
	if kind == "gurke": return "sour"
	if kind == "doener": return "doener"
	if kind == "turbo" or kind == "schild": return "powerup"
	return "item"


func test_wirkung_wie_vorher() -> void:
	for k: String in KINDS:
		check_eq(PR.effect(k), _alt_effect(k), "Wirkung %s" % k)
	check_eq(PR.sour_time(), 5.0, "Gurke 5 s")
	check_eq(PR.pick_dy(), 1.0, "Aufheb-Hoehe")


func test_aussehen_wie_vorher() -> void:
	var b := {"chili": "build_chili", "water": "build_water", "gurke": "build_gurke", "turbo": "build_turbo", "schild": "build_schild", "doener": "build_doener"}
	var c := {"chili": Color("ff3020"), "gurke": Color("6ad13a"), "turbo": Color("ffe14a"), "schild": Color("7af0ff"), "doener": Color("ffb347")}
	for k: String in KINDS:
		check_eq(PR.builder(k), b.get(k, "build_chili"), "Modell %s" % k)
		check_eq(PR.burst_color(k), c.get(k, Color("40a0ff")), "Farbe %s" % k)
