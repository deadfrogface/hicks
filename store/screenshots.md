# Screenshots

Steam: mindestens 5, besser 8–10, 16:9, 1920 × 1080 (Minimum 1280 × 720). Nur echte Spielszenen. Die ersten 4 zählen am meisten
(Suche, Hover). Prüfen: UI-Text lesbar, kein Debug-Text, keine QA-Ausgaben, kein Blau im Bildzentrum.

Aufnahme (Fenster 1920 × 1080, nicht headless), Grundbefehl:
`HICKS_PLAYERS=<n> HICKS_BOT=1 HICKS_SEED=<s> HICKS_WAVE=<w> HICKS_SHOT=user://shot_<nr>.png HICKS_SHOT_FRAME=<f> godot --path . res://scenes/main.tscn`

| Nr. | Motiv | Modus / Welle | Zusatz zum Befehl | Warum |
|---|---|---|---|---|
| 1 | 4er-Splitscreen in der Küche, alle hicksen, Schrotgarben sichtbar | Koop 4P, W3 | `HICKS_PLAYERS=4 HICKS_WAVE=3` | Hook: 4 Leute, Chaos, lokal |
| 2 | Boss „Der untote Dönermann“ füllt das Bild, Phasenblitz | Koop 2P, W5 | `HICKS_PLAYERS=2 HICKS_WAVE=5` | Boss zeigt Umfang |
| 3 | Nach Chili: Hitze-Anzeige rot, Dauerfeuer | Solo, W2 | `HICKS_PLAYERS=1 HICKS_WAVE=2` | Kernmechanik Chili/Wasser |
| 4 | Versus: 4 Spieler hicksen sich ab, Deckung | Versus 4P | `HICKS_VERSUS=1 HICKS_PLAYERS=4` | zweiter Modus |
| 5 | Nachtmarkt mit Laternen-Geistern, Sprung auf 2. Ebene | Koop 2P, W7 | `HICKS_PLAYERS=2 HICKS_WAVE=7` | zweite Arena, Höhe |
| 6 | Eisdiele, Rutsch-Eis, Wasabi-Wal | Koop 3P, W15 | `HICKS_PLAYERS=3 HICKS_WAVE=15` | dritte Arena |
| 7 | Hicks-Kette zwischen Spielern mit Kombo-Zähler | Koop 3P, W4 | `HICKS_PLAYERS=3 HICKS_WAVE=4` | Teamplay |
| 8 | Titel mit Modus-Karten | Titel | `HICKS_TITLE_SHOT=user://shot_08.png` | zeigt Modi |
| 9 | Daily mit Modifier-Banner | Daily, W1 | `HICKS_DAILY=1 HICKS_PLAYERS=1` | Wiederspielwert |
| 10 | Game-Over-Statistik / Bestenliste | Koop 2P | `HICKS_GAMEOVER=1` | Ziel, Wettbewerb |

Offen: Frame-Nummern (`HICKS_SHOT_FRAME`) und beste Seeds beim Aufnehmen notieren. Für die Demo-Seite nur Motive aus
Welle 1–5 und Versus nehmen (Nr. 1–4, 7, 8, 10).
