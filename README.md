# HICKS!

Chaotisches 3D-Top-Down-Twin-Stick-Spiel für 1–4 Spieler im Splitscreen (Godot 4.7). Du hast Schluckauf – und jeder Hicks ist ein Schuss. Chili beschleunigt den Hicks, Wasser kühlt und bremst ihn. Alle Grafik, Sounds und Musik sind per Code erzeugt.

## Story

Freitagabend im Scharf-Imbiss: Kemal, Lena, Jay und Olli wollen eigentlich nur Scharf-Döner essen. Kemal findet unterm Stehtisch eine Schrotflinte – da platzt ein Zombie durch die Tür. Kemal erschrickt so sehr, dass er hickst und abdrückt. Seitdem gilt: **Jeder Hicks ein Schuss.** Draußen warten Zombies, Geister und der untote Dönermann.

Das Intro (`scenes/ui/intro.tscn`, ca. 25 s) läuft beim ersten Start pro Session zwischen Titel und Spiel. X/Enter oder Options/Esc überspringen es (ab 0,5 s). `HICKS_NO_INTRO=1` schaltet es ab, headless wird es immer übersprungen. Der gewählte Modus (Solo/Koop/Daily/Versus) bleibt erhalten.

## Spielen

Fertige Builds: `dist/HICKS_windows.zip` (HICKS.exe) und `dist/HICKS_linux.zip` (HICKS.x86_64). Entpacken, starten.

## Aus dem Quellcode starten

`./start.sh` (Linux/macOS) bzw. `start.bat` (Windows) – braucht Godot 4.7 im PATH oder `GODOT=/pfad/zu/godot`. Beim ersten Start wird einmal importiert; ohne diesen Import (frischer Clone direkt mit `godot --path .`) fehlen Musik, Sounds und Modelle. Alternativ das Projekt einmal im Godot-Editor öffnen.

## Steuerung

Die Waffe feuert nur beim Hicksen (automatisch im Rhythmus). Chili beschleunigt den Hicks, Wasser kühlt und bremst ihn.

| Aktion | PlayStation-Pad | Tastatur + Maus |
|---|---|---|
| Laufen | linker Stick / D-Pad | WASD |
| Zielen | rechter Stick (Zielhilfe einstellbar) | Maus oder Pfeiltasten |
| Chili essen | R2 | E / rechte Maustaste |
| Wasser trinken | L2 | Q |
| Pups-Dash | R1 (oder O) | Shift |
| Springen | L1 | Leertaste |
| Sprinten (kostet Hitze) | L3 halten | Strg halten |
| Kamera zentrieren | R3 | C |
| Emote-Hicks | Touchpad | T |
| Pause / Menü | Options | Esc / P |
| Bestätigen / Beitreten | X | Enter |
| Zurück | O | Rücktaste |
| Mitten im Lauf verlassen | Share 1,5 s halten | Rücktaste 1,5 s halten |

- Bis zu 4 Spieler lokal (Splitscreen): X bzw. Enter auf einem freien Gerät tritt bei, auch mitten im Lauf.
- Im Solo-Modus steuert jedes Gerät P1.
- Umbelegen, Rumble, Deadzone, Zielhilfe und Y-Invertieren gibt es pro Spieler in den Optionen.
- Tasten-Icons passen sich dem Pad an (PlayStation, Xbox, Nintendo, Tastatur).
- Wird ein Controller getrennt, pausiert das Spiel, bis er wieder steckt oder ein anderes Gerät übernimmt.
- Versus: 2–4 Spieler hicksen gegeneinander. `HICKS_BOT=1` macht alle Spieler zu Test-Bots.

## Modi

- **Solo** – ein Spieler mit Extraleben.
- **Koop** – 2–4 Spieler, Wiederbeleben gefallener Mitspieler.
- **Daily** – Tages-Seed mit einem Modifier pro Tag und eigener Highscore-Tabelle.
- **Versus** – 2–4 Spieler im Hicks-Duell, Best of 5, kleine Arena mit Deckung und Power-ups (Turbo, Schild).

Gegner u. a.: Schlurf-, Kotz-, Spuck- und Grab-Zombies, Poltergeister, Boss „Der untote Dönermann“. Die Schrotflinte streut eine Schrotgarbe (Schaden fällt mit der Distanz ab, Treffer stoßen zurück). Scharf-Döner heilt 35 HP, heizt aber ein.

- **Stampfer:** Aus großer Höhe landen (ab 2,6 m Fallhöhe, z. B. von der 2. Etage oder einem Sprungpolster) richtet im Umkreis Schaden an Gegnern an.
- **Sprungpolster / 2. Etage:** Gelbe Polster katapultieren dich auf die obere Ebene (nur per Sprung erreichbar); eine Brücke verbindet die Inseln, darunter bleibt der Weg frei.

Wellen-Arenen rotieren: Küche (W1–5), Nachtmarkt (W6–10), Eisdiele (W11–15), mit Minibossen und Gold-Elites ab W12. Zwischen Wellen gibt's Perks.

## Demo (Steam Next Fest)

Export-Presets „Windows Demo“ und „Linux Demo“ setzen das Feature `demo` (`scripts/demo.gd`): Solo/Koop bis Welle 5
(Küche + erster Boss), danach Demo-Ende-Bildschirm; Versus frei, Daily gesperrt. Bauen: `DEMO=1 bash scripts/ui/build.sh`
→ `dist/HICKS_Demo_windows.zip`, `dist/HICKS_Demo_linux.zip`. Ohne Export testen: `HICKS_DEMO=1`. Umfang ist ein Vorschlag.

## Bauen

Voraussetzung: Godot 4.7 mit Export-Templates.

```bash
bash scripts/ui/build.sh   # Import, Headless-Smoke-Test (0/1/2/4 Spieler + Titel), Export, ZIPs in dist/
```

Headless testen:

```bash
HICKS_PLAYERS=4 HICKS_BOT=1 HICKS_QA=1 godot --headless --path . res://scenes/main.tscn --quit-after 3000
```

Intro-Screenshot (gerendert): `HICKS_SHOT=/tmp/i.png HICKS_SHOT_T=15.5 xvfb-run -a godot --rendering-driver opengl3 --path . res://scenes/ui/intro.tscn` speichert bei Intro-Zeit 15,5 s und beendet.

### Release (CI)

`.github/workflows/release.yml` baut Windows + Linux (Godot 4.7, Import, Smoke-Test, Export) und veröffentlicht ein GitHub-Release mit `HICKS_windows.zip` und `HICKS_linux.zip`. Auslöser:

- ein gepushter Tag `v*` (z. B. `git tag v1.2.0 && git push origin v1.2.0`), oder
- ein Push mit `[release vX.Y.Z]` in der Commit-Nachricht (die Action legt den Tag selbst an).

Release-Text kommt aus `.github/release_notes.md`. Ohne Tag oder Marker baut die Action nichts.

Nützliche Umgebungsvariablen: `HICKS_PLAYERS`, `HICKS_BOT=1` (Bots spielen), `HICKS_QA=1` (Statuszeile), `HICKS_SEED`, `HICKS_WAVE`, `HICKS_VERSUS=1`, `HICKS_DAILY=1`, `HICKS_DAILY_MOD=<id>`.

## Projekt

- `scripts/game.gd`, `scripts/player.gd` – Kernspiel
- `scripts/enemies/` – Gegner, Bosse, Wellen
- `scripts/input/` – Controller, Mehrspieler-Eingabe
- `scripts/fx/`, `shaders/` – Grafik und Effekte
- `scripts/audio/` – prozeduraler Sound und Musik
- `scripts/ui/`, `scenes/ui/` – Menüs, HUD, Game Over, Build
