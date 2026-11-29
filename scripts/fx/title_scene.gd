extends Node3D
## 3D-Titelszene: 4 Hicks-Figuren tanzen im Takt der Titelmusik (~132 BPM, synchron zur Musik-Position),
## Buehne mit Farb-Spots, Hicks-Hopser + Blasen. Bauen per Fx.build_title_scene(); eigene Kamera.
## Einbau (Build): SubViewport (own_world_3d, transparent_bg=false) -> add_child(Fx.build_title_scene()),
## SubViewportContainer hinter das 2D-Titel-_draw legen (dann den Hintergrund-draw_rect weglassen).
const BEAT := 10000.0 / 22050.0   # Viertel der Titelmusik in s
var _figs: Array[Node3D] = []
var _hop: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _next_hop: Array[float] = [0.8, 1.6, 2.3, 3.1]
var _spots: Array[OmniLight3D] = []
var _t := 0.0
var _last_beat := -1
var _beat_n := 0
var _bar_kick := 0.0
var _sx: Node
var _cam: Camera3D
var _bg_mat: ShaderMaterial
## Attract-Parade: alle ~7 s laeuft ein Gegner hinter der Buehne durch und wird weggehickst.
const PARADE := [["build_pretzel", "animate_pretzel"], ["build_popcorn_tuete", "animate_popcorn_tuete"], ["build_rutsch_kugel", "animate_rutsch_kugel"], ["build_laternen_geist", "animate_laternen_geist"], ["build_zausel", "animate_zausel"]]
var _pz = null   # untypisiert: kann freigegeben sein (is_instance_valid)
var _pz_anim := ""
var _pz_t := 0.0
var _pz_next := 2.5
var _pz_i := 0
var _pz_hit := false

func _ready() -> void:
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.2, 8.5), Vector3(0, 0.9, 0))
	cam.current = true
	_cam = cam
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1a0f24")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.5, 0.6)
	e.glow_enabled = true
	e.glow_intensity = 0.6
	env.environment = e
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.8, 0.4, 0)
	key.light_energy = 0.8
	key.shadow_enabled = true
	add_child(key)
	# Buehne: runde Platte + Rand + Kantinen-Kacheln im Hintergrund
	var stage := FxModels.toon(Color(0.8, 0.4, 0.18))
	FxModels.cyl(self, "Stage", 4.6, 4.8, 0.3, Vector3(0, -0.15, 0), stage)
	FxModels.cyl(self, "StageRim", 4.95, 4.95, 0.3, Vector3(0, -0.22, 0), FxModels.toon(Color(0.25, 0.12, 0.3)))
	# Rueckwand: Shader-Sonnenstrahlen + Kacheln (Arena-Palette Kueche), statt Einzel-Kacheln
	var back := MeshInstance3D.new()
	back.name = "Backdrop"
	var qm := QuadMesh.new()
	qm.size = Vector2(26.0, 10.8)
	if not FxModels._HL:
		back.mesh = qm
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = load("res://shaders/title_bg.gdshader")
	_bg_mat.set_shader_parameter("aspect", qm.size.x / qm.size.y)
	back.material_override = _bg_mat
	back.position = Vector3(0, 3.6, -4.3)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)
	FxModels.box(self, "Ledge", Vector3(18, 1.0, 1.1), Vector3(0, 0.5, -3.0), FxModels.toon(Color(0.35, 0.16, 0.42)))
	FxModels.box(self, "LedgeTrim", Vector3(18, 0.12, 0.12), Vector3(0, 1.0, -2.45), FxModels.toon(Color(1.0, 0.8, 0.2)))
	for i in 4:
		var f: Node3D = Fx.build_player(i)
		# links/rechts neben dem Logo (Mitte ist vom Schriftzug verdeckt), leicht zur Mitte gedreht
		f.position = Vector3([-4.3, -2.75, 2.75, 4.3][i], 0.0, [0.1, 0.5, 0.5, 0.1][i])
		f.rotation.y = PI + [0.35, 0.15, -0.15, -0.35][i]
		add_child(f)
		_figs.append(f)
	var cols := [Color(1, 0.3, 0.3), Color(0.3, 0.6, 1), Color(0.4, 1, 0.4), Color(1, 0.85, 0.2)]
	for i in 3:
		var sp := OmniLight3D.new()
		sp.light_energy = 0.8
		sp.omni_range = 6.0
		sp.light_color = cols[i]
		sp.position = Vector3(-4.0 + i * 4.0, 2.5, 2.0)
		add_child(sp)
		_spots.append(sp)
	_sx = get_node_or_null("/root/Sfx")
	if _sx and _sx.has_signal("bar"):
		_sx.connect("bar", _on_bar)
	if _sx and _sx.has_signal("beat"):
		_sx.connect("beat", _on_beat)

## Sfx-Bar-Hook: jeder 4. Takt = Gruppen-Hicks (alle hopsen gleichzeitig), sonst Licht-Flash
func _on_bar(n: int) -> void:
	_bar_kick = 1.0
	if n % 4 == 3:
		for i in _figs.size():
			_hop[i] = 1.0
			_next_hop[i] = randf_range(2.0, 4.0)
			Fx._hicks_bubbles(_figs[i].global_position + Vector3.UP * 1.3, Fx.player_color(i))

## Beat-Zaehler + Phase: bevorzugt Sfx-Beatclock (folgt Tempo/Loop), sonst Musikposition / eigene Uhr
func _beat_pos() -> float:
	if _sx and _sx.has_method("get_bpm") and float(_sx.call("get_bpm")) > 0.0:
		return float(_beat_n) + float(_sx.call("get_beat_phase"))
	return _beat_time() / BEAT

func _beat_time() -> float:
	var sx := get_node_or_null("/root/Sfx")
	if sx and sx.get("_music_player") is AudioStreamPlayer:
		var mp := sx.get("_music_player") as AudioStreamPlayer
		if mp.playing:
			return mp.get_playback_position() + AudioServer.get_time_since_last_mix()
	return _t

func _process(d: float) -> void:
	_t += d
	var bt := _beat_pos()
	_bar_kick = maxf(0.0, _bar_kick - d * 2.5)
	var ph := fmod(bt, 1.0)
	var b := int(bt)
	var kick := pow(1.0 - ph, 3.0)
	var cols := [Color(1, 0.3, 0.3), Color(0.3, 0.6, 1), Color(0.4, 1, 0.4), Color(1, 0.85, 0.2)]
	for i in _figs.size():
		var f := _figs[i]
		_next_hop[i] -= d
		if _next_hop[i] <= 0.0:
			_next_hop[i] = randf_range(1.5, 4.0)
			_hop[i] = 1.0
			Fx._hicks_bubbles(f.global_position + Vector3.UP * 1.3, Fx.player_color(i))
		_hop[i] = maxf(0.0, _hop[i] - d * 3.0)
		var side := 1.0 if (b + i) % 2 == 0 else -1.0
		var hop_y := sin(_hop[i] * PI) * 0.8
		f.position.y = absf(sin(ph * PI)) * 0.25 + hop_y
		f.rotation.y = PI + side * 0.35 * (1.0 - ph)
		f.rotation.z = side * 0.12 * sin(ph * PI)
		Fx.animate_player(f, i, 30.0 + 40.0 * kick, kick * 0.6 + _hop[i] * 0.4, true)
	if b != _last_beat:
		_last_beat = b
		for k in _spots.size():
			_spots[k].light_color = cols[(b + k) % cols.size()]
	_parade(d)
	# Kamera-Drift + Beat-Zoom, Rueckwand pulst mit
	if is_instance_valid(_cam):
		var cp := Vector3(sin(_t * 0.21) * 0.7, 3.2 + sin(_t * 0.33) * 0.18, 8.5 + sin(_t * 0.17) * 0.3)
		_cam.look_at_from_position(cp, Vector3(sin(_t * 0.21) * 0.25, 0.95, 0))
		_cam.fov = 40.0 - kick * 0.6 - _bar_kick * 0.8
	if _bg_mat != null:
		_bg_mat.set_shader_parameter("kick", maxf(kick * 0.6, _bar_kick))
	for k in _spots.size():
		var sp := _spots[k]
		sp.light_energy = 0.4 + kick * 1.4 + _bar_kick * 1.2
		sp.position.x = -4.0 + k * 4.0 + sin(_t * 0.9 + k * 2.1) * 1.5

func _parade(d: float) -> void:
	if not is_instance_valid(_pz):
		_pz = null
		_pz_next -= d
		if _pz_next > 0.0: return
		var e: Array = PARADE[_pz_i % PARADE.size()]
		_pz_i += 1
		if not Fx.has_method(e[0]): return
		var m = Fx.call(e[0])
		if not (m is Node3D): return
		_pz = m
		_pz_anim = e[1]
		_pz_t = 0.0
		_pz_hit = false
		add_child(_pz)
		_pz.position = Vector3(-7.5, 1.0, -3.0)
		_pz.rotation.y = -PI * 0.5
		return
	_pz_t += d
	var x := -7.5 + _pz_t * 2.4
	if not _pz_hit:
		_pz.position.x = x
		if Fx.has_method(_pz_anim): Fx.call(_pz_anim, _pz, 0, _pz_t * 3.0)
		if x > -0.5 + float(_pz_i % 3) * 1.2:
			_pz_hit = true
			var i := _pz_i % _figs.size()
			_hop[i] = 1.0
			_next_hop[i] = randf_range(2.0, 4.0)
			Fx._hicks_bubbles(_figs[i].global_position + Vector3.UP * 1.3, Fx.player_color(i))
			var at: Vector3 = _pz.global_position + Vector3.UP * 0.8
			if not FxModels._HL:
				add_child(FxBurst3D.make(at, Fx.player_color(i), 16, 1.0, false))
				add_child(FxBurst3D.ring(at, Fx.player_color(i), 2.5, 0.25))
			var tw: Tween = _pz.create_tween()
			tw.tween_property(_pz, "scale", Vector3(1.35, 0.6, 1.35), 0.08)
			tw.tween_property(_pz, "scale", Vector3(0.01, 1.6, 0.01), 0.14)
			tw.tween_callback(_pz.queue_free)
			_pz_next = randf_range(4.0, 7.0)

func _on_beat(n) -> void:
	_beat_n = int(n)
