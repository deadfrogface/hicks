## Sprach-System (Kern): welche Sprache gilt. Reine Regel, kein TranslationServer, keine Datei außer lang.json.
## Der Autoload Lang (scripts/ui/lang.gd) ist der Adapter: liest Umgebung/Einstellung und setzt die Sprache.
extends RefCounted

const CONFIG := "res://scripts/core/lang/lang.json"
static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = (load(CONFIG) as JSON).data
	return _cfg


static func langs() -> Array:
	return cfg().langs


static func default_lang() -> String:
	return str(cfg().default)


static func is_valid(l: String) -> bool:
	return l in langs()


## Umgebung (HICKS_LANG) vor gespeicherter Wahl, sonst Standard. Unbekannte Sprache -> Standard.
static func pick(env_lang: String, saved_lang: String) -> String:
	var l := env_lang if env_lang != "" else saved_lang
	return l if is_valid(l) else default_lang()
