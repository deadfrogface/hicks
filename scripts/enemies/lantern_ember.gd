extends Node3D
## Laternen-Geist: Irrlicht. Langsamer Suchfunke (6 m/s, lenkt traege nach), 3,5 s Leben.
## Treffer r0.7: Schaden + 10 Hitze. Hooks: Fx.build_irrlicht()
const EB := preload("res://scripts/enemies/enemy_base.gd")
var target: Node3D
var dir := Vector3.FORWARD
var damage := 0.5
var speed := 6.0
var life := 3.5
var t := 0.0
var _y := -1.0

func _ready() -> void:
	var f := EB.al("Fx")
	var v = f.build_irrlicht() if f and f.has_method("build_irrlicht") else null
	if v is Node3D:
		add_child(v)
	else:
		var mi := MeshInstance3D.new()
		if not FxModels._HL: mi.mesh = EB.sphere(0.22)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.8, 0.3)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.6, 0.2)
		m.emission_energy_multiplier = 2.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		add_child(mi)

func _physics_process(delta: float) -> void:
	if _y < 0.0: _y = maxf(1.0, global_position.y)
	t += delta
	if t > life:
		EB.call_al("Fx", "burst", [global_position, Color(1, 0.7, 0.3), 4])
		queue_free()
		return
	if is_instance_valid(target) and target.get("dead") != true:
		var want := EB.flat(target.global_position - global_position).normalized()
		dir = dir.lerp(want, clampf(delta * 1.6, 0.0, 1.0)).normalized()
	global_position += dir * speed * delta
	_y = move_toward(_y, 1.0, 3.5 * delta)   # vom Turm aus: sanft auf Spielerhoehe sinken
	global_position.y = _y + sin(t * 8.0) * 0.1
	if fmod(t, 0.15) < delta: EB.call_al("Fx", "burst", [global_position, Color(1, 0.75, 0.3, 0.6), 1])
	for p in EB.grp(self, "players"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("dead") == true or p.is_in_group("downed"): continue
		if EB.flat(p.global_position - global_position).length() < 0.7:
			EB.hurt_player(p, damage, self)
			if p.get("heat") != null: p.heat = minf(100.0, p.heat + 10.0)
			EB.call_al("Fx", "burst", [global_position, Color(1, 0.6, 0.2), 10])
			EB.call_al("Sfx", "play", ["lg_ember_hit", global_position])
			queue_free()
			return
