## Hitstop-Budget (stapelbar, ohne Projekt-Abhängigkeiten): entscheidet, ob und wie lang ein kleiner Freeze-Frame läuft.
## Viele Kills stapeln sich so nie zu einem Ruckeln. Zeit kommt vom Aufrufer (ms), Engine.time_scale setzt der Aufrufer.
## In anderes Spiel übernehmen: Ordner addons/hitstop kopieren; Werte in hitstop.json.
extends RefCounted

const CONFIG := "res://addons/hitstop/hitstop.json"
static var _cfg: Dictionary = {}

var budget: float
var last_ms := 0
var skipped := 0


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = (load(CONFIG) as JSON).data
	return _cfg


func _init() -> void:
	budget = float(cfg().max)


## Nicht erzwungener Hitstop: liefert die erlaubte Dauer (s) oder -1.0, wenn er ausfällt.
## stop_until_ms = Ende des laufenden Hitstops beim Aufrufer.
func request(now_ms: int, dur: float, stop_until_ms: int) -> float:
	var c := cfg()
	budget = minf(float(c.max), budget + float(now_ms - last_ms) / 1000.0 * float(c.refill))
	if now_ms < stop_until_ms + int(float(c.gap) * 1000.0) and last_ms > 0:
		skipped += 1
		return -1.0
	dur = minf(dur, budget)
	if dur < float(c.min_dur):
		skipped += 1
		return -1.0
	budget -= dur
	last_ms = now_ms
	return dur
