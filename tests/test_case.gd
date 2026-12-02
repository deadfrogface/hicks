## Basis für Tests: Methoden mit Präfix test_ werden vom Läufer (run_tests.gd) aufgerufen.
class_name HicksTestCase
extends RefCounted

var failures: PackedStringArray = []
var checks := 0
var tree: SceneTree


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func check_eq(got: Variant, want: Variant, msg: String) -> void:
	checks += 1
	if typeof(got) != typeof(want) or got != want:
		failures.append("%s: erwartet %s, bekommen %s" % [msg, str(want), str(got)])
