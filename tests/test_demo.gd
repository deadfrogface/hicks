## Demo-Umfang (scripts/demo.gd): Vollversion unverändert, Demo begrenzt.
extends HicksTestCase


func _set_demo(on: bool) -> void:
	OS.set_environment("HICKS_DEMO", "1" if on else "")


func test_vollversion_unbegrenzt() -> void:
	_set_demo(false)
	if OS.has_feature("demo"):
		return
	check(not Demo.enabled(), "ohne Feature/Env keine Demo")
	check(Demo.wave_allowed(6) and Demo.wave_allowed(50), "alle Wellen erlaubt")
	for m in 4:
		check(Demo.mode_allowed(m), "Modus %d erlaubt" % m)


func test_demo_begrenzt() -> void:
	_set_demo(true)
	check(Demo.enabled(), "HICKS_DEMO=1 schaltet Demo ein")
	check(Demo.wave_allowed(1) and Demo.wave_allowed(Demo.MAX_WAVE), "Wellen bis MAX_WAVE")
	check(not Demo.wave_allowed(Demo.MAX_WAVE + 1), "danach Schluss")
	check(Demo.mode_allowed(0) and Demo.mode_allowed(1) and Demo.mode_allowed(3), "Solo, Koop, Versus offen")
	check(not Demo.mode_allowed(2), "Daily gesperrt")
	check_eq(G_arena(Demo.MAX_WAVE), "kueche", "Demo bleibt in der ersten Arena")
	_set_demo(false)


func G_arena(n: int) -> String:
	return preload("res://scripts/game.gd").arena_for_wave(n)


func test_export_presets_mit_demo() -> void:
	var c := ConfigFile.new()
	check_eq(c.load("res://export_presets.cfg"), OK, "export_presets.cfg lesbar")
	var names := {}
	for s: String in c.get_sections():
		if s.count(".") == 1:
			names[str(c.get_value(s, "name"))] = str(c.get_value(s, "custom_features"))
	check(names.has("Windows Demo") and names["Windows Demo"] == "demo", "Windows Demo mit Feature demo")
	check(names.has("Linux Demo") and names["Linux Demo"] == "demo", "Linux Demo mit Feature demo")
	check(names.get("Windows", "x") == "", "Vollversion ohne demo")
