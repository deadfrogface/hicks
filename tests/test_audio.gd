## Klang-Erzeugung (sfx_gen.gd, aufgeteilt in sfx_gen_teile/): deterministisch und unverändert.
extends HicksTestCase

const SfxGen = preload("res://scripts/audio/sfx_gen.gd")
const Digest = preload("res://tests/audio_digest.gd")
## Fingerabdruck je Klang (Länge, mittlerer Betrag, Energie) aus tests/audio_golden.json (Stand vor der Aufteilung).
## Plattformfest: Länge exakt, Pegel mit Toleranz (Windows und Linux rechnen sin/exp minimal anders).
## Ändert jemand bewusst einen Klang: HICKS_DIGEST_FP=1 godot --headless --path . -s res://tests/audio_digest.gd
const GOLDEN_PATH := "res://tests/audio_golden.json"
const TOL := 0.0001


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
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN_PATH))
	check(golden.size() > 50, "Vergleichswerte geladen")
	var fp: Dictionary = Digest.fingerprint(SfxGen.new(), subset_keys())
	for k: String in fp:
		check(golden.has(k), "Vergleichswert fuer %s" % k)
		if not golden.has(k):
			continue
		var got: Array = fp[k]
		var want: Array = golden[k]
		check_eq(int(got[0]), int(want[0]), "Laenge %s" % k)
		check(absf(float(got[1]) - float(want[1])) <= TOL and absf(float(got[2]) - float(want[2])) <= TOL,
			"Pegel %s: erwartet %s, bekommen %s" % [k, str(want), str(got)])
