class_name HiResView
extends Control
## 3D-Ansicht in nativer Fensteraufloesung (statt der 1280x720-Basisgroesse, die sonst hochskaliert wird
## und das Bild verpixelt), mit MSAA und Render-Skalierung aus Gfx.
## Nutzung: var hv := HiResView.new(); hv.viewport.add_child(camera); parent.add_child(hv)
## views = Anzahl gleichzeitiger Ansichten (Splitscreen) -> MSAA-Stufe.

var viewport := SubViewport.new()
var views := 1
var _tex := TextureRect.new()
var _last := Vector2i.ZERO
static var _sharpen: Shader

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	if _sharpen == null: _sharpen = load("res://shaders/upscale_sharpen.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = _sharpen
	_tex.material = sm
	add_child(_tex)

func _ready() -> void:
	add_to_group("hires_views")
	_tex.texture = viewport.get_texture()
	resized.connect(refresh)
	get_viewport().size_changed.connect(refresh)
	refresh()

## Physische Pixelgroesse der Flaeche * Render-Skalierung; MSAA nach Gfx-Stufe.
func refresh() -> void:
	if not is_inside_tree():
		return
	# Canvas-Skalierung * Fenster-Streckung (stretch canvas_items: 1280x720-Basis -> echte Fensterpixel)
	var px := get_global_transform_with_canvas().get_scale().abs() * get_viewport().get_final_transform().get_scale().abs()
	var want := Vector2i((size * px * Gfx.render_scale()).round())
	want = want.max(Vector2i(16, 16))
	if want != _last:
		_last = want
		viewport.size = want
	viewport.msaa_3d = Gfx.msaa(views)
	# Nachschaerfen nur bei hochskaliertem Bild (Render-Skalierung < 1)
	var up := 1.0 - clampf(Gfx.render_scale(), 0.0, 1.0)
	(_tex.material as ShaderMaterial).set_shader_parameter("amount", clampf(up * 2.0, 0.0, 0.7))
