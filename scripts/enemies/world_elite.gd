extends Node
## Welt-Elite (ab W6, je Arena genau 1 Variante). Haengt als Kind am Wirt (enemy_base), waves.gd setzt
## meta "world_elite" = kind und Gruppe "world_elites". Wirt fragt steer(v, delta) pro Tick ab.
##  kueche     "walze"   NUDELHOLZ-ELITE: 0,8 s roter Streifen zum Ziel + "ANSTURM!", dann 0,45 s Sturmlauf (16 m/s)
##  nachtmarkt "boeller" BOELLER-ELITE:   0,85 s orange Kreise unter bis zu 2 Spielern + "BOELLER!", dann Explosionen
##  eisdiele   "frost"   FROST-ELITE:     0,7 s eisblauer Ring waechst auf r 3,4 + "FROST!", dann Frostnova (Schaden + Rutschen)
## Nur gleiche Ebene (|dy| < 1.3). Ansagemarker liegen in Gruppe "hazards" (meta hazard_r) -> Bots weichen aus.
## Optionale Hooks (nur wenn vorhanden): Fx.world_elite_mark(host, kind, color) statt Fallback-Krone,
##  Fx.elite_<kind>_tell(host, data), Fx.elite_<kind>(pos, data); Sfx "elite_<kind>_tell", "elite_<kind>".
const EB := preload("res://scripts/enemies/enemy_base.gd")
const COL := {"walze": Color(1.0, 0.25, 0.15), "boeller": Color(1.0, 0.6, 0.1), "frost": Color(0.55, 0.9, 1.0)}
const NAME := {"walze": "ANSTURM!", "boeller": "BOELLER!", "frost": "FROST!"}
const TELL := {"walze": 0.8, "boeller": 0.85, "frost": 0.7}
const CHARGE_V := 16.0
const CHARGE_T := 0.45
const BOOM_R := 1.7
const NOVA_R := 3.4
const DY := 1.3
static var _LOG := OS.get_environment("HICKS_WE_LOG") == "1"

var kind := "walze"
var dmg_mult := 1.0
var host: Node3D
var state := 0          # 0 bereit, 1 Ansage, 2 Aktion (nur walze)
var cd := 3.0
var st := 0.0
var _dir := Vector3.ZERO
var _hit := {}
var _marks: Array[Node3D] = []
var _mats: Array[StandardMaterial3D] = []
var _targets: Array[Vector3] = []

func _ready() -> void:
	host = get_parent() as Node3D
	cd = randf_range(2.0, 3.5)
	_mark_host.call_deferred()

func col() -> Color:
	return COL.get(kind, Color.WHITE)

## Dauer-Kennzeichen: Krone/Reif ueber dem Kopf (Art kann ersetzen).
func _mark_host() -> void:
	if not is_instance_valid(host): return
	var f := EB.al("Fx")
	if f and f.has_method("world_elite_mark"):
		f.world_elite_mark(host, kind, col())
		return
	var vis = host.get("visual")
	if not (vis is Node3D): return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.28; tm.outer_radius = 0.42; tm.rings = 12; tm.ring_segments = 6
	if not FxModels._HL: mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = col()
	m.emission_enabled = true; m.emission = col(); m.emission_energy_multiplier = 1.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := float(host.get("radius")) if host.get("radius") != null else 0.7
	mi.position = Vector3(0, r * 2.0 + 0.45, 0)
	(vis as Node3D).add_child(mi)

func _exit_tree() -> void:
	_clear()

func _clear() -> void:
	for mk in _marks:
		if is_instance_valid(mk): mk.queue_free()
	_marks.clear()
	_mats.clear()

## Wunschgeschwindigkeit des Wirts ueberschreiben (Ansage: stehen, Sturmlauf: fester Kurs).
func steer(v: Vector3, delta: float) -> Vector3:
	if not is_instance_valid(host) or host.get("dead") == true: return v
	match state:
		0:
			cd -= delta
			if cd <= 0.0 and _try_start(): return Vector3.ZERO
			return v
		1:
			if _marks_gone():   # z. B. boss_phase() raeumt "hazards" -> Ansage abbrechen, Cooldown neu
				_clear()
				state = 0
				cd = randf_range(5.0, 8.0)
				return v
			st -= delta
			_pulse()
			if fmod(st, 0.12) < delta: host.set("flash", 0.06)
			if st <= 0.0: _act()
			return Vector3.ZERO if state != 2 else _dir * CHARGE_V
		2:
			st -= delta
			_charge_hits()
			if st <= 0.0:
				state = 0
				cd = randf_range(5.0, 7.0)
				return Vector3.ZERO
			return _dir * CHARGE_V
	return v

func _marks_gone() -> bool:
	for mk in _marks:
		if not is_instance_valid(mk) or mk.is_queued_for_deletion(): return true
	return false

func _players() -> Array:
	return (host as EB).alive_players() if host is EB else EB.grp(host, "players")

## Marker/Treffpunkt auf die Oberflaeche unter p (Deck/Etage/Boden), nicht in die Luft.
func _floor(p: Vector3) -> Vector3:
	if host is EB: p.y = (host as EB).ground_at(p + Vector3.UP * 0.3, true)
	return p

func _same_level(p: Node3D, y: float) -> bool:
	return absf(p.global_position.y - y) < DY

func _try_start() -> bool:
	var hy := host.global_position.y
	_targets.clear()
	match kind:
		"walze":
			var p: Node3D = (host as EB).nearest_player()
			if p == null: return _retry()
			var d := EB.flat(p.global_position - host.global_position)
			if d.length() < 2.5 or d.length() > 10.0 or not _same_level(p, hy): return _retry()
			_dir = d.normalized()
			var mid := host.global_position + _dir * (CHARGE_V * CHARGE_T * 0.5)
			_targets.append(mid)
			var st_m := _mk_stripe(_floor(host.global_position), _dir, CHARGE_V * CHARGE_T + 0.8)
			for k in [0.15, 0.5, 0.85]:
				var h := Node3D.new()
				h.add_to_group("hazards")
				h.set_meta("hazard_r", 1.6)
				st_m.add_child(h)
				h.position = Vector3(0, 0, -(CHARGE_V * CHARGE_T + 0.8) * k)
		"boeller":
			var ps: Array = []
			for p in _players():
				if EB.flat(p.global_position - host.global_position).length() < 12.0: ps.append(p)
			if ps.is_empty(): return _retry()
			ps.sort_custom(func(a, b): return EB.flat(a.global_position - host.global_position).length() < EB.flat(b.global_position - host.global_position).length())
			for i in mini(2, ps.size()):
				var pp: Vector3 = _floor((ps[i] as Node3D).global_position)
				_targets.append(pp)
				_mk_disc(pp, BOOM_R)
		"frost":
			var near := false
			for p in _players():
				if EB.flat(p.global_position - host.global_position).length() < NOVA_R + 1.0 and _same_level(p, hy): near = true
			if not near: return _retry()
			_targets.append(_floor(host.global_position))
			var dm := _mk_disc(_floor(host.global_position), NOVA_R)
			dm.scale = Vector3(0.2, 1, 0.2)
	state = 1
	st = float(TELL.get(kind, 0.8))
	if _LOG: print("WORLD_ELITE tell ", kind, " targets ", _targets.size())
	var p0 := host.global_position
	EB.call_al("Fx", "pop_text", [p0 + Vector3.UP * 3.0, NAME.get(kind, "!"), col()])
	EB.call_al("Fx", "ring", [p0 + Vector3.UP * 0.08, col(), 1.6])
	EB.call_al("Fx", "elite_" + kind + "_tell", [host, {"dir": _dir, "targets": _targets.duplicate(), "t": st}])
	_snd("elite_" + kind + "_tell", "elite_tell", p0)
	return true

func _retry() -> bool:
	cd = 0.4
	return false

func _act() -> void:
	var pos := host.global_position
	_snd("elite_" + kind, "elite_stomp", pos)
	EB.call_al("Fx", "elite_" + kind, [pos, {"dir": _dir, "targets": _targets.duplicate()}])
	var dmg := maxf(0.4, float(host.get("contact_damage")) * 1.1) * dmg_mult
	if _LOG: print("WORLD_ELITE act ", kind)
	match kind:
		"walze":
			_clear()
			state = 2
			st = CHARGE_T
			_hit.clear()
			host.set("knockback", Vector3.ZERO)
			EB.call_al("Fx", "shake", [3.0])
			return
		"boeller":
			for tp in _targets:
				EB.call_al("Fx", "burst", [tp + Vector3.UP * 0.4, col(), 14])
				EB.call_al("Fx", "ring", [tp + Vector3.UP * 0.08, Color(1, 0.9, 0.4), BOOM_R])
				for p in _players():
					if EB.flat(p.global_position - tp).length() < BOOM_R + 0.3 and _same_level(p, tp.y):
						EB.hurt_player(p, dmg * 0.9, tp)
			EB.call_al("Fx", "shake", [4.0])
		"frost":
			pos = _floor(pos)
			EB.call_al("Fx", "ring", [pos + Vector3.UP * 0.08, col(), NOVA_R])
			EB.call_al("Fx", "burst", [pos + Vector3.UP * 0.5, col(), 18])
			for p in _players():
				if EB.flat(p.global_position - pos).length() < NOVA_R and _same_level(p, pos.y):
					EB.hurt_player(p, dmg * 0.8, host)
					if p.has_method("slip"): p.slip(1.4, 0.12)
			EB.call_al("Fx", "shake", [4.0])
	_clear()
	state = 0
	cd = randf_range(6.0, 8.0)

func _charge_hits() -> void:
	var r := float(host.get("radius")) + 0.7
	var dmg := maxf(0.4, float(host.get("contact_damage")) * 1.2) * dmg_mult
	for p in _players():
		var id: int = p.get_instance_id()
		if _hit.has(id): continue
		if EB.flat(p.global_position - host.global_position).length() < r and _same_level(p, host.global_position.y):
			_hit[id] = true
			if _LOG: print("WORLD_ELITE hit walze")
			EB.hurt_player(p, dmg, host)
			host.set("_contact_cd", 0.6)

func _pulse() -> void:
	var k := 1.0 - clampf(st / float(TELL.get(kind, 0.8)), 0.0, 1.0)
	for m in _mats:
		m.albedo_color.a = 0.25 + 0.4 * absf(sin(k * (10.0 + 14.0 * k)))
	if kind == "frost" and not _marks.is_empty() and is_instance_valid(_marks[0]):
		var s := 0.2 + 0.8 * k
		_marks[0].scale = Vector3(s, 1, s)
		_marks[0].global_position = Vector3(host.global_position.x, _marks[0].global_position.y, host.global_position.z)

func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col().r, col().g, col().b, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	_mats.append(m)
	return m

func _world() -> Node:
	return host.get_parent() if host.get_parent() else host

func _mk_disc(at: Vector3, r: float) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.02; cm.radial_segments = 24; cm.rings = 1
	if not FxModels._HL: mi.mesh = cm
	mi.material_override = _mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("hazards")
	mi.set_meta("hazard_r", r + 0.4)
	_world().add_child(mi)
	mi.global_position = Vector3(at.x, at.y + 0.05, at.z)
	_marks.append(mi)
	return mi

func _mk_stripe(from: Vector3, dir: Vector3, length: float) -> Node3D:
	var root := Node3D.new()
	_world().add_child(root)
	root.global_position = Vector3(from.x, from.y + 0.05, from.z)
	root.look_at(root.global_position + dir, Vector3.UP)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.3, 0.02, length)
	if not FxModels._HL: mi.mesh = bm
	mi.material_override = _mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, -length * 0.5)
	root.add_child(mi)
	_marks.append(root)
	return root

## Eigener Sound, falls Audio ihn hat (Sfx._bank), sonst Standard-Elite-Sound (keine Warnungen).
func _snd(key: String, fallback: String, pos: Vector3) -> void:
	var sx := EB.al("Sfx")
	if sx == null or not sx.has_method("play"): return
	var b = sx.get("_bank")
	sx.play(key if (b is Dictionary and b.has(key)) else fallback, pos)
