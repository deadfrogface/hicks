class_name Unlocks
extends RefCounted
## Freischaltbare Hüte (Meta-Progression). Lebenslange Statistik + Auswahl pro Spieler in user://unlocks.cfg
## (Bots/QA/Headless schreiben in eine Testdatei wie Highscore).
##   Unlocks.record_run(stats)  -> am Rundenende (game._record_highscore), fuellt last_new
##   Unlocks.hat_of(pid)        -> gewaehlter Hut (0 = eigener Look), FxModels.friend baut ihn ein
##   Unlocks.cycle_hat(pid, d)  -> Pausemenue "HUT Px"
## Alle Modelle prozedural (FxModels.unlock_hat), keine fremden Assets.

const PATH := "user://unlocks.cfg"
const TEST_PATH := "user://unlocks_test.cfg"

## [Name, Statistik, benoetigt, Bedingungstext]
const HATS := [
	["EIGENER LOOK", "", 0, ""],
	["PARTYHUT", "games", 1, "1 Runde gespielt"],
	["KOCHMUETZE", "best_wave", 5, "Welle 5 erreicht"],
	["DOENER-SPIESS", "kills", 250, "250 Gegner besiegt"],
	["PROPELLER", "perfects", 25, "25x PERFEKT gehickst"],
	["WIKINGER", "best_wave", 10, "Welle 10 erreicht"],
	["HEILIGENSCHEIN", "max_multi", 5, "MASSAKER (5 auf einen Schuss)"],
	["CHILI-HUT", "kills", 1000, "1000 Gegner besiegt"],
	["KRONE", "best_wave", 15, "Welle 15 erreicht"],
]
const STATS := ["games", "kills", "perfects", "best_wave", "max_multi"]
const MAX_STATS := ["best_wave", "max_multi"]   # Bestwert statt Summe

static var last_new: Array = []   # Hut-IDs, die in der letzten Runde neu freigeschaltet wurden

static func _path() -> String:
	for e in ["HICKS_BOT", "HICKS_QA", "HICKS_TEST", "HICKS_SHOT"]:
		if OS.get_environment(e) != "": return TEST_PATH
	if DisplayServer.get_name() == "headless" or "--quit-after" in OS.get_cmdline_args(): return TEST_PATH
	return PATH

static var _cache: ConfigFile = null
static func _load() -> ConfigFile:
	# einmal lesen, danach im Speicher (alle Schreibzugriffe laufen ueber diese Instanz)
	if _cache == null:
		_cache = ConfigFile.new()
		_cache.load(_path())
	return _cache

static func stat(c: ConfigFile, k: String) -> int:
	return int(c.get_value("stats", k, 0))

static func is_unlocked(id: int, c: ConfigFile = null) -> bool:
	if id <= 0: return true
	if id >= HATS.size(): return false
	if OS.get_environment("HICKS_ALL_HATS") == "1": return true
	if c == null: c = _load()
	return stat(c, HATS[id][1]) >= int(HATS[id][2])

static func unlocked_count() -> int:
	var c := _load()
	var n := 0
	for i in range(1, HATS.size()):
		if is_unlocked(i, c): n += 1
	return n

## stats: {"kills", "perfects", "best_wave", "max_multi"} dieser Runde (Summe/Max ueber alle Spieler)
static func record_run(run: Dictionary) -> Array:
	var c := _load()
	var before: Array = []
	for i in HATS.size(): before.append(is_unlocked(i, c))
	c.set_value("stats", "games", stat(c, "games") + 1)
	for k in STATS:
		if k == "games" or not run.has(k): continue
		var v := int(run[k])
		c.set_value("stats", k, maxi(stat(c, k), v) if MAX_STATS.has(k) else stat(c, k) + v)
	c.save(_path())
	last_new = []
	for i in HATS.size():
		if not before[i] and is_unlocked(i, c):
			last_new.append(i)
	return last_new

## Fortschritt zum naechsten noch gesperrten Hut: [id, aktuell, benoetigt] oder [] wenn alles frei
static func next_goal() -> Array:
	var c := _load()
	for i in range(1, HATS.size()):
		if not is_unlocked(i, c):
			return [i, stat(c, HATS[i][1]), int(HATS[i][2])]
	return []

static func hat_of(pid: int) -> int:
	var c := _load()
	var h := int(c.get_value("equip", "p%d" % pid, 0))
	return h if is_unlocked(h, c) else 0

static func set_hat(pid: int, id: int) -> void:
	var c := _load()
	c.set_value("equip", "p%d" % pid, id)
	c.save(_path())

## Naechster freigeschalteter Hut in Richtung d (+1/-1)
static func cycle_hat(pid: int, d: int) -> int:
	var c := _load()
	var h := hat_of(pid)
	for k in HATS.size():
		h = posmod(h + (d if d != 0 else 1), HATS.size())
		if is_unlocked(h, c): break
	set_hat(pid, h)
	return h

static func hat_name(id: int) -> String:
	return String(HATS[clampi(id, 0, HATS.size() - 1)][0])
