class_name SplitScreen
extends Control
## 3D-Splitscreen: eine SubViewport pro Spieler, alle teilen die World3D der Spielwelt.
## Nutzung (Core): var ss := SplitScreen.new(); ss.world_root = $World3D_Root; add_child(ss)
## Kameras folgen den Nodes in Gruppe "players" (pid-Property, Node3D).
## 1 Spieler = Vollbild, 2 = links/rechts, 3-4 = 2x2.

@export var cam_offset := Vector3(0, 14, 9)   # schräg von oben
@export var cam_fov := 55.0
@export var follow_speed := 6.0
var world_root: Node3D
var _overlay: Control
var views := {}  # pid -> {container, viewport, camera}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_dividers)
	add_child(_overlay)
	var inp := UiUtil.autoload("Inputs")
	if inp and inp.has_signal("recenter"):
		inp.recenter.connect(_recenter)

func _recenter(pid: int) -> void:
	if not views.has(pid):
		return
	for p in get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("downed"):
		if p is Node3D and int(UiUtil.prop(p, ["pid"], 0)) == pid:
			var cam: Camera3D = views[pid].camera
			cam.global_position = (p as Node3D).global_position + cam_offset
			cam.look_at(cam.global_position - cam_offset, Vector3.UP)
			UiUtil.sfx("ui_move")
			return

func _process(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("downed")
	var seen := {}
	for p in players:
		if not (p is Node3D):
			continue
		var pid := int(UiUtil.prop(p, ["pid"], 0))
		seen[pid] = true
		if not views.has(pid):
			_add_view(pid)
		var cam: Camera3D = views[pid].camera
		var target: Vector3 = (p as Node3D).global_position + cam_offset
		cam.global_position = cam.global_position.lerp(target, clamp(delta * follow_speed, 0.0, 1.0))
		cam.look_at(cam.global_position - cam_offset, Vector3.UP)
	for pid in views.keys():
		if not seen.has(pid):
			views[pid].container.queue_free()
			views.erase(pid)
			_layout()

func _add_view(pid: int) -> void:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.handle_input_locally = false
	vp.audio_listener_enable_3d = (views.is_empty())
	if world_root:
		vp.world_3d = world_root.get_world_3d()
	var cam := Camera3D.new()
	cam.fov = cam_fov
	cam.current = true
	vp.add_child(cam)
	c.add_child(vp)
	add_child(c)
	move_child(c, 0)
	views[pid] = {"container": c, "viewport": vp, "camera": cam}
	_layout()

func _layout() -> void:
	var sz := get_viewport_rect().size
	var pids := views.keys()
	pids.sort()
	var n := pids.size()
	for i in n:
		var r := Rect2(Vector2.ZERO, sz)
		if n == 2:
			r = Rect2(Vector2(sz.x / 2 * i, 0), Vector2(sz.x / 2, sz.y))
		elif n >= 3:
			r = Rect2(Vector2(sz.x / 2 * (i % 2), sz.y / 2 * (i / 2)), sz / 2)
		var c: SubViewportContainer = views[pids[i]].container
		c.position = r.position
		c.size = r.size
	if _overlay:
		move_child(_overlay, -1)
		_overlay.queue_redraw()

## Bildschirmbereich eines Spielers (fürs HUD).
func rect_for(pid: int) -> Rect2:
	if views.has(pid):
		var c: Control = views[pid].container
		return Rect2(c.position, c.size)
	return get_viewport_rect()

func _draw_dividers() -> void:
	var sz := get_viewport_rect().size
	var n := views.size()
	if n >= 2:
		_overlay.draw_line(Vector2(sz.x / 2, 0), Vector2(sz.x / 2, sz.y), Color.BLACK, 6)
	if n >= 3:
		_overlay.draw_line(Vector2(0, sz.y / 2), Vector2(sz.x, sz.y / 2), Color.BLACK, 6)
