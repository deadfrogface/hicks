extends Node3D
## Animiert das Maulwurf-Modell selbst: Sterne wenn der Gegner benommen ist (state DAZED = 3),
## Erdkrater + Brocken beim Eingraben (depth steigt ueber 0.5) und Auftauchen (faellt darunter).
var _owner_enemy: Node = null
var _prev_depth := -1.0

func _process(_d: float) -> void:
	if _owner_enemy == null or not is_instance_valid(_owner_enemy):
		var n := get_parent()
		while n and not ("state" in n and "depth" in n):
			n = n.get_parent()
		_owner_enemy = n
	var dazed := false
	if _owner_enemy:
		dazed = int(_owner_enemy.get("state")) == 3
		var dp: float = float(_owner_enemy.get("depth"))
		if _prev_depth >= 0.0 and _owner_enemy is Node3D:
			var pos := (_owner_enemy as Node3D).global_position
			if _prev_depth < 0.5 and dp >= 0.5:
				Fx.mole_crater(pos, false)
			elif _prev_depth > 0.5 and dp <= 0.5:
				Fx.mole_crater(pos, true)
		_prev_depth = dp
	Fx.animate_mole(self, dazed)
