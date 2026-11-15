extends Node
## QA-Hook: HICKS_PLAYERS=N lässt N Testspieler beitreten, HICKS_SHOT=pfad speichert nach HICKS_SHOT_FRAME Frames einen Screenshot,
## HICKS_QA=1 druckt einmal pro Sekunde Status (Spieler, Views, Gegner, Welle).

var frame := 0
var t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sd := OS.get_environment("HICKS_SEED")
	if sd != "":
		seed(int(sd))
	var n := int(OS.get_environment("HICKS_PLAYERS"))
	if n <= 0:
		return
	await get_tree().process_frame
	var g := get_tree().get_first_node_in_group("game")
	if g and g.has_method("_on_player_joined"):
		for pid in n:
			g._on_player_joined(pid)

func _process(delta: float) -> void:
	frame += 1
	t += delta
	if OS.get_environment("HICKS_QA") == "1" and frame % 60 == 0:
		var g := get_tree().get_first_node_in_group("game")
		var views: int = g.split.views.size() if g and g.get("split") else -1
		var hud := get_parent().get_node_or_null("HUD")
		var pup := 0
		var eup := 0
		var eupg := 0
		for pl in get_tree().get_nodes_in_group("players"):
			if pl is Node3D and (pl as Node3D).global_position.y > 0.8: pup += 1
		for en in get_tree().get_nodes_in_group("enemies"):
			if en is Node3D and (en as Node3D).global_position.y > 0.8:
				eup += 1
				if not ("fly" in String(en.name).to_lower() or en.get("flying") == true or en.is_in_group("flyers") or en.is_in_group("ghosts")): eupg += 1
		print("QA f=%d fps=%d nodes=%d players=%d views=%d enemies=%d wave=%s over=%s pup=%d eup=%d eupg=%d" % [frame, Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), get_tree().get_nodes_in_group("players").size(), views, get_tree().get_nodes_in_group("enemies").size(), str(hud.get("wave") if hud else "?"), str(get_parent().get_node("GameOver").visible), pup, eup, eupg])
	if OS.get_environment("HICKS_QA") == "2" and frame % 600 == 0:
		for e in get_tree().get_nodes_in_group("enemies"):
			print("QA enemy ", e.name, " ", e.get_script().resource_path.get_file() if e.get_script() else "", " pos=", e.get("global_position"), " hp=", e.get("hp"))
		for p in get_tree().get_nodes_in_group("players"):
			print("QA player pos=", p.global_position, " hp=", p.get("hp"), " heat=", p.get("heat"))
	if OS.get_environment("HICKS_VICTORY") == "1" and frame == 100:
		var vi := get_parent().get_node_or_null("Victory")
		if vi and vi.has_method("_show"): vi._show()
	if OS.get_environment("HICKS_GAMEOVER") == "1" and frame == 100:
		var go := get_parent().get_node_or_null("GameOver")
		if go and go.has_method("_show"): go._show()
	if OS.get_environment("HICKS_STATUS") == "1" and frame == 140:
		for p in get_tree().get_nodes_in_group("players"):
			if p.has_method("sour"): p.sour(5.0)
			if p.has_method("frost") and int(p.get("pid")) % 2 == 1: p.frost(3.0)
		var hud := get_parent().find_child("HUD", true, false)
		if hud and hud.has_method("_chain_show"):
			hud._chain_show(get_tree().get_nodes_in_group("players").size(), 7)
			hud._on_arena("nachtmarkt")
	if OS.get_environment("HICKS_POWERUP") == "1" and frame == 140:
		for p in get_tree().get_nodes_in_group("players"):
			if p.has_method("powerup"):
				p.powerup("turbo" if int(p.get("pid")) % 2 == 0 else "schild")
				if int(p.get("pid")) == 0: p.powerup("schild")
	if OS.get_environment("HICKS_PERK") == "1" and frame == 140:
		var g := get_tree().get_first_node_in_group("game")
		if g and g.has_method("offer_perks"): g.offer_perks()
	if OS.get_environment("HICKS_GO") == "1" and frame == 120:
		var i := 0
		for p in get_tree().get_nodes_in_group("players"):
			if p.has_method("add_perk"):
				for k in i + 1: p.add_perk(["hicks", "chili", "revive"][k % 3])
			i += 1
		var go := get_parent().get_node_or_null("GameOver")
		if go and go.has_method("_show"): go._show()
	if OS.get_environment("HICKS_PAUSE") == "1" and frame == 100:
		get_parent().get_node("Pause")._toggle(true)
	var shot := OS.get_environment("HICKS_SHOT")
	if shot != "" and frame == int(OS.get_environment("HICKS_SHOT_FRAME") if OS.get_environment("HICKS_SHOT_FRAME") != "" else "180"):
		get_viewport().get_texture().get_image().save_png(shot)
		print("QA shot ", shot)
