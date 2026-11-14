extends SceneTree
## Latenz: Taste in Physik-Frame k gedrückt -> Spieler reagiert in Frame k? (0 = gleicher Frame)
var k := 0
var press_at := -1
var res := []
var pl
func _initialize():
	await process_frame
	var I = root.get_node("Inputs")
	I.reset_players()
	I.join_device(-1)
	for i in 3: I.join_virtual()
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await physics_frame
	for rep in 10:
		pl = null
		for p in get_nodes_in_group("players"):
			if p.get("pid") == 0: pl = p
		if pl == null: break
		pl.dash_cd = 0.0
		await physics_frame
		var e := InputEventKey.new(); e.physical_keycode = KEY_SHIFT; e.keycode = KEY_SHIFT; e.pressed = true
		Input.parse_input_event(e); Input.flush_buffered_events()
		var f0 := Engine.get_physics_frames()
		var lat := -1
		for j in 6:
			await physics_frame   # signal kommt vor _physics_process des nächsten Frames
			if pl.dash_cd > 0.0 and lat < 0:
				lat = Engine.get_physics_frames() - f0 - 1
		e = e.duplicate(); e.pressed = false
		Input.parse_input_event(e); Input.flush_buffered_events()
		res.append(lat)
		for j in 30: await physics_frame
	print("LATENCY_FRAMES ", res)
	var t0 := Time.get_ticks_usec()
	for i in 1000: I._poll(1)
	print("POLL_US ", (Time.get_ticks_usec() - t0) / 1000.0)
	I.reset_players()
	quit()
