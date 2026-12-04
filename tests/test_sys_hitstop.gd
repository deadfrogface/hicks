## Hitstop-Budget (addons/hitstop): gleiche Entscheidungen wie game.hitstop() vor dem Umbau (04.12.2026).
extends HicksTestCase

const HB := preload("res://addons/hitstop/hitstop_budget.gd")

# alte Logik aus game.gd, nachgebaut
var _b := 0.3
var _last := 0
var _until := 0


func _alt(now: int, dur: float) -> float:
	_b = minf(0.3, _b + float(now - _last) / 1000.0 * 0.12)
	if now < _until + int(0.25 * 1000.0) and _last > 0: return -1.0
	dur = minf(dur, _b)
	if dur < 0.015: return -1.0
	_b -= dur
	_last = now
	return dur


func test_folge_wie_vorher() -> void:
	seed(4711)
	var hb := HB.new()
	var until_new := 0
	var now := 1000
	var skips := 0
	for i in 600:
		now += randi_range(0, 400)
		var dur: float = [0.05, 0.06, 0.18, 0.25][randi() % 4]
		var a := _alt(now, dur)
		var b := hb.request(now, dur, until_new)
		check_eq(b, a, "Schritt %d" % i)
		if a < 0.0: skips += 1
		if a >= 0.0:
			var u := now + int(a * 1000.0)
			if u > _until: _until = u
			if u > until_new: until_new = u
	check_eq(hb.skipped, skips, "Zahl der ausgelassenen Hitstops")
	check(skips > 0 and skips < 600, "Budget greift, aber nicht immer")
