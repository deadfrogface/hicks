## Highscore: Sortierung, Top 5, Testdatei statt echter Bestenliste.
extends HicksTestCase


func _reset() -> void:
	var p := ProjectSettings.globalize_path(Highscore.TEST_PATH)
	if FileAccess.file_exists(Highscore.TEST_PATH):
		DirAccess.remove_absolute(p)


func test_schreibt_in_testdatei() -> void:
	check_eq(Highscore._path(), Highscore.TEST_PATH, "headless/Skript -> Testdatei")


func test_sortiert_und_kappt_auf_5() -> void:
	_reset()
	for s: int in [300, 100, 500, 200, 400, 50, 600]:
		Highscore.record("solo", s, 3)
	var t := Highscore.table("solo")
	check_eq(t.size(), Highscore.SIZE, "nur Top 5")
	check_eq(int(t[0].score), 600, "Bester oben")
	check_eq(int(t[4].score), 200, "Platz 5")
	check_eq(Highscore.best("solo"), 600, "best()")
	check_eq(Highscore.record("solo", 10, 1), -1, "zu wenig Punkte -> kein Rang")
	check_eq(Highscore.record("coop", 0, 1), -1, "0 Punkte zaehlen nicht")
	_reset()


func test_gleichstand_nach_welle() -> void:
	_reset()
	Highscore.record("coop", 100, 2)
	var r := Highscore.record("coop", 100, 5)
	check_eq(r, 0, "gleiche Punkte, hoehere Welle -> vorne")
	_reset()
