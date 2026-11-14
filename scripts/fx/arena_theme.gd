extends Node3D
## Arena-Thema: "cantine" (W1-10) / "nachtmarkt" (ab W11). Haengt an der Arena-Wurzel (Fx.build_arena).
## Nachtmarkt wird erst beim ersten Wechsel gebaut (spart Nodes in W1-10).
## Fx.set_arena_theme(name) oder automatisch ueber waves.wave_started(n).
const NIGHT_WAVE := 11
var theme := "cantine"
var rect := Rect2()
var _night: Node3D = null
var _keep := ["Floor", "OuterFloor", "Wall0", "Wall1", "Wall2", "Wall3"]
var _wall_mats := {}
var _lamps: Array[Node3D] = []
var _t := 0.0

func set_theme(name: String, instant := false) -> void:
	if name == theme:
		return
	theme = name
	var night := name == "nachtmarkt"
	if night and _night == null:
		_night = FxModels.nachtmarkt(rect)
		add_child(_night)
		_lamps.clear()
		for n in _night.find_children("LString*", "Node3D", false, false):
			_lamps.append(n as Node3D)
	if _night:
		_night.visible = night
	var cant := get_node_or_null("Cantine") as Node3D
	if cant:
		for c in cant.get_children():
			if c is Node3D and not _keep.has(String(c.name)) and not String(c.name).begins_with("Prop_"):
				(c as Node3D).visible = not night
		for wn: String in ["Wall0", "Wall1", "Wall2", "Wall3"]:
			var w := cant.get_node_or_null(wn) as MeshInstance3D
			if w == null:
				continue
			if not _wall_mats.has(wn):
				_wall_mats[wn] = w.material_override
			w.material_override = FxModels.toon(Color(0.42, 0.24, 0.14)) if night else _wall_mats[wn]
		var fl := cant.get_node_or_null("Floor") as MeshInstance3D
		if fl and fl.material_override is ShaderMaterial:
			var sm := fl.material_override as ShaderMaterial
			sm.set_shader_parameter("col_a", Color(0.34, 0.29, 0.26) if night else Color(0.6, 0.58, 0.52))
			sm.set_shader_parameter("col_b", Color(0.24, 0.2, 0.2) if night else Color(0.32, 0.5, 0.48))
			sm.set_shader_parameter("tiles", rect.size / (0.9 if night else 1.5))
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	var we := get_node_or_null("Env") as WorldEnvironment
	var props := {}
	if sun:
		props[[sun, "light_energy"]] = 0.3 if night else 0.9
		props[[sun, "light_color"]] = Color(0.65, 0.7, 0.95) if night else Color(1.0, 0.92, 0.8)
	if we and we.environment:
		props[[we.environment, "ambient_light_color"]] = Color(0.42, 0.34, 0.5) if night else Color(0.55, 0.45, 0.7)
		props[[we.environment, "ambient_light_energy"]] = 0.5 if night else 0.35
		props[[we.environment, "glow_intensity"]] = 0.8 if night else 0.4
	if instant or not is_inside_tree():
		for k in props:
			(k[0] as Object).set(k[1], props[k])
		return
	var tw := create_tween().set_parallel(true)
	for k in props:
		tw.tween_property(k[0], k[1], props[k], 0.8)
	if true:
		Fx.pop_text(Vector3(rect.get_center().x, 2.5, rect.get_center().y), "NACHTMARKT!" if night else "KANTINE!", Color(1, 0.7, 0.2) if night else Color.WHITE)
		Fx.shake(0.3)

func _on_wave(n: int) -> void:
	set_theme("nachtmarkt" if n >= NIGHT_WAVE else "cantine", n <= 1)

func _process(d: float) -> void:
	if _night == null or not _night.visible:
		return
	_t += d
	for i in _lamps.size():
		_lamps[i].rotation.x = sin(_t * 1.3 + i * 1.7) * 0.06
