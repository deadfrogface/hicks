## Spieler-System (Kern): Schluckauf-Takt, Hitze-Multiplikator, Essen/Trinken, Wiederbeleben, Perks.
## Reine Regeln ohne Knoten; Werte in player.json. player.gd (Szene) hält den Zustand, würfelt und spielt Fx/Sfx.
extends RefCounted

const CONFIG := "res://scripts/core/player/player.json"
static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = (load(CONFIG) as JSON).data
	return _cfg


static func num(key: String) -> float:
	return float(cfg()[key])


## Zeit bis zum nächsten Hicks. roll = randf_range(hick_min, hick_max) (würfelt der Aufrufer).
static func hick_interval(roll: float, tempo: float, sour: bool, perk_hicks: int, hick_mul: float) -> float:
	return roll / tempo / (num("sour_hick_div") if sour else 1.0) / (1.0 + num("perk_hicks_step") * perk_hicks) / hick_mul


## Wiederbeleben dauert mit jedem weiteren Umfallen in der Welle länger (gedeckelt).
static func revive_time(downs: int) -> float:
	return minf(num("revive_max"), num("revive_time") + num("revive_step") * maxi(0, downs - 1))


## Punkte-Multiplikator für Hicks-Kills: <50 % x1, 50-80 % x2, ab 80 % x3.
static func heat_mult(heat: float) -> int:
	return 3 if heat >= num("heat_mult_x3") else (2 if heat >= num("heat_mult_x2") else 1)


static func item_cap() -> int:
	return int(cfg().item_cap)


## Dauer eines Versus-Power-ups, 0 = unbekannt.
static func powerup_time(kind: String) -> float:
	return float((cfg().powerup_time as Dictionary).get(kind, 0.0))


static func eat_chili(tempo: float, heat: float, heat_mul: float, hick_timer: float) -> Dictionary:
	return {"tempo": minf(tempo + num("chili_tempo"), num("tempo_max")), "heat": heat + num("chili_heat") * heat_mul,
		"hick_timer": minf(hick_timer, num("chili_hick_timer"))}


static func eat_doener(hp: float, max_hp: float, tempo: float, heat: float, heat_mul: float) -> Dictionary:
	return {"hp": minf(max_hp, hp + num("doener_heal")), "heat": minf(heat + num("doener_heat") * heat_mul, num("doener_heat_cap")),
		"tempo": minf(tempo + num("doener_tempo"), num("tempo_max"))}


static func drink_water(tempo: float, heat: float, perk_water: int) -> Dictionary:
	return {"heat": maxf(0.0, heat - num("water_cool") * (1.0 + num("perk_water_step") * perk_water)),
		"tempo": maxf(tempo - num("water_tempo"), num("tempo_min_water"))}
