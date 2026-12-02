## Demo-Ende: erscheint nach Welle Demo.MAX_WAVE (nur in der Demo). Hält das Spiel an,
## X/Enter (ab 1,5 s) führt zurück zum Titel. Texte sind Entwürfe – TODO(Text).
class_name DemoEnd
extends CanvasLayer

const TITLE_SCENE := "res://scenes/ui/title.tscn"

var t := 0.0
var _view: Control


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)
	get_tree().paused = true
	UiUtil.sfx("victory")
	if OS.get_environment("HICKS_QA") != "":
		print("QA DEMO-ENDE")


func _process(delta: float) -> void:
	t += delta
	_view.queue_redraw()
	if t > 1.5 and UiUtil.any_pressed("confirm"):
		get_tree().paused = false
		get_tree().change_scene_to_file(TITLE_SCENE)


func _draw_view() -> void:
	var sz := _view.get_viewport_rect().size
	var k := clampf(t * 2.0, 0.0, 1.0)
	_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(UiUtil.INK, 0.75 * k))
	var c := Vector2(sz.x / 2, sz.y * 0.38)
	# TODO(Text): Überschrift und Hinweise vom Nutzer schreiben lassen
	UiUtil.title(_view, c, "DEMO GESCHAFFT!", 72, Color(UiUtil.GOLD, k))
	UiUtil.text(_view, c + Vector2(0, 60), "Danke fürs Spielen. Mehr Arenen, Bosse und Daily in der Vollversion.", 24, Color(UiUtil.CREAM, k), 1)
	UiUtil.text(_view, c + Vector2(0, 100), "Auf die Steam-Wunschliste setzen hilft uns sehr.", 22, Color(UiUtil.CREAM, 0.85 * k), 1)
	if t > 1.5:
		UiUtil.text(_view, c + Vector2(0, 170), "WEITER", 24, Color(UiUtil.ORANGE, k), 1)
