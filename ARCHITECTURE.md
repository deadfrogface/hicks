# Architektur – HICKS!

Godot 4.7 (GL Compatibility), alles per Code: Modelle, Klänge, Musik, UI. Keine Fremd-Assets.

## Szenen

| Szene | Skript | Zweck |
|---|---|---|
| `scenes/ui/title.tscn` (Hauptszene) | `scripts/ui/title.gd` | Titel, Moduswahl (Solo/Koop/Daily/Versus) |
| `scenes/ui/intro.tscn` | `scripts/ui/intro.gd` | Intro (~25 s), überspringbar |
| `scenes/main.tscn` | `scripts/game.gd` | Spiel: Welt, Spieler, Wellen, Splitscreen, HUD |
| `scenes/enemies/*.tscn` | `scripts/enemies/*.gd` | Gegner, Bosse, `waves.tscn` = Wellensystem |
| `scenes/ui/ui.tscn` | `scripts/ui/*.gd` | HUD, Pause/Optionen, Game Over, Versus, Sieg |

## Autoloads (project.godot)

| Name | Skript | Aufgabe |
|---|---|---|
| `Lang` | `scripts/ui/lang.gd` | Sprache (Standard Deutsch, Englisch als Entwurf) |
| `Inputs` | `scripts/input/inputs.gd` | Bis zu 4 Spieler, Pads + Tastatur, Umbelegen, Rumble |
| `Fx` | `scripts/fx/fx.gd` | Screenshake, Partikel, Modelle (`FxModels`), Arena-Bau |
| `Sfx` | `scripts/audio/sfx.gd` | Klänge, Musik, Mix, Beat-Takt (`beat`/`bar`-Signale) |

## Aufgeteilte Skripte (Vererbungskette)

Große Skripte sind in `*_teile/` aufgeteilt. Der Einstieg bleibt gleich (Autoload-Pfad, `class_name`, `preload`),
die Teile erben voneinander: `x_1.gd ← x_2.gd ← … ← x.gd`. Ein Teil nutzt nur Namen aus sich selbst oder früheren Teilen.

| Einstieg | Teile |
|---|---|
| `scripts/audio/sfx_gen.gd` | `scripts/audio/sfx_gen_teile/` (5) |
| `scripts/audio/sfx.gd` | `scripts/audio/sfx_teile/` (4) |
| `scripts/fx/models.gd` (`FxModels`) | `scripts/fx/models_teile/` (4) |
| `scripts/fx/fx.gd` | `scripts/fx/fx_teile/` (3) |
| `scripts/input/inputs.gd` | `scripts/input/inputs_teile/` (1) |
| `scripts/game.gd` | `scripts/game_teile/` (1) |

Regeln:
- Neue Funktion dort einfügen, wo ihre Abhängigkeiten liegen (gleicher oder späterer Teil). Datei voll (~55 KB)? Neuen Teil anhängen.
- `get_script_constant_map()` liefert nur die eigenen Konstanten eines Skripts. Darum stehen **alle Konstanten von `game.gd`**
  in `game.gd` selbst (hud, title, waves, fx, sfx lesen sie per Reflexion). `bake_audio.gd` sammelt die `sfx.gd`-Konstanten über die Basisskripte.
- `tests/test_aufteilung.gd` prüft Methodenzahl und 60-KB-Grenze.

## Datenfluss

- `game.gd` besitzt den Lauf: Spieler beitreten (`Inputs.joined`), Wellen (`waves.gd`), Pickups, Perks, Versus-Runden, Highscore (`highscore.gd`).
- Signale von `game.gd` (u. a. `game_over`, `combo_changed`, `pickup`, `perk_offer`, `arena_changed`, `boss_phase_changed`,
  `vs_round_won`, `run_stats_ready`) treiben HUD, Fx und Sfx. Fx/Sfx hängen sich selbst an (Gruppen + `node_added`).
- Gegner erben von `enemy_base.gd` (`take_damage`, `radius`); Fx/Sfx-Aufrufe über `call_al()` (tolerant gegenüber 2D/3D).
- Arena wechselt alle 5 Wellen: Küche → Nachtmarkt → Eisdiele (`game.gd.arena_for_wave`).

## Demo

`scripts/demo.gd` (`Demo`): aktiv mit Feature-Tag `demo` (Export-Presets „… Demo“) oder `HICKS_DEMO=1`.
`waves.gd` startet keine Welle über `Demo.MAX_WAVE` und zeigt `DemoEnd` (`scripts/ui/demo_end.gd`, pausiert, zurück zum Titel);
`title.gd` sperrt Modi aus `Demo.LOCKED_MODES` (Daily). Vollversion: `Demo.enabled() == false`, nichts ändert sich.

## Texte und Sprache

- Spielertexte sind deutsch im Code. `lang/texte.csv` (Schlüssel = deutscher Text, Spalten `de`, `en`) übersetzt alles,
  was über `UiUtil.text/title/text_w` gezeichnet wird. Englisch ist **Entwurf – TODO(Text)**, nicht final.
- Texte mit Platzhaltern (`"WELLE %d"`) und direkte `draw_string`-Aufrufe sind noch nicht übersetzt (dafür `UiUtil.t()` am Aufrufort nutzen).
- `HICKS_LANG=en` zeigt Englisch; ein Menüpunkt fehlt noch.

## Theme

`art/ui_theme.tres` ist das zentrale UI-Theme (im Editor bearbeitbar). `UiFx.theme()` lädt es und setzt die Schrift per Code.
Aus dem Code neu erzeugen: `godot --headless --path . -s res://scripts/fx/bake_theme.gd`.

## Audio und Grafik backen

- Klänge/Musik: `godot --headless --path . --script res://scripts/audio/bake_audio.gd`, danach `--import`.
- `tests/audio_digest.gd` gibt eine Prüfsumme über alle Klänge (`HICKS_DIGEST_MUSIC=1` mit Musik) – vor/nach Umbauten vergleichen.

## Tests

`godot --headless --path . -s res://tests/run_tests.gd` – eigener Läufer ohne Addon, lädt `tests/test_*.gd`, meldet die Anzahl,
Exit-Code 1 bei Fehlern. CI: `.github/workflows/tests.yml` (nach Merge auf master, auf Knopfdruck) und im Release-Workflow.
Smoke-/QA-Läufe: `scripts/ui/build.sh`, Umgebungsvariablen `HICKS_PLAYERS`, `HICKS_BOT`, `HICKS_QA`, `HICKS_WAVE`, `HICKS_VERSUS`, `HICKS_DAILY`.
