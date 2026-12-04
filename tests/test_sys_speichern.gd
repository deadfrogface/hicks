## Speichern: reine Bestenlisten-Regeln (addons/score_table) ohne Datei.
extends HicksTestCase

const ScoreTable := preload("res://addons/score_table/score_table.gd")


func test_einfuegen_sortiert_und_kappt() -> void:
	var t: Array = []
	var id := 1
	for s: int in [300, 100, 500, 200, 400, 50, 600]:
		t = ScoreTable.insert(t, {"score": s, "wave": 3, "id": id}, 5).table
		id += 1
	check_eq(t.size(), 5, "Top 5")
	check_eq(int(t[0].score), 600, "Bester oben")
	check_eq(int(t[4].score), 200, "Platz 5")
	check_eq(int(ScoreTable.insert(t, {"score": 10, "wave": 1, "id": 99}, 5).rank), -1, "zu wenig -> kein Rang")


func test_gleichstand_nach_welle() -> void:
	var t: Array = ScoreTable.insert([], {"score": 100, "wave": 2, "id": 1}, 5).table
	check_eq(int(ScoreTable.insert(t, {"score": 100, "wave": 5, "id": 2}, 5).rank), 0, "hoehere Welle vorne")


func test_name_setzen_und_eingabe_unveraendert() -> void:
	var t: Array = [{"score": 5, "wave": 1, "id": 7, "name": ""}]
	var r := ScoreTable.insert(t, {"score": 9, "wave": 1, "id": 8}, 5)
	check_eq(t.size(), 1, "Eingabe-Array bleibt")
	ScoreTable.rename_entry(r.table, 7, "FROSCH")
	check_eq(str(r.table[1].name), "FROSCH", "Name gesetzt")
