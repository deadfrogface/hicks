extends "res://scripts/enemies/enemy_base.gd"
## Gaehn-Frosch: huepft heran, reisst dann das Maul zum GAEHNEN auf (Warnung ~1 s),
## saugt alle Spieler in der Naehe an und schnappt zu. Gaehnen ist ansteckend:
## andere Froesche in der Naehe fangen kurz danach auch an.
enum S { HOP, YAWN, SNAP, REST }
var state := S.HOP
var timer := 1.0
var hop_dir := Vector3.ZERO
var _sucked := false
var body: MeshInstance3D
var jaw: Node3D
const PULL_RANGE := 7.0

func _init() -> void:
	max_hp = 6.0
	speed = 4.0
	radius = 0.8
	color = Color(0.35, 0.7, 0.3)
	score = 20
	contact_damage = 0.0

func build_visual() -> void:
	if use_model("build_frog"): return
	body = part(sphere(radius), Vector3(0, radius * 0.8, 0), color, Vector3(1.2, 0.8, 1.0))
	part(sphere(0.25), Vector3(-0.4, radius * 1.4, 0.3), color)
	part(sphere(0.25), Vector3(0.4, radius * 1.4, 0.3), color)
	part(sphere(0.13), Vector3(-0.4, radius * 1.45, 0.48), Color.BLACK)
	part(sphere(0.13), Vector3(0.4, radius * 1.45, 0.48), Color.BLACK)
	jaw = Node3D.new()
	jaw.position = Vector3(0, radius * 0.6, 0.2)
	visual.add_child(jaw)
	part(sphere(0.5), Vector3(0, 0, 0.45), Color(0.6, 0.1, 0.2), Vector3(1.0, 0.15, 0.6), jaw)

func think(delta: float) -> Vector3:
	timer -= delta
	var p := nearest_player()
	match state:
		S.HOP:
			if timer <= 0:
				if p and to_player(p).length() < PULL_RANGE * 0.8:
					start_yawn()
				else:
					timer = randf_range(0.6, 0.9)
					hop_dir = to_player(p).normalized() if p else Vector3.ZERO
					velocity.y = 6.0
			return hop_dir * speed if not is_on_floor() or timer > 0.4 else Vector3.ZERO
		S.YAWN:
			if not _sucked and timer < 0.7:
				_sucked = true
				sfx("frog_suck")
			for pl in alive_players():
				var to := flat(global_position - pl.global_position)
				var d := to.length()
				if d < PULL_RANGE and d > 0.1:
					var pull := to / d * (1.0 - d / PULL_RANGE) * 50.0 * delta
					if pl is CharacterBody3D: pl.velocity += pull
					else: pl.global_position += pull * 0.1
			if timer <= 0:
				state = S.SNAP
				timer = 0.25
				fx_shake(4.0)
				sfx("frog_snap")
				for pl in alive_players():
					if to_player(pl).length() < radius + 1.3:
						hurt_player(pl, 2.0, self)
			return Vector3.ZERO
		S.SNAP:
			if timer <= 0:
				state = S.REST
				timer = 1.5
			return Vector3.ZERO
		S.REST:
			if timer <= 0:
				state = S.HOP
				timer = 0.3
			return Vector3.ZERO
	return Vector3.ZERO

func start_yawn() -> void:
	if state == S.YAWN: return
	state = S.YAWN
	timer = 1.1
	hop_dir = Vector3.ZERO
	sfx("frog_yawn")
	_sucked = false
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 2.2, "GÄÄÄHN", Color(0.8, 1, 0.6)])
	# ansteckend
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.has_method("start_yawn") and flat(e.global_position - global_position).length() < 8.0:
			e.get_tree().create_timer(randf_range(0.4, 0.9)).timeout.connect(e._yawn_contagious)

## Bound method statt Lambda (Capture auf freigegebenen Frosch crasht).
func _yawn_contagious() -> void:
	if not dead and state == S.HOP: start_yawn()

func animate(_delta: float) -> void:
	var open := 0.0
	match state:
		S.YAWN: open = 1.0 - timer / 1.1
		S.SNAP: open = 0.0
	if model:
		fx_anim("animate_frog", [open])
		return
	jaw.rotation.x = open * 0.9
	body.scale = Vector3(1.2 + open * 0.3, 0.8 + open * 0.2, 1.0)
	var p := nearest_player()
	if state == S.YAWN and p: visual.rotation.y = face_angle(to_player(p))
