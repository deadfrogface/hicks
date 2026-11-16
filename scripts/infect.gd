extends Node
## Ansteckender Schluckauf (Core). Child of an enemy: for DURATION it hiccups
## and sprays bullets at random, which hit its own kind. Kills credit `source` player.
const G := preload("res://scripts/game.gd")
const BulletScript := preload("res://scripts/bullet.gd")
const DURATION := 3.0
var source: Node = null
var t := DURATION
var next := 0.3
static var _snd_ms := -10000

static func apply(e: Node, src: Node) -> void:
	if not is_instance_valid(e) or G.is_boss(e):
		return   # bosses are immune
	var n := e.get_node_or_null("Hicksed")
	if n:
		n.t = DURATION
		n.source = src
		return
	n = Node.new()
	n.set_script(load("res://scripts/infect.gd"))
	n.name = "Hicksed"
	n.source = src
	e.add_child(n)

func _physics_process(dt: float) -> void:
	var e := get_parent() as Node3D
	if e == null or e.get("dead") == true:
		queue_free()
		return
	t -= dt
	next -= dt
	if t <= 0.0:
		queue_free()
		return
	if next <= 0.0:
		next = randf_range(0.45, 0.9)
		_hick(e)

func _hick(e: Node3D) -> void:
	# Angesteckte Gegner hicksen oft gleichzeitig -> Laut global hoechstens alle 0.5 s (sonst Dauer-Hicks-Brei)
	var now := Time.get_ticks_msec()
	if now - _snd_ms >= 500:
		_snd_ms = now
		Sfx.play("hicks", e.global_position)
	G.fx("burst", [e.global_position + Vector3.UP, Color("9cff6a"), 6])
	var world := e.get_parent()
	var a0 := randf() * TAU
	for i in 3:
		var a := a0 + i * TAU / 3.0 + randf_range(-0.3, 0.3)
		var b := Node3D.new()
		b.set_script(BulletScript)
		b.dmg = 1.0
		b.color = Color("9cff6a")
		b.pid = source.pid if is_instance_valid(source) and source.get("pid") != null else 0
		b.shooter = source if is_instance_valid(source) else null
		b.ignore = e
		b.vel = Vector3(sin(a), 0, cos(a)) * 14.0
		b.position = e.global_position + Vector3(0, 0.8, 0) + b.vel.normalized() * 0.8
		world.add_child(b)
