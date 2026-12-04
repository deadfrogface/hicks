class_name Highscore
## Local top-5 tables, separate for "solo" and "coop". Owned by Core.
## Highscore.record(mode, score, wave, combo, players) -> rank 0..4 or -1
## mode "daily" = own table per date (key daily_YYYY-MM-DD). Bots/QA/shots/headless/--quit-after (HICKS_BOT/QA/TEST/SHOT) write to a separate test file.
## Highscore.table(mode) -> Array[{score, wave, combo, players, date, id, name}]
## Aufbau: reine Tabellenregeln in addons/score_table (stapelbar), hier nur Speichern (ConfigFile) und Pfade.
const ScoreTable := preload("res://addons/score_table/score_table.gd")
const PATH := "user://hicks_scores.cfg"
const TEST_PATH := "user://hicks_scores_test.cfg"
const SIZE := 5
static var last_rank := -1
static var last_mode := ""
static var last_key := ""
static var last_id := 0
## Name: automatisch aus Inputs.team_name(); nach der Namenseingabe set_last_name(n).
static func set_last_name(n: String) -> void:
	if last_rank < 0 or last_key == "": return
	var c := ConfigFile.new()
	c.load(_path())
	var t: Array = ScoreTable.rename_entry(c.get_value("top", last_key, []), last_id, n)
	c.set_value("top", last_key, t)
	c.save(_path())

static func _auto_name() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var inp = tree.root.get_node_or_null("Inputs") if tree else null
	return str(inp.team_name()) if inp and inp.has_method("team_name") else ""

static func table(mode: String) -> Array:
	var c := ConfigFile.new()
	c.load(_path())
	return c.get_value("top", _key(mode), [])

static func best(mode: String) -> int:
	var t := table(mode)
	return int(t[0].score) if t.size() > 0 else 0

static func record(mode: String, score: int, wave: int, combo: int = 0, players: int = 1) -> int:
	last_rank = -1
	last_mode = _key(mode).get_slice("_", 0)  # "solo" / "coop" / "daily"
	if score <= 0: return -1
	var key := _key(mode)
	var c := ConfigFile.new()
	c.load(_path())
	var t: Array = c.get_value("top", key, [])
	var id := Time.get_ticks_usec() ^ randi()
	var entry := {"score": score, "wave": wave, "combo": combo, "players": players,
		"date": Time.get_date_string_from_system(), "id": id, "name": _auto_name()}
	last_key = key
	last_id = id
	var res := ScoreTable.insert(t, entry, SIZE)
	last_rank = res.rank
	c.set_value("top", key, res.table)
	c.save(_path())
	return last_rank

static func _key(mode: String) -> String:
	if mode == "daily": return "daily_" + Time.get_date_string_from_system()
	return "solo" if mode == "solo" else "coop"

static func _path() -> String:
	for e in ["HICKS_BOT", "HICKS_QA", "HICKS_TEST", "HICKS_SHOT"]:
		if OS.get_environment(e) != "": return TEST_PATH
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name() == "headless" or "--quit-after" in args or "-s" in args or "--script" in args: return TEST_PATH
	return PATH
