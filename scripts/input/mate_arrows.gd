extends CanvasLayer
## Splitscreen-Komfort: In jeder Spieler-Ansicht zeigt ein pulsierender Pfeil am Rand
## zu umgefallenen Mitspielern (Gruppe "downed") außerhalb der Ansicht, mit Abstand in m.
## Im Bild: kleiner Ring über dem Mitspieler. Wird von Inputs unter den Game-Node gehängt (>= 2 Spieler).
const EDGE := 26.0
var game: Node
var _c: Control

func _ready() -> void:
	layer = 40
	_c = Control.new()
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.draw.connect(_draw_arrows)
	add_child(_c)

func _process(_d: float) -> void:
	_c.queue_redraw()

func _col(pid: int) -> Color:
	if game and game.has_method("color_of"): return game.color_of(pid)
	return Inputs.PLAYER_COLORS[pid % 4]

func _draw_arrows() -> void:
	if not is_instance_valid(game): return
	var sp = game.get("split")
	if sp == null or not (sp.get("views") is Dictionary): return
	var downed := get_tree().get_nodes_in_group("downed")
	if downed.is_empty(): return
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.65 + 0.35 * sin(t * 8.0)
	var font := ThemeDB.fallback_font
	for pid in sp.views.keys():
		var v: Dictionary = sp.views[pid]
		var cam: Camera3D = v.get("camera")
		var c: Control = v.get("container")
		if not is_instance_valid(cam) or not is_instance_valid(c): continue
		var rect := Rect2(c.position, c.size)
		var vps: Vector2 = Vector2(v.viewport.size) if is_instance_valid(v.get("viewport")) else rect.size
		var k := rect.size / vps.max(Vector2.ONE)
		var me = game.players.get(pid) if game.get("players") is Dictionary else null
		for q in downed:
			if not is_instance_valid(q) or not (q is Node3D) or q == me: continue
			var qp: Vector3 = q.global_position + Vector3.UP * 1.2
			var col := _col(int(q.get("pid")) if q.get("pid") != null else 0)
			col.a = pulse
			var behind := cam.is_position_behind(qp)
			var sp2 := rect.position + cam.unproject_position(qp) * k
			var inner := rect.grow(-EDGE)
			if not sp2.is_finite() or inner.size.x < 4.0 or inner.size.y < 4.0: continue
			if not behind and inner.has_point(sp2):
				_c.draw_arc(sp2 + Vector2(0, -28), 14.0 + 4.0 * pulse, 0, TAU, 24, col, 3.0)
				continue
			var center := rect.get_center()
			var dir := (sp2 - center)
			if behind: dir = -dir
			if dir.length() < 0.01: dir = Vector2.UP
			dir = dir.normalized()
			# Schnitt des Strahls mit dem inneren Rechteck
			var half := inner.size * 0.5
			var s := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
			var tip := center + dir * s
			var side := dir.orthogonal()
			var sz := 16.0 + 4.0 * pulse
			if not tip.is_finite() or not dir.is_finite(): continue
			var pts := PackedVector2Array([tip + dir * sz, tip - dir * sz * 0.6 + side * sz * 0.8, tip - dir * sz * 0.6 - side * sz * 0.8])
			_c.draw_colored_polygon(pts, col)
			_c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, pulse), 2.0)
			if me is Node3D and font:
				var dm := Vector2(q.global_position.x - me.global_position.x, q.global_position.z - me.global_position.z).length()
				var txt := "%dm" % roundi(dm)
				var tp := tip - dir * (sz + 14.0) + Vector2(-12, 6)
				_c.draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, pulse))
				_c.draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
