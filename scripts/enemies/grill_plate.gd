extends Node3D
## Nachtmarkt (ab W11): heisse Grillplatte. Wer drauf steht: +22 Hitze/s, "HEISS!".
## Gruppe hazards (Bots meiden sie). Hooks: Fx.build_grill(size) / Sfx loop "grill_sizzle", "grill_burn"
const EB := preload("res://scripts/enemies/enemy_base.gd")
var size := Vector2(2.6, 1.6)
var heat_rate := 22.0
var _pop := {}
var _t := 0.0
var glow: StandardMaterial3D

func _ready() -> void:
	add_to_group("hazards")
	add_to_group("market_hazards")
	set_meta("hazard_r", maxf(size.x, size.y) * 0.6)
	var f := EB.al("Fx")
	if f and f.has_method("build_grill"):
		add_child(f.build_grill(size))
	else:
		var box := BoxMesh.new(); box.size = Vector3(size.x, 0.12, size.y)
		var mi := MeshInstance3D.new()
		if not FxModels._HL: mi.mesh = box
		mi.position.y = 0.06
		glow = StandardMaterial3D.new()
		glow.albedo_color = Color(0.25, 0.2, 0.2)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.35, 0.1)
		mi.material_override = glow
		add_child(mi)
		for i in 5:
			var bar := BoxMesh.new(); bar.size = Vector3(size.x * 0.95, 0.03, 0.06)
			var b := MeshInstance3D.new()
			if not FxModels._HL: b.mesh = bar
			b.position = Vector3(0, 0.14, -size.y * 0.4 + i * size.y * 0.2)
			var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.1, 0.1, 0.1)
			b.material_override = bm
			add_child(b)
	EB.call_al("Sfx", "loop_start", ["grill_sizzle", self, 9999.0])

func _exit_tree() -> void:
	EB.call_al("Sfx", "loop_stop", [self])

func _physics_process(delta: float) -> void:
	_t += delta
	if glow: glow.emission_energy_multiplier = 1.2 + sin(_t * 3.0) * 0.4
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or p.get("dead") == true: continue
		var l := to_local(p.global_position)
		if absf(l.x) < size.x * 0.5 + 0.2 and absf(l.z) < size.y * 0.5 + 0.2:
			if p.get("heat") != null:
				p.heat = minf(100.0, p.heat + heat_rate * delta)
			var k := p.get_instance_id()
			if _t - float(_pop.get(k, -9.0)) > 1.2:
				_pop[k] = _t
				EB.call_al("Fx", "pop_text", [p.global_position + Vector3.UP * 2.0, "HEISS!", Color(1, 0.4, 0.1)])
				EB.call_al("Sfx", "play", ["grill_burn", p.global_position])
