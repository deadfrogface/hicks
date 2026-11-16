extends Control
## Story-Intro (vor dem ersten Lauf): Vier Freunde essen Scharf-Döner im Imbiss, Kemal findet unterm
## Stehtisch eine Schrotflinte, ein Zombie platzt rein – Kemal erschrickt so sehr, dass er HICKST und abdrückt.
## Eigene 3D-Welt in einer SubViewport. X/Enter überspringt. Danach -> main.tscn.

const MAIN_SCENE := "res://scenes/main.tscn"
const END_T := 25.6
const FINDER := 0
const NAMES := ["Kemal", "Lena", "Jay", "Olli"]
## [start, ende, sprecher (-1 = Erzähler, -2 = Zombie), text]
const LINES := [
	[0.3, 3.8, -1, "Freitagabend. Vier Freunde. Ein Imbiss. SCHARF DÖNER."],
	[4.0, 6.0, 3, "Chef! Noch einen – mit EXTRA Chili!"],
	[6.2, 8.0, 1, "Alter, ist der scharf... gleich krieg ich Schluckauf."],
	[8.2, 10.6, 0, "Moment... was liegt denn da unterm Tisch?"],
	[10.8, 12.4, 0, "Ist das... 'ne SCHROTFLINTE?!"],
	[12.6, 13.4, 2, "Leg die weg, Kemal! Du hast doch—"],
	[13.5, 15.0, -2, "GRAAAAAHHH!"],
	[15.2, 16.5, 0, "HICKS!"],
	[16.8, 18.4, 1, "...hast du den gerade WEGGEHICKST?!"],
	[18.6, 20.4, 0, "Ich... *hicks* ...kann's nicht kontrollieren!"],
	[20.6, 22.2, 2, "Leute. Da draußen sind noch MEHR von denen!"],
	[22.4, 24.8, 3, "Dann gilt ab jetzt: Jeder Hicks ein Schuss. Chili rein – LOS!"],
]
const SHOT_T := 15.4
const SHOT2_T := 19.0
const ZOMBIE_IN := 13.2

var _skip_w := 330.0
var t := 0.0
var _leaving := false
var _stage: Node3D
var _cam: Camera3D
var _cam_pos := Vector3(0, 3.2, 9.5)
var _cam_look := Vector3(0, 1.2, 0)
var _friends: Array[Node3D] = []
var _zombie: Node3D
var _zombie2: Node3D
var _lights: Array[OmniLight3D] = []
var _door: Node3D
var _spit: Node3D
var _gun_given := false
var _shot_done := false
var _shot2_done := false
var _squash := [0.0, 0.0, 0.0, 0.0]
var _flash := 0.0
var _fade := 1.0
var _sounds := {}

static func skip_wanted() -> bool:
	return DisplayServer.get_name() == "headless" or OS.get_environment("HICKS_NO_INTRO") == "1" or ((OS.get_environment("HICKS_BOT") != "" or OS.get_environment("HICKS_QA") != "") and OS.get_environment("HICKS_SHOT_T") == "") or Engine.has_meta("hicks_intro_seen")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Engine.set_meta("hicks_intro_seen", true)
	if DisplayServer.get_name() == "headless":
		_go.call_deferred()
		return
	var c := SubViewportContainer.new()
	c.stretch = true
	c.show_behind_parent = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	_stage = Node3D.new()
	vp.add_child(_stage)
	c.add_child(vp)
	add_child(c)
	_build()

# ---------------- Bühne ----------------

func _build() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.015, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.5, 0.45)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.position = _cam_pos
	_stage.add_child(_cam)
	_cam.look_at(_cam_look, Vector3.UP)
	# Raum: Fliesenboden, Wände, Theke, Dönerspieß, Menütafel, Tür
	var room := Node3D.new()
	_stage.add_child(room)
	var tile_a := FxModels.toon(Color(0.78, 0.74, 0.66))
	var tile_b := FxModels.toon(Color(0.55, 0.5, 0.46))
	for ix in 8:
		for iz in 6:
			FxModels.box(room, "Tile", Vector3(1.5, 0.05, 1.5), Vector3(-5.25 + ix * 1.5, -0.025, -3.75 + iz * 1.5), tile_a if (ix + iz) % 2 == 0 else tile_b)
	var wall := FxModels.toon(Color(0.86, 0.55, 0.3))
	FxModels.box(room, "WallBack", Vector3(12, 4.5, 0.2), Vector3(0, 2.25, -4.6), wall)
	FxModels.box(room, "WallLeft", Vector3(0.2, 4.5, 9.2), Vector3(-6.1, 2.25, 0), wall)
	FxModels.box(room, "WallRightA", Vector3(0.2, 4.5, 3.6), Vector3(6.1, 2.25, -2.8), wall)
	FxModels.box(room, "WallRightB", Vector3(0.2, 4.5, 2.6), Vector3(6.1, 2.25, 3.3), wall)
	FxModels.box(room, "WallRightTop", Vector3(0.2, 1.7, 3.0), Vector3(6.1, 3.65, 0.5), wall)
	FxModels.box(room, "Tiles", Vector3(12, 1.2, 0.22), Vector3(0, 0.6, -4.55), FxModels.toon(Color(0.95, 0.95, 0.92)))
	# Theke + Glasvitrine
	FxModels.box(room, "Counter", Vector3(4.5, 1.1, 1.0), Vector3(-2.8, 0.55, -3.3), FxModels.toon(Color(0.7, 0.72, 0.76)))
	FxModels.box(room, "CounterTop", Vector3(4.6, 0.08, 1.1), Vector3(-2.8, 1.14, -3.3), FxModels.toon(Color(0.35, 0.33, 0.35)))
	var glass := FxModels.mat(Color(0.7, 0.9, 1.0, 0.25), 0.1)
	FxModels.box(room, "Glass", Vector3(3.0, 0.45, 0.6), Vector3(-2.4, 1.4, -3.1), glass)
	for k in 5:
		FxModels.sphere(room, "Veg", 0.12, Vector3(-3.6 + k * 0.6, 1.27, -3.1), FxModels.toon([Color(0.3, 0.8, 0.25), Color(0.95, 0.2, 0.15), Color(0.85, 0.55, 0.85), Color(1, 0.9, 0.4), Color(0.9, 0.2, 0.1)][k]), Vector3(1.5, 0.5, 1.2))
	# Dönerspieß dreht sich
	_spit = Node3D.new()
	_spit.position = Vector3(-4.8, 1.2, -3.9)
	room.add_child(_spit)
	FxModels.cyl(_spit, "Meat", 0.32, 0.42, 1.3, Vector3(0, 0.65, 0), FxModels.toon(Color(0.6, 0.3, 0.13)))
	FxModels.cyl(_spit, "Rod", 0.03, 0.03, 1.8, Vector3(0, 0.75, 0), FxModels.mat(Color(0.8, 0.8, 0.85), 0.2))
	FxModels.box(room, "Grill", Vector3(0.9, 1.6, 0.15), Vector3(-4.8, 1.9, -4.45), FxModels.mat(Color(1.0, 0.35, 0.1), 0.6, 2.0))
	# Menütafel
	var board := Label3D.new()
	board.text = "DÖNER  5,50\nSCHARF DÖNER  6,00\nEXTRA CHILI  GRATIS*\n*auf eigene Gefahr"
	board.font_size = 64
	board.pixel_size = 0.006
	board.outline_size = 12
	board.modulate = Color(1, 0.92, 0.5)
	board.position = Vector3(1.8, 3.1, -4.45)
	room.add_child(board)
	FxModels.box(room, "Board", Vector3(3.4, 1.5, 0.05), Vector3(1.8, 3.1, -4.5), FxModels.toon(Color(0.12, 0.1, 0.1)))
	var neon := Label3D.new()
	neon.text = "SCHARF-IMBISS"
	neon.font_size = 96
	neon.pixel_size = 0.008
	neon.modulate = Color(1, 0.3, 0.2)
	neon.position = Vector3(-2.8, 3.6, -4.4)
	room.add_child(neon)
	# Tür (rechts), fliegt beim Zombie-Auftritt auf
	_door = Node3D.new()
	_door.position = Vector3(6.05, 0, -0.95)
	room.add_child(_door)
	FxModels.box(_door, "Door", Vector3(0.1, 2.75, 2.9), Vector3(0, 1.4, 1.45), FxModels.toon(Color(0.4, 0.25, 0.15)))
	FxModels.box(_door, "Window", Vector3(0.12, 0.8, 1.2), Vector3(0, 1.9, 1.45), FxModels.mat(Color(0.5, 0.7, 0.9, 0.5), 0.1))
	# Stehtisch mit vier Dönern
	var table := Node3D.new()
	room.add_child(table)
	FxModels.cyl(table, "Leg", 0.08, 0.08, 1.05, Vector3(0, 0.52, 0), FxModels.mat(Color(0.6, 0.6, 0.65), 0.3))
	FxModels.cyl(table, "Foot", 0.45, 0.45, 0.04, Vector3(0, 0.02, 0), FxModels.mat(Color(0.4, 0.4, 0.45), 0.3))
	FxModels.box(table, "Top", Vector3(3.6, 0.07, 1.0), Vector3(0, 1.07, 0), FxModels.toon(Color(0.9, 0.88, 0.82)))
	for i in 4:
		var d := FxModels.doener()
		d.scale = Vector3.ONE * 0.55
		d.position = Vector3(-1.35 + i * 0.9, 0.82, 0.25)
		table.add_child(d)
		var sauce := FxModels.cyl(table, "ChiliBottle", 0.05, 0.05, 0.22, Vector3(-0.9 + i * 0.6, 1.21, -0.3), FxModels.toon(Color(0.9, 0.1, 0.05)))
		sauce.visible = i % 2 == 0
	FxModels.outline(room)
	# Licht: zwei Deckenlampen (flackern später) + warmes Grilllicht
	for x: float in [-2.5, 2.5]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, 3.8, 0.5)
		l.omni_range = 9.0
		l.light_energy = 1.4
		l.light_color = Color(1.0, 0.9, 0.75)
		l.shadow_enabled = x < 0.0
		_stage.add_child(l)
		_lights.append(l)
	var grill := OmniLight3D.new()
	grill.position = Vector3(-4.6, 1.8, -3.6)
	grill.light_color = Color(1.0, 0.45, 0.15)
	grill.omni_range = 4.0
	grill.light_energy = 1.2
	_stage.add_child(grill)
	var fx := get_node_or_null("/root/Fx")
	if fx and fx.has_method("build_intro_dressing"):
		_stage.add_child(fx.build_intro_dressing())
	# Die vier Freunde hinter dem Tisch, Blick zur Kamera (+Z)
	for i in 4:
		var o: Dictionary = (FxModels.FRIENDS[i] as Dictionary).duplicate()
		o["shirt"] = Fx.player_color(i) if Fx.has_method("player_color") else Color.WHITE
		var f := FxModels.outline(FxModels.humanoid(o), 0.025)
		f.position = Vector3(-1.35 + i * 0.9, 0, -0.75)
		f.rotation.y = PI
		_stage.add_child(f)
		_friends.append(f)
	_zombie = FxModels.outline(FxModels.zombie(0), 0.025)
	_zombie.position = Vector3(8.5, 0, 0.6)
	_zombie.rotation.y = PI / 2   # schaut nach -X (in den Laden)
	_stage.add_child(_zombie)
	_zombie2 = FxModels.outline(FxModels.zombie(2), 0.025)
	_zombie2.position = Vector3(9.5, 0, -0.2)
	_zombie2.rotation.y = PI / 2
	_zombie2.visible = false
	_stage.add_child(_zombie2)

func _give_gun() -> void:
	var f := _friends[FINDER]
	var torso := f.get_node("Rig/Hips/Torso") as Node3D
	var gun := FxModels.outline(FxModels.shotgun(), 0.02, Color(0.06, 0.03, 0.08), true)
	gun.position = Vector3(0.1, 0.36, -0.28)
	torso.add_child(gun)
	var ar := torso.get_node("ArmR") as Node3D
	ar.rotation = Vector3(1.05, 0.25, 0)
	(ar.get_node("Elbow") as Node3D).rotation.x = 0.55
	var al := torso.get_node("ArmL") as Node3D
	al.rotation = Vector3(1.3, -0.55, 0)
	(al.get_node("Elbow") as Node3D).rotation.x = 0.2
	f.set_meta("arms_fixed", true)

# ---------------- Ablauf ----------------

func _process(delta: float) -> void:
	if _stage == null:
		return
	t += delta
	if not _leaving and (t >= END_T or (t > 0.5 and (UiUtil.any_pressed("confirm") or UiUtil.any_pressed("back") or UiUtil.any_pressed("pause")))):
		_leave()
	_fade = move_toward(_fade, 1.0 if _leaving else 0.0, delta * (1.8 if _leaving else 1.2))
	_flash = maxf(0.0, _flash - delta * 3.0)
	_spit.rotation.y += delta * 0.8
	_animate_friends(delta)
	_animate_zombies(delta)
	_animate_lights()
	_camera(delta)
	_cues()
	queue_redraw()
	_qa_shot()

## QA: HICKS_SHOT=pfad.png + HICKS_SHOT_T=s (Intro-Zeit) speichert einen Screenshot und beendet (ohne _T: bei 3 s, läuft weiter).
var _q_done := false
func _qa_shot() -> void:
	var shot := OS.get_environment("HICKS_SHOT")
	if shot == "" or _q_done: return
	var st := OS.get_environment("HICKS_SHOT_T")
	if t >= (float(st) if st != "" else 3.0):
		_q_done = true
		get_viewport().get_texture().get_image().save_png(shot)
		print("QA shot ", shot, " t=", snappedf(t, 0.01))
		if st != "": get_tree().quit()   # nur Intro-Shot, nicht bis main weiterlaufen

func _cues() -> void:
	_cue("intro_hic1", 6.9, "hicks")
	_cue("pickup", 10.2, "ui_select")
	_cue("door", ZOMBIE_IN, "explode")
	_cue("roar", ZOMBIE_IN + 0.3, "boss")
	if t >= 12.9 and not _sounds.has("music_off"):
		_sounds["music_off"] = true
		if Sfx.has_method("music"): Sfx.music(false)
	if t >= 10.0 and not _gun_given:
		_gun_given = true
		_give_gun()
	if t >= SHOT_T and not _shot_done:
		_shot_done = true
		_shoot(true)
	if t >= SHOT2_T and not _shot2_done:
		_shot2_done = true
		_shoot(false)
	if t >= 20.4 and not _zombie2.visible:
		_zombie2.visible = true
		_cue_now("boss")

func _cue(key: String, at: float, snd: String) -> void:
	if t >= at and not _sounds.has(key):
		_sounds[key] = true
		_cue_now(snd)

func _cue_now(snd: String) -> void:
	if Sfx.has_method("play"):
		Sfx.play(snd)

func _shoot(hit: bool) -> void:
	_squash[FINDER] = 1.0
	_flash = 1.0 if hit else 0.5
	_cue_now("hicks")
	_cue_now("shot")
	var f := _friends[FINDER]
	var muzzle := f.find_child("Muzzle", true, false) as Node3D
	var mp := muzzle.global_position if muzzle else f.global_position + Vector3(0, 1.2, 0.8)
	_stage.add_child(FxBurst3D.make(mp - Vector3(0, 0.5, 0), Color(1.0, 0.75, 0.3), 24, 0.8, false))
	_stage.add_child(FxBurst3D.flash_light(mp, Color(1, 0.7, 0.3), 8.0))
	_stage.add_child(FxBurst3D.pop_text(f.global_position + Vector3(0, 0.8, 0), "HICKS!", Color(1, 0.85, 0.3)))
	if hit:
		_zombie.set_meta("hit_t", t)
		_stage.add_child(FxBurst3D.make(_zombie.global_position + Vector3(0, 0.6, 0), Color(0.5, 0.8, 0.3), 30, 1.0, false))
		_cue_now("enemy_die")
	else:
		_friends[FINDER].set_meta("ceiling", true)
		_stage.add_child(FxBurst3D.make(Vector3(f.global_position.x, 3.6, 0.5), Color(0.9, 0.9, 0.85), 20, 0.7, true))

func _animate_friends(delta: float) -> void:
	for i in _friends.size():
		var f := _friends[i]
		_squash[i] = move_toward(_squash[i], 0.0, delta * 3.0)
		# kleine Hickser beim Essen (scharf!)
		if i == 1 and absf(t - 6.9) < 0.02: _squash[i] = 0.8
		var heat := 30.0 + 25.0 * clampf((t - 4.0) / 8.0, 0.0, 1.0)
		FxModels.animate_friend(f, Fx.player_color(i), heat, _squash[i], true, t)
		var torso := f.get_node("Rig/Hips/Torso") as Node3D
		var hips := f.get_node("Rig/Hips") as Node3D
		var head := torso.get_node("Neck/Head") as Node3D
		# Essen: rechte Hand zum Mund, bis die Zombies kommen
		if not (i == FINDER and t >= 8.2) and t < ZOMBIE_IN:
			var ar := torso.get_node("ArmR") as Node3D
			var bite := maxf(0.0, sin(t * 1.6 + i * 1.7))
			ar.rotation.x = 0.6 + bite * 1.6
			(ar.get_node("Elbow") as Node3D).rotation.x = 0.4 + bite * 1.4
		# Finder bückt sich unter den Tisch
		if i == FINDER:
			var crouch := clampf((t - 8.4) / 0.6, 0.0, 1.0) * (1.0 - clampf((t - 9.9) / 0.5, 0.0, 1.0))
			hips.position.y -= crouch * 0.45
			torso.rotation.x -= crouch * 0.9
		# Schreck: alle drehen sich zur Tür
		if t >= ZOMBIE_IN:
			var turn := clampf((t - ZOMBIE_IN - 0.2) / 0.4, 0.0, 1.0)
			f.rotation.y = lerp_angle(PI, -PI * 0.5 - (0.3 if i == FINDER else 0.0), turn * (1.0 if t < 20.0 else 0.6))
			if head and t < 15.2:
				head.rotation.x -= 0.25 * turn
		if t >= SHOT2_T - 0.05 and t < SHOT2_T + 0.4 and i == FINDER:
			torso.rotation.x += 0.6

func _animate_zombies(_delta: float) -> void:
	var z := _zombie
	if t >= ZOMBIE_IN and not z.has_meta("hit_t"):
		var k := clampf((t - ZOMBIE_IN) / 2.0, 0.0, 1.0)
		z.position.x = lerpf(8.5, 3.4, k)
		_door.rotation.y = lerpf(_door.rotation.y, -1.9, 0.25)
		FxModels.animate_zombie(z, 0.4 if t - ZOMBIE_IN < 1.6 else 0.0, t)
	elif z.has_meta("hit_t"):
		var ht: float = t - float(z.get_meta("hit_t"))
		var k := clampf(ht / 0.7, 0.0, 1.0)
		z.position.x = 3.4 + (1.0 - pow(1.0 - k, 3.0)) * 3.2
		z.position.y = sin(k * PI) * 0.6
		z.rotation.z = -k * PI * 0.48
		FxModels.animate_zombie(z, 0.0, t)
	if _zombie2.visible:
		var k2 := clampf((t - 20.4) / 3.0, 0.0, 1.0)
		_zombie2.position.x = lerpf(9.5, 6.6, k2)
		FxModels.animate_spitter(_zombie2, 0.3, t)

func _animate_lights() -> void:
	for i in _lights.size():
		var l := _lights[i]
		var e := 1.4
		if t >= ZOMBIE_IN and t < 15.2:
			e = 1.4 if randf() > 0.35 else 0.15
		elif t >= 20.4:
			e = 1.1 + sin(t * 17.0 + i) * 0.15
		l.light_energy = e

## Kamera-Einstellungen pro Abschnitt, weich überblendet
func _camera(delta: float) -> void:
	var fx := _friends[FINDER].global_position.x
	var pos: Vector3
	var look: Vector3
	if t < 4.0:
		var k := t / 4.0
		pos = Vector3(0, 3.2, 9.5).lerp(Vector3(0.5, 2.3, 5.4), k)
		look = Vector3(0, 1.3, -0.5)
	elif t < 8.2:
		pos = Vector3(0.8 + sin(t * 0.3), 2.0, 4.3)
		look = Vector3(0, 1.35, -0.6)
	elif t < 13.2:
		pos = Vector3(fx + 0.4, 1.35, 2.2)
		look = Vector3(fx, 1.0 if t < 10.0 else 1.35, -0.7)
	elif t < 15.2:
		pos = Vector3(0.2, 1.7, 3.6)
		look = Vector3(4.8, 1.3, 0.4)
	elif t < 16.8:
		pos = Vector3(fx - 1.1, 1.45, 1.6)
		look = Vector3(fx + 0.5, 1.35, -0.6)
	elif t < 20.4:
		pos = Vector3(-0.5, 2.1, 4.6)
		look = Vector3(0.5, 1.3, -0.4)
	else:
		pos = Vector3(-2.0, 2.4, 5.2)
		look = Vector3(3.5, 1.3, 0.0)
	var snap := clampf(delta * (8.0 if absf(t - ZOMBIE_IN) < 0.3 or absf(t - 15.2) < 0.2 else 3.0), 0.0, 1.0)
	_cam_pos = _cam_pos.lerp(pos, snap)
	_cam_look = _cam_look.lerp(look, snap)
	var shake := Vector3.ZERO
	if _flash > 0.0:
		shake = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.08 * _flash
	_cam.position = _cam_pos + shake
	_cam.look_at(_cam_look, Vector3.UP)

func _leave() -> void:
	_leaving = true
	get_tree().create_timer(0.6).timeout.connect(_go)

func _go() -> void:
	if not is_inside_tree():
		return
	if Sfx.has_method("music"): Sfx.music(false)
	if ResourceLoader.exists(MAIN_SCENE):
		get_tree().change_scene_to_file(MAIN_SCENE)

# ---------------- Untertitel ----------------

func _draw() -> void:
	var sz := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 0.95, 0.85, _flash * 0.7))
	# Kino-Balken
	var bar := sz.y * 0.09
	draw_rect(Rect2(0, 0, sz.x, bar), Color.BLACK)
	draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color.BLACK)
	for ln in LINES:
		if t < float(ln[0]) or t > float(ln[1]):
			continue
		var who: int = ln[2]
		var txt: String = ln[3]
		var a := clampf(minf(t - float(ln[0]), float(ln[1]) - t) * 6.0, 0.0, 1.0)
		var fs := 34 if who != -2 else 56
		var name: String = "" if who == -1 else ("ZOMBIE" if who == -2 else NAMES[who])
		var col := Color(0.85, 1.0, 0.5) if who == -2 else (Fx.player_color(who) if who >= 0 else Color(1, 1, 1))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := sz.y - bar - 40.0
		draw_rect(Rect2(sz.x / 2 - tw / 2 - 24, y - fs - 14, tw + 48, fs + 34), Color(0, 0, 0, 0.6 * a))
		if name != "":
			draw_string(font, Vector2(sz.x / 2 - tw / 2 - 12, y - fs - 22), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(col, a))
		draw_string_outline(font, Vector2(sz.x / 2 - tw / 2, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, a))
		draw_string(font, Vector2(sz.x / 2 - tw / 2, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a) if who == -1 else Color(col.lerp(Color.WHITE, 0.5), a))
	if t > END_T - 3.0:
		var k := clampf((t - (END_T - 3.0)) / 0.5, 0.0, 1.0)
		var title := "HICKS!"
		var tfs := UiUtil.snap_fs(140 + sin(t * 9.0) * 6)
		var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		draw_string_outline(font, Vector2(sz.x / 2 - w / 2, sz.y * 0.42), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, 18, Color(0.1, 0.02, 0.05, k))
		draw_string(font, Vector2(sz.x / 2 - w / 2, sz.y * 0.42), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(1, 0.45, 0.2, k))
	# Skip-Hinweis mit Glyphen des zuletzt benutzten Geraets (X/O/Options bzw. Enter/Backspace/Esc)
	var inp := get_node_or_null("/root/Inputs")
	var kb: bool = inp == null or not inp.has_method("pad_family") or str(inp.pad_family(-1)) == "kb"
	var parts := [["confirm", ""], ["pause", "ÜBERSPRINGEN"]] if kb else [["confirm", ""], ["back", ""], ["pause", "ÜBERSPRINGEN"]]
	# rechtsbuendig mit gemessener Breite vom letzten Frame (Tastatur-Kappen sind breiter)
	_skip_w = UiUtil.draw_prompts(self, Vector2(sz.x - 24.0 - _skip_w * 0.5, bar - 20), parts, 24.0, 0.6)
	if _fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, _fade))
