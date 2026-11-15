extends Node3D
## Nachtmarkt (ab W11): Marktstand wackelt 1,1 s (Warnstreifen am Boden), kippt dann um.
## Treffer im Streifen (4 x 1,8 m) = 1.2 Schaden. Truemmer bleiben 2,5 s, dann weg.
## Hooks: Fx.build_stall() / Sfx "stall_creak", "stall_crash"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const WARN := 1.1
const LEN := 4.0
const WID := 1.8
var damage := 1.2
var t := 0.0
var fallen := false
var pivot: Node3D
var strip: MeshInstance3D
var strip_mat: StandardMaterial3D

func _ready() -> void:
	add_to_group("hazards")
	add_to_group("market_hazards")
	set_meta("hazard_r", 2.4)
	pivot = Node3D.new()
	add_child(pivot)
	var f := EB.al("Fx")
	if f and f.has_method("build_stall"):
		pivot.add_child(f.build_stall())
	else:
		_fallback()
	strip = MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(WID, 0.02, LEN)
	if not FxModels._HL: strip.mesh = bm
	strip.position = Vector3(0, 0.03, -LEN * 0.5)
	strip_mat = StandardMaterial3D.new()
	strip_mat.albedo_color = Color(1, 0.2, 0.1, 0.35)
	strip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material_override = strip_mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)
	EB.call_al("Sfx", "play", ["stall_creak", global_position])

func _fallback() -> void:
	var cols := [Color(0.9, 0.2, 0.2), Color(1, 0.85, 0.3)]
	for x in [-0.8, 0.8]:
		var pole := CylinderMesh.new(); pole.top_radius = 0.06; pole.bottom_radius = 0.06; pole.height = 2.6
		var p := MeshInstance3D.new()
		if not FxModels._HL: p.mesh = pole
		p.position = Vector3(x, 1.3, 0)
		var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.4, 0.25, 0.15)
		p.material_override = pm
		pivot.add_child(p)
	for i in 4:
		var roof := BoxMesh.new(); roof.size = Vector3(0.45, 0.08, 1.4)
		var r := MeshInstance3D.new()
		if not FxModels._HL: r.mesh = roof
		r.position = Vector3(-0.68 + i * 0.45, 2.65, 0)
		var rm := StandardMaterial3D.new(); rm.albedo_color = cols[i % 2]
		r.material_override = rm
		pivot.add_child(r)
	var counter := BoxMesh.new(); counter.size = Vector3(1.8, 0.9, 0.7)
	var c := MeshInstance3D.new()
	if not FxModels._HL: c.mesh = counter
	c.position = Vector3(0, 0.45, 0)
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color(0.55, 0.35, 0.2)
	c.material_override = cm
	pivot.add_child(c)

func _physics_process(delta: float) -> void:
	t += delta
	if not fallen:
		var w := t / WARN
		pivot.rotation.x = sin(t * (14.0 + 20.0 * w)) * 0.06 * w
		strip_mat.albedo_color.a = 0.25 + 0.3 * absf(sin(t * 12.0))
		if t >= WARN: _fall()
		return
	pivot.rotation.x = move_toward(pivot.rotation.x, -PI / 2, delta * 9.0)
	if t > WARN + 2.5:
		scale = scale.move_toward(Vector3.ZERO, delta * 3.0)
		if scale.x <= 0.01: queue_free()

func _fall() -> void:
	fallen = true
	strip.visible = false
	remove_from_group("hazards")
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or p.get("dead") == true: continue
		var l := to_local(p.global_position)
		if absf(l.x) < WID * 0.5 + 0.3 and l.z < 0.5 and l.z > -LEN - 0.3:
			EB.hurt_player(p, damage, self)
	EB.call_al("Sfx", "play", ["stall_crash", global_position])
	EB.call_al("Fx", "shake", [8.0])
	EB.call_al("Fx", "burst", [global_position - global_transform.basis.z * 2.0 + Vector3.UP * 0.3, Color(0.8, 0.6, 0.3), 18])
