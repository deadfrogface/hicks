class_name ScreenFx
extends CanvasLayer
## Vollbild-Overlay. In game.gd: add_child(ScreenFx.new())
## Liest die hoechste Hitze aus der Gruppe "players" selbst aus.

var _rect: ColorRect
var _mat: ShaderMaterial

func _ready() -> void:
	layer = 90
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/screen_fx.gdshader")
	_rect.material = _mat
	add_child(_rect)

func _process(_delta: float) -> void:
	var h := 0.0
	for p in get_tree().get_nodes_in_group("players"):
		var v = p.get("heat")
		if v != null:
			var hv := float(v)
			if hv > 1.0:
				hv /= 100.0
			h = maxf(h, hv)
	_mat.set_shader_parameter("heat", clampf((h - 0.5) * 2.0, 0.0, 1.0))
	_mat.set_shader_parameter("aberration", clampf(Fx._trauma, 0.0, 1.0))
