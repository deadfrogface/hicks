extends CharacterBody2D
## Basis fuer alle HICKS-Gegner. Schnittstelle fuer Kugeln/Explosionen:
##   take_damage(dmg: float, source = null)  (source = Schuetze/Node2D oder Vector2-Knockback)
##   Gruppe "enemies", Signal died(enemy)
class_name EnemyBase

signal died(enemy)

@export var max_hp := 3.0
@export var speed := 80.0
@export var radius := 16.0
@export var contact_damage := 1.0
@export var score := 10
@export var color := Color(0.8, 0.5, 0.3)

var hp := 3.0
var knockback := Vector2.ZERO
var flash := 0.0
var dead := false
var t := 0.0
var _contact_cd := 0.0
var knock_mult := 1.0
var clamp_arena := true

func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	if get_node_or_null("Shape") == null:
		var cs := CollisionShape2D.new()
		cs.name = "Shape"
		var c := CircleShape2D.new()
		c.radius = radius
		cs.shape = c
		add_child(cs)

static func al(n: String) -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null(n) if ml else null

func sfx(n: String) -> void:
	var s := al("Sfx")
	if s and s.has_method("play"): s.play(n, global_position)

func fx_burst(c: Color, n: int) -> void:
	var f := al("Fx")
	if f and f.has_method("burst"): f.burst(global_position, c, n)

func fx_shake(a: float) -> void:
	var f := al("Fx")
	if f and f.has_method("shake"): f.shake(a)

func alive_players() -> Array:
	var out := []
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p): continue
		if "hp" in p and p.hp <= 0: continue
		if p.has_method("is_dead") and p.is_dead(): continue
		out.append(p)
	return out

func nearest_player() -> Node2D:
	var best: Node2D = null
	var bd := INF
	for p in alive_players():
		var d := global_position.distance_squared_to(p.global_position)
		if d < bd:
			bd = d
			best = p
	return best

static func hurt_player(p: Node, amount: float, source = null) -> void:
	if not is_instance_valid(p): return
	if p.has_method("take_damage"):
		p.take_damage(amount, source)
	elif "hp" in p:
		p.hp -= amount

func take_damage(amount: float, source = null) -> void:
	if dead: return
	hp -= amount
	if source is Vector2:
		knockback += source
	elif source is Node2D and is_instance_valid(source):
		knockback += source.global_position.direction_to(global_position) * 160.0 * knock_mult
	flash = 0.12
	var f := al("Fx")
	if f and f.has_method("hit_flash"): f.hit_flash(self)
	sfx("hit")
	if hp <= 0: die()

func die() -> void:
	if dead: return
	dead = true
	sfx("enemy_die")
	fx_burst(color, 14)
	died.emit(self)
	queue_free()

func _physics_process(delta: float) -> void:
	if dead: return
	t += delta
	flash = maxf(flash - delta, 0.0)
	_contact_cd = maxf(_contact_cd - delta, 0.0)
	var v := think(delta)
	velocity = v + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	if clamp_arena:
		var g := get_tree().get_first_node_in_group("game")
		if g and g.has_method("clamp_to_arena"):
			global_position = g.clamp_to_arena(global_position, radius)
	if contact_damage > 0 and _contact_cd <= 0:
		for p in alive_players():
			if global_position.distance_to(p.global_position) < radius + 14.0:
				hurt_player(p, contact_damage, self)
				_contact_cd = 0.6
				break
	queue_redraw()

## Ueberschreiben: gibt Wunschgeschwindigkeit zurueck.
func think(_delta: float) -> Vector2:
	var p := nearest_player()
	if p == null: return Vector2.ZERO
	return global_position.direction_to(p.global_position) * speed

func body_color() -> Color:
	return Color.WHITE if flash > 0 else color
