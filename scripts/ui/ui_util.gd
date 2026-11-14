class_name UiUtil
## Kleine Helfer, damit die UI auch mit Stubs/fehlenden Autoloads läuft.

static var mode := "coop"  # "solo" oder "coop", gesetzt im Titel

const COLORS := [Color("ff4d4d"), Color("4dc3ff"), Color("ffd94d"), Color("7dff6b")]

static func autoload(name: String) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(name)

static func any_pressed(action: String) -> bool:
	var inp := autoload("Inputs")
	if inp and inp.has_method("any_pressed"):
		if int(inp.any_pressed(action)) != -1:
			return true
	elif inp and inp.has_method("pressed"):
		for pid in 4:
			if inp.pressed(pid, action):
				return true
	var fallback := {"confirm": "ui_accept", "pause": "ui_cancel"}
	if fallback.has(action) and Input.is_action_just_pressed(fallback[action]):
		return true
	if InputMap.has_action(action) and Input.is_action_just_pressed(action):
		return true
	return false

static func sfx(name: String) -> void:
	var s := autoload("Sfx")
	if s and s.has_method("play"):
		s.play(name)

static func prop(obj: Object, names: Array, default_value = null):
	if obj == null:
		return default_value
	for n in names:
		var v = obj.get(n)
		if v != null:
			return v
	return default_value

static func player_color(pid: int) -> Color:
	return COLORS[posmod(pid, 4)]

const SAVE := "user://hicks_save.cfg"

static func load_best() -> Dictionary:
	var c := ConfigFile.new()
	c.load(SAVE)
	return {"score": int(c.get_value("best", "score", 0)), "wave": int(c.get_value("best", "wave", 0))}

## Speichert neuen Rekord, gibt true zurück wenn Score-Rekord.
static func save_best(score: int, wave: int) -> bool:
	var b := load_best()
	var c := ConfigFile.new()
	c.load(SAVE)
	var rec: bool = score > int(b.score)
	c.set_value("best", "score", max(score, b.score))
	c.set_value("best", "wave", max(wave, b.wave))
	c.save(SAVE)
	return rec

static func game() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("game") if tree else null
