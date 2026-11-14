# HICKS!

Chaotisches 3D-Top-Down-Twin-Stick-Spiel für 1–4 Spieler im Splitscreen (Godot 4.3). Du hast Schluckauf – und jeder Hicks ist ein Schuss. Chili heizt auf, Wasser kühlt ab. Alle Grafik, Sounds und Musik sind per Code erzeugt.

## Spielen

Fertige Builds: `dist/HICKS_windows.zip` (HICKS.exe) und `dist/HICKS_linux.zip` (HICKS.x86_64). Entpacken, starten.

## Steuerung

| Aktion | PlayStation-Pad | Tastatur + Maus |
|---|---|---|
| Laufen | linker Stick | WASD |
| Zielen | rechter Stick | Maus / Pfeiltasten |
| Chili (aufheizen, Hicks-Schuss) | R2 / R1 | E / rechte Maustaste |
| Wasser (abkühlen) | L2 / L1 | Q |
| Dash | Kreis | Shift / Leertaste |
| Sprint | L3 | Strg |
| Kamera zentrieren | R3 | C |
| Bestätigen / Beitreten | Kreuz (X) | Enter |
| Pause / Optionen | Options | Esc / P |

Beitreten: Kreuz (X) drücken, bis zu 4 Spieler, auch mitten im Spiel. Xbox-, Nintendo- und Standard-Pads werden erkannt, Tasten-Symbole passen sich an. Belegung, Zielhilfe, Rumble und Y-Invertierung pro Spieler im Pausemenü.

## Modi

- **Solo** – ein Spieler mit Extraleben.
- **Koop** – 2–4 Spieler, Wiederbeleben gefallener Mitspieler.
- **Daily** – Tages-Seed mit einem Modifier pro Tag und eigener Highscore-Tabelle.
- **Versus** – 2–4 Spieler im Hicks-Duell, Best of 5, kleine Arena mit Deckung und Power-ups (Turbo, Schild).

Wellen-Arenen rotieren: Küche (W1–5), Nachtmarkt (W6–10), Eisdiele (W11–15), mit Minibossen und Gold-Elites ab W12. Zwischen Wellen gibt's Perks.

## Bauen

Voraussetzung: Godot 4.3 mit Export-Templates.

```bash
bash scripts/ui/build.sh   # Import, Headless-Smoke-Test (0/1/2/4 Spieler + Titel), Export, ZIPs in dist/
```

Headless testen:

```bash
HICKS_PLAYERS=4 HICKS_BOT=1 HICKS_QA=1 godot --headless --path . res://scenes/main.tscn --quit-after 3000
```

Nützliche Umgebungsvariablen: `HICKS_PLAYERS`, `HICKS_BOT=1` (Bots spielen), `HICKS_QA=1` (Statuszeile), `HICKS_SEED`, `HICKS_WAVE`, `HICKS_VERSUS=1`, `HICKS_DAILY=1`, `HICKS_DAILY_MOD=<id>`.

## Projekt

- `scripts/game.gd`, `scripts/player.gd` – Kernspiel
- `scripts/enemies/` – Gegner, Bosse, Wellen
- `scripts/input/` – Controller, Mehrspieler-Eingabe
- `scripts/fx/`, `shaders/` – Grafik und Effekte
- `scripts/audio/` – prozeduraler Sound und Musik
- `scripts/ui/`, `scenes/ui/` – Menüs, HUD, Game Over, Build
