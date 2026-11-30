# Hicks! (hicks)

## DFF Studios Status (Pflicht am Ende jeder Sitzung)

Dieses Repo erscheint in **DFF Studios** als Projekt-Steckbrief. Die App liest `.dff/status.json` aus dem Standard-Branch.
Bevor du eine Sitzung beendest oder pushst, aktualisiere `.dff/status.json` und committe sie mit dem übrigen Stand (kein eigener Commit):
- `now`: ein Satz, woran gerade gearbeitet wird (das sieht der Nutzer zuerst).
- `log`: neuen Eintrag **oben** einfügen (`date` = YYYY-MM-DD, `summary` = ein Satz, was erledigt wurde, `by` = "Claude Code"); höchstens 20 Einträge behalten.
- `next`: die nächsten 1–5 Schritte. `blockers`: was ohne den Nutzer nicht weitergeht (leer lassen, wenn nichts).
- `stage` nur ändern, wenn sich der Entwicklungsstand wirklich geändert hat; `version` bei Releases anpassen.
- `updated`: jetzt (ISO-Zeit).

Gültige Werte für `stage`: Idee, Prototyp, In Arbeit, Alpha, Beta, Release-reif, Veröffentlicht, Wartung, Pausiert, Archiv.
Pflichtfelder: `project`, `stage`, `updated`, `now`, `log`. Optional: `version`, `next`, `blockers`,
`tagline` (ein Satz, was das Projekt ist), `color` (#hex, **kein Blau**), `icon` (Pfad zu PNG/JPG im Repo oder `lucide:name`),
`covers` (Pfade zu Bildern im Repo), `music` (Liste: `{ "title", "path" }` für Audiodateien im Repo oder `{ "title", "url", "prompt" }` für Suno-Links).
Offene Aufgaben gehören als GitHub-Issues ins Repo (Labels: bug, feature, release-blocker, design, idee) – DFF Studios zeigt sie an.

## Spiel-Check (Playbook „Fixing AI Slop in Games“) – Pflicht

DFF Studios zeigt den Spiel-Check im Projekt an. Vor jedem Push: `node .dff/game-check.js . --write` ausführen und
`.dff/game-check.json` mitcommitten. Keine neuen ✖ einführen; bestehende nur nach Absprache angehen.
- **Plan zuerst:** Szenen-/Modulstruktur, Signale/Events und zwei Lösungswege nennen, erst nach Freigabe umsetzen.
- **Godot:** nur Godot-4-APIs (CharacterBody, Node3D, @export, @onready, await, Callable), GDScript streng typisiert.
  .tscn-Dateien nicht als Rohtext umschreiben: Logik in `class_name`-Skripte mit `@export` und Signalen, die Verdrahtung macht der Nutzer im Editor.
- **Keine finalen Spielertexte** (Store, Tooltips, Dialoge, Item-Beschreibungen): nur Entwürfe mit `TODO(Text)` markieren, der Nutzer schreibt oder redigiert.
- **Keine KI-Stimmen (TTS)**, KI-Grafik höchstens als Rohbasis. Was Spieler sehen, hören oder lesen, braucht menschliche Nacharbeit (Steam-KI-Angabe).
- **Tests:** Kernlogik (Schaden, Wellen, Ökonomie, Speichern) automatisch testen; im CI-Log muss die Testanzahl > 0 sein.
- **ARCHITECTURE.md** aktuell halten (Szenenbaum/Module, Autoloads, Signale, Datenfluss). Dateien über ~60 KB aufteilen statt erweitern.
- **Nach jedem größeren Arbeitspaket:** selbst eingeführte Regeln, Workarounds und Sonderfälle offenlegen und entfernen, was nicht in der Spezifikation steht.
- **Balance und Spielgefühl** (Werte, Tempo, Hitstop, Shake) nur vorschlagen – getunt wird im Playtest vom Nutzer.
