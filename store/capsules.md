# Capsules und Grafiken

Regeln (Valve): Auf Capsules nur Spiel-Artwork und Logo/Name. Keine Zitate, Preise, Rabatte, Award-Logos oder „Jetzt erhältlich“.
Das Logo muss auch auf der kleinsten Capsule lesbar sein. Farben: Studio-Palette (Weinrot, Gold, Grün, Elfenbein, dunkle Töne), **kein Blau**.
Dateien als PNG unter `store/art/<datei>` ablegen (Ordner anlegen, sobald es Grafiken gibt).

| Name in Steamworks | Größe (px) | Datei | Motiv / Hinweis | Status |
|---|---|---|---|---|
| Header Capsule | 920 × 430 | `header_capsule.png` | Logo groß, Kemal mit Schrotflinte mitten im Hicks, Chili + Döner | offen |
| Small Capsule | 462 × 174 | `small_capsule.png` | Fast nur Logo (muss winzig lesbar sein) | offen |
| Main Capsule | 1232 × 706 | `main_capsule.png` | Startseiten-Karussell: alle 4 Figuren, Zombie-Horde, Logo | offen |
| Vertical Capsule | 748 × 896 | `vertical_capsule.png` | Hochformat für Sales und Events | offen |
| Page Background | 1438 × 810 | `page_background.png` | Optional; ruhig, dunkel (Nachtmarkt), wenig Kontrast | optional |
| Library Capsule | 600 × 900 | `library_capsule.png` | Bibliothek, Hochformat, Logo + eine Figur | offen |
| Library Header | 920 × 430 | `library_header.png` | Wie Header Capsule | offen |
| Library Hero | 3840 × 1240 | `library_hero.png` | Breites Motiv **ohne** Logo/Text, Mitte frei | offen |
| Library Logo | bis 1280 × 720, PNG mit Transparenz | `library_logo.png` | Nur Schriftzug HICKS! | offen |
| Event Cover | 800 × 450 | `event_cover.png` | Für Ankündigungen (Next Fest, Demo, Release) | offen |
| Event Header | 1920 × 622 | `event_header.png` | Banner über Ankündigungen | offen |
| Community Icon | 184 × 184 | `community_icon.png` | Aus `art/icon.png` nachgezeichnet | offen |
| Client Icon | 32 × 32, .ico | `client_icon.ico` | Aus `art/icon.png` | offen |
| Shortcut Icon (Linux) | 256 × 256 | `shortcut_icon.png` | Aus `art/icon.png` | offen |

## Demo
Eigene App-ID, gleiche Größen, Capsules mit sichtbarem „DEMO“ (z. B. Banderole). Build: Export-Preset „Windows Demo“ (PR #4).

## Hinweise
- Rohmotive aus dem Spiel rendern (`HICKS_SHOT`, `HICKS_SHOT_FRAME`, `HICKS_TITLE_SHOT`, siehe `scripts/ui/qa.gd`), danach von Hand
  nachbearbeiten. Sichtbare Grafik braucht menschliche Nacharbeit (Playbook, Steam-KI-Angabe).
- Logo-Schriftzug „HICKS!“ einmal als Vektor bauen und überall gleich verwenden.
- Werkzeuge kostenlos: Krita, Inkscape, GIMP.
