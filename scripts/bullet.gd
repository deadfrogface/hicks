extends Node3D
## Hicks salvo bullet (3D, flies in x/z). Owned by Core. Hits group "enemies".
const G := preload("res://scripts/game.gd")
var vel := Vector3.ZERO
var dmg := 10.0
var life := 1.1
var radius := 0.2
var color := Color.WHITE
var shooter: Node = null
var pid := 0
var ignore: Node = null   # infected enemy does not hit itself
var pierce := 0           # MEGA-HICKS: passes through this many enemies
var mega := false
var _hit: Array = []
var _aligned := false
## Schrot-Rueckstoss auf Gegner (m/s), nimmt mit Flugzeit ab
var knock := 3.0
## Schrot: Schaden faellt mit der Flugzeit auf 45 % ab
var falloff := false
var _life0 := 0.0
## Hoehen-Toleranz fuer Treffer (Ziel-Mitte = y + radius); grosszuegig, Gegner stehen meist auf y 0.
const V_TOL := 1.1

func _ready() -> void:
	add_to_group("bullets")
	_life0 = life
	var v = G.fx("build_bullet", [pid])
	if v == null:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = radius
		s.height = radius * 2
		if not G.HL: m.mesh = s
		m.material_override = G.mat(color, 2.0)
		v = m
	if mega and v is Node3D:
		v.scale = Vector3.ONE * 2.6
	add_child(v)

static var _game: Node
static var _fx_cnt := {}   # pid -> [frame, n]: max. 2 Treffer-Partikel pro Frame und Schuetze
func _fx_ok() -> bool:
	var f := Engine.get_physics_frames()
	var c: Array = _fx_cnt.get(pid, [-1, 0])
	if c[0] != f:
		c = [f, 0]
	c[1] += 1
	_fx_cnt[pid] = c
	return c[1] <= 2

## Perf: Gruppen einmal pro Frame (Inputs-Cache), Game-Ref gecacht, look_at nur einmal (Flugrichtung konstant).
func _enter_tree() -> void:
	if not is_instance_valid(_game):
		_game = get_tree().get_first_node_in_group("game")

func _physics_process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec() if G._PERF else 0
	if not _aligned and vel.length_squared() > 0.0001:
		_aligned = true
		look_at(global_position + vel, Vector3.UP)
	position += vel * dt
	life -= dt
	var game := _game if is_instance_valid(_game) else null
	if life <= 0.0 or (game and not game.play_rect.has_point(Vector2(position.x, position.z))):
		if G._PERF: G.pf("bullet._physics", Time.get_ticks_usec() - _t0)
		queue_free()
		return
	# Ebenen: Boden schluckt den Schuss. Plattformen sind KEINE Deckung (Bot-Sim 4P: Schrot an Kanten -> W3/W4 Game Over).
	if position.y < 0.02:
		G.fx("burst", [global_position, color, 3])
		if G._PERF: G.pf("bullet._physics", Time.get_ticks_usec() - _t0)
		queue_free()
		return
	var py := global_position.y
	if game and game.versus:
		if game.cover_hit(position):
			G.fx("burst", [global_position, color, 3])
			if G._PERF: G.pf("bullet._physics", Time.get_ticks_usec() - _t0)
			queue_free()
			return
		for q in Inputs._group("players"):   # VERSUS: hit other players
			if not is_instance_valid(q) or q.get("pid") == pid or not (q is Node3D): continue
			if G.dist_xz(q.global_position, global_position) < float(q.get("radius")) + radius and absf(py - q.global_position.y - 0.9) < 1.1 + radius:
				q.take_damage(game.VS_HIT_DMG * (2.0 if mega else 1.0), shooter if is_instance_valid(shooter) else global_position - vel.normalized())
				G.fx("burst", [global_position, color, 6])
				if G._PERF: G.pf("bullet._physics", Time.get_ticks_usec() - _t0)
				queue_free()
				return
	var px := global_position.x
	var pz := global_position.z
	for e in Inputs._group("enemies"):
		if not is_instance_valid(e) or not (e is Node3D) or e == ignore or e.get("dead") == true or _hit.has(e): continue
		var er = e.get("radius")
		var rr: float = (float(er) if er != null else 0.6) + radius
		var ep: Vector3 = e.global_position
		var dx := ep.x - px
		var dz := ep.z - pz
		if dx * dx + dz * dz < rr * rr and absf(py - ep.y - rr) < rr + V_TOL:
			var d := dmg * (lerpf(0.45, 1.0, clampf(life / maxf(_life0, 0.01), 0.0, 1.0)) if falloff else 1.0)
			# Rueckstoss VOR dem Schaden: toetet der Treffer, fliegt die Leiche mit diesem Schwung weg
			if is_instance_valid(e) and e.get("knockback") is Vector3:
				var km = e.get("knock_mult")
				e.knockback += Vector3(vel.x, 0, vel.z).normalized() * knock * (float(km) if km != null else 1.0)
			if is_instance_valid(shooter) and shooter.has_method("deal"):
				shooter.deal(e, d)
			elif e.has_method("take_damage"):
				e.take_damage(d, shooter)
			# Schrotgarbe: 7-10 Kugeln treffen oft im selben Frame -> nur 2 Partikel/Sounds pro Frame und Schuetze
			if _fx_ok():
				G.fx("burst", [global_position, color, 4])   # Treffer-Sound spielt der Gegner selbst (nicht doppelt)
			if pierce > 0:
				pierce -= 1
				_hit.append(e)
				continue
			if G._PERF: G.pf("bullet._physics", Time.get_ticks_usec() - _t0)
			queue_free()
			return
	if G._PERF: G.pf("bullet._physics", Time.get_ticks_usec() - _t0)
