extends Skeleton3D
## Haengt am Skelett eines geskinnten Humanoiden (FxModels.skin_humanoid). Die Animationen bewegen weiterhin die
## (jetzt mesh-losen) Pivot-Knoten Rig/Hips/LegL/... – hier werden deren Lagen nach allen Animationen des Frames
## (process_priority hoch) auf die Knochen kopiert. So bleibt aller Animationscode unveraendert.
var _nodes: Array = []   # untyped: Pivots koennen frei werden

func _ready() -> void:
	process_priority = 1000
	var root := get_parent()
	_nodes.clear()
	var paths: PackedStringArray = root.get_meta("skin_bones", PackedStringArray())
	for p in paths:
		_nodes.append(root if p == "" else root.get_node_or_null(NodePath(p)))
	_sync()

func _process(_d: float) -> void:
	_sync()

func _sync() -> void:
	var root := get_parent() as Node3D
	if root == null or not root.is_inside_tree():
		return
	var inv := root.global_transform.affine_inverse()
	for i in _nodes.size():
		var n = _nodes[i]
		if n != null and is_instance_valid(n):
			set_bone_pose(i, inv * (n as Node3D).global_transform)
