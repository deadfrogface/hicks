extends Node2D
## HICKS player. Owned by Core.
## The gun ONLY fires on a hiccup. R2 chili = faster hiccups + heat, L2 water = cools + slower.
## Heat 100 => boom (area damage, death). O = burp dash.
signal hiccup(player: Node)
signal died(player: Node)

const SPEED := 260.0
const DASH_SPEED := 720.0
const DASH_TIME := 0.18
const DASH_CD := 0.8
const HICK_MIN := 0.6
const HICK_MAX := 2.0
const BOOM_RADIUS := 190.0
const BulletScript := preload("res://scripts/bullet.gd")

var pid := 0
var color := Color.WHITE
var radius := 16.0
var hp := 100.0
var max_hp := 100.0
var heat := 0.0            # 0..100
var max_heat := 100.0
var dead := false
var tempo := 1.0           # >1 faster hiccups (chili), <1 slower (water)
var chilis := 1
var waters := 1
var alive := true
var aim := Vector2.RIGHT
var vel := Vector2.ZERO
var hick_timer := 1.0
var hick_interval := 1.0   # for HUD: progress = 1 - hick_timer / hick_interval
var hop := 0.0             # visual hop height
var squash := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var invuln := 0.0

func _ready() -> void:
	add_to_group("players")
	_next_hiccup()
	invuln = 1.0

func _next_hiccup() -> void:
	hick_interval = randf_range(HICK_MIN, HICK_MAX) / tempo
	hick_timer = hick_interval

func hick_progress() -> float:
	return clampf(1.0 - hick_timer / maxf(hick_interval, 0.01), 0.0, 1.0)

func add_item(kind: String) -> void:
	if kind == "chili": chilis = mini(chilis + 1, 9)
	else: waters = mini(waters + 1, 9)
	Sfx.play("hit", global_position)

func _physics_process(dt: float) -> void:
	if not alive:
		return
	var game := get_tree().get_first_node_in_group("game")
	# --- input
	var mv: Vector2 = Inputs.get_move(pid)
	var a: Vector2 = Inputs.get_aim(pid)
	if a.length() > 0.1: aim = a.normalized()
	elif mv.length() > 0.1: aim = mv.normalized()
	if Inputs.pressed(pid, "chili") and chilis > 0:
		eat_chili()
	if Inputs.pressed(pid, "water") and waters > 0:
		drink_water()
	dash_cd -= dt
	if Inputs.pressed(pid, "dash") and dash_cd <= 0.0:
		burp_dash(mv if mv.length() > 0.1 else aim)
	# --- movement
	if dash_t > 0.0:
		dash_t -= dt
	else:
		vel = vel.lerp(mv * SPEED, clampf(dt * 12.0, 0, 1))
	position += vel * dt
	if game: position = game.clamp_to_arena(position, radius)
	# --- hiccup clock
	hick_timer -= dt
	if hick_timer <= 0.0:
		do_hiccup()
	# --- heat & tempo drift
	tempo = move_toward(tempo, 1.0, dt * 0.08)
	heat = maxf(0.0, heat - dt * (1.5 if tempo <= 1.0 else 0.0))
	heat += dt * maxf(0.0, tempo - 1.0) * 4.0   # spicy tempo keeps cooking you
	if heat >= 100.0:
		explode()
		return
	invuln -= dt
	hop = move_toward(hop, 0.0, dt * 60.0)
	squash = move_toward(squash, 0.0, dt * 4.0)
	queue_redraw()

func eat_chili() -> void:
	chilis -= 1
	tempo = minf(tempo + 0.6, 3.5)
	heat += 22.0
	hick_timer = minf(hick_timer, 0.25)
	Sfx.play("chili", global_position)
	Fx.burst(global_position, Color("ff4020"), 10)
	Inputs.rumble(pid, 0.3, 0.0, 0.2)

func drink_water() -> void:
	waters -= 1
	heat = maxf(0.0, heat - 40.0)
	tempo = maxf(tempo - 0.5, 0.45)
	Sfx.play("water", global_position)
	Fx.burst(global_position, Color("40a0ff"), 10)

func burp_dash(dir: Vector2) -> void:
	dash_cd = DASH_CD
	dash_t = DASH_TIME
	invuln = maxf(invuln, DASH_TIME + 0.1)
	vel = dir.normalized() * DASH_SPEED
	Sfx.play("burp", global_position)
	Fx.burst(global_position - dir * 12.0, Color(0.7, 1.0, 0.5), 8)
	# a burp is a weapon too: tiny shove for nearby enemies
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node2D and e.global_position.distance_to(global_position) < 70.0 and e.has_method("take_damage"):
			e.take_damage(4.0, self)

func do_hiccup() -> void:
	_next_hiccup()
	hop = 14.0
	squash = 1.0
	# salvo grows with heat: 3..6 bullets
	var n := 3 + int(heat / 34.0)
	var spread := 0.22
	for i in n:
		var b := Node2D.new()
		b.set_script(BulletScript)
		var ang := aim.angle() + (i - (n - 1) / 2.0) * spread / maxf(1.0, n - 1) * 2.0
		b.vel = Vector2.from_angle(ang) * randf_range(620.0, 700.0)
		b.position = global_position + aim * (radius + 4.0)
		b.color = color.lightened(0.3)
		b.dmg = 10.0
		b.shooter = self
		b.pid = pid
		get_parent().add_child(b)
	vel -= aim * 170.0            # recoil hop
	hiccup.emit(self)
	Sfx.play("hicks", global_position)
	Sfx.play("shot", global_position)
	Fx.shake(3.0)
	Inputs.rumble(pid, 0.5, 0.2, 0.12)

func take_damage(dmg: float, _source = null) -> void:
	if not alive or invuln > 0.0:
		return
	hp -= dmg
	invuln = 0.4
	Fx.hit_flash(self)
	Fx.shake(5.0)
	Sfx.play("hit", global_position)
	Inputs.rumble(pid, 0.2, 0.7, 0.2)
	if hp <= 0.0:
		die()

func explode() -> void:
	if not alive: return
	Sfx.play("explode", global_position)
	Fx.shake(16.0)
	Fx.explosion(global_position, BOOM_RADIUS)
	Inputs.rumble(pid, 1.0, 1.0, 0.6)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node2D and e.global_position.distance_to(global_position) < BOOM_RADIUS and e.has_method("take_damage"):
			e.take_damage(80.0, self)
	for p in get_tree().get_nodes_in_group("players"):
		if p != self and p.global_position.distance_to(global_position) < BOOM_RADIUS:
			p.take_damage(25.0, self)
	die()

func die() -> void:
	if not alive: return
	alive = false
	dead = true
	hp = 0.0
	remove_from_group("players")
	died.emit(self)
	modulate = Color(0.4, 0.4, 0.4, 0.6)
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2(0, -hop))
	Fx.draw_player(self, pid, aim, heat, squash, alive)
	return
	var y := -hop
	var s := Vector2(1.0 + squash * 0.25, 1.0 - squash * 0.2)
	draw_set_transform(Vector2(0, y), 0.0, s)
	draw_circle(Vector2.ZERO, radius, color if alive else Color.DIM_GRAY)
	draw_circle(aim * 6 + Vector2(-5, -4), 3, Color.WHITE)
	draw_circle(aim * 6 + Vector2(5, -4), 3, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if alive:
		draw_line(aim * radius, aim * (radius + 12), Color.WHITE, 4)
		if heat > 0.0:
			draw_arc(Vector2(0, y), radius + 4, -PI / 2, -PI / 2 + TAU * heat / 100.0, 24, Color(1, 0.3, 0.1), 3)
