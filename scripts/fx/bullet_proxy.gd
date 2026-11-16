extends Node3D
## Platzhalter einer normalen Schrotkugel: wird von FxBulletBatch per MultiMesh gezeichnet.
## MEGA-Kugeln (Eltern-Bullet mega == true) bekommen stattdessen das volle Einzelmodell (bullet_mega.gd).
var color := Color.WHITE
var color_key := ""
var born := 0.0

func _ready() -> void:
	born = Time.get_ticks_msec() / 1000.0
	color_key = color.to_html()
	var b := get_parent()
	if b != null and ("mega" in b) and bool(b.get("mega")):
		# bullet_mega.gd liest mega/vel/color vom Elternknoten -> Modell direkt an die Kugel haengen
		var m := FxModels.bullet(color)
		m.set_script(load("res://scripts/fx/bullet_mega.gd"))
		m.scale = scale
		b.add_child.call_deferred(m)
		return
	if FxModels._HL:
		return
	FxBulletBatch.register(self)

func _exit_tree() -> void:
	FxBulletBatch.unregister(self)
