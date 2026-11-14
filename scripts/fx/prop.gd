extends Node3D
## Zerstoerbares Arena-Prop (Chili-Kiste / Wasserfass). Rein visuell, keine Kollision:
## wackelt bei Spieler-Kontakt, nimmt Treffer von Bullets (Kinder des game-Knotens mit `pierce`)
## und Explosionen (Fx.explosion ruft blast()). Bricht nach HP 0, kommt nach RESPAWN s zurueck.
const HP := 3
const RESPAWN := 40.0
const R := 0.9
var kind := "crate"   # "crate" | "barrel"
var _hp := HP
var _dead_t := 0.0
var _wob := 0.0
var _frame := 0
var _seen: Array[int] = []
var _model: Node3D

func _ready() -> void:
	add_to_group("fx_props")
	_model = get_child(0) as Node3D
	_frame = randi() % 3

func _physics_process(dt: float) -> void:
	if _dead_t > 0.0:
		_dead_t -= dt
		if _dead_t <= 0.0:
			_respawn()
		return
	_frame += 1
	if _wob > 0.0:
		_wob = maxf(0.0, _wob - dt * 2.5)
		var w := sin(_wob * 40.0) * _wob * 0.25
		_model.rotation = Vector3(w, 0, w * 0.6)
	if _frame % 3 != 0:
		return
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and _d2((p as Node3D).global_position) < R * R:
			_wob = maxf(_wob, 0.5)
	var g := get_tree().get_first_node_in_group("game")
	if g == null:
		return
	for b in g.get_children():
		if not (b is Node3D) or not ("pierce" in b):
			continue
		var id: int = b.get_instance_id()
		if _seen.has(id):
			continue
		var rr: float = R + float(b.get("radius")) if b.get("radius") != null else R
		if _d2((b as Node3D).global_position) < rr * rr:
			_seen.append(id)
			if _seen.size() > 32:
				_seen.remove_at(0)
			hit(3 if bool(b.get("mega")) else 1)

func _d2(p: Vector3) -> float:
	var dx := p.x - global_position.x
	var dz := p.z - global_position.z
	return dx * dx + dz * dz

func hit(n: int = 1) -> void:
	if _dead_t > 0.0:
		return
	_hp -= n
	_wob = 1.0
	if _hp > 0:
		Sfx.play("prop_hit", self)
	Fx.hit_flash(_model)
	if _hp <= 0:
		_break()

func blast(pos: Vector3, rad: float) -> void:
	if _d2(pos) < (rad + R) * (rad + R):
		hit(HP)

func _break() -> void:
	_dead_t = RESPAWN
	_model.visible = false
	Sfx.play("prop_break", self)
	var at := global_position + Vector3.UP * 0.6
	Fx.burst(at, Color(0.6, 0.4, 0.2), 14)
	if kind == "barrel":
		Fx.burst(at, Color(0.4, 0.7, 1.0), 18)
		Fx.ring(global_position + Vector3.UP * 0.1, Color(0.5, 0.8, 1.0, 0.8), 2.5)
		Fx.prop_puddle(global_position, Color(0.35, 0.6, 0.95, 0.7))
		Fx.pop_text(at + Vector3.UP, "PLATSCH!", Color(0.5, 0.8, 1.0))
	else:
		Fx.burst(at, Color(1.0, 0.2, 0.1), 16)
		Fx.prop_puddle(global_position, Color(0.85, 0.15, 0.05, 0.55))
		Fx.pop_text(at + Vector3.UP, "KRACH!", Color(1.0, 0.5, 0.2))
	Fx.shake(0.2)

func _respawn() -> void:
	_hp = HP
	_seen.clear()
	_model.visible = true
	_model.scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
