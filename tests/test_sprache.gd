## Übersetzungen (lang/texte.csv): Deutsch bleibt unverändert, Englisch als Entwurf vorhanden.
extends HicksTestCase


func _after() -> void:
	TranslationServer.set_locale("de")


func test_deutsch_unveraendert() -> void:
	TranslationServer.set_locale("de")
	check_eq(UiUtil.t("PUNKTE"), "PUNKTE", "deutscher Text bleibt")
	check_eq(UiUtil.t("Text ohne Eintrag"), "Text ohne Eintrag", "unbekannter Text bleibt")


func test_englisch_entwurf() -> void:
	TranslationServer.set_locale("en")
	check_eq(UiUtil.t("PUNKTE"), "SCORE", "PUNKTE -> SCORE")
	check_eq(UiUtil.t("ÜBERSPRINGEN"), "SKIP", "Umlaute im Schluessel")
	_after()


func test_alle_schluessel_in_beiden_sprachen() -> void:
	var f := FileAccess.open("res://lang/texte.csv", FileAccess.READ)
	check(f != null, "CSV lesbar")
	if f == null:
		return
	var head := f.get_csv_line()
	check_eq(Array(head), ["keys", "de", "en"], "Spalten")
	var n := 0
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 3:
			continue
		n += 1
		check(row[1] == row[0], "de = Schluessel: " + row[0])
		check(row[2].strip_edges() != "", "en vorhanden: " + row[0])
	check(n >= 100, "mindestens 100 Texte (%d)" % n)
