extends Node2D
## HICKS! core: arena, player spawn, pickups, win/lose. Owned by Core.
## Groups: "players" (alive players), "enemies" (anything hittable by players).
## Contract for enemies: func take_damage(dmg: float, source) ; optional var radius: float.
## Contract for players: same take_damage(dmg, source); var radius; signals hiccup, died.

signal game_over
signal player_spawned(player: Node)

const ARENA := Rect2(40, 40, 1200, 640)
const PLAYER_COLORS := [Color("ff5a3c"), Color("3cc8ff"), Color("ffd23c"), Color("8cff5a")]
const PlayerScript := preload("res://scripts/player.gd")
const PickupScript := preload("res://scripts/pickup.gd")

@onready var world: Node2D = $World
@onready var ui: CanvasLayer = $UI
var players := {}          # pid -> player node
var waves: Node = null
var started := false
var over := false
var pickup_timer := 2.0

func _ready() -> void:
	add_to_group("game")
	Inputs.player_joined.connect(_on_player_joined)
	var bg := ArenaBG.new()
	bg.set_rect(ARENA)
	add_child(bg)
	move_child(bg, 0)
	add_child(ScreenFx.new())
	if ResourceLoader.exists("res://scenes/enemies/waves.tscn"):
		waves = load("res://scenes/enemies/waves.tscn").instantiate()
		waves.set("arena", ARENA)
		waves.set("spawn_parent", world)
		add_child(waves)
	if ResourceLoader.exists("res://scenes/ui/ui.tscn"):
		ui.queue_free()
		ui = load("res://scenes/ui/ui.tscn").instantiate()
		add_child(ui)
	# already-joined devices (e.g. joined on a title screen)
	for pid in Inputs.devices:
		_on_player_joined(pid)
	if OS.get_environment("HICKS_AUTOJOIN") == "1" and players.is_empty():
		Inputs.join_device(-1)

func _on_player_joined(pid: int) -> void:
	if players.has(pid) or over:
		return
	var p := Node2D.new()
	p.set_script(PlayerScript)
	p.pid = pid
	p.color = Fx.player_color(pid)
	p.position = ARENA.get_center() + Vector2(-90 + 60 * pid, 0)
	p.name = "Player%d" % pid
	players[pid] = p
	world.add_child(p)
	p.died.connect(_on_player_died)
	player_spawned.emit(p)
	if not started:
		started = true
		Sfx.music(true)
		if waves and waves.has_method("start"):
			waves.start()

func _on_player_died(_p: Node) -> void:
	await get_tree().process_frame
	if get_tree().get_nodes_in_group("players").is_empty() and not over:
		over = true
		game_over.emit()
		Sfx.music(false)

func _physics_process(dt: float) -> void:
	if over:
		# fallback restart if no UI handles it
		if not ResourceLoader.exists("res://scenes/ui/ui.tscn"):
			for pid in players:
				if Inputs.pressed(pid, "confirm"):
					restart()
		return
	if not started:
		return
	pickup_timer -= dt
	if pickup_timer <= 0.0:
		pickup_timer = randf_range(2.5, 5.0)
		if get_tree().get_nodes_in_group("pickups").size() < 6:
			spawn_pickup("chili" if randf() < 0.55 else "water", random_point(60.0))

func spawn_pickup(kind: String, pos: Vector2) -> Node:
	var k := Node2D.new()
	k.set_script(PickupScript)
	k.kind = kind
	k.position = pos
	world.add_child(k)
	return k

func spawn(node: Node) -> void:
	## generic helper: add bullets/enemies/fx into the y-sorted world
	world.add_child(node)

func random_point(margin := 40.0) -> Vector2:
	var r := ARENA.grow(-margin)
	return Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))

func clamp_to_arena(pos: Vector2, r := 0.0) -> Vector2:
	var a := ARENA.grow(-r)
	return Vector2(clampf(pos.x, a.position.x, a.end.x), clampf(pos.y, a.position.y, a.end.y))

func restart() -> void:
	get_tree().reload_current_scene()

