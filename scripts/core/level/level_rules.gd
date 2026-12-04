## Level-System (Kern): Arena-Wechsel je Welle, Rutsch-Physik, Tages-Modifier-Wahl.
## Reine Regeln: keine Knoten, keine Autoloads, kein Dateizugriff außer der eigenen level.json.
## Einstieg für alle anderen: nur die statischen Funktionen hier.
extends RefCounted

const CONFIG := "res://scripts/core/level/level.json"
static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = (load(CONFIG) as JSON).data
	return _cfg


## Arena für Welle n: kueche W1-5, nachtmarkt W6-10, eisdiele W11-15, dann von vorn (Welle 0 wie 1).
static func arena_for_wave(n: int) -> String:
	var cycle: Array = cfg().arena_cycle
	return cycle[(maxi(n, 1) - 1) / int(cfg().arena_every) % cycle.size()]


## Bodenhaftung der Arena: 1.0 = Griff, kleiner = rutscht.
static func traction(arena: String) -> float:
	return float((cfg().traction as Dictionary).get(arena, cfg().traction_default))


## Tages-Modifier: fest je Tag (day_seed = JJJJMMTT), aus den sortierten ids gewählt.
static func daily_mod_for(day_seed: int, mod_ids: Array) -> String:
	var ids := mod_ids.duplicate()
	ids.sort()
	return ids[(day_seed * int(cfg().daily_mul) + int(cfg().daily_add)) % ids.size()]
