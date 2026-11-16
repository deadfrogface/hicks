extends Node3D
## Kantinen-Tablett, das im Boss-Beben von der Decke faellt. Schatten am Boden warnt vorher.
const EB := preload("res://scripts/enemies/enemy_base.gd")
var fall_time := 1.1
var t := 0.0
var landed := false
var damage := 0.7
var tray: Node3D
var shadow: MeshInstance3D
var _start_h := 14.0

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", 1.5)
	shadow = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 0.02
	if not FxModels._HL: shadow.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	shadow.position.y = 0.03
	add_child(shadow)
	var f := EB.al("Fx")
	if f and f.has_method("lay_on_surface"):
		f.lay_on_surface(shadow, global_position, 0.03)   # Landeschatten auf Rampe geneigt
	if f and f.has_method("build_tray"):
		tray = f.build_tray()
	else:
		tray = Node3D.new()
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 0.08, 1.0)
		if not FxModels._HL: base.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color(0.9, 0.5, 0.2), Color(0.3, 0.6, 0.9), Color(0.85, 0.85, 0.8)].pick_random()
		base.material_override = m
		tray.add_child(base)
		var food := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.25
		fm.height = 0.3
		if not FxModels._HL: food.mesh = fm
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(0.7, 0.15, 0.1)
		food.material_override = fmat
		food.position = Vector3(0.2, 0.12, 0)
		tray.add_child(food)
	tray.position.y = _start_h
	tray.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	add_child(tray)

func _physics_process(delta: float) -> void:
	t += delta
	if not landed:
		var k := clampf(t / fall_time, 0.0, 1.0)
		tray.position.y = _start_h * (1.0 - k * k)
		tray.rotate_x(delta * 6.0)
		shadow.scale = Vector3.ONE * (0.4 + 0.6 * k)
		if k >= 1.0:
			landed = true
			t = 0.0
			tray.position.y = 0.05
			tray.rotation = Vector3(0, randf() * TAU, 0)
			shadow.visible = false
			EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, Color(0.9, 0.85, 0.7), 10])
			EB.call_al("Sfx", "play", ["hit", global_position])
			for p in EB.grp(self, "players"):
				if p is Node3D and not p.is_in_group("downed"):
					var d: Vector3 = p.global_position - global_position
					var dy := absf(d.y)
					d.y = 0
					if d.length() < 1.2 and dy < 1.3:   # nur auf derselben Ebene
						EB.hurt_player(p, damage, self)
	elif t > 2.0:
		tray.scale = Vector3.ONE * maxf(0.0, 1.0 - (t - 2.0) * 2.0)
		if t > 2.5: queue_free()
