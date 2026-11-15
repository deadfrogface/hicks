extends Node3D
## Suppenkasper-Kessel-Wurf: Suppenschwall im Bogen, Marker, Einschlag r 1.3 -> Schaden, danach Dampf-Zone.
## Hooks: Fx.build_soup_blob() / Sfx "sk_splash"
const EB := preload("res://scripts/enemies/enemy_base.gd")
const ZONE := preload("res://scripts/enemies/steam_zone.gd")
const R := 1.3
var from := Vector3.ZERO
var to := Vector3.ZERO
var flight := 0.9
var height := 4.0
var damage := 0.6
var zone_life := 4.0
var t := 0.0
var blob: Node3D
var marker: MeshInstance3D

func _ready() -> void:
	add_to_group("hazards")
	set_meta("hazard_r", R + 0.3)
	top_level = true
	global_position = Vector3(to.x, 0.0, to.z)
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = R; cm.bottom_radius = R; cm.height = 0.02
	if not FxModels._HL: marker.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1, 0.55, 0.15, 0.4)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm
	marker.position.y = 0.03
	add_child(marker)
	var f := EB.al("Fx")
	if f and f.has_method("build_soup_blob"): blob = f.build_soup_blob()
	if not (blob is Node3D):
		var gm := MeshInstance3D.new()
		if not FxModels._HL: gm.mesh = EB.sphere(0.3)
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.95, 0.55, 0.2)
		gm.material_override = sm
		blob = gm
	blob.top_level = true
	add_child(blob)
	blob.global_position = from

func _physics_process(delta: float) -> void:
	t += delta
	var k := clampf(t / flight, 0.0, 1.0)
	var p := from.lerp(Vector3(to.x, 0.2, to.z), k)
	p.y += sin(k * PI) * height
	blob.global_position = p
	marker.scale = Vector3.ONE * (0.5 + 0.5 * k)
	if k < 1.0: return
	for pl in get_tree().get_nodes_in_group("players"):
		if pl is Node3D and is_instance_valid(pl) and not pl.is_in_group("downed") and pl.get("dead") != true:
			if EB.flat(pl.global_position - global_position).length() < R + 0.3:
				EB.hurt_player(pl, damage, self)
	var z: Node3D = ZONE.new()
	z.life = zone_life
	z.position = Vector3(global_position.x, 0.0, global_position.z)
	get_parent().add_child(z)
	EB.call_al("Sfx", "play", ["sk_splash", global_position])
	EB.call_al("Fx", "burst", [global_position + Vector3.UP * 0.3, Color(0.95, 0.55, 0.2), 12])
	queue_free()
