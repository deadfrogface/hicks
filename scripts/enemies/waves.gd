extends Node2D
## Wellensystem. In game.gd einfach instanzieren (scenes/enemies/waves.tscn) und
## optional `arena` setzen. Gegner landen als Geschwister in get_parent() bzw. `spawn_parent`.
## Signale: wave_started(n), wave_cleared(n), boss_spawned(boss)
class_name Waves

signal wave_started(n: int)
signal wave_cleared(n: int)
signal boss_spawned(boss: Node)
signal enemy_killed(enemy: Node, score: int)

const BEAR := preload("res://scenes/enemies/cough_bear.tscn")
const GHOST := preload("res://scenes/enemies/sneeze_ghost.tscn")
const BOSS := preload("res://scenes/enemies/diaphragm_boss.tscn")

@export var arena := Rect2(40, 40, 1200, 640)
@export var autostart := false
@export var pause_between := 2.5
var spawn_parent: Node = null

var wave := 0
var to_spawn: Array = []
var spawn_timer := 0.0
var gap := 0.0
var running := false

func _ready() -> void:
	add_to_group("waves")
	if autostart:
		call_deferred("start")

func start() -> void:
	if not is_inside_tree():
		call_deferred("start")
		return
	var g := get_tree().get_first_node_in_group("game")
	if g:
		var consts: Dictionary = g.get_script().get_script_constant_map() if g.get_script() else {}
		if consts.has("ARENA"): arena = consts["ARENA"]
		if spawn_parent == null and g.get("world"): spawn_parent = g.world
	running = true
	gap = 1.0

func stop() -> void:
	running = false
	to_spawn.clear()

func _target() -> Node:
	return spawn_parent if spawn_parent else get_parent()

func alive_enemies() -> int:
	return get_tree().get_nodes_in_group("enemies").size()

func _process(delta: float) -> void:
	if not running: return
	if to_spawn.size() > 0:
		spawn_timer -= delta
		if spawn_timer <= 0:
			_spawn(to_spawn.pop_front())
			spawn_timer = maxf(0.25, 0.9 - wave * 0.04)
		return
	if alive_enemies() == 0:
		if gap <= 0 and wave > 0:
			wave_cleared.emit(wave)
		gap -= delta
		if gap <= -pause_between or wave == 0 and gap <= 0:
			_begin_wave(wave + 1)

func _begin_wave(n: int) -> void:
	wave = n
	gap = 0.0
	var players := maxi(1, get_tree().get_nodes_in_group("players").size())
	to_spawn.clear()
	if n % 5 == 0:
		to_spawn.append("boss")
	else:
		var count := 3 + n * 2 + (players - 1) * 2
		for i in count:
			var ghost_share := clampf(0.2 + n * 0.06, 0.2, 0.6)
			to_spawn.append("ghost" if randf() < ghost_share else "bear")
	spawn_timer = 0.3
	wave_started.emit(n)

func _edge_point() -> Vector2:
	var side := randi() % 4
	match side:
		0: return Vector2(randf_range(arena.position.x, arena.end.x), arena.position.y + 10)
		1: return Vector2(randf_range(arena.position.x, arena.end.x), arena.end.y - 10)
		2: return Vector2(arena.position.x + 10, randf_range(arena.position.y, arena.end.y))
		_: return Vector2(arena.end.x - 10, randf_range(arena.position.y, arena.end.y))

func _spawn(kind: String) -> Node:
	var e: Node2D
	match kind:
		"boss":
			e = BOSS.instantiate()
			e.level = int(wave / 5)
			e.spawner = self
			e.position = arena.get_center() + Vector2(0, -arena.size.y * 0.3)
		"ghost":
			e = GHOST.instantiate()
			e.position = _edge_point()
		_:
			e = BEAR.instantiate()
			e.position = _edge_point()
	var hp_scale := 1.0 + wave * 0.08
	if kind != "boss":
		e.max_hp *= hp_scale
		e.speed *= 1.0 + wave * 0.02
	e.died.connect(func(en): enemy_killed.emit(en, en.score))
	_target().add_child(e)
	if kind == "boss": boss_spawned.emit(e)
	return e

func spawn_minions(at: Vector2, n: int) -> void:
	for i in n:
		var e: Node2D = (GHOST if i % 2 == 0 else BEAR).instantiate()
		e.position = at + Vector2.RIGHT.rotated(i * TAU / n) * 90.0
		e.died.connect(func(en): enemy_killed.emit(en, en.score))
		_target().add_child(e)
