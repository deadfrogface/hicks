extends Node
## Versus-Hazard: Eiszapfen-Regen (nur VERSUS, waves.gd haengt ihn an). Alle 4,5-6,5 s 1-2 Zapfen
## nahe zufaelliger lebender Spieler (0,5-2,5 m daneben), nie in Deckung. Pausiert bei game.over / <2 lebend.
## Hooks wie icicle.gd (Fx.build_eiszapfen, Fx.zapfen_impact / Sfx ez_tell, ez_impact)
const ICICLE := preload("res://scripts/enemies/icicle.gd")
var timer := 6.0

func _process(delta: float) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null or g.get("versus") != true:
		queue_free()
		return
	if g.get("over") == true: return
	var ps: Array = []
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p) and p.get("alive") != false: ps.append(p)
	if ps.size() < 2: return
	timer -= delta
	if timer > 0.0: return
	timer = randf_range(4.5, 6.5)
	var rect: Rect2 = g.get("play_rect") if g.get("play_rect") is Rect2 else Rect2(-16, -10, 32, 20)
	var a := rect.grow(-1.0)
	for i in (2 if randf() < 0.4 else 1):
		var p: Node3D = ps.pick_random()
		for _try in 6:
			var ang := randf() * TAU
			var at := Vector3(p.global_position.x, 0, p.global_position.z) + Vector3(cos(ang), 0, sin(ang)) * randf_range(0.5, 2.5)
			at.x = clampf(at.x, a.position.x, a.end.x); at.z = clampf(at.z, a.position.y, a.end.y)
			if g.has_method("cover_hit") and g.cover_hit(at, 0.6): continue
			var z: Node3D = ICICLE.new()
			z.damage = 1.0
			z.tell = 1.1
			z.patch_life = 2.5
			z.position = at
			g.add_child(z)
			break
