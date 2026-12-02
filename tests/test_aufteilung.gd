## Aufgeteilte Skripte (Vererbungsketten unter *_teile/): Einstieg bleibt gleich, alles erreichbar.
extends HicksTestCase

const SPLIT := {
	"res://scripts/audio/sfx_gen.gd": 295,
	"res://scripts/fx/models.gd": 171,
	"res://scripts/audio/sfx.gd": 242,
	"res://scripts/fx/fx.gd": 308,
	"res://scripts/input/inputs.gd": 173,
	"res://scripts/game.gd": 92,
}


static func methods_with_bases(sc: Script) -> Dictionary:
	var out := {}
	while sc != null:
		for m: Dictionary in sc.get_script_method_list():
			out[m.name] = true
		sc = sc.get_base_script()
	return out


func test_alle_methoden_erreichbar() -> void:
	for p: String in SPLIT:
		var sc: Script = load(p)
		check(sc != null, "%s laedt" % p)
		if sc:
			check_eq(methods_with_bases(sc).size(), SPLIT[p], "Methodenzahl %s" % p)


func test_keine_datei_ueber_60_kb() -> void:
	for dir: String in ["res://scripts", "res://scripts/audio", "res://scripts/audio/sfx_gen_teile", "res://scripts/audio/sfx_teile",
			"res://scripts/fx", "res://scripts/fx/fx_teile", "res://scripts/fx/models_teile", "res://scripts/input",
			"res://scripts/input/inputs_teile", "res://scripts/game_teile"]:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var size := FileAccess.get_file_as_bytes(dir + "/" + f).size()
				check(size <= 60000, "%s/%s hat %d Bytes" % [dir, f, size])


func test_statische_aufrufe_ueber_einstieg() -> void:
	check(FxModels.OUTLINE is Color, "FxModels.OUTLINE ueber class_name")
	var sg := preload("res://scripts/audio/sfx_gen.gd")
	check(sg.sfx_keys().size() > 0, "SfxGen.sfx_keys() aus Teil erreichbar")
