## Bestenliste (stapelbar, ohne Projekt-Abhängigkeiten): Top-N-Tabelle als reines Array von Dictionaries.
## Sortierung: "score" absteigend, bei Gleichstand "wave" absteigend. Kein Speichern – das macht der Aufrufer.
## In anderes Spiel übernehmen: Ordner addons/score_table kopieren.
extends RefCounted


## Fügt entry ein, sortiert, kappt auf size. Rückgabe {"table": Array, "rank": int (-1 = nicht drin)}.
## entry braucht "score", "wave" und eine eindeutige "id".
static func insert(table: Array, entry: Dictionary, size: int) -> Dictionary:
	var t := table.duplicate()
	t.append(entry)
	t.sort_custom(func(x, y): return int(x.score) > int(y.score) or (int(x.score) == int(y.score) and int(x.wave) > int(y.wave)))
	t = t.slice(0, size)
	var rank := -1
	for i in t.size():
		if int(t[i].id) == int(entry.id): rank = i
	return {"table": t, "rank": rank}


## Setzt "name" beim Eintrag mit dieser id (z. B. nach der Namenseingabe).
static func rename_entry(table: Array, id: int, name: String) -> Array:
	for e in table:
		if int(e.get("id", 0)) == id: e["name"] = name
	return table
