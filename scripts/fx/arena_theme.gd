extends Node3D
## Arena-Thema an der Arena-Wurzel (Fx.build_arena): "cantine"/"kueche" (W1-10), "nachtmarkt" (ab W11),
## "eisdiele" (ab W21). Deko wird erst beim ersten Wechsel gebaut. Core tauscht ueber Fx.build_arena_<name>.
var theme := "cantine"
var rect := Rect2()
var _deco := {}            # theme -> Node3D
var _keep := ["Floor", "OuterFloor", "Wall0", "Wall1", "Wall2", "Wall3"]
var _wall_mats := {}
var _lamps: Array[Node3D] = []
var _spin: Array[Node3D] = []
var _t := 0.0
# Thema -> [wand, boden_a, boden_b, kachel_m, frost, sun_e, sun_col, amb_col, amb_e, glow, banner, banner_col]
const T := {
	"cantine": [null, Color(0.56, 0.54, 0.5), Color(0.43, 0.52, 0.5), 2.0, 0.0, 0.9, Color(1.0, 0.92, 0.8), Color(0.55, 0.45, 0.7), 0.35, 0.4, "KANTINE!", Color.WHITE],
	"nachtmarkt": [Color(0.42, 0.24, 0.14), Color(0.34, 0.29, 0.26), Color(0.24, 0.2, 0.2), 0.9, 0.0, 0.3, Color(0.65, 0.7, 0.95), Color(0.42, 0.34, 0.5), 0.5, 0.8, "NACHTMARKT!", Color(1, 0.7, 0.2)],
	"eisdiele": [Color(0.9, 0.55, 0.7), Color(0.62, 0.78, 0.88), Color(0.38, 0.6, 0.78), 1.2, 1.0, 0.7, Color(0.85, 0.93, 1.0), Color(0.55, 0.62, 0.85), 0.4, 0.6, "EISDIELE!", Color(0.5, 0.85, 1.0)],
}
# fog_col, fog_density, fill_col, fill_energy
const FOG := {
	"cantine": [Color(0.14, 0.1, 0.12), 0.008, Color(0.55, 0.62, 0.9), 0.28],
	"nachtmarkt": [Color(0.08, 0.06, 0.16), 0.016, Color(0.45, 0.4, 0.75), 0.22],
	"eisdiele": [Color(0.6, 0.75, 0.88), 0.01, Color(0.7, 0.85, 1.0), 0.32],
}

func set_theme(name: String, instant := false) -> void:
	if name == "kueche":
		name = "cantine"
	if name == theme or not T.has(name):
		return
	theme = name
	var cfg: Array = T[name]
	if name != "cantine" and not _deco.has(name):
		var d: Node3D = FxModels.nachtmarkt(rect) if name == "nachtmarkt" else FxModels.eisdiele(rect)
		add_child(d)
		_deco[name] = d
		for n in d.find_children("LString*", "Node3D", false, false):
			_lamps.append(n as Node3D)
		for n in d.find_children("Spin*", "Node3D", true, false):
			_spin.append(n as Node3D)
	for k in _deco:
		(_deco[k] as Node3D).visible = k == name
	var cant := get_node_or_null("Cantine") as Node3D
	if cant:
		for c in cant.get_children():
			if c is Node3D and not _keep.has(String(c.name)) and not String(c.name).begins_with("Prop_"):
				(c as Node3D).visible = name == "cantine"
		for wn: String in ["Wall0", "Wall1", "Wall2", "Wall3"]:
			var w := cant.get_node_or_null(wn) as MeshInstance3D
			if w == null:
				continue
			if not _wall_mats.has(wn):
				_wall_mats[wn] = w.material_override
			w.material_override = FxModels.toon(cfg[0]) if cfg[0] != null else _wall_mats[wn]
		var fl := cant.get_node_or_null("Floor") as MeshInstance3D
		if fl and fl.material_override is ShaderMaterial:
			var sm := fl.material_override as ShaderMaterial
			sm.set_shader_parameter("col_a", cfg[1])
			sm.set_shader_parameter("col_b", cfg[2])
			sm.set_shader_parameter("tiles", rect.size / float(cfg[3]))
			sm.set_shader_parameter("frost", cfg[4])
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	var we := get_node_or_null("Env") as WorldEnvironment
	var props := {}
	if sun:
		props[[sun, "light_energy"]] = cfg[5]
		props[[sun, "light_color"]] = cfg[6]
	if we and we.environment:
		props[[we.environment, "ambient_light_color"]] = cfg[7]
		props[[we.environment, "ambient_light_energy"]] = cfg[8]
		props[[we.environment, "glow_intensity"]] = cfg[9]
		# Himmels-Umgebungslicht (models.arena, ab Grafik MITTEL): nachts kaum, sonst sanft
		if we.environment.sky != null:
			props[[we.environment, "ambient_light_sky_contribution"]] = {"nachtmarkt": 0.15, "eisdiele": 0.4}.get(name, 0.45)
		if FOG.has(name):
			var fg: Array = FOG[name]
			props[[we.environment, "fog_light_color"]] = fg[0]
			props[[we.environment, "fog_density"]] = fg[1]
	var fill := get_node_or_null("Fill") as DirectionalLight3D
	if fill and FOG.has(name):
		var fg2: Array = FOG[name]
		props[[fill, "light_color"]] = fg2[2]
		props[[fill, "light_energy"]] = fg2[3]
	if instant or not is_inside_tree():
		for k in props:
			(k[0] as Object).set(k[1], props[k])
		return
	var tw := create_tween().set_parallel(true)
	for k in props:
		tw.tween_property(k[0], k[1], props[k], 0.8)
	Fx.pop_text(Vector3(rect.get_center().x, 2.5, rect.get_center().y), cfg[10], cfg[11])
	Fx.shake(0.3)

func _process(d: float) -> void:
	_t += d
	if _deco.has("nachtmarkt") and (_deco["nachtmarkt"] as Node3D).visible:
		for i in _lamps.size():
			_lamps[i].rotation.x = sin(_t * 1.3 + i * 1.7) * 0.06
	if _deco.has("eisdiele") and (_deco["eisdiele"] as Node3D).visible:
		for i in _spin.size():
			_spin[i].rotation.y = _t * (1.2 + 0.3 * i)
