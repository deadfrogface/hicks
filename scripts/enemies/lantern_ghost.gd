extends "res://scripts/enemies/enemy_base.gd"
## Laternen-Geist (Nachtmarkt-Standard): schwebende Papierlaterne, haelt 5-7 m Abstand.
## Zielt ein Spieler beim Hicksen auf ihn (< 14 m, Kegel ~28 Grad): BLINK! weg (0,3 s unverwundbar,
## 3,5-5 m seitlich versetzt), Cooldown 2,8 s -> Doppel-Hicks / Kette trifft.
## Alle 3,5-4,5 s IRRLICHT: 0,5 s Ansage, dann langsamer Suchfunke (lantern_ember).
## Hooks: Fx.build_laternen_geist(), Fx.animate_laternen_geist(model, 0 idle|1 tell|2 blink, glow 0..1),
##        Fx.build_irrlicht(), Fx.blink(from, to, color)
## Sfx: lg_spawn, lg_blink, lg_tell, lg_shot, lg_hit, lg_die
const EMBER := preload("res://scripts/enemies/lantern_ember.gd")
const COL := Color(1.0, 0.7, 0.25)
enum S { DRIFT, TELL, BLINK }
var state := S.DRIFT
var timer := 0.0
var shot_t := 2.5
var blink_cd := 0.0
var _hooked := {}
var _hook_t := 0.0
var _r0 := 0.6
var body: Node3D

func _init() -> void:
	max_hp = 3.5
	speed = 3.0
	radius = 0.6
	hover = 1.2
	color = COL
	contact_damage = 0.7
	score = 14

func _ready() -> void:
	super()
	collision_mask = 0
	_r0 = radius
	sfx("lg_spawn")

func build_visual() -> void:
	body = Node3D.new()
	visual.add_child(body)
	if use_model("build_laternen_geist"):
		model.reparent(body)
		return
	part(sphere(0.5), Vector3(0, 0.6, 0), COL, Vector3(1, 1.25, 1), body)
	var cap := CylinderMesh.new(); cap.top_radius = 0.25; cap.bottom_radius = 0.3; cap.height = 0.12
	part(cap, Vector3(0, 1.25, 0), Color(0.2, 0.1, 0.1), Vector3.ONE, body)
	part(cap, Vector3(0, -0.02, 0), Color(0.2, 0.1, 0.1), Vector3.ONE, body)
	for x in [-0.16, 0.16]:
		part(sphere(0.07), Vector3(x, 0.7, -0.46), Color.BLACK, Vector3.ONE, body)

func take_damage(amount: float, source = null) -> void:
	if typeof(source) == TYPE_OBJECT and not is_instance_valid(source): source = null
	if state == S.BLINK: return
	super.take_damage(amount, source)
	if not dead: sfx("lg_hit")

## Spieler-Hicks abonnieren (Hotjoin-fest, gebundene Methode).
func _hook_players() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		if p.has_signal("hiccup") and not p.is_connected("hiccup", _on_hiccup):
			p.connect("hiccup", _on_hiccup)

func _on_hiccup(p) -> void:
	if dead or state == S.BLINK or blink_cd > 0.0 or not (p is Node3D) or not is_instance_valid(p): return
	var to := flat(global_position - p.global_position)
	if to.length() > 14.0: return
	var aim = p.get("aim")
	if aim is Vector3 and flat(aim).length() > 0.1 and flat(aim).normalized().dot(to.normalized()) < 0.88: return
	_blink(to)

func _blink(away: Vector3) -> void:
	state = S.BLINK
	timer = 0.3
	blink_cd = 2.8
	radius = -9.0   # Kugeln treffen nicht
	var from := global_position
	var side := Vector3(-away.z, 0, away.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
	var np := global_position + side * randf_range(3.5, 5.0)
	var a := arena.grow(-1.0)
	np.x = clampf(np.x, a.position.x, a.end.x)
	np.z = clampf(np.z, a.position.y, a.end.y)
	global_position = np
	visual.visible = false
	sfx("lg_blink")
	call_al("Fx", "blink", [from, np, COL])
	call_al("Fx", "burst", [from + Vector3.UP, COL, 8])

func think(delta: float) -> Vector3:
	timer -= delta
	shot_t -= delta
	blink_cd = maxf(0.0, blink_cd - delta)
	_hook_t -= delta
	if _hook_t <= 0.0:
		_hook_t = 1.0
		_hook_players()
	var p := nearest_player()
	match state:
		S.BLINK:
			if timer <= 0.0:
				state = S.DRIFT
				radius = _r0
				visual.visible = true
				fx_burst(COL, 8)
			return Vector3.ZERO
		S.TELL:
			if fmod(timer, 0.12) < delta: flash = 0.06
			if timer <= 0.0:
				state = S.DRIFT
				_shoot(p)
			return Vector3.ZERO
	if p == null: return Vector3.ZERO
	var to := to_player(p)
	if shot_t <= 0.0 and to.length() < 13.0:
		state = S.TELL
		timer = 0.5
		shot_t = randf_range(3.5, 4.5)
		sfx("lg_tell")
		return Vector3.ZERO
	var side := Vector3(-to.z, 0, to.x).normalized() * sin(t * 1.3 + get_instance_id()) * 0.7
	if to.length() > 7.0: return (to.normalized() + side * 0.4).normalized() * speed
	if to.length() < 4.5: return (-to.normalized() + side).normalized() * speed * 0.7
	return side * speed

func _shoot(p: Node3D) -> void:
	if p == null: return
	sfx("lg_shot")
	var e: Node3D = EMBER.new()
	e.position = global_position + Vector3.UP * 0.6
	e.target = p
	e.dir = to_player(p).normalized()
	e.damage = 0.5
	get_parent().add_child(e)

func sfx(n: String) -> void:
	super.sfx("lg_die" if n == "enemy_die" or n == "elite_die" else n)

func animate(_delta: float) -> void:
	var glow := 1.0 if state == S.TELL else 0.4 + 0.2 * sin(t * 6.0)
	if not model and body: body.rotation.z = sin(t * 2.0) * 0.12
	fx_anim("animate_laternen_geist", [1 if state == S.TELL else (2 if state == S.BLINK else 0), glow])
