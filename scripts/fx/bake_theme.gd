## Schreibt das zentrale UI-Theme nach res://art/ui_theme.tres (aus UiFx.build_theme()).
##   godot --headless --path . -s res://scripts/fx/bake_theme.gd
extends SceneTree

const UiFx := preload("res://scripts/fx/ui_fx.gd")


func _initialize() -> void:
	var th := UiFx.build_theme()
	var err := ResourceSaver.save(th, UiFx.THEME_PATH)
	print("Theme gespeichert: %s (%s)" % [UiFx.THEME_PATH, error_string(err)])
	quit(0 if err == OK else 1)
