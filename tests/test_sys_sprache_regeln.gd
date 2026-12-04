## Sprach-System (scripts/core/lang): Vorrang Umgebung > Einstellung > Standard, wie vor dem Umbau.
extends HicksTestCase

const LangRules := preload("res://scripts/core/lang/lang_rules.gd")


func _alt(env: String, saved: String) -> String:
	var l := env
	if l == "": l = saved
	return l if l in ["de", "en"] else "de"


func test_wahl_wie_vorher() -> void:
	for env: String in ["", "de", "en", "fr", "EN"]:
		for saved: String in ["", "de", "en", "xx"]:
			check_eq(LangRules.pick(env, saved), _alt(env, saved), "env=%s saved=%s" % [env, saved])


func test_standard_deutsch() -> void:
	check_eq(LangRules.default_lang(), "de", "Standard")
	check(LangRules.is_valid("en") and not LangRules.is_valid("fr"), "nur de/en")
