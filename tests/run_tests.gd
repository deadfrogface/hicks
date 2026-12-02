## Test-Läufer ohne Addon: godot --headless --path . -s res://tests/run_tests.gd
## Lädt alle res://tests/test_*.gd, ruft jede Methode test_* auf und meldet die Anzahl.
## Exit-Code 1, wenn ein Test fehlschlägt oder keine Tests gefunden wurden.
extends SceneTree


func _initialize() -> void:
	var files := DirAccess.get_files_at("res://tests")
	var total := 0
	var failed := 0
	var checks := 0
	for f: String in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_case.gd":
			continue
		var sc: GDScript = load("res://tests/" + f)
		if sc == null or not sc.can_instantiate():
			print("FEHLER  %s laesst sich nicht laden" % f)
			failed += 1
			continue
		for m: Dictionary in sc.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			var tc: HicksTestCase = sc.new()
			tc.tree = self
			var t0 := Time.get_ticks_msec()
			tc.call(name)
			total += 1
			checks += tc.checks
			if tc.failures.is_empty():
				print("ok      %s::%s (%d ms)" % [f, name, Time.get_ticks_msec() - t0])
			else:
				failed += 1
				print("FEHLER  %s::%s" % [f, name])
				for msg in tc.failures:
					print("        - " + msg)
	print("TESTS: %d gelaufen, %d bestanden, %d fehlgeschlagen, %d Pruefungen" % [total, total - failed, failed, checks])
	quit(1 if failed > 0 or total == 0 else 0)
