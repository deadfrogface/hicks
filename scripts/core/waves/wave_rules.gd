## Wellen-System (Kern): wie viele Gegner, welche Welle ist Boss/Thema. Reine Regeln, Werte in waves.json.
## waves.gd (Szene) baut daraus die Spawnliste und spawnt; der Zufall bleibt dort (gleiche Reihenfolge wie vorher).
extends RefCounted

const CONFIG := "res://scripts/core/waves/waves.json"
static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = (load(CONFIG) as JSON).data
	return _cfg


static func is_boss_wave(n: int) -> bool:
	return n % int(cfg().boss_every) == 0


static func max_alive(player_count: int) -> int:
	return int(cfg().max_alive_base) + int(cfg().max_alive_per_player) * player_count


## Normale Welle: Anzahl Gegner (vor Thema-Faktor). Endlos ab W11 wächst sie halb so schnell.
static func enemy_count(n: int, players: int, solo: bool) -> int:
	var c := cfg()
	var ef := int(c.endless_from)
	var ne := mini(n, ef) + int(maxi(0, n - ef) * float(c.endless_growth))
	var count := int(c.count_base) + int(ne * float(c.count_per_wave)) + int((players - 1) * (float(c.count_per_player) + ne * float(c.count_per_player_wave)))
	if solo:
		var mul: float
		if n < int(c.solo_early_below): mul = float(c.solo_mul_early)
		elif n < int(c.solo_mid_below): mul = float(c.solo_mul_mid)
		else: mul = minf(1.0, float(c.solo_mul_mid) + float(c.solo_ramp_step) * (n - int(c.solo_ramp_from)))
		count = maxi(int(c.solo_min), int(round(count * mul)))
	elif players >= int(c.big_team_players) and n >= int(c.big_team_from) and n < int(c.big_team_below):
		count = int(round(count * (float(c.big_team_mul) + float(c.big_team_step) * (n - int(c.big_team_from)))))
	if n > ef: count = int(round(count * float(c.endless_mul)))
	return count


## Thema-Faktor auf die Anzahl ("geister" etwas weniger).
static func themed_count(count: int, theme: String) -> int:
	return int(round(count * float(cfg().ghost_mul))) if theme == "geister" else count


## Thema der Welle ("zombies", "geister" oder ""), nie im Versus.
static func theme_for(n: int, versus: bool) -> String:
	if versus: return ""
	return str((cfg().themes as Dictionary).get(str(n % int(cfg().themes_every)), ""))


## Boss-Eskorte im Endlos-Modus: Anzahl Brezel-Trupps und ob ein Grillmeister dazukommt.
static func boss_escort(n: int, solo: bool) -> Dictionary:
	var c := cfg()
	var pretzels := 0
	if n >= int(c.escort_from):
		pretzels = (0 if solo else 1) + int((n - int(c.escort_from)) / int(c.escort_every))
	return {"pretzel": pretzels, "grillmaster": n >= int(c.grillmaster_escort_from)}
