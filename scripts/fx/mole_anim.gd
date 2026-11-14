extends Node3D
## Animiert das Maulwurf-Modell selbst: Sterne wenn der Gegner benommen ist (state DAZED = 3).
var _owner_enemy: Node = null

func _process(_d: float) -> void:
	if _owner_enemy == null or not is_instance_valid(_owner_enemy):
		var n := get_parent()
		while n and not ("state" in n and "depth" in n):
			n = n.get_parent()
		_owner_enemy = n
	var dazed := false
	if _owner_enemy:
		dazed = int(_owner_enemy.get("state")) == 3
	Fx.animate_mole(self, dazed)
