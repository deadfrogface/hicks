## Klang-Erzeugung (sfx_gen.gd, aufgeteilt in sfx_gen_teile/): deterministisch und unverändert.
extends HicksTestCase

const SfxGen = preload("res://scripts/audio/sfx_gen.gd")
const Digest = preload("res://tests/audio_digest.gd")
## SHA-256 über die erste Variante jedes Klangs + einen Hicks je Spieler (Stand vor der Aufteilung).
## Ändert jemand bewusst einen Klang, diesen Wert neu setzen (Ausgabe des Tests zeigt den neuen).
const GOLDEN_SUBSET := "ec40bf3295efdbc00bcdda393c76b0b1e6207b086a37d9f30b9ee4d069c11211"


static func subset_keys() -> Array:
	var keys := []
	for arr: Array in SfxGen.hicks_keys():
		keys.append(arr[0])
	var groups: Dictionary = SfxGen.sfx_keys()
	var names: Array = groups.keys()
	names.sort()
	for n: String in names:
		keys.append(groups[n][0])
	return keys


func test_schluessel_vorhanden() -> void:
	var groups: Dictionary = SfxGen.sfx_keys()
	check(groups.size() > 50, "mindestens 50 Klanggruppen")
	check_eq(SfxGen.hicks_keys().size(), 4, "Hicks-Stimmen fuer 4 Spieler")
	for n: String in groups:
		check((groups[n] as Array).size() > 0, "Gruppe %s hat Varianten" % n)


func test_deterministisch_und_nicht_still() -> void:
	var a: PackedFloat32Array = SfxGen.new().make("shot_v0")
	var b: PackedFloat32Array = SfxGen.new().make("shot_v0")
	check(a.size() > 1000, "Schuss hat Laenge")
	check(a == b, "gleicher Schluessel, gleicher Klang")
	var peak := 0.0
	for s in a:
		peak = maxf(peak, absf(s))
	check(peak > 0.05 and peak <= 1.0, "Pegel im Bereich (%.3f)" % peak)


func test_klaenge_unveraendert() -> void:
	var d := Digest.digest_keys(SfxGen.new(), subset_keys())
	check_eq(d, GOLDEN_SUBSET, "Pruefsumme Klang-Stichprobe")
