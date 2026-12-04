## Autoload "Lang": Sprache der Oberfläche. Standard Deutsch (wie bisher), unabhängig von der Systemsprache.
## Englisch ist ein Entwurf (lang/texte.csv, TODO(Text)): HICKS_LANG=en oder Lang.set_lang("en").
## Gespeichert in user://hicks_lang.cfg. Ein Menüpunkt dafür fehlt noch (Optionen in pause.gd).
extends Node

## Regeln (erlaubte Sprachen, Standard, Vorrang) in scripts/core/lang; hier nur Umgebung, Datei und TranslationServer.
const LangRules := preload("res://scripts/core/lang/lang_rules.gd")
const PATH := "user://hicks_lang.cfg"


func _enter_tree() -> void:
	var env := OS.get_environment("HICKS_LANG")
	var saved := ""
	if env == "":
		var c := ConfigFile.new()
		if c.load(PATH) == OK:
			saved = str(c.get_value("ui", "lang", LangRules.default_lang()))
	TranslationServer.set_locale(LangRules.pick(env, saved))


func set_lang(l: String) -> void:
	if not LangRules.is_valid(l):
		return
	TranslationServer.set_locale(l)
	var c := ConfigFile.new()
	c.set_value("ui", "lang", l)
	c.save(PATH)


func get_lang() -> String:
	return TranslationServer.get_locale().substr(0, 2)
