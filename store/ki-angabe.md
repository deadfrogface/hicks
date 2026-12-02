# Entwurf: Angabe zu KI-generierten Inhalten (Steam)

> Entwurf zum Prüfen. Die Angabe macht der Nutzer selbst in Steamworks (Inhaltsumfrage).
> Seit Januar 2026 fragt Valve nur nach Inhalten, die Spieler sehen, hören oder lesen (Spiel und Store),
> nicht nach Entwicklungswerkzeugen wie Code-Assistenten. Vor dem Ausfüllen den aktuellen Wortlaut in Steamworks lesen.

## Bestand laut Repo

| Bereich | Wie entstanden | KI-Inhalt im Sinne von Steam? |
|---|---|---|
| 3D-Modelle, Effekte, UI | Prozedural per GDScript aus Grundformen (`scripts/fx/models.gd`), keine Bild-KI | Nein, solange keine Bild-KI beteiligt ist |
| Klänge, Musik, Ansagen | Per Code synthetisiert (`scripts/audio/sfx_gen.gd`, Formant-Synthese), keine TTS, keine Musik-KI | Nein (algorithmisch, nicht generativ) |
| Spielertexte (Intro-Dialoge, Menüs, Perks, Tutorial) | Im Code; große Teile der Entwicklung mit Claude Code (viele Commits „Co-Authored-By: Claude“) | **Klären:** Hat Claude Texte formuliert? Dann selbst umschreiben oder als „vorab generiert“ angeben |
| Code | Mit Claude Code geschrieben | Nach aktueller Regel nicht angabepflichtig (Werkzeug) – prüfen |
| Englische Übersetzung (`lang/texte.csv`, PR #3) | Entwurf von Claude | Vor Release von einem Menschen prüfen/umschreiben, sonst angeben |
| Store-Texte, Capsules, Trailer | Noch nicht erstellt | Selbst machen bzw. KI-Rohbasis stark nachbearbeiten, sonst angeben |

## Vorschlag fürs Formular – TODO(Text)
**Vorab generierte Inhalte:** je nach Klärung oben, z. B.
„Teile der Spieltexte wurden mit einem KI-Assistenten entworfen und vom Team überarbeitet.“ TODO(Text)

**Live generierte Inhalte:** Nein. Das Spiel erzeugt zur Laufzeit nichts mit KI. Klänge und Modelle kommen aus festem,
deterministischem Code (gleiche Ausgabe bei jedem Start, geprüft in `tests/test_audio.gd`, PR #3).

## Vorher erledigen (Playbook)
- Hauptthema der Musik von Hand nachbearbeiten oder neu komponieren.
- Ansagen: menschlich eingesprochene Variante erwägen.
- Alle Spieler- und Store-Texte selbst schreiben oder streng redigieren.
