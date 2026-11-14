extends SceneTree
## QA-Fuzz: 4 Pads random disconnect/reconnect/reclaim während Spiel, Pause, Rebind, GO.
## godot --headless -s res://scripts/input/qa_fuzz.gd  (FUZZ_SEED=n)
var rng := RandomNumberGenerator.new()
func _find(n: Node, f: String) -> Node:
	if n.get_script() and String(n.get_script().resource_path).ends_with(f): return n
	for c in n.get_children():
		var r := _find(c, f)
		if r: return r
	return null
func _initialize():
	rng.seed = int(OS.get_environment("FUZZ_SEED")) if OS.get_environment("FUZZ_SEED") != "" else 1
	await process_frame
	var I = root.get_node("Inputs")
	I.reset_players()
	for i in 4: I.join_virtual()
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var next_dev := 104
	var ops := {}
	var go_done := false
	for f in 2400:
		await process_frame
		if f % 4 != 0: continue
		var r := rng.randi_range(0, 11)
		var pid := rng.randi_range(0, 3)
		var dev: int = I.slots[pid] if I.slots[pid] != null else 100 + pid
		var op := ""
		match r:
			0, 1: I._on_joy_changed(dev, false); op = "lost"
			2: I._on_joy_changed(dev, true); op = "back"
			3:  # reconnect mit neuer ID -> Reclaim
				if not I.connected[pid]:
					I._guid_override[next_dev] = "g%d" % pid
					I.join_device(next_dev); next_dev += 1; op = "reclaim"
			4:
				var p := _find(root, "ui/pause.gd")
				if p and p.has_method("_toggle"):
					var on := not paused
					paused = on; p._toggle(on); op = "pause%s" % on
			5: I.start_capture(pid, ["chili","water","dash"][rng.randi_range(0,2)]); op = "cap"
			6:
				if I.is_capturing():
					var e := InputEventJoypadButton.new(); e.device = dev; e.button_index = rng.randi_range(1, 15); e.pressed = true
					I._capture_input(e); op = "capin"
			7: I.cancel_capture(); op = "capx"
			8:
				if f > 1200 and not go_done:
					var g = get_first_node_in_group("game")
					if g: g.over = true; g.game_over.emit(); go_done = true; op = "GO"
			9: if I.is_joined(pid) and rng.randf() < 0.3: I.leave(pid); op = "leave"
			10: if not I.is_joined(pid): I.join_device(100 + pid); op = "join"
			11: I.rumble_event(pid, "hit"); op = "rumble"
		ops[op] = ops.get(op, 0) + 1
	print("FUZZ_DONE ", ops, " paused=", paused, " lostp=", I._lost_paused)
	I.reset_bindings()
	quit()
