extends Node3D
## Eisdiele: Softeis-Kanone am Rand. Zielt alle 4-6 s auf einen Spieler (0,9 s Ansage:
## Duese glueht, Marker), schiesst Softeis-Kugel -> kurz eingefroren + Eispfuetze. Unzerstoerbar.
## Hooks: Fx.build_softeis_kanone() (Kopf-Node "Spin" dreht, Muendung -Z), optional Fx.animate_softeis_cannon(m, charge) / Sfx "softeis_tell", "softeis_shot"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const BLOB := preload("res://scripts/enemies/softeis_blob.gd")
const TELL := 0.9
var interval := Vector2(4.0, 6.0)
var cd := 3.0
var tell := -1.0
var target: Node3D
var head: Node3D
var model: Node3D
var nozzle_mat: StandardMaterial3D
var spin: Node3D

func _ready() -> void:
	add_to_group("eis_hazards")
	cd = randf_range(2.0, 4.0)
	head = Node3D.new()
	head.position.y = 1.2
	add_child(head)
	var f := EB.al("Fx")
	if f and f.has_method("build_softeis_kanone"): model = f.build_softeis_kanone()
	if model is Node3D:
		add_child(model)
		spin = model.find_child("Spin", true, false) as Node3D
		if spin == null: spin = model
	else:
		_fallback()

func _fallback() -> void:
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.0, 1.2, 1.0)
	if not FxModels._HL: base.mesh = bm
	base.position.y = 0.6
	var m1 := StandardMaterial3D.new(); m1.albedo_color = Color(0.9, 0.9, 0.95)
	base.material_override = m1
	add_child(base)
	var barrel := MeshInstance3D.new()
	var cy := CylinderMesh.new(); cy.top_radius = 0.16; cy.bottom_radius = 0.24; cy.height = 0.9
	if not FxModels._HL: barrel.mesh = cy
	barrel.rotation.x = -PI / 2
	barrel.position = Vector3(0, 0.15, -0.45)
	nozzle_mat = StandardMaterial3D.new(); nozzle_mat.albedo_color = Color(1.0, 0.7, 0.8)
	nozzle_mat.emission_enabled = true; nozzle_mat.emission = Color(0.6, 0.9, 1.0)
	barrel.material_override = nozzle_mat
	head.add_child(barrel)
	var swirl := MeshInstance3D.new()
	if not FxModels._HL: swirl.mesh = EB.sphere(0.35)
	swirl.position.y = 0.45
	var m2 := StandardMaterial3D.new(); m2.albedo_color = Color(1.0, 0.85, 0.9)
	swirl.material_override = m2
	head.add_child(swirl)

func _alive() -> Array:
	var out := []
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p) and p.get("dead") != true and not p.is_in_group("downed"): out.append(p)
	return out

func _physics_process(delta: float) -> void:
	var charge := 0.0
	if tell >= 0.0:
		tell += delta
		charge = clampf(tell / TELL, 0.0, 1.0)
		if is_instance_valid(target):
			var d := EB.flat(target.global_position - global_position)
			if d.length() > 0.1:
				var rot: Node3D = head if spin == null else spin
				var ang: float = atan2(-d.x, -d.z) - (global_rotation.y if spin == null else spin.get_parent().global_rotation.y)
				rot.rotation.y = lerp_angle(rot.rotation.y, ang, 8.0 * delta)
		if model and fmod(tell, 0.15) < delta: EB.call_al("Fx", "burst", [global_position + Vector3.UP * 1.8, Color(0.7, 0.9, 1.0), 2])
		if tell >= TELL: _fire()
	else:
		if get_tree().get_nodes_in_group("enemies").is_empty(): return
		cd -= delta
		if cd <= 0.0:
			var ps := _alive()
			if ps.is_empty(): return
			target = ps.pick_random()
			tell = 0.0
			EB.call_al("Sfx", "play", ["softeis_tell", global_position])
	if nozzle_mat: nozzle_mat.emission_energy_multiplier = charge * 3.0
	if model:
		var f := EB.al("Fx")
		if f and f.has_method("animate_softeis_cannon"): f.animate_softeis_cannon(model, charge)

func _fire() -> void:
	tell = -1.0
	cd = randf_range(interval.x, interval.y)
	if not is_instance_valid(target): return
	var b: Node3D = BLOB.new()
	b.from = global_position + Vector3.UP * 1.6
	var lead := Vector3.ZERO
	if target.get("velocity") is Vector3: lead = EB.flat(target.velocity) * 0.35
	b.to = target.global_position + lead
	get_parent().add_child(b)
	EB.call_al("Sfx", "play", ["softeis_shot", global_position])
