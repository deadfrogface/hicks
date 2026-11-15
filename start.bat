@echo off
rem HICKS! aus dem Quellcode starten (Windows). GODOT=Pfad zur Godot-4.3-exe setzen, falls nicht im PATH.
cd /d "%~dp0"
if "%GODOT%"=="" set GODOT=godot
if not exist ".godot\global_script_class_cache.cfg" (
  echo Importiere Assets einmalig...
  "%GODOT%" --headless --path . --import
)
"%GODOT%" --path . %*
