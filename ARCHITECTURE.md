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

## Systemkarte (Systeme trennen, 12/2026)

Schichten, Abhängigkeiten nur nach innen: **Szenen/UI → Adapter → Kern**. Der Kern kennt weder Szenen noch Autoloads.

```
 Szenen/UI (scripts/*.gd, scripts/ui, scripts/fx, scripts/audio, scripts/enemies)
   game.gd ──signale──> HUD / Fx / Sfx      player.gd   pickup.gd   waves.gd
      │                                        │           │           │
 Adapter (Speicher, Sprache, Zeit)             │           │           │
   highscore.gd (ConfigFile)  ui/lang.gd (TranslationServer, user://)  │
      │                          │             │           │           │
 Kern – reine Regeln, Werte in JSON (scripts/core/<system>)            │
   level/ ◄── game.gd        lang/ ◄── Lang   player/ ◄─┘  pickups/ ◄─┘ waves/ ◄─┘
 Stapelbar – ohne Projekt-Bezug (addons/<system>, in andere Spiele kopierbar)
   score_table/ ◄── highscore.gd      hitstop/ ◄── game.gd
```

| System | Ordner (Einstieg, Werte) | Aufgabe | Benutzt von | Test |
|---|---|---|---|---|
| Level | `scripts/core/level/level_rules.gd`, `level.json` | Arena je Welle, Bodenhaftung, Tages-Modifier-Wahl | `game.gd` | `test_sys_level.gd` |
| Gegner/Wellen | `scripts/core/waves/wave_rules.gd`, `waves.json` | Gegneranzahl, Bosswellen, Themen, Boss-Eskorte, max. lebend | `waves.gd` | `test_sys_wellen.gd` |
| Spieler | `scripts/core/player/player_rules.gd`, `player.json` | Schluckauf-Takt, Hitze-Multiplikator, Essen/Trinken, Wiederbeleben, Perks, Power-ups | `player.gd` | `test_sys_spieler.gd` |
| Sammeln | `scripts/core/pickups/pickup_rules.gd`, `pickups.json` | Wirkung je Pickup, Farbe, Modell-Bauer, Aufheb-Höhe | `pickup.gd` | `test_sys_sammeln.gd` |
| Lokalisierung | `scripts/core/lang/lang_rules.gd`, `lang.json` | erlaubte Sprachen, Standard, Vorrang Umgebung > Einstellung | Autoload `Lang` | `test_sys_sprache_regeln.gd`, `test_sprache.gd` |
| Speichern | `addons/score_table/score_table.gd` (+ Adapter `scripts/highscore.gd`) | Top-N einfügen/sortieren/kappen, Namen setzen; Adapter speichert | `Highscore` | `test_sys_speichern.gd`, `test_highscore.gd` |
| Spielgefühl | `addons/hitstop/hitstop_budget.gd`, `hitstop.json` | Hitstop-Budget (Abstand, Nachfüllen, Maximum) | `game.gd` | `test_sys_hitstop.gd` |
| UI | `scripts/ui/*` | HUD, Menüs; hört auf Signale von `game.gd` und liest dessen Konstanten (Reflexion) | – | `test_theme.gd` |

### Abhängigkeitsregeln (geprüft von `tests/test_abhaengigkeiten.gd`)

1. Kern (`scripts/core/<system>`) und stapelbare Systeme (`addons/<system>`) erben nur von `RefCounted`: keine Knoten, kein `get_tree`,
   keine Autoloads (`Fx`, `Sfx`, `Inputs`, `Lang`), kein `OS`/`Engine`/`FileAccess`/`ConfigFile`/`TranslationServer`, keine Szenen, kein `class_name`
   (Einbinden per `preload`, damit nichts vom globalen Klassen-Cache abhängt).
2. Ein System lädt nur Dateien aus seinem eigenen Ordner (seine JSON). Kein System kennt ein anderes; verbunden wird in der Szene.
3. Genau ein Einstieg (`.gd`) je System, eigene `.json` mit den Werten, eigener Test in `tests/`.
4. Spielcode greift nicht auf Innereien (`_cfg`) zu, nur auf die statischen Funktionen.
5. Zufall, Zeit, Fx/Sfx und Knoten bleiben in der Szene; der Kern bekommt Würfe/Zeiten als Parameter (gleiche Zufallsreihenfolge wie vorher).
6. Konstanten, die HUD/Titel/Wellen/Fx/Sfx per `get_script_constant_map()` lesen (`ARENA`, `DAILY_MODS`, `PERKS`, `VS_*`, `PERK_TIMEOUT`), bleiben in `game.gd`.

Neues System: Ordner unter `scripts/core/` (projektbezogen) oder `addons/` (wiederverwendbar), Einstieg + JSON + Test, Zeile in der Tabelle oben.
Werte ändern (Balance): nur die JSON – getunt wird im Playtest vom Nutzer.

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
