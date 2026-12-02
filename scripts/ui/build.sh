#!/usr/bin/env bash
# HICKS! Build: Import, Headless-Smoke-Test, Export, ZIP.
set -euo pipefail
cd "$(dirname "$0")/../.."
# Standard: sauberer HEAD in eigenem Worktree (fremde uncommittete Arbeit stört nicht). DIRTY=1 baut den Arbeitsstand.
if [ "${DIRTY:-0}" != "1" ] && [ -z "${HICKS_IN_WT:-}" ]; then
  REPO="$PWD"; WT=/tmp/hicks_clean
  git worktree remove --force "$WT" 2>/dev/null || rm -rf "$WT"; git worktree prune
  git worktree add -q --detach "$WT" HEAD
  [ -d "$REPO/.godot" ] && cp -r "$REPO/.godot" "$WT/" 2>/dev/null || true
  HICKS_IN_WT=1 bash "$WT/scripts/ui/build.sh"
  mkdir -p "$REPO/dist"; cp "$WT"/dist/HICKS*.zip "$REPO/dist/"
  echo "HEAD $(git rev-parse --short HEAD)"; ls -la "$REPO"/dist/*.zip
  git worktree remove --force "$WT"; exit 0
fi
GODOT="${GODOT:-/home/box/tools/godot/godot}"
"$GODOT" --headless --import --quit >/tmp/hicks_import.log 2>&1 || true
echo "== Smoke-Test (5 s) =="
for n in 0 1 2 4; do
  HICKS_PLAYERS=$n timeout 90 "$GODOT" --headless --quit-after 900 res://scenes/main.tscn > /tmp/hicks_smoke_$n.log 2>&1 || true
  if grep -E "SCRIPT ERROR|Parse Error" /tmp/hicks_smoke_$n.log; then echo "SMOKE FAIL ($n Spieler)"; exit 1; fi
  grep -E "^ERROR" /tmp/hicks_smoke_$n.log | grep -vE 'Parameter "m" is null|resources still in use|ObjectDB' | sort | uniq -c | sed 's/^/  WARN /' | head -5 || true
  echo "SMOKE OK ($n Spieler)"
done
timeout 30 "$GODOT" --headless --quit-after 200 > /tmp/hicks_smoke_title.log 2>&1 || true
grep -E "SCRIPT ERROR|Parse Error" /tmp/hicks_smoke_title.log && { echo "SMOKE FAIL (Titel)"; exit 1; } || echo "SMOKE OK (Titel)"
rm -rf dist/build && mkdir -p dist/build/windows dist/build/linux
"$GODOT" --headless --export-release "Windows" dist/build/windows/HICKS.exe >/tmp/hicks_export_win.log 2>&1
"$GODOT" --headless --export-release "Linux" dist/build/linux/HICKS.x86_64 >/tmp/hicks_export_lin.log 2>&1
chmod +x dist/build/linux/HICKS.x86_64
# Demo fürs Next Fest (Feature-Tag "demo", siehe scripts/demo.gd): DEMO=1 bash scripts/ui/build.sh
if [ "${DEMO:-0}" = "1" ]; then
  rm -rf dist/build/windows_demo dist/build/linux_demo && mkdir -p dist/build/windows_demo dist/build/linux_demo
  "$GODOT" --headless --export-release "Windows Demo" dist/build/windows_demo/HICKS_Demo.exe >/tmp/hicks_export_win_demo.log 2>&1
  "$GODOT" --headless --export-release "Linux Demo" dist/build/linux_demo/HICKS_Demo.x86_64 >/tmp/hicks_export_lin_demo.log 2>&1
  chmod +x dist/build/linux_demo/HICKS_Demo.x86_64
  python3 -c "import shutil;shutil.make_archive('dist/HICKS_Demo_windows','zip','dist/build/windows_demo')"
  python3 -c "import shutil;shutil.make_archive('dist/HICKS_Demo_linux','zip','dist/build/linux_demo')"
fi
rm -f dist/HICKS_windows.zip dist/HICKS_linux.zip
python3 -c "import shutil;shutil.make_archive('dist/HICKS_windows','zip','dist/build/windows')"
python3 -c "import shutil;shutil.make_archive('dist/HICKS_linux','zip','dist/build/linux')"
ls -la dist/*.zip
