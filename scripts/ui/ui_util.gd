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
## Platz (0-4) des letzten save_best-Eintrags in der Top-5, sonst -1.
static var last_rank := -1

static func save_best(score: int, wave: int) -> bool:
	var b := load_best()
	var c := ConfigFile.new()
	c.load(SAVE)
	var rec: bool = score > int(b.score)
	c.set_value("best", "score", max(score, b.score))
	c.set_value("best", "wave", max(wave, b.wave))
	var table: Array = c.get_value("best", "table", [])
	last_rank = -1
	if score > 0:
		var id := Time.get_ticks_usec()
		table.append({"score": score, "wave": wave, "mode": mode, "id": id})
		table.sort_custom(func(x, y): return int(x.score) > int(y.score))
		table = table.slice(0, 5)
		for i in table.size():
			if int(table[i].get("id", 0)) == id: last_rank = i
	c.set_value("best", "table", table)
	c.save(SAVE)
	return rec

static func game() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("game") if tree else null

static func load_table() -> Array:
	var c := ConfigFile.new()
	c.load(SAVE)
	return c.get_value("best", "table", [])

## Optionen: volume 0..10, aim_assist, rumble. Persistiert und sofort angewendet.
static func get_opts() -> Dictionary:
	var c := ConfigFile.new()
	c.load(SAVE)
	return {"sfx": int(c.get_value("opts", "sfx", 8)), "music": int(c.get_value("opts", "music", 7)), "aim_assist": bool(c.get_value("opts", "aim_assist", true)), "rumble": bool(c.get_value("opts", "rumble", true)), "amb": int(c.get_value("opts", "amb", 7))}

static func set_opts(o: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(SAVE)
	for k in o:
		c.set_value("opts", k, o[k])
	c.save(SAVE)
	apply_opts(o)

static func apply_opts(o: Dictionary = {}) -> void:
	if o.is_empty():
		o = get_opts()
	var sf := autoload("Sfx")
	if sf and sf.has_method("set_bus_volume") and AudioServer.get_bus_index("SFX") != -1:
		sf.set_bus_volume("SFX", clampi(int(o.sfx), 0, 10) / 10.0)
		if sf.has_method("set_category_volume"):
			sf.set_category_volume("music", clampi(int(o.music), 0, 10) / 10.0)
			sf.set_category_volume("ambience", clampi(int(o.get("amb", 7)), 0, 10) / 10.0)
		else:
			sf.set_bus_volume("Music", clampi(int(o.music), 0, 10) / 10.0)
	else:
		var v: int = clampi(int(o.sfx), 0, 10)
		AudioServer.set_bus_mute(0, v == 0)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, v / 10.0)))
	var inp := autoload("Inputs")
	if inp:
		if "aim_assist" in inp: inp.aim_assist = bool(o.aim_assist)
		if "rumble_enabled" in inp: inp.rumble_enabled = bool(o.rumble)
