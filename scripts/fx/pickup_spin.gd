extends Node3D
## Laesst Pickup-Modelle von selbst drehen/huepfen.
func _process(_d: float) -> void:
	Fx.animate_pickup(self)
