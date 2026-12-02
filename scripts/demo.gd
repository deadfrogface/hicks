## Demo-Umfang fürs Steam Next Fest (Februar 2027). Vorschlag – Umfang legt der Nutzer im Playtest fest.
## Aktiv im Export-Preset „Windows Demo“/„Linux Demo“ (Feature-Tag "demo") oder mit HICKS_DEMO=1.
## Vollversion: alles unverändert (enabled() == false).
##   - Solo/Koop: Wellen 1–MAX_WAVE (Küche + erster Boss „Der untote Dönermann“), danach Demo-Ende-Bildschirm.
##   - Versus: frei. Daily: gesperrt (LOCKED_MODES).
class_name Demo
extends RefCounted

const MAX_WAVE := 5
## Titel-Index der Modi: 0 Solo, 1 Koop, 2 Daily, 3 Versus
const LOCKED_MODES := [2]


static func enabled() -> bool:
	return OS.has_feature("demo") or OS.get_environment("HICKS_DEMO") == "1"


static func wave_allowed(n: int) -> bool:
	return not enabled() or n <= MAX_WAVE


static func mode_allowed(sel: int) -> bool:
	return not enabled() or not (sel in LOCKED_MODES)
