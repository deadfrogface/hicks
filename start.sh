#!/usr/bin/env bash
# HICKS! aus dem Quellcode starten (ohne Editor).
# Importiert beim ersten Mal (bzw. nach neuen Assets) automatisch – sonst fehlen Musik,
# Sounds und Klassen (Godot braucht den .godot/-Import-Cache, der nicht im Git liegt).
set -euo pipefail
cd "$(dirname "$0")"
GODOT="${GODOT:-}"
if [ -z "$GODOT" ]; then
  for c in godot godot4 Godot /home/box/tools/godot/godot /Applications/Godot.app/Contents/MacOS/Godot; do
    if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then GODOT="$c"; break; fi
  done
fi
[ -z "$GODOT" ] && { echo "Godot 4.7 nicht gefunden – GODOT=/pfad/zu/godot ./start.sh"; exit 1; }
stamp=.godot/.hicks_import_stamp
if [ ! -f .godot/global_script_class_cache.cfg ] || [ ! -f "$stamp" ] || [ -n "$(find audio art scripts -newer "$stamp" -print -quit)" ]; then
  echo "Importiere Assets (einmalig, ~1 min)..."
  "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
  touch "$stamp"
fi
exec "$GODOT" --path . "$@"
