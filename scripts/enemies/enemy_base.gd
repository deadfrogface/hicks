extends CharacterBody3D
## Basis fuer alle HICKS-Gegner (3D, Boden = XZ-Ebene, Y = oben).
## Vertrag: Gruppe "enemies", take_damage(dmg, source), var radius, Signal died(enemy).
## Spieler werden ueber player.take_damage(dmg, self) getroffen.

signal died(enemy)

@export var max_hp := 3.0
@export var speed := 3.0
@export var radius := 0.7
@export var contact_damage := 1.0
@export var score := 10
@export var color := Color(0.8, 0.5, 0.3)
@export var gravity := 20.0
@export var hover := 0.0          # >0: schwebt in dieser Hoehe, keine Schwerkraft

var hp := 3.0
var knockback := Vector3.ZERO
var flash := 0.0
var dead := false
var t := 0.0
var knock_mult := 1.0
var arena := Rect2(-18, -12, 36, 24)   # XZ-Rechteck in Metern, setzt waves.gd
var visual: Node3D
var _contact_cd := 0.0
var _mats: Array[StandardMaterial3D] = []
var _flash_on := false
var model: Node3D = null   # Art-Modell aus Fx.build_* (schaut nach -Z)
var world_elite: Node = null   # Welt-Elite-Komponente (world_elite.gd), setzt waves.gd
## Turm-Posten (setzt waves.gd ab W3): Bewegung bleibt im XZ-Rechteck des Turmdecks, kein Rampen-Routing.
## Wird er Nachzuegler (meta "straggler"), gibt er den Posten auf und kommt runter.
var perch := Rect2()
var perch_t := 0.0   # >0: Posten nur so lange (Deck-Elite W11-14), danach frei

func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	cs.position.y = radius
	add_child(cs)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	build_visual()
	_ignore_bridges.call_deferred()

## Art-Modell holen (Fx.build_<name>), sonst null -> eigene Primitive bauen.
func use_model(builder: String, args := []) -> bool:
	var f := al("Fx")
	if f == null or not f.has_method(builder): return false
	var m = f.callv(builder, args)
	if not (m is Node3D): return false
	model = m
	visual.add_child(model)
	return true

func fx_anim(method: String, args: Array) -> void:
	if model == null: return
	var f := al("Fx")
	if f and f.has_method(method): f.callv(method, [model] + args)

## Ueberschreiben: Mesh unter `visual` bauen (mit mat()/part()).
func build_visual() -> void:
	part(SphereMesh.new(), Vector3(0, radius, 0), color)

func mat(c: Color, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color.BLACK
	_mats.append(m)
	return m

func part(mesh: Mesh, pos: Vector3, c: Color, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not FxModels._HL: mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat(c, c.a < 1.0)
	(parent if parent else visual).add_child(mi)
	return mi

static func sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m

static func al(n: String) -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null(n) if ml else null

## Fx/Sfx tolerant aufrufen: wandelt Vector3 in Vector2(x, z), solange die API noch 2D ist.
## Perf: Signatur-Info pro (Node, Methode) cachen statt jedes Mal get_method_list() (Fx/Sfx haben hunderte Methoden).
static var _sig := {}
static func call_al(node_name: String, method: String, args: Array) -> void:
	var n := al(node_name)
	if n == null: return
	var key := "%d:%s" % [n.get_instance_id(), method]
	var v2 = _sig.get(key)
	if v2 == null:
		v2 = PackedInt32Array()
		if not n.has_method(method):
			v2 = false
		else:
			for m in n.get_method_list():
				if m.name == method:
					for i in m.args.size():
						if m.args[i].type == TYPE_VECTOR2: v2.append(i)
					break
		_sig[key] = v2
	if v2 is bool: return
	for i: int in v2:
		if i < args.size() and args[i] is Vector3:
			args[i] = Vector2(args[i].x, args[i].z)
	n.callv(method, args)

func sfx(n: String) -> void: call_al("Sfx", "play", [n, global_position])
func fx_burst(c: Color, n: int) -> void: call_al("Fx", "burst", [global_position + Vector3.UP * radius, c, n])
func fx_shake(a: float) -> void: call_al("Fx", "shake", [a])

func face_angle(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z) if model else atan2(dir.x, dir.z)

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

## Perf: einmal pro Physik-Tick fuer alle Gegner berechnen statt pro Gegner/Aufruf.
static var _ap: Array = []
static var _ap_frame := -1
func alive_players() -> Array:
	var f := Engine.get_physics_frames()
	if f == _ap_frame:
		var ok := true
		for p in _ap:
			if not is_instance_valid(p): ok = false; break
		if ok: return _ap
	_ap_frame = f
	_ap = []
	for p in grp(self, "players"):
		if not (p is Node3D) or not is_instance_valid(p): continue
		if p.get("dead") == true or p.is_in_group("downed"): continue
		if p.get("hp") != null and p.hp <= 0: continue
		_ap.append(p)
	return _ap

## Ziel-Verteilung (Coop): statt alle auf den naechsten Spieler gehen Gegner verteilt.
## Score = Distanz * (1 + 0.35 * Anzahl anderer Gegner auf dem Spieler); Ziel bleibt 1,5-2,5 s,
## Wechsel nur bei 25 % besserem Score. Unter 3 m zaehlt immer der wirklich naechste Spieler.
var _tgt: Node3D = null
var _tgt_t := 0.0
func nearest_player() -> Node3D:
	var ps := alive_players()
	if ps.is_empty():
		_tgt = null
		return null
	var best: Node3D = null
	var bd := INF
	for p in ps:
		var d := flat(p.global_position - global_position).length_squared()
		if d < bd:
			bd = d
			best = p
	if ps.size() == 1 or bd < 9.0:
		_set_tgt(best)
		return best
	if is_instance_valid(_tgt) and _tgt in ps and t < _tgt_t:
		return _tgt
	_tgt_t = t + randf_range(1.5, 2.5)
	var aggro := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e): continue
		var id = e.get_meta("tgt_id", 0)
		if id: aggro[id] = int(aggro.get(id, 0)) + 1
	var pick: Node3D = null
	var ps_best := INF
	var cur := INF
	for p in ps:
		var sc := sqrt(flat(p.global_position - global_position).length_squared()) * (1.0 + 0.35 * int(aggro.get(p.get_instance_id(), 0)))
		if p == _tgt: cur = sc
		if sc < ps_best:
			ps_best = sc
			pick = p
	if cur < INF and ps_best > cur * 0.75: pick = _tgt
	_set_tgt(pick)
	return pick

func _set_tgt(p: Node3D) -> void:
	_tgt = p
	set_meta("tgt_id", p.get_instance_id() if p else 0)

## --- Ebenen: Hoehe der Oberflaeche unter pos (Core: game.ground_height), 0 ohne Plattformen.
static var _game_ref: Node = null
## below=true: nur Flaechen unter pos.y+0.6 (unter Bruecke/2. Etage -> darunter liegender Boden)
## Gruppen-Lookup ueber Inputs._group (pro Frame gecacht); Ergebnis nicht veraendern.
var _hover_base := 0.0
var _hb_t := 0.0

static func grp(n: Node, g: String) -> Array:
	var i := n.get_node_or_null("/root/Inputs")
	if i and i.has_method("_group"): return i._group(g)
	return n.get_tree().get_nodes_in_group(g)

func ground_at(pos, below := false) -> float:
	if not is_instance_valid(_game_ref):
		_game_ref = get_tree().get_first_node_in_group("game")
		if _game_ref == null: return 0.0
	if below and pos is Vector3 and _game_ref.has_method("surface_below"): return _game_ref.surface_below(pos, 0.6)
	if not _game_ref.has_method("ground_height"): return 0.0
	return _game_ref.ground_height(pos)

## Grosse Gegner (Hoehe > Brueckenunterkante 1.4) kollidieren nicht mit Bruecken (sonst Klemmer)
func _ignore_bridges() -> void:
	if not is_instance_valid(_game_ref): _game_ref = get_tree().get_first_node_in_group("game")
	if radius * 2.0 < 1.35 or not is_instance_valid(_game_ref) or not ("platforms" in _game_ref): return
	for pl in _game_ref.platforms:
		if pl.get("bridge", false) and is_instance_valid(pl.node): add_collision_exception_with(pl.node)

## Bodengegner meiden Sprungpolster (Core: Gruppe "jump_pads", meta radius)
func _avoid_pads(v: Vector3) -> Vector3:
	if not is_instance_valid(_game_ref) or not ("jump_pads" in _game_ref) or _game_ref.jump_pads.is_empty(): return v
	for pad in _game_ref.jump_pads:
		if not is_instance_valid(pad): continue
		var d := flat(global_position - pad.global_position)
		var r := float(pad.get_meta("radius", 1.2)) + radius + 0.4
		if d.length() < r and d.length() > 0.01:
			var out := d.normalized()
			if flat(v).dot(out) < 0.0:
				var tang := Vector3(-out.z, 0, out.x)
				if tang.dot(v) < 0.0: tang = -tang
				v = (tang * flat(v).length() + out * speed * 0.6)
	return v

## Bodengegner: steht der Zielspieler oben auf einer Plattform, erst zum Rampenfuss, dann hoch.
## Greift nur, wenn think() grob auf den Spieler zulaeuft (Flucht/Sonderzuege bleiben unberuehrt).
func _route_platform(v: Vector3) -> Vector3:
	if not is_instance_valid(_game_ref) or not ("platforms" in _game_ref): return v
	var fv := flat(v)
	if fv.length() < 0.2: return v
	var p := nearest_player()
	if p == null: return v
	var tp := flat(to_player(p))
	if tp.length() < 0.5 or fv.normalized().dot(tp.normalized()) < 0.3: return v
	if p.global_position.y < global_position.y + 0.7: return v
	var pp := Vector2(p.global_position.x, p.global_position.z)
	var me := Vector2(global_position.x, global_position.z)
	for pl in _game_ref.platforms:
		if not pl.ramp.has_area(): continue   # 2. Etage/Bruecke: keine Rampe -> Eltern-Plattform greift
		if not pl.rect.grow(0.6).has_point(pp): continue
		if pl.rect.has_point(me): return v
		var goal: Vector2
		if pl.ramp.grow(0.3).has_point(me):
			goal = pl.edge - pl.axis * 1.5          # auf der Rampe: hoch auf die Plattform
		else:
			goal = pl.edge + pl.axis * (pl.run + 0.8)  # sonst zum Rampenfuss
		var dir := goal - me
		if dir.length() < 0.3: return v
		dir = dir.normalized() * maxf(fv.length(), speed * 0.9)
		return Vector3(dir.x, 0, dir.y)
	return v

func to_player(p: Node3D) -> Vector3:
	return flat(p.global_position - global_position)

static func hurt_player(p: Node, amount: float, source = null) -> void:
	if not is_instance_valid(p): return
	# Gegner-Schaden ist in "Herzen" (1 = 10 % der Spieler-HP)
	var mh = p.get("max_hp")
	if mh != null and float(mh) >= 20.0:
		amount *= float(mh) / 10.0
	if p.has_method("take_damage"):
		p.take_damage(amount, source)
	elif p.get("hp") != null:
		p.hp -= amount

var _hit_fx_frame := -1
var _xhit_frame := -1
## true nur beim ersten Aufruf pro Physik-Frame (Schrotgarbe: Zusatz-Treffer-Sounds nicht pro Kugel)
func hit_once() -> bool:
	var f := Engine.get_physics_frames()
	if f == _xhit_frame: return false
	_xhit_frame = f
	return true
func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	if dead: return
	hp -= amount
	if source is Vector3:
		knockback += source * knock_mult
	elif source is Node3D and is_instance_valid(source):
		knockback += flat(global_position - source.global_position).normalized() * 6.0 * knock_mult
	flash = 0.12
	# Schrotgarbe trifft mit mehreren Kugeln im selben Frame: Blitz + Sound nur einmal pro Frame
	var fr := Engine.get_physics_frames()
	if fr != _hit_fx_frame:
		_hit_fx_frame = fr
		call_al("Fx", "hit_flash", [self, source])
		sfx("elite_hit" if has_meta("elite") else "hit")
	if hp <= 0: die()
	else: check_rage()

## Mini-Boss-Wutphase: einmalig unter RAGE_AT HP. Tempo x1.3, Cooldowns x0.7 (rage_k()).
## Hooks: Fx.rage(enemy) optional, Sfx "miniboss_rage", Signal raged.
signal raged(enemy)
const RAGE_AT := 0.4
var is_raging := false
func check_rage() -> void:
	if is_raging or dead or not is_in_group("minibosses") or hp > max_hp * RAGE_AT: return
	is_raging = true
	speed *= 1.3
	flash = 0.4
	fx_shake(10.0)
	fx_burst(Color(1, 0.2, 0.1), 24)
	sfx("miniboss_rage")
	call_al("Fx", "rage", [self])
	call_al("Fx", "pop_text", [global_position + Vector3.UP * 3.6, "WUT!", Color(1, 0.25, 0.15)])
	raged.emit(self)
func rage_k() -> float:
	return 0.7 if is_raging else 1.0

## Gold-Elite (ab W12, setzt waves.gd meta "gold_elite"): Extra-Move alle 6-8 s, wenn ein Spieler < 4 m.
## Default GOLD-STAMPFER: 0,6 s Ansage (Goldring r2.8), dann Schockwelle (Schaden + Wegstoss).
## Ueberschreiben: can_elite_move() / elite_move(). Hooks: Fx.elite_tell(enemy, r), Fx.elite_stomp(pos, r)
## Sfx: elite_tell, elite_stomp
const ELITE_R := 2.8
var _em_t := 3.0
var _em_tell := 0.0
func _elite_tick(delta: float) -> bool:
	if dead: return false
	if _em_tell > 0.0:
		_em_tell -= delta
		if fmod(_em_tell, 0.12) < delta: flash = 0.06
		if _em_tell <= 0.0: elite_move()
		return true
	_em_t -= delta
	if _em_t > 0.0 or not can_elite_move(): return false
	var p := nearest_player()
	if p == null or to_player(p).length() > 4.0: return false
	_em_t = randf_range(6.0, 8.0)
	_em_tell = 0.6
	sfx("elite_tell")
	call_al("Fx", "elite_tell", [self, ELITE_R])
	call_al("Fx", "ring", [global_position + Vector3.UP * 0.08, Color(1.0, 0.8, 0.15), ELITE_R])
	return true

func can_elite_move() -> bool:
	return true

func elite_move() -> void:
	sfx("elite_stomp")
	fx_shake(5.0)
	fx_burst(Color(1.0, 0.8, 0.15), 16)
	call_al("Fx", "elite_stomp", [global_position, ELITE_R])
	for p in alive_players():
		if to_player(p).length() < ELITE_R:
			hurt_player(p, maxf(0.4, contact_damage * 0.6), self)

func die() -> void:
	if dead: return
	dead = true
	sfx("elite_die" if has_meta("elite") else "enemy_die")
	fx_burst(color, 14)
	_drop_loot()
	died.emit(self)
	_fling_corpse()
	queue_free()

## Juice: das Modell fliegt in Schussrichtung weg (Bogen, Drehung, schrumpft) statt einfach zu verschwinden.
## Laeuft unabhaengig vom (sofort entfernten) Gegner-Node; Bosse haben eigene Todes-Inszenierungen.
func _fling_corpse() -> void:
	if visual == null or not is_instance_valid(visual) or not visual.is_inside_tree() or is_in_group("bosses"):
		return
	if DisplayServer.get_name() == "headless":
		return
	var host := get_parent()
	if host == null:
		return
	var dir := flat(knockback)
	if dir.length() < 0.5:
		dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	dir = dir.normalized()
	var corpse := Node3D.new()
	corpse.name = "Corpse"
	host.add_child(corpse)
	corpse.global_transform = visual.global_transform
	visual.reparent(corpse, true)
	var p0 := corpse.position
	var dist := clampf(knockback.length() * 0.3, 1.4, 4.0)
	var spin_axis := dir.cross(Vector3.UP).normalized()
	var tw := corpse.create_tween().set_parallel(true)
	tw.tween_property(corpse, "position:x", p0.x + dir.x * dist, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(corpse, "position:z", p0.z + dir.z * dist, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(corpse, "rotation", corpse.rotation + spin_axis * randf_range(2.2, 3.4), 0.45)
	tw.tween_property(corpse, "scale", Vector3.ONE * 0.25, 0.45).set_ease(Tween.EASE_IN)
	var up := corpse.create_tween()   # Bogen: hoch, dann runter
	up.tween_property(corpse, "position:y", p0.y + 1.1, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	up.tween_property(corpse, "position:y", p0.y + 0.1, 0.27).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(corpse.queue_free)

## Kill-Drops (Damiano: mehr Wasser/Chili): normal 5 %, Elite 40 %, Boss 1x Chili + 1x Wasser.
## Kommt zusaetzlich zum Timer-Spawn in game.gd. Kein Drop im Versus, Deckel ueber Gruppe "pickups".
func _drop_loot() -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null or not g.has_method("spawn_pickup") or g.get("versus") == true: return
	var solo := alive_players().size() <= 1
	if get_tree().get_nodes_in_group("pickups").size() >= (5 if solo else 8): return
	var pos := Vector3(global_position.x, 0.0, global_position.z)
	if is_in_group("bosses"):
		g.spawn_pickup.call_deferred("chili", pos + Vector3(1.5, 0, 0))
		g.spawn_pickup.call_deferred("water", pos + Vector3(-1.5, 0, 0))
		return
	var ch := 0.4 if (has_meta("elite") or has_meta("gold_elite")) else 0.05
	if randf() < ch: g.spawn_pickup.call_deferred("chili" if randf() < 0.5 else "water", _tower_drop(g, pos))

## Turm-Drops: 25 % der normalen Kill-Drops landen oben auf dem Turmdeck (lockt hoch). spawn_pickup legt
## pos.y > 0 per surface_below auf die Deckflaeche.
const TOWER_DROP := 0.25
static func _tower_drop(g: Node, pos: Vector3) -> Vector3:
	if randf() >= TOWER_DROP or not ("platforms" in g): return pos
	for pl in g.platforms:
		if not pl.get("tower", false) or not is_instance_valid(pl.get("node")): continue
		var r: Rect2 = pl.rect.grow(-0.7)
		var top: float = pl.top
		return Vector3(randf_range(r.position.x, r.end.x), top, randf_range(r.position.y, r.end.y))
	return pos

func _physics_process(delta: float) -> void:
	if dead: return
	t += delta
	flash = maxf(flash - delta, 0.0)
	_contact_cd = maxf(_contact_cd - delta, 0.0)
	var v := think(delta)
	if has_meta("gold_elite") and _elite_tick(delta): v = Vector3.ZERO
	if world_elite != null: v = world_elite.steer(v, delta)
	if has_meta("straggler") and hover <= 0.0:
		var sp := nearest_player()
		if sp:
			var tp := flat(to_player(sp))
			if tp.length() > 2.5: v = v.lerp(tp.normalized() * maxf(speed, 2.5), 0.7)
	if perch.has_area() and has_meta("straggler"): perch = Rect2()
	if perch_t > 0.0:
		perch_t -= delta
		if perch_t <= 0.0: perch = Rect2()
	if hover <= 0.0 and not perch.has_area(): v = _avoid_pads(_route_platform(v))
	var vy := velocity.y
	velocity = Vector3(v.x, 0, v.z) + knockback
	if hover > 0.0:
		# Flieger halten Abstand zur Oberflaeche (inkl. Vorausblick), schweben ueber Plattformen
		_hb_t -= delta
		if _hb_t <= 0.0:   # Perf: Hoehe nur ~15x/s abfragen
			_hb_t = 0.066
			_hover_base = maxf(ground_at(global_position), ground_at(global_position + flat(v) * 0.6))
		var base := _hover_base
		velocity.y = (base + hover + sin(t * 3.0) * 0.15 - global_position.y) * 6.0
	else:
		velocity.y = 0.0 if is_on_floor() and vy <= 0.0 else vy - gravity * delta
		if global_position.y < -0.01 and not is_on_floor():
			global_position.y = 0.0
			velocity.y = 0.0
	knockback = knockback.move_toward(Vector3.ZERO, 30.0 * delta)
	move_and_slide()
	var a := arena.grow(-radius)
	global_position.x = clampf(global_position.x, a.position.x, a.end.x)
	global_position.z = clampf(global_position.z, a.position.y, a.end.y)
	if perch.has_area():
		var pr := perch.grow(-minf(radius + 0.15, perch.size.x * 0.45))
		global_position.x = clampf(global_position.x, pr.position.x, pr.end.x)
		global_position.z = clampf(global_position.z, pr.position.y, pr.end.y)
	if hover <= 0.0 and global_position.y < 0.0: global_position.y = 0.0
	var f := flat(v)
	if f.length() > 0.1 and visual:
		visual.rotation.y = lerp_angle(visual.rotation.y, face_angle(f), 10.0 * delta)
	var fl := flash > 0
	if fl != _flash_on:
		_flash_on = fl
		for m in _mats:
			m.emission = Color(1, 1, 1) * (2.0 if fl else 0.0)
	if contact_damage > 0 and _contact_cd <= 0:
		for p in alive_players():
			var foot := global_position.y - (hover if hover > 0.0 else 0.0)
			if to_player(p).length() < radius + 0.5 and absf(p.global_position.y - foot) < 1.3 + (hover if hover > 0.0 else radius * 0.5):
				hurt_player(p, contact_damage, self)
				_contact_cd = 0.6
				break
	animate(delta)

## Ueberschreiben: Wunschgeschwindigkeit (XZ) zurueckgeben.
func think(_delta: float) -> Vector3:
	var p := nearest_player()
	return to_player(p).normalized() * speed if p else Vector3.ZERO

## Ueberschreiben fuer Mesh-Animation.
func animate(_delta: float) -> void:
	pass
