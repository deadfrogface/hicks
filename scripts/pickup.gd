extends Node3D
## Chili / water pickup (3D). Owned by Core.
const G := preload("res://scripts/game.gd")
## Regeln (Effekt, Farbe, Modell, Aufheb-Höhe): scripts/core/pickups (pickups.json)
const PickupRules := preload("res://scripts/core/pickups/pickup_rules.gd")
var kind := "chili"
var radius := 0.6
var t := 0.0
var visual: Node3D
## Ebenen: Pickup auf Plattform nur von oben einsammelbar (Spieler-Fuesse +-PickupRules.pick_dy() um Pickup-Hoehe)

func _ready() -> void:
	add_to_group("pickups")
	visual = G.fx(PickupRules.builder(kind), [])
	if visual == null:
		var m := MeshInstance3D.new()
		if kind == "turbo" or kind == "schild":
			if kind == "schild":
				var o := SphereMesh.new()
				o.radius = 0.35
				o.height = 0.7
				if not G.HL: m.mesh = o
			else:
				var o := PrismMesh.new()
				o.size = Vector3(0.5, 0.6, 0.2)
				if not G.HL: m.mesh = o
			m.material_override = G.mat(Color("ffe14a") if kind == "turbo" else Color("7af0ff"), 1.5)
		elif kind == "gurke" or kind == "doener":
			var j := CylinderMesh.new()
			j.top_radius = 0.3
			j.bottom_radius = 0.3
			j.height = 0.6
			if not G.HL: m.mesh = j
			m.material_override = G.mat(Color("6ad13a"), 0.8)
		elif kind == "chili":
			var s := CapsuleMesh.new()
			s.radius = 0.2
			s.height = 0.8
			if not G.HL: m.mesh = s
			m.rotation.z = 0.6
			m.material_override = G.mat(Color("ff3020"), 0.8)
		else:
			var c := CylinderMesh.new()
			c.top_radius = 0.25
			c.bottom_radius = 0.25
			c.height = 0.7
			if not G.HL: m.mesh = c
			m.material_override = G.mat(Color("40a0ff"), 0.8)
		visual = Node3D.new()
		visual.add_child(m)
	add_child(visual)

func _physics_process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec() if G._PERF else 0
	t += dt
	if G.fx3d():
		G.fx("animate_pickup", [visual])
	else:
		visual.position.y = 0.6 + sin(t * 4.0) * 0.15
		visual.rotation.y = t * 2.0
	for p in Inputs._group("players"):
		if not is_instance_valid(p) or not p.alive: continue
		if G.dist_xz(p.global_position, global_position) < radius + p.radius and absf(p.global_position.y - global_position.y) < PickupRules.pick_dy():
			match PickupRules.effect(kind):
				"sour":
					if p.has_method("sour"): p.sour(PickupRules.sour_time())
				"doener":
					if p.has_method("eat_doener"): p.eat_doener()
				"powerup":
					if p.has_method("powerup"): p.powerup(kind)
				_:
					p.add_item(kind)
			if p.has_method("_rum"): p._rum("pickup")
			var g := get_tree().get_first_node_in_group("game")
			if g and g.has_signal("pickup"): g.pickup.emit(p.pid, kind)
			G.fx("burst", [global_position + Vector3.UP * 0.6, PickupRules.burst_color(kind), 8])
			if G._PERF: G.pf("pickup._physics", Time.get_ticks_usec() - _t0)
			queue_free()
			return
	if G._PERF: G.pf("pickup._physics", Time.get_ticks_usec() - _t0)
