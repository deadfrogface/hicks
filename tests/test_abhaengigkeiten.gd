## Schutz gegen Rückfall (Systeme trennen, 04.12.2026): Kern-Systeme (scripts/core/<system>) und stapelbare
## Systeme (addons/<system>) bleiben rein – keine Knoten, Szenen, Autoloads, Dateien, Umgebung, keine Querverweise.
## Jedes System: genau ein Einstieg (.gd), eigene Konfiguration (.json), eigener Test in tests/.
extends HicksTestCase

const ROOTS := ["res://scripts/core", "res://addons"]
const VERBOTEN := ["get_tree", "get_node", "Engine.", "OS.", "FileAccess", "ConfigFile", "DirAccess", "HTTPRequest",
	"TranslationServer", "Input.", "Fx.", "Sfx.", "Inputs.", "Lang.", "DisplayServer", "add_child", "queue_free",
	"res://scenes/", "class_name"]
const ERLAUBTE_BASIS := ["extends RefCounted"]


func _systeme() -> Array:
	var out: Array = []
	for root: String in ROOTS:
		for d: String in DirAccess.get_directories_at(root):
			out.append(root + "/" + d)
	return out


func _code(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	var lines: PackedStringArray = []
	for l: String in f.get_as_text().split("\n"):
		var s := l.strip_edges()
		if s.begins_with("#"): continue   # Kommentare/Doku zählen nicht
		lines.append(l)
	return "\n".join(lines)


func test_systeme_vorhanden() -> void:
	var names := []
	for s: String in _systeme(): names.append(s.get_file())
	for want: String in ["level", "waves", "player", "pickups", "lang", "score_table", "hitstop"]:
		check(want in names, "System %s vorhanden" % want)


func test_ein_einstieg_eigene_konfiguration_eigener_test() -> void:
	var tests := ""
	for f: String in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_abhaengigkeiten.gd":
			tests += FileAccess.get_file_as_string("res://tests/" + f)
	for sys: String in _systeme():
		var gds: Array = []
		for f: String in DirAccess.get_files_at(sys):
			if f.ends_with(".gd"): gds.append(f)
		check_eq(gds.size(), 1, "%s: genau ein Einstieg" % sys)
		if gds.size() == 1:
			check(tests.contains(sys + "/" + gds[0]), "%s: eigener Test in tests/" % sys)
		if sys != "res://addons/score_table":   # reine Tabelle, Größe gibt der Aufrufer vor
			var has_json := false
			for f: String in DirAccess.get_files_at(sys):
				if f.ends_with(".json"): has_json = true
			check(has_json, "%s: eigene Konfiguration (.json)" % sys)


func test_keine_verbotenen_abhaengigkeiten() -> void:
	for sys: String in _systeme():
		for f: String in DirAccess.get_files_at(sys):
			if not f.ends_with(".gd"): continue
			var path := sys + "/" + f
			var code := _code(path)
			var basis_ok := false
			for b: String in ERLAUBTE_BASIS:
				if code.contains(b): basis_ok = true
			check(basis_ok, "%s: erbt nur von RefCounted (keine Knoten)" % path)
			for bad: String in VERBOTEN:
				check(not code.contains(bad), "%s nutzt verbotenes %s" % [path, bad])
			# Nur eigene Dateien laden: keine anderen Systeme, kein Spielcode
			var rx := RegEx.create_from_string("res://[^\"]+")
			for m: RegExMatch in rx.search_all(code):
				check(m.get_string().begins_with(sys + "/"), "%s greift auf fremdes %s zu" % [path, m.get_string()])


func test_spielcode_nutzt_nur_den_einstieg() -> void:
	# Szenen/UI greifen nicht in Innereien (static var _cfg) eines Systems.
	var rx := RegEx.create_from_string("(Rules|ScoreTable|HitstopBudget)[.]_cfg")
	for dir: String in ["res://scripts", "res://scripts/enemies", "res://scripts/ui", "res://scripts/fx", "res://scripts/audio", "res://scripts/input", "res://scripts/game_teile"]:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				check(rx.search(FileAccess.get_file_as_string(dir + "/" + f)) == null, "%s/%s greift auf _cfg zu" % [dir, f])
