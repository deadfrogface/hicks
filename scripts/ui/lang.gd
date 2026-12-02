## Autoload "Lang": Sprache der Oberfläche. Standard Deutsch (wie bisher), unabhängig von der Systemsprache.
## Englisch ist ein Entwurf (lang/texte.csv, TODO(Text)): HICKS_LANG=en oder Lang.set_lang("en").
## Gespeichert in user://hicks_lang.cfg. Ein Menüpunkt dafür fehlt noch (Optionen in pause.gd).
extends Node

const LANGS := ["de", "en"]
const PATH := "user://hicks_lang.cfg"


func _enter_tree() -> void:
	var l := OS.get_environment("HICKS_LANG")
	if l == "":
		var c := ConfigFile.new()
		if c.load(PATH) == OK:
			l = str(c.get_value("ui", "lang", "de"))
	TranslationServer.set_locale(l if l in LANGS else "de")


func set_lang(l: String) -> void:
	if not l in LANGS:
		return
	TranslationServer.set_locale(l)
	var c := ConfigFile.new()
	c.set_value("ui", "lang", l)
	c.save(PATH)


func get_lang() -> String:
	return TranslationServer.get_locale().substr(0, 2)
