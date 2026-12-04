## Sammel-System (Kern): was ein Pickup beim Einsammeln bewirkt und wie es aussieht (Farbe, Modell-Bauer).
## Reine Regeln, Werte in pickups.json. pickup.gd (Szene) prüft Abstand, ruft den Effekt am Spieler auf und meldet game.pickup.
extends RefCounted

const CONFIG := "res://scripts/core/pickups/pickups.json"
static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = (load(CONFIG) as JSON).data
	return _cfg


## "sour" (Gurke), "doener", "powerup" (Versus) oder "item" (Chili/Wasser ins Inventar).
static func effect(kind: String) -> String:
	return str((cfg().effects as Dictionary).get(kind, cfg().effect_default))


static func builder(kind: String) -> String:
	return str((cfg().builders as Dictionary).get(kind, cfg().builder_default))


static func burst_color(kind: String) -> Color:
	return Color(str((cfg().burst_colors as Dictionary).get(kind, cfg().burst_default)))


static func pick_dy() -> float:
	return float(cfg().pick_dy)


static func sour_time() -> float:
	return float(cfg().sour_time)
