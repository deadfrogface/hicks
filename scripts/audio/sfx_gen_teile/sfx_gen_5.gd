extends "res://scripts/audio/sfx_gen_teile/sfx_gen_4.gd"
## Teil 5 von res://scripts/audio/sfx_gen.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx_gen.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

## Match win (~3.4 s): big fanfare – drum roll, brass arpeggio up to a held major chord, cymbal,
## timpani hits, winner's hiccup on top (v = pid -> key/register like the round win).
func _gen_versus_match_win(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(3.5)
	var hp: float = HICKS_PITCH[v % HICKS_PITCH.size()]
	var tr := clampi(int(round(6.0 * log(hp) / log(2.0))), -5, 5)
	for i in 14:   # snare roll, crescendo
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.001, 0.02, 1.0, rng), 2500.0, 2000.0, 2500.0), int(i * 0.045 * R), 0.12 + 0.02 * i)
	var t0 := 0.66
	var arp := [60, 64, 67, 72]
	for i in arp.size():
		Synth.mix_into(b, _trumpet(Synth.midi_hz(arp[i] + tr), int(0.16 * R)), int((t0 + i * 0.15) * R), 0.3)
	var c0 := t0 + 0.62
	for n in [60, 64, 67, 72, 76]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n + tr), int(1.7 * R), true), int(c0 * R), 0.11)
	Synth.mix_into(b, Synth.sweep(1.8, Synth.midi_hz(36 + tr), Synth.midi_hz(36 + tr), 2, 0.01, 0.8), int(c0 * R), 0.45)
	for k in 3:   # timpani
		Synth.mix_into(b, Synth.sweep(0.4, Synth.midi_hz(43 + tr) * 1.05, Synth.midi_hz(43 + tr), 0, 0.002, 0.2), int((c0 + k * 0.18 if k < 2 else c0 + 1.6) * R), 0.4)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.6, 0.002, 0.8, 1.0, rng), 8000.0, 6000.0, 5000.0), int(c0 * R), 0.25)
	Synth.mix_into(b, Synth.sweep(0.09, 520.0 * hp, 1400.0 * hp, 1, 0.002, 0.03, 0.3), int((c0 + 1.85) * R), 0.45)
	return Synth.fade_tail(b, 0.1)


## ---- Popcorn-Tüte (nachtmarkt) ------------------------------------------------------------------
## Single popcorn "pop": tiny filtered click-burst with a short pitched body.
func _corn_pop(rng: RandomNumberGenerator, f: float) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.035, 0.0005, 0.01, 1.0, rng), f * 2.2, f * 1.6, f)
	Synth.mix_into(b, Synth.sweep(0.03, f, f * 0.6, 0, 0.0005, 0.01), 0, 0.6)
	return b


## Paper bag crumple: dense crackle bursts in the mid/high band.
func _bag_crumple(rng: RandomNumberGenerator, dur: float, density: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	var n := int(dur * density)
	for i in n:
		var at := int(rng.randf_range(0.0, dur - 0.03) * R)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0005, 0.01, 1.0, rng), rng.randf_range(1800.0, 4200.0), 1500.0, 1800.0), at, rng.randf_range(0.15, 0.4))
	return b


## Spawn (~0.7 s): paper bag rustle + kernels rattling inside.
func _gen_popcorn_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.7)
	Synth.mix_into(b, _bag_crumple(rng, 0.45, 40.0 + 10.0 * v), 0, 0.6)
	for i in 10:   # rattle: dry little ticks, two shakes
		var at := (0.05 if i < 5 else 0.32) + 0.035 * (i % 5) + rng.randf_range(-0.008, 0.008)
		Synth.mix_into(b, Synth.sweep(0.012, rng.randf_range(2400.0, 3600.0), 2000.0, 0, 0.0005, 0.004), int(at * R), 0.22)
	return Synth.fade_tail(b, 0.03)


## Tell (0.9 s, before the volley): sizzle/crackle that rises in density + pitch, oil hiss swelling.
func _gen_popcorn_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.88)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.88, 0.7, 0.04, 1.0, rng), 3500.0, 7000.0, 3000.0), 0, 0.3)
	var t := 0.0
	while t < 0.84:
		var k := t / 0.88
		Synth.mix_into(b, Synth.sweep(0.008, 1500.0 + 3000.0 * k + rng.randf_range(-300.0, 300.0), 1200.0, 0, 0.0005, 0.003), int(t * R), 0.15 + 0.2 * k)
		t += lerpf(0.09, 0.015, k) * rng.randf_range(0.6, 1.4) * (1.0 + 0.1 * v)
	return Synth.fade_tail(b, 0.01)


## Pop (volley of 6 kernels): POPP! – one fat pop + 5 quick mini pops (~0.35 s); pitch randomised at runtime.
func _gen_popcorn_pop(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	Synth.mix_into(b, _corn_pop(rng, 520.0 + 60.0 * v), 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.08, 180.0, 70.0, 0, 0.001, 0.03), 0, 0.4)
	for i in 5:
		Synth.mix_into(b, _corn_pop(rng, rng.randf_range(650.0, 1100.0)), int((0.03 + 0.05 * i + rng.randf_range(0.0, 0.02)) * R), 0.4)
	return Synth.fade_tail(b, 0.02)


## Hit: paper crunch (short, dry).
func _gen_popcorn_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.14)
	Synth.mix_into(b, _bag_crumple(rng, 0.12, 70.0 + 15.0 * v), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.04, 240.0, 120.0, 0, 0.001, 0.015), 0, 0.3)
	return Synth.fade_tail(b, 0.02)


## Die (~0.9 s): big pop explosion (bag bursts) + 8 kernels popping off + paper rustle settling.
func _gen_popcorn_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	Synth.mix_into(b, Synth.noise(0.25, 0.001, 0.08, 0.5, rng), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.2, 150.0 + 15.0 * v, 45.0, 0, 0.001, 0.08), 0, 0.7)
	Synth.mix_into(b, _corn_pop(rng, 420.0), 0, 0.7)
	for i in 8:
		Synth.mix_into(b, _corn_pop(rng, rng.randf_range(600.0, 1200.0)), int((0.06 + 0.04 * i + rng.randf_range(0.0, 0.03)) * R), 0.35)
	Synth.mix_into(b, _bag_crumple(rng, 0.5, 30.0), int(0.3 * R), 0.35)
	return Synth.fade_tail(b, 0.04)


## ---- Rutsch-Kugel (eisdiele) --------------------------------------------------------------------
## Ice shard tinkle: short inharmonic glassy ping.
func _ice_ping(rng: RandomNumberGenerator, f: float, dec: float) -> PackedFloat32Array:
	var b := Synth.sweep(dec * 3.0, f, f * 0.995, 0, 0.0005, dec)
	Synth.mix_into(b, Synth.sweep(dec * 2.0, f * 2.76, f * 2.74, 0, 0.0005, dec * 0.6), 0, 0.4)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.01, 0.0003, 0.004, 1.0, rng), f * 1.5, f, f), 0, 0.3)
	return b


## Spawn (~0.6 s): icy "plop" onto the floor + crystalline shimmer.
func _gen_rutschkugel_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.sweep(0.12, 260.0 + 20.0 * v, 110.0, 0, 0.002, 0.05), 0, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.025, 1.0, rng), 2500.0, 1500.0, 1500.0), 0, 0.3)
	for i in 5:
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2600.0, 4200.0), 0.05), int((0.08 + 0.06 * i) * R), 0.18)
	return Synth.fade_tail(b, 0.03)


## Tell (0.7 s, "Andrehen"): ice grinding/crunching that speeds up and rises (wind-up).
func _gen_rutschkugel_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.68)
	var t := 0.0
	while t < 0.64:
		var k := t / 0.68
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.001, 0.012, 1.0, rng), 900.0 + 2200.0 * k, 700.0, 900.0), int(t * R), 0.25 + 0.3 * k)
		t += lerpf(0.07, 0.02, k) * rng.randf_range(0.7, 1.3) * (1.0 + 0.08 * v)
	Synth.mix_into(b, Synth.sweep(0.66, 70.0, 140.0, 2, 0.4, 0.03), 0, 0.3)   # rising low spin
	return Synth.fade_tail(b, 0.01)


## Roll (one-shot, ~1.2 s = the 1.1 s dash): icy rumble + fast crackle, fades as it stops.
## (loop_start("rk_roll", node) uses the scoop_roll_loop bed instead, node-bound / freed-safe.)
func _gen_rutschkugel_roll(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.2)
	var n := b.size()
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.06
		var e := minf(k / 0.05, 1.0) * (1.0 - k) * (1.0 - k)
		b[i] += (lp * 1.4 * (0.7 + 0.3 * sin(TAU * (18.0 + 4.0 * v) * float(i) / R))) * e
	var t := 0.0
	while t < 1.05:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.012, 0.0005, 0.005, 1.0, rng), rng.randf_range(3000.0, 6000.0), 3000.0, 2500.0), int(t * R), 0.25 * (1.0 - t))
		t += rng.randf_range(0.015, 0.04)
	return Synth.fade_tail(b, 0.05)


## Bounce (wall): glassy "klonk" – hard ice knock + bright ping.
func _gen_rutschkugel_bounce(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.4)
	Synth.mix_into(b, Synth.sweep(0.08, 320.0 + 30.0 * v, 140.0, 0, 0.001, 0.03), 0, 0.6)
	Synth.mix_into(b, _ice_ping(rng, [1760.0, 1975.0, 1568.0][v % 3], 0.09), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.015, 1.0, rng), 4000.0, 2500.0, 3000.0), 0, 0.3)
	return Synth.fade_tail(b, 0.03)


## Hit: icy thunk + small crack.
func _gen_rutschkugel_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.18)
	Synth.mix_into(b, Synth.sweep(0.06, 420.0 + 40.0 * v, 220.0, 0, 0.001, 0.02), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.015, 1.0, rng), 3500.0, 2200.0, 2500.0), 0, 0.4)
	Synth.mix_into(b, _ice_ping(rng, 2800.0 + 200.0 * v, 0.03), 0, 0.15)
	return Synth.fade_tail(b, 0.02)


## Die (~0.9 s): shatters into ice shards – crack, burst, cascade of falling shard tinkles.
func _gen_rutschkugel_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.0005, 0.06, 1.0, rng), 3000.0, 1200.0, 3000.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.18, 180.0 + 15.0 * v, 55.0, 0, 0.001, 0.06), 0, 0.6)
	for i in 14:
		var at := 0.03 + 0.05 * i + rng.randf_range(0.0, 0.03)
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2000.0, 5200.0) * (1.0 - 0.02 * i), 0.05), int(at * R), 0.22 * (1.0 - 0.05 * i))
	return Synth.fade_tail(b, 0.04)


## ---- Versus power-ups (Core player.powerup) -----------------------------------------------------
## Turbo pickup (~0.8 s): engine-like saw riser that "howls" up + whoosh + small exhaust pop. Pid pitch at runtime.
func _gen_powerup_turbo(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	var f0: float = [110.0, 123.0, 98.0][v % 3]
	var n := int(0.55 * R)
	var ph := 0.0
	var ph2 := 0.0
	var tone := PackedFloat32Array()
	tone.resize(n)
	for i in n:
		var k := float(i) / n
		var f := f0 * pow(6.0, k * k)
		ph = fmod(ph + f / R, 1.0)
		ph2 = fmod(ph2 + f * 1.5 / R, 1.0)
		var e := minf(k / 0.1, 1.0) * (1.0 - maxf(k - 0.85, 0.0) / 0.15)
		tone[i] = tanh((Synth.osc(3, ph) * 0.6 + Synth.osc(1, ph2, 0.3) * 0.3) * 1.8) * e
	Synth.mix_into(b, tone, 0, 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.3, 0.25, 1.0, rng), 600.0, 5000.0, 1500.0), int(0.15 * R), 0.45)   # whoosh
	Synth.mix_into(b, Synth.sweep(0.08, 180.0, 60.0, 0, 0.001, 0.03), int(0.55 * R), 0.45)   # exhaust pop
	return Synth.fade_tail(b, 0.04)


## Shield on (~0.9 s): warm energy swell (detuned major chord, slow attack) + glass ping on top.
func _gen_powerup_schild(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var r: int = 57 + [0, 2, -3][v % 3]
	Synth.mix_into(b, _soft_pad([float(r), float(r + 4), float(r + 7), float(r + 12)], int(0.85 * R), 0.35, 0.4), 0, 0.55)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.35, 0.1, 1.0, rng), 800.0, 3000.0, 600.0), 0, 0.2)
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 31), 0.5, 0.18), int(0.36 * R), 0.22)
	Synth.mix_into(b, Synth.sweep(0.05, Synth.midi_hz(r + 43), Synth.midi_hz(r + 43), 0, 0.001, 0.02), int(0.36 * R), 0.1)
	return Synth.fade_tail(b, 0.05)


## Shield break (~0.7 s): glass shatter (pings + crack) + energy collapse (pad sweeping down, filtered).
func _gen_shield_break(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.0005, 0.04, 1.0, rng), 4500.0, 2500.0, 3500.0), 0, 0.55)
	for i in 9:
		Synth.mix_into(b, Synth.sweep(0.08, rng.randf_range(2500.0, 6000.0), 2000.0, 0, 0.0005, 0.03), int((0.01 + 0.035 * i + rng.randf_range(0.0, 0.02)) * R), 0.2)
	var f := Synth.midi_hz(69 + [0, 2, -3][v % 3])
	Synth.mix_into(b, Synth.sweep(0.55, f, f * 0.3, 2, 0.005, 0.3), 0, 0.35)
	Synth.mix_into(b, Synth.sweep(0.55, f * 1.26, f * 0.38, 2, 0.005, 0.3), 0, 0.2)
	Synth.mix_into(b, Synth.sweep(0.15, 140.0, 45.0, 0, 0.001, 0.06), 0, 0.4)
	return Synth.fade_tail(b, 0.04)


## Turbo active loop (~1.7 s): soft high engine whine + air rush (whole-cycle terms -> seamless).
func _turbo_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var L := float(n) / R
	var f1 := roundf(220.0 * L) / L
	var f2 := roundf(331.0 * L) / L
	var wob := roundf(7.0 * L) / L
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / R
		var r := rng.randf_range(-1.0, 1.0)
		lp += (r - lp) * 0.3
		hp = r - lp
		out[i] += (sin(TAU * f1 * t) * 0.3 + sin(TAU * f2 * t) * 0.15) * (0.8 + 0.2 * sin(TAU * wob * t)) + hp * 0.25


## Shield active loop (~1.7 s): quiet warm hum + slow shimmer.
func _schild_bed(out: PackedFloat32Array, _rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var L := float(n) / R
	var f1 := roundf(220.0 * L) / L
	var f2 := roundf(277.2 * L) / L
	var f3 := roundf(330.0 * L) / L
	var sh := roundf(2.0 * L) / L
	for i in n:
		var t := float(i) / R
		out[i] += (sin(TAU * f1 * t) * 0.4 + sin(TAU * f2 * t) * 0.25 + sin(TAU * f3 * t) * 0.2) * (0.7 + 0.3 * sin(TAU * sh * t)) + sin(TAU * f3 * 4.0 * t) * 0.05 * (0.5 + 0.5 * sin(TAU * sh * 2.0 * t))


## ---- Daily challenge modifier stingers (built in C / A minor, transposed to the music key at runtime) ----
func _gen_mod_eiszeit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	var gl := [72, 76, 79, 83, 84, 88, 91, 95, 96]
	for i in gl.size():
		Synth.mix_into(b, _celesta(Synth.midi_hz(gl[i]), 0.6), int(i * 0.045 * R), 0.2)
	for n in [84, 88, 91, 95]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 0.9, 0.4), int(0.42 * R), 0.09)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.0, 0.3, 0.5, 1.0, rng), 7000.0, 9000.0, 3000.0), int(0.2 * R), 0.12)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_nachtschicht(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.5)
	var org := PackedFloat32Array()
	var n := int(1.3 * R)
	org.resize(n)
	var notes := [45, 57, 60, 64]
	for i in n:
		var t := float(i) / R
		var e := minf(t / 0.06, 1.0) * minf(float(n - i) / (0.3 * R), 1.0)
		var v := 0.0
		for m in notes:
			var f := Synth.midi_hz(m)
			v += sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)
		org[i] = v * e * (0.85 + 0.15 * sin(TAU * 5.5 * t)) / 7.0
	Synth.mix_into(b, Synth.resonate(org, 900.0, 700.0, 900.0), 0, 0.6)   # muffled
	Synth.mix_into(b, org, 0, 0.2)
	for k in 2:   # owl "huu-huu"
		var o := Synth.sweep(0.22 if k == 0 else 0.4, 440.0, 392.0, 0, 0.04, 0.12)
		Synth.mix_into(b, o, int((0.5 + 0.32 * k) * R), 0.25)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.1, 0.15, 1.0, rng), 300.0, 200.0, 200.0), 0, 0.1)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_glaskanone(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.3)
	for i in 3:   # glasses clink
		Synth.mix_into(b, _bell(Synth.midi_hz([88, 91, 96][i]), 0.4, 0.12), int(i * 0.09 * R), 0.22)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.008, 1.0, rng), 5000.0, 4000.0, 3000.0), int(i * 0.09 * R), 0.2)
	var at := int(0.42 * R)   # cannon
	Synth.mix_into(b, Synth.sweep(0.5, 90.0, 32.0, 0, 0.002, 0.2), at, 0.85)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.25, rng), at, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.01, 0.3, 1.0, rng), 6000.0, 3000.0, 4000.0), at + int(0.05 * R), 0.15)   # glass rain
	return Synth.fade_tail(b, 0.08)


func _gen_mod_dauerhicks(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	var deg := [60, 64, 67, 72]
	for voice in 4:   # 4-voice hiccup canon, each voice 3 hiccups, entries 0.12 s apart
		for k in 3:
			var f := Synth.midi_hz(deg[voice] + [0, 7, 12][k])
			var at := 0.12 * voice + 0.3 * k
			Synth.mix_into(b, Synth.sweep(0.08, f * 0.7, f * 1.6, 1, 0.002, 0.03, 0.3), int(at * R), 0.22)
			Synth.mix_into(b, _musicbox(f, 0.3), int(at * R), 0.08)
	Synth.mix_into(b, Synth.sweep(0.12, 150.0, 50.0, 0, 0.001, 0.05), int(1.05 * R), 0.4)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_turbo(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.25)
	Synth.mix_into(b, _gen_powerup_turbo(rng, 0), 0, 0.7)
	for n in [60, 64, 67, 72]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(0.45 * R), true), int(0.62 * R), 0.13)
	Synth.mix_into(b, Synth.sweep(0.2, 140.0, 45.0, 0, 0.002, 0.08), int(0.62 * R), 0.5)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_gurkenregen(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	var sc := [84, 81, 79, 76, 74, 72, 69, 67, 64, 62, 60, 57]
	for i in sc.size():   # pickle "plopp" cascade (descending A minor pentatonic), slightly wet
		var f := Synth.midi_hz(sc[i])
		var at := 0.07 * i + rng.randf_range(0.0, 0.02)
		Synth.mix_into(b, Synth.sweep(0.07, f * 0.6, f, 0, 0.002, 0.03), int(at * R), 0.35)
		Synth.mix_into(b, _water_pluck(f, int(0.15 * R)), int(at * R), 0.12)
	Synth.mix_into(b, Synth.sweep(0.15, 300.0, 120.0, 0, 0.002, 0.06), int(0.9 * R), 0.4)   # final big plopp
	return Synth.fade_tail(b, 0.08)


func _gen_mod_generic(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, _bell(Synth.midi_hz(72), 0.9, 0.35), 0, 0.25)
	for n in [60, 64, 67, 72]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(0.4 * R), true), int(0.15 * R), 0.13)
	return Synth.fade_tail(b, 0.08)


## ---- Zapfen-Möwe + Eiszapfen (eisdiele / versus hazard) ---------------------------------------------
## Gull screech "kyaah": nasal saw/pulse with an arched pitch contour + flutter, band-passed.
func _gull(f0: float, dur: float, peak: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := f0 * (1.0 + peak * sin(PI * minf(k * 1.3, 1.0))) * (1.0 - 0.25 * maxf(k - 0.6, 0.0)) * (1.0 + 0.03 * sin(TAU * 28.0 * t))
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.015, 1.0) * minf(float(n - i) / (0.06 * R), 1.0)
		b[i] = (Synth.osc(1, ph, 0.18) * 0.6 + Synth.osc(3, ph) * 0.4 + rng.randf_range(-0.15, 0.15)) * e
	return Synth.resonate(b, 2600.0, 2200.0, 1800.0)


## Wing flaps: soft low air thumps.
func _flaps(rng: RandomNumberGenerator, count: int, gap: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(count * gap + 0.12)
	for i in count:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.09, 0.01, 0.05, 1.0, rng), 500.0, 250.0, 400.0), int(i * gap * R), 0.7)
	return b


## Spawn (~0.8 s): screech "kyaah-ka" + wing flaps.
func _gen_zapfenmoewe_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var f: float = [1050.0, 1180.0, 960.0][v % 3]
	Synth.mix_into(b, _gull(f, 0.38, 0.45, rng), 0, 0.55)
	Synth.mix_into(b, _gull(f * 1.1, 0.16, 0.3, rng), int(0.44 * R), 0.4)
	Synth.mix_into(b, _flaps(rng, 4, 0.13), int(0.1 * R), 0.4)
	return Synth.fade_tail(b, 0.03)


## Tell (0.45 s, dive): descending whistle (wind over wings) + short urgent squawk at the start.
func _gen_zapfenmoewe_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.45)
	var f: float = [2400.0, 2600.0, 2200.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.43, f, f * 0.45, 0, 0.03, 0.4), 0, 0.3)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.43, 0.05, 0.35, 1.0, rng), 3500.0, 1200.0, 900.0), 0, 0.35)
	Synth.mix_into(b, _gull(f * 0.5, 0.1, 0.2, rng), 0, 0.3)
	return Synth.fade_tail(b, 0.01)


## Hit: feather puff + small squawk.
func _gen_zapfenmoewe_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.25)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.003, 0.06, 1.0, rng), 1800.0, 900.0, 1600.0), 0, 0.6)
	Synth.mix_into(b, _gull([1300.0, 1450.0, 1200.0][v % 3], 0.09, 0.15, rng), int(0.03 * R), 0.35)
	return Synth.fade_tail(b, 0.02)


## Die (~1.0 s): falling screech + feather burst + ice breaking (the carried icicle shatters).
func _gen_zapfenmoewe_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.0)
	var f: float = [1100.0, 1250.0, 1000.0][v % 3]
	var sc := _gull(f, 0.6, 0.35, rng)
	for i in sc.size():   # pitch already arched; add a droop in level/brightness
		sc[i] *= 1.0 - 0.5 * float(i) / sc.size()
	Synth.mix_into(b, sc, 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.002, 0.1, 1.0, rng), 1600.0, 800.0, 1500.0), 0, 0.4)
	var at := int(0.35 * R)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.15, 0.0005, 0.05, 1.0, rng), 3500.0, 1500.0, 3000.0), at, 0.5)
	for i in 8:
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2200.0, 5000.0), 0.05), at + int((0.02 + 0.045 * i) * R), 0.18)
	return Synth.fade_tail(b, 0.04)


## Icicle tell (~0.9 s, from above): high glassy creaking/cracking that gets denser + a thin falling whistle at the end.
func _gen_eiszapfen_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.92)
	var t := 0.0
	while t < 0.7:
		var k := t / 0.7
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(3200.0, 5500.0) + 300.0 * v, 0.03), int(t * R), 0.1 + 0.15 * k)
		if rng.randf() < 0.35:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.006, 1.0, rng), 4500.0, 3000.0, 2500.0), int(t * R), 0.15 + 0.2 * k)
		t += lerpf(0.11, 0.035, k) * rng.randf_range(0.7, 1.3)
	Synth.mix_into(b, Synth.sweep(0.25, 3400.0, 1500.0, 0, 0.02, 0.2), int(0.66 * R), 0.12)   # falls
	return Synth.fade_tail(b, 0.01)


## Icicle impact: sharp crack + glass shatter + shard tinkles, short low thud.
func _gen_eiszapfen_impact(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.1, 0.0003, 0.035, 1.0, rng), 4200.0, 2000.0, 3500.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.12, 220.0 + 20.0 * v, 70.0, 0, 0.001, 0.04), 0, 0.5)
	for i in 7:
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2500.0, 5800.0), 0.04), int((0.02 + 0.05 * i + rng.randf_range(0.0, 0.02)) * R), 0.2 * (1.0 - 0.08 * i))
	return Synth.fade_tail(b, 0.03)


## ---- Versus music (versus_s0..s2) -----------------------------------------------------------------
## Competitive duel loop, A minor (stingers need no transpose), 176 BPM (STEP = 16th), 8 bars
## Am Am F G Am Am F E. s0 = neutral (kick 4/4, backbeat snare+clap, offbeat hats, driving saw octave
## bass, brass stabs), s1 = someone leads (+16th hats, "hic" square-lead duel riff, ghost snares, fill),
## s2 = match point (+16th bass, extra kicks, open hats, lead doubled, crash, riser into the loop).
## Same tempo/length for all three -> bar-synced switches keep the groove.
func _song_versus(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, lvl: int) -> void:
	var roots := [45, 45, 41, 43, 45, 45, 41, 40]
	var minor := [true, true, false, false, true, true, false, false]
	var riff_a := [0, -99, 0, 3, -99, 5, -99, 3, 7, -99, 5, 3, 0, -99, -2, -99]
	var riff_b := [0, -99, 12, -99, 10, -99, 7, -99, 8, -99, 7, 5, 3, -99, 5, -99]
	var kick := _kick()
	for bar in 8:
		var off: int = bar * 16 * STEP
		var r: int = roots[bar]
		var third := 3 if minor[bar] else 4
		# drums
		for s in [0, 4, 8, 12]:
			Synth.mix_wrap(out, kick, off + s * STEP, 0.42)
		if lvl >= 2 and bar % 2 == 1:
			Synth.mix_wrap(out, kick, off + 14 * STEP, 0.32)
			Synth.mix_wrap(out, kick, off + 7 * STEP, 0.22)
		for s in [4, 12]:
			Synth.mix_wrap(out, _snare(rng), off + s * STEP, 0.3)
			Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.09, 0.001, 0.03, 1.0, rng), 1500.0, 1100.0, 900.0), off + s * STEP, 0.16)   # clap
		if lvl >= 1 and bar % 2 == 1:
			Synth.mix_wrap(out, _snare(rng), off + 15 * STEP, 0.1)
		if (lvl >= 1 and bar == 7) or (lvl >= 2 and bar == 3):
			for s in range(8, 16):
				Synth.mix_wrap(out, _snare(rng), off + s * STEP, 0.08 + 0.025 * float(s - 8))
		for s in 16:
			if lvl >= 1:
				Synth.mix_wrap(out, _hat(rng, 0.012), off + s * STEP, 0.08 if s % 4 == 2 else 0.045)
			elif s % 4 == 2:
				Synth.mix_wrap(out, _hat(rng, 0.015), off + s * STEP, 0.08)
		if lvl >= 2:
			for s in [2, 6, 10, 14]:
				Synth.mix_wrap(out, _hat(rng, 0.06), off + s * STEP, 0.05)
			if bar % 4 == 0:
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(1.2, 0.002, 0.45, 1.0, rng), 7000.0, 5000.0, 4000.0), off, 0.11)   # crash
			if bar == 7:   # riser into the loop start
				Synth.mix_wrap(out, Synth.sweep(float(16 * STEP) / Synth.RATE, Synth.midi_hz(57), Synth.midi_hz(81), 3, 0.5, 4.0), off, 0.035)
		# bass: saw octaves (8ths; 16ths at match point)
		var bstep := 1 if lvl >= 2 else 2
		for s in range(0, 16, bstep):
			var n: int = r - 12 + (12 if (s / bstep) % 2 == 1 else 0)
			Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n), bstep * STEP - 120, 3, 0.5, false), off + s * STEP, 0.2 if s % 4 == 0 else 0.15)
		# brass stabs (syncopated)
		var stabs := [0, 3, 6] if lvl == 0 else [0, 3, 6, 10]
		for i in stabs.size():
			for n in [r + 12, r + 12 + third, r + 19]:
				Synth.mix_wrap(out, _trumpet(Synth.midi_hz(n), int(STEP * (1.8 if i == 0 else 1.2))), off + int(stabs[i]) * STEP, 0.075 if i == 0 else 0.055)
		# duel riff ("hic" square lead), call (bars 0/4) + answer (1/5), shifted with the chord
		if lvl >= 1:
			var riff: Array = riff_a if bar % 2 == 0 else riff_b
			for s in 16:
				if int(riff[s]) == -99:
					continue
				var o: int = int(riff[s])
				if not minor[bar] and (o == 3 or o == 10):
					o += 1
				var n: int = 57 + (r - 45) + o
				var hic := s == 0 or s == 8
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n), STEP * 2 - 150, 1, 0.25, hic), off + s * STEP, 0.075)
				if lvl >= 2:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n + 12), STEP * 2 - 150, 1, 0.125, false), off + s * STEP, 0.035)


## ---- tutorial hint blip ----------------------------------------------------------------------------
## Short friendly two-note "bloop" (soft sine + triangle, slight scoop into pitch) + tiny sparkle, in C
## pentatonic (runtime transposes to the music key). v0 C5-G5, v1 D5-A5, v2 E5-C6; ~0.3 s, soft attack.
func _gen_tutorial_hint(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var pairs := [[72, 79], [74, 81], [76, 84]]
	var pr: Array = pairs[v % pairs.size()]
	var b := Synth.buf(0.34)
	for i in 2:
		var f := Synth.midi_hz(float(pr[i]))
		var at := int(i * 0.075 * R)
		Synth.mix_into(b, Synth.sweep(0.16, f * 0.97, f, 0, 0.004, 0.06), at, 0.5 if i == 0 else 0.6)
		Synth.mix_into(b, Synth.sweep(0.12, f * 0.97, f, 2, 0.004, 0.035), at, 0.12)
	Synth.mix_into(b, _bell(Synth.midi_hz(float(pr[1]) + 12.0), 0.18, 0.05), int(0.08 * R), 0.07)
	return Synth.fade_tail(b, 0.03)


## ---- Game over extras / versus end screen / boss telegraph -------------------------------------
## "NEUER REKORD!" (~1.6 s, layered on stats_done v1): rubber-stamp thump, cymbal swell, trumpet
## triad up to a held major chord, music-box glitter run. C major like stats_done (E/A dings).
func _gen_go_record(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.7)
	Synth.mix_into(b, Synth.sweep(0.25, 110.0, 45.0, 0, 0.002, 0.08), 0, 0.7)   # stamp body
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.0005, 0.02, 1.0, rng), 1800.0, 900.0, 1200.0), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.35, 0.12, 1.0, rng), 6000.0, 9000.0, 5000.0), 0, 0.18)   # swell
	var arp := [72, 76, 79]
	for i in arp.size():
		Synth.mix_into(b, _trumpet(Synth.midi_hz(arp[i]), int(0.12 * R)), int((0.08 + 0.1 * i) * R), 0.26)
	for n in [72, 76, 79, 84]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(1.0 * R), true), int(0.38 * R), 0.09)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.1, 0.002, 0.5, 1.0, rng), 8000.0, 6000.0, 5000.0), int(0.38 * R), 0.16)
	for i in 6:
		Synth.mix_into(b, _musicbox(Synth.midi_hz([84, 88, 91, 96, 100, 103][i]), 0.35), int((0.42 + 0.055 * i) * R), 0.16)
	return Synth.fade_tail(b, 0.08)


## MVP crown / podium crown (~0.9 s): glassy "pling-pling" up a fifth + shimmer, register follows the
## player's hiccup voice (v = pid).
func _gen_go_mvp(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var hp: float = HICKS_PITCH[v % HICKS_PITCH.size()]
	var tr := clampi(int(round(6.0 * log(hp) / log(2.0))), -5, 5)
	Synth.mix_into(b, _bell(Synth.midi_hz(84 + tr), 0.7, 0.35), 0, 0.35)
	Synth.mix_into(b, _bell(Synth.midi_hz(91 + tr), 0.8, 0.4), int(0.09 * R), 0.4)
	Synth.mix_into(b, _celesta(Synth.midi_hz(96 + tr), 0.5), int(0.16 * R), 0.18)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.05, 0.25, 1.0, rng), 9000.0, 7000.0, 4000.0), int(0.08 * R), 0.1)
	return Synth.fade_tail(b, 0.06)


## Versus draw end screen (~2.3 s, Music bus instead of the winner fanfare): short drum roll that
## fizzles, two deflated tuba/bassoon "wah-wah" steps down, then a hopeful "nochmal?" question up
## (A minor like the versus music), woodblock button.
func _gen_versus_match_draw(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.4)
	for i in 9:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.001, 0.02, 1.0, rng), 2500.0, 2000.0, 2500.0), int(i * 0.05 * R), 0.2 - 0.012 * i)
	Synth.mix_into(b, _tuba(Synth.midi_hz(45), int(0.38 * R)), int(0.5 * R), 0.4)
	Synth.mix_into(b, _bassoon(Synth.midi_hz(57), int(0.38 * R)), int(0.5 * R), 0.25)
	Synth.mix_into(b, _tuba(Synth.midi_hz(44), int(0.6 * R)), int(0.92 * R), 0.4)
	Synth.mix_into(b, _bassoon(Synth.midi_hz(56), int(0.6 * R)), int(0.92 * R), 0.25)
	Synth.mix_into(b, Synth.sweep(0.5, Synth.midi_hz(56), Synth.midi_hz(54), 2, 0.05, 0.3), int(0.92 * R), 0.1)
	for i in 3:   # "noch-mal?" rising
		Synth.mix_into(b, _marimba(Synth.midi_hz([69, 72, 76][i]), int(0.3 * R)), int((1.6 + 0.13 * i) * R), 0.4)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(83), 0.5), int(1.99 * R), 0.25)
	Synth.mix_into(b, _woodblock(true), int(2.15 * R), 0.25)
	return Synth.fade_tail(b, 0.06)


## Podium block lands (~0.45 s): short whoosh into a wooden stage thump; v0 last places (low, dry),
## v1 2nd place, v2 winner (bigger, + low boom).
func _gen_vs_podium(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.14, 0.11, 0.02, 1.0, rng), 700.0, 2400.0 + 400.0 * v, 900.0), 0, 0.3)
	var at := int(0.12 * R)
	var f: float = [140.0, 175.0, 210.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.2, f * 1.4, f * 0.6, 0, 0.001, 0.06), at, 0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.09, 0.0005, 0.03, 1.0, rng), 1100.0, 700.0, 600.0), at, 0.5)
	Synth.mix_into(b, _woodblock(v == 2), at, 0.25)
	if v == 2:
		Synth.mix_into(b, Synth.sweep(0.35, 80.0, 40.0, 0, 0.002, 0.15), at, 0.6)
	return Synth.fade_tail(b, 0.03)


## Boss attack telegraph (~0.85 s = TELL_TIME, ends where the attack starts): warning riser + pulsing
## alarm that accelerates. v0 generic (spasm/spout/steam), v1 slam (heavy sub-riser + target-lock
## clicks), v2 inhale/suck (air sucked inward, falling noise).
func _gen_boss_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var base: float = [220.0, 110.0, 330.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.85, base, base * 2.0, 3, 0.25, 0.6), 0, 0.22)
	var t := 0.0
	var gap := 0.2
	while t < 0.78:   # accelerating alarm pips
		Synth.mix_into(b, Synth.sweep(0.05, base * 4.0, base * 4.2, 1, 0.002, 0.02, 0.3), int(t * R), 0.22)
		t += gap
		gap = maxf(gap * 0.72, 0.05)
	if v == 1:
		Synth.mix_into(b, Synth.sweep(0.85, 40.0, 75.0, 0, 0.3, 0.6), 0, 0.6)
		for k in 3:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), 3200.0, 3200.0, 900.0), int((0.05 + 0.06 * k) * R), 0.5)
	elif v == 2:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.85, 0.5, 0.2, 1.0, rng), 4000.0, 600.0, 1500.0), 0, 0.45)
	else:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.85, 0.6, 0.15, 1.0, rng), 900.0, 3500.0, 1500.0), 0, 0.3)
	return Synth.fade_tail(b, 0.02)


## Target lock (~0.45 s): metallic "klack" + two short beeps; v0 slam launch (target fixed),
## v1 whale dive lock (watery, lower).
func _gen_boss_lock(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.45)
	var f: float = 1800.0 if v == 0 else 1100.0
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.01, 1.0, rng), f * 1.6, f * 1.2, 700.0), 0, 0.6)
	Synth.mix_into(b, _bell(f * 0.5, 0.3, 0.08), 0, 0.2)
	for k in 2:
		Synth.mix_into(b, Synth.sweep(0.06, f, f, 1, 0.002, 0.03, 0.4), int((0.1 + 0.11 * k) * R), 0.25)
	if v == 1:
		Synth.mix_into(b, Synth.sweep(0.3, 300.0, 120.0, 0, 0.01, 0.1), int(0.05 * R), 0.35)   # bloop
	return Synth.fade_tail(b, 0.02)


## Boss phase change (game.boss_phase_changed, v = phase-2): the shockwave that shoves everyone away -
## sub drop + body slam at t=0 (hitstop), cracking crust, air-blast whoosh outwards; higher + longer per phase.
func _gen_boss_phase(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var ph := clampi(v, 0, 2)
	var dur := 1.1 + 0.15 * ph
	var b := Synth.buf(dur)
	var f0 := 62.0 + 8.0 * ph
	Synth.mix_into(b, Synth.sweep(0.55 + 0.1 * ph, f0, f0 * 0.5, 0, 0.002, 0.3), 0, 0.85)          # sub drop
	Synth.mix_into(b, Synth.sweep(0.12, 190.0 + 30.0 * ph, 80.0, 0, 0.001, 0.05), 0, 0.5)          # body slam
	Synth.mix_into(b, Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), 0, 0.45)                           # transient
	for k in 3 + ph:                                                                                # crust cracks
		var at := int((0.03 + 0.05 * k + rng.randf_range(0.0, 0.03)) * R)
		var fc := rng.randf_range(1400.0, 2600.0) + 300.0 * ph
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), fc, fc * 0.9, 900.0), at, 0.28)
	var n := int((dur - 0.05) * R)                                                                  # air-blast whoosh
	var w := PackedFloat32Array()
	w.resize(n)
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var cut := lerpf(0.35, 0.04, k)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * cut
		w[i] = lp * pow(1.0 - k, 1.6) * minf(float(i) / (0.03 * R), 1.0)
	Synth.mix_into(b, w, int(0.02 * R), 0.55)
	var rt := 45 + 3 * ph                                                                           # rising minor-third brass hit
	for m in [rt + 12, rt + 15, rt + 19]:
		var f := Synth.midi_hz(m)
		Synth.mix_into(b, Synth.sweep(0.5 + 0.1 * ph, f * 0.97, f, 1, 0.004, 0.25, 0.35), int(0.04 * R), 0.09)
	return Synth.fade_tail(b, 0.05)


## ---- Doenermann: Doenerspiess-Rotation (diaphragm_boss P.SPIESS) ----------------------------------
## boss_spiess (Start der Rotation): Messer-Schliff am Spiess (resonantes Rauschen glissando hoch), schwerer
## Luftzug, Grillmotor springt an (brummender Saege-Hum, der hochdreht) + zwei Metall-Klacks. v1 = P3 (3 Arme, schneller).
func _gen_boss_spiess(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.5
	var b := Synth.buf(dur)
	var fast := 1.0 + 0.25 * v
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.45, 0.02, 0.2, 0.9, rng), 1800.0, 5200.0 * fast, 600.0), 0, 0.55)   # shhhing
	Synth.mix_into(b, _metal(rng, 920.0 + 120.0 * v, 0.08), int(0.38 * R), 0.35)                                       # klack
	Synth.mix_into(b, _metal(rng, 1240.0 + 120.0 * v, 0.06), int(0.5 * R), 0.25)
	var n := int(0.9 * R)                                                                                              # whoosh
	var w := PackedFloat32Array()
	w.resize(n)
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.3, sin(PI * k))
		w[i] = lp * sin(PI * k) * (0.6 + 0.4 * sin(TAU * 5.0 * fast * k))
	Synth.mix_into(b, w, int(0.3 * R), 0.9)
	var m := int(1.1 * R)                                                                                              # motor spin-up
	var mo := PackedFloat32Array()
	mo.resize(m)
	var ph := 0.0
	for i in m:
		var k := float(i) / m
		var f := lerpf(38.0, 70.0 * fast, sqrt(k))
		ph = fmod(ph + f / R, 1.0)
		mo[i] = (Synth.osc(3, ph) * 0.6 + Synth.osc(1, fmod(ph * 2.0, 1.0)) * 0.2) * minf(k * 6.0, 1.0) * (1.0 - k) * (0.7 + 0.3 * sin(TAU * f * 0.25 * float(i) / R))
	Synth.mix_into(b, Synth.resonate(mo, 300.0, 520.0, 400.0), int(0.35 * R), 0.4)
	Synth.mix_into(b, Synth.sweep(0.25, 90.0, 55.0, 0, 0.003, 0.1), int(0.36 * R), 0.4)
	return Synth.fade_tail(b, 0.08)


## boss_spiess_hit: Spiessarm trifft einen Spieler – Fleisch-Klatsch + Metall-Klong + kurzer Wisch zur Seite.
func _gen_boss_spiess_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.07, 0.001, 0.025, 0.7, rng), 700.0, 420.0, 500.0), 0, 0.9)   # klatsch
	Synth.mix_into(b, Synth.sweep(0.12, 160.0 + 15.0 * v, 70.0, 0, 0.001, 0.05), 0, 0.6)                        # thump
	Synth.mix_into(b, _metal(rng, 610.0 + 70.0 * v, 0.07), int(0.004 * R), 0.32)                                # klong
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.02, 0.06, 0.6, rng), 2400.0, 900.0, 900.0), int(0.04 * R), 0.35)   # wisch
	return Synth.fade_tail(b, 0.05)


## ---- Springen / Ebenen -------------------------------------------------------------------------
## jump: kurzes "hupp" – Sohlen-Abdruck (Tick) + federnder Boing-Aufwaertsgleiter + Stoff-Wisch. Leise, 4 Varianten.
func _gen_jump(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	var f: float = 260.0 * pow(2.0, [0, 2, 4, 7][v % 4] / 12.0)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0005, 0.008, 0.8, rng), 1500.0, 1500.0, 900.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.18, f, f * 2.3, 2, 0.004, 0.08), int(0.01 * R), 0.45)
	Synth.mix_into(b, Synth.sweep(0.18, f * 1.5, f * 3.4, 0, 0.004, 0.06), int(0.012 * R), 0.15)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.16, 0.03, 0.05, 0.5, rng), 1200.0, 3500.0, 1400.0), int(0.02 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## land: v0 leicht (Tapp + Staub), v1 mittel (Plumps + Knie-Federn), v2 schwer (dumpfer Wumms + Staubwolke + Klapper).
## v0-2 light/medium/heavy, v3-5 alternates (other body pitch + scuff colour) so repeated landings rotate.
func _gen_land(rng: RandomNumberGenerator, v_in: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var v: int = v_in % 3
	var alt: int = v_in / 3
	var b := Synth.buf(0.35 + 0.15 * v)
	var low: float = [150.0, 110.0, 75.0][v] * (0.88 if alt == 1 else 1.0)
	Synth.mix_into(b, Synth.sweep(0.08 + 0.05 * v, low * 1.6, low, 0, 0.001, 0.035 + 0.03 * v), 0, 0.5 + 0.2 * v)
	var sc: float = 1150.0 if alt == 1 else 900.0
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.012, 0.8, rng), sc, sc * 2.0 / 3.0, 700.0), 0, 0.55)
	Synth.mix_into(b, Synth.noise(0.2 + 0.12 * v, 0.01, 0.06 + 0.04 * v, 0.25, rng), int(0.01 * R), 0.25 + 0.1 * v)
	if v >= 1:
		Synth.mix_into(b, Synth.sweep(0.1, 300.0, 520.0, 2, 0.005, 0.04), int(0.07 * R), 0.12)   # knee spring
	if v == 2:
		for k in 3:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 0.9, rng), 2600.0 + 400.0 * k, 2400.0, 800.0), int((0.06 + 0.05 * k + rng.randf_range(0.0, 0.02)) * R), 0.18)
	return Synth.fade_tail(b, 0.05)


## chili_pickup (aufheben, nicht essen): WARM + AUFSTEIGEND + DUR. Kleiner Knack, warmer Koerperton (Grundton
## eine Oktave tiefer, Dreieck), Dur-Arpeggio 1-3-5-8 hoch aus gefilterten Saege-Plucks (mittig, keine Glasspitzen).
## Kontrast zu water_pickup: tiefer Schwerpunkt (~1 kHz), Kontur hoch, Rhythmus 4 gleichmaessige 16tel.
func _gen_chili_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.45)
	var root: int = 62 + [0, 2, -2][v % 3]
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0005, 0.008, 0.7, rng), 1800.0, 1400.0, 900.0), 0, 0.15)   # knack
	var body := Synth.sweep(0.2, Synth.midi_hz(root - 12), Synth.midi_hz(root - 12) * 1.03, 2, 0.01, 0.07)
	Synth.mix_into(b, body, int(0.01 * R), 0.16)
	var notes := [0, 4, 7, 12]
	for i in notes.size():
		var f := Synth.midi_hz(root + notes[i])
		var at := int((0.02 + 0.055 * i) * R)
		Synth.mix_into(b, Synth.sweep(0.16, f, f, 2, 0.003, 0.07), at, 0.4 + 0.05 * i)   # warm triangle pluck
		Synth.mix_into(b, Synth.sweep(0.12, f * 2.0, f * 2.0, 0, 0.003, 0.04), at, 0.1)
	return Synth.fade_tail(b, 0.04)


## water_pickup: KUEHL + GLASIG + ABSTEIGENDER TROPFEN. Hoher Glas-Ping, zwei fallende Sinus-Tropfen (Quarte
## abwaerts, keine Terz -> neutral/kuehl), am Ende ein tiefer Blubb. Schwerpunkt hoch (~2-3 kHz), Kontur runter,
## Rhythmus: Ping - Tropf - Tropf (lang-kurz-kurz).
func _gen_water_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.48)
	var f0: float = 2093.0 * pow(2.0, [0, 2, -2][v % 3] / 12.0)
	Synth.mix_into(b, _bell(f0, 0.3, 0.09), 0, 0.4)
	Synth.mix_into(b, _bell(f0 * 1.5, 0.2, 0.05), 0, 0.12)
	Synth.mix_into(b, Synth.sweep(0.09, f0 * 0.84, f0 * 0.5, 0, 0.002, 0.035), int(0.13 * R), 0.45)
	Synth.mix_into(b, Synth.sweep(0.09, f0 * 0.63, f0 * 0.38, 0, 0.002, 0.035), int(0.22 * R), 0.4)
	Synth.mix_into(b, Synth.sweep(0.1, 520.0, 240.0, 0, 0.003, 0.04), int(0.31 * R), 0.14)   # blubb
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.001, 0.012, 1.0, rng), 5200.0, 4000.0, 1500.0), int(0.13 * R), 0.08)   # spritz
	return Synth.fade_tail(b, 0.04)


## drop_ping (Drop erscheint, 3D): v0/1 Chili (warmes Dur-Quint-Blip hoch), v2/3 Wasser (Glas-Tropfen runter),
## v4/5 sonst (Gurke/Doener/Powerups: weiches Doppel-Glockerl). Kurz + leise, Sfx hebt die Tonhoehe je Ebene.
func _gen_drop_ping(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	var k := v % 2
	match v / 2:
		0:
			var f := Synth.midi_hz(67 + 2 * k)
			Synth.mix_into(b, Synth.resonate(Synth.sweep(0.1, f, f, 2, 0.003, 0.04), f * 2.5, f * 1.5, f * 1.5), 0, 0.5)
			Synth.mix_into(b, Synth.sweep(0.14, f * 1.5, f * 1.5, 3, 0.003, 0.06), int(0.06 * R), 0.45)
		1:
			var f := 1760.0 * pow(2.0, (2 * k) / 12.0)
			Synth.mix_into(b, _bell(f, 0.2, 0.06), 0, 0.5)
			Synth.mix_into(b, Synth.sweep(0.08, f * 0.6, f * 0.32, 0, 0.002, 0.03), int(0.07 * R), 0.4)
		_:
			var f := Synth.midi_hz(79 + 2 * k)
			Synth.mix_into(b, _bell(f, 0.2, 0.07), 0, 0.35)
			Synth.mix_into(b, _bell(f * 1.335, 0.2, 0.07), int(0.07 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## heartbeat (Low-HP, pro Spieler): lub-dub. Body 70-110 Hz (ueber dem Sub der Musik/Gefahr-Stem) + kurzer
## gedaempfter Haut-Klick fuer kleine Lautsprecher. v = leicht andere Koerper (no-repeat).
func _gen_heartbeat(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	var f: float = [95.0, 102.0, 90.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.12, f * 1.2, f * 0.8, 0, 0.004, 0.045), 0, 0.9)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.001, 0.006, 0.5, rng), 700.0, 500.0, 400.0), 0, 0.25)
	Synth.mix_into(b, Synth.sweep(0.12, f * 1.35, f * 0.95, 0, 0.004, 0.04), int(0.16 * R), 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.001, 0.006, 0.5, rng), 800.0, 600.0, 400.0), int(0.16 * R), 0.15)
	return Synth.fade_tail(b, 0.04)


## stomp (Sprung-Angriff, Core): wuchtiger Bass-Hit beim Aufschlag. v0 kurz/niedrig .. v2 aus grosser Hoehe:
## Sub-Drop + Koerper-Wumms + Boden-Knirschen + Truemmer-Klicks + tiefe Druckwelle.
func _gen_stomp(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.7 + 0.2 * v
	var b := Synth.buf(dur)
	var f0 := 70.0 - 6.0 * v
	Synth.mix_into(b, Synth.sweep(0.45 + 0.15 * v, f0, f0 * 0.45, 0, 0.001, 0.18 + 0.08 * v), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.14, 180.0, 60.0, 0, 0.001, 0.05), 0, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.09, 0.0005, 0.03, 0.9, rng), 900.0, 400.0, 900.0), 0, 0.5)
	Synth.mix_into(b, Synth.noise(0.3 + 0.1 * v, 0.003, 0.1 + 0.04 * v, 0.12, rng), 0, 0.45 + 0.1 * v)
	for k in 2 + 2 * v:
		var fc := rng.randf_range(1800.0, 3400.0)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), fc, fc * 0.9, 700.0), int((0.05 + rng.randf_range(0.0, 0.18 + 0.06 * v)) * R), 0.16)
	return Synth.fade_tail(b, 0.06)


## fall_respawn: Sturz ins Aus + Wiedereinstieg - Slide-Pfeife runter, "plopp" + aufsteigendes Glitzer-Arpeggio.
func _gen_fall_respawn(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.05)
	var n := int(0.38 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f := 1500.0 * pow(0.22, k) * (1.0 + 0.02 * sin(TAU * 7.0 * float(i) / R))
		ph = fmod(ph + f / R, 1.0)
		w[i] = sin(TAU * ph) * minf(k * 20.0, 1.0) * (1.0 - 0.4 * k)
	Synth.mix_into(b, w, 0, 0.35)
	Synth.mix_into(b, Synth.sweep(0.08, 280.0, 900.0, 0, 0.002, 0.04), int(0.42 * R), 0.5)
	Synth.mix_into(b, Synth.noise(0.05, 0.001, 0.015, 0.6, rng), int(0.42 * R), 0.2)
	var notes := [79, 83, 86, 91]
	for i in notes.size():
		Synth.mix_into(b, _bell(Synth.midi_hz(notes[i]), 0.35, 0.12), int((0.5 + 0.06 * i) * R), 0.2)
	return Synth.fade_tail(b, 0.05)


## plat_step: Schritt auf einer Plattform. v0-3 Holz (Nachtmarkt-Kisten: hohles Klopfen),
## v4-7 Metall (Kuechen-Theke: gedaempftes Klonk), v8-11 Eis (Eisdiele: knirschiges Klicken). Kurz + leise.
func _gen_plat_step(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.16)
	var j := rng.randf_range(0.92, 1.08)
	match v / 4:
		0:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.018, 0.8, rng), 420.0 * j, 360.0 * j, 160.0), 0, 0.8)
			Synth.mix_into(b, Synth.sweep(0.07, 190.0 * j, 150.0 * j, 0, 0.001, 0.025), 0, 0.4)
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.004, 1.0, rng), 2200.0, 2200.0, 900.0), 0, 0.25)
		1:
			Synth.mix_into(b, _metal(rng, 520.0 * j, 0.025), 0, 0.35)
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0005, 0.01, 0.9, rng), 1300.0 * j, 1100.0 * j, 500.0), 0, 0.6)
			Synth.mix_into(b, Synth.sweep(0.05, 160.0, 120.0, 0, 0.001, 0.02), 0, 0.3)
		_:
			for k in 3:
				var fc := rng.randf_range(2500.0, 4200.0)
				Synth.mix_into(b, Synth.resonate(Synth.noise(0.012, 0.0003, 0.004, 1.0, rng), fc, fc, 900.0), int(rng.randf_range(0.0, 0.02) * Synth.RATE), 0.45)
			Synth.mix_into(b, Synth.sweep(0.04, 4200.0 * j, 3900.0 * j, 0, 0.001, 0.012), 0, 0.12)
			Synth.mix_into(b, Synth.sweep(0.05, 130.0, 100.0, 0, 0.001, 0.02), 0, 0.35)
	return Synth.fade_tail(b, 0.02)


## ---- Knoedel-Hopser (W3+, springt auf Ebenen) ----------------------------------------------------
## kn_crouch (0,55 s Ansetzen = Ansage): Teig quetscht sich - matschiges Knautschen + angestrengtes,
## steigendes "hnnnng" (Saege durch Mund-Formanten) + kleines Knarzen. Endet kurz vor dem Absprung.
func _gen_kn_crouch(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	var f0 := 130.0 * pow(2.0, [0, 3, -2][v % 3] / 12.0)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.22, 0.01, 0.08, 0.5, rng), 480.0, 260.0, 180.0), 0, 0.6)
	var n := int(0.45 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f := f0 * pow(1.7, k) * (1.0 + 0.03 * sin(TAU * 9.0 * float(i) / R))
		ph = fmod(ph + f / R, 1.0)
		w[i] = (2.0 * ph - 1.0) * minf(k * 8.0, 1.0) * (0.4 + 0.6 * k) * minf((1.0 - k) * 12.0, 1.0)
	Synth.mix_into(b, Synth.resonate(w, 600.0, 900.0, 220.0), int(0.06 * R), 0.5)
	for k in 2:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.001, 0.01, 0.7, rng), 1100.0 + 300.0 * k, 900.0, 300.0), int((0.15 + 0.17 * k) * R), 0.25)
	return Synth.fade_tail(b, 0.03)


## kn_jump: Absprung - federnder Teig-"bwoing" (Sinus 150 -> 520 Hz mit Wabbeln) + Luftzug.
func _gen_kn_jump(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	var f0 := 150.0 * pow(2.0, [0, 2, -3][v % 3] / 12.0)
	var n := int(0.32 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f := f0 * pow(3.4, sqrt(k)) * (1.0 + 0.08 * sin(TAU * 18.0 * float(i) / R) * (1.0 - k))
		ph = fmod(ph + f / R, 1.0)
		w[i] = sin(TAU * ph) * minf(k * 40.0, 1.0) * pow(1.0 - k, 1.5)
	Synth.mix_into(b, w, 0, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.001, 0.015, 0.6, rng), 350.0, 300.0, 200.0), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.04, 0.1, 0.5, rng), 800.0, 2600.0, 1200.0), int(0.02 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## kn_land: matschiger Aufprall - nasser Teig-Klatsch + tiefer Plumps (Bass-Budget) + Schmatz-Blubber.
func _gen_kn_land(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, Synth.sweep(0.25, 95.0 + 8.0 * v, 45.0, 0, 0.001, 0.09), 0, 0.85)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.0008, 0.04, 0.6, rng), 320.0 + 30.0 * v, 220.0, 260.0), 0, 0.9)
	Synth.mix_into(b, Synth.noise(0.06, 0.0005, 0.02, 0.35, rng), 0, 0.35)
	for k in 3 + v:
		Synth.mix_into(b, _bubble(rng, 250.0, 520.0), int((0.06 + 0.05 * k + rng.randf_range(0.0, 0.03)) * R), 0.22)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.15, 0.02, 0.05, 0.4, rng), 700.0, 400.0, 300.0), int(0.08 * R), 0.25)
	return Synth.fade_tail(b, 0.05)


## jump_pad (game.jump_pad_used): Sprungpolster - Feder-Klong beim Eintreten + grosses federndes "BOOO-ING"
## (Sinus mit abklingendem Wabbeln) + Aufwaerts-Sweep (Pfeife + Luftzug), ~0.75 s. v = Tonhoehe.
func _gen_jump_pad(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	var f0: float = 110.0 * pow(2.0, [0, 2, -2][v % 3] / 12.0)
	Synth.mix_into(b, _metal(rng, 380.0 + 40.0 * v, 0.05), 0, 0.25)                                  # spring klong
	Synth.mix_into(b, Synth.sweep(0.08, 140.0, 70.0, 0, 0.001, 0.03), 0, 0.5)                         # pad thump
	var n := int(0.55 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := f0 * pow(4.0, k) * (1.0 + 0.18 * sin(TAU * 22.0 * t) * exp(-t * 6.0))
		ph = fmod(ph + f / R, 1.0)
		w[i] = (sin(TAU * ph) + 0.25 * sin(TAU * 2.0 * ph)) * minf(k * 60.0, 1.0) * pow(1.0 - k, 1.2)
	Synth.mix_into(b, w, int(0.01 * R), 0.6)
	Synth.mix_into(b, Synth.sweep(0.45, 700.0, 2600.0, 0, 0.05, 0.2), int(0.08 * R), 0.12)            # whistle up
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.05, 0.18, 0.6, rng), 600.0, 3200.0, 1300.0), int(0.05 * R), 0.35)
	return Synth.fade_tail(b, 0.05)


## Hoehenwind loop (ambient_wind): two noise bands through a slowly wandering resonant filter (whistle),
## gusts from integer-cycle LFOs (seamless), rendered with pre-roll + equal-power wrap crossfade.
func _wind_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var xf := int(0.6 * R)
	var m := n + xf
	var raw := PackedFloat32Array()
	raw.resize(m)
	var lp := 0.0
	var lp2 := 0.0
	var bp_l := 0.0
	var bp_b := 0.0
	for i in m:
		var k := float(i) / n   # integer cycles over n -> modulation identical at i and i + n
		var gust := 0.55 + 0.25 * sin(TAU * 3.0 * k) + 0.15 * sin(TAU * 5.0 * k + 1.3) + 0.05 * sin(TAU * 11.0 * k + 0.4)
		var x := rng.randf_range(-1.0, 1.0)
		lp += (x - lp) * 0.12
		lp2 += (lp - lp2) * 0.02
		var body := (lp - lp2) * (0.6 + 0.4 * gust)
		var fc := 520.0 + 260.0 * sin(TAU * 2.0 * k + 0.7) + 120.0 * sin(TAU * 7.0 * k)
		var f := 2.0 * sin(PI * fc / R)
		bp_l += f * bp_b
		var hp := x * 0.5 - bp_l - 0.08 * bp_b
		bp_b += f * hp
		raw[i] = body * 0.8 + bp_b * 0.22 * gust * gust
	for i in n:
		if i < xf:
			var a := float(i) / xf
			out[i] += raw[i] * sqrt(a) + raw[n + i] * sqrt(1.0 - a)
		else:
			out[i] += raw[i]


## ---- Grabscher (Kueche, Kriech-Zombie: buddelt sich ein, Erdriss-Ansage, packt Spieler) ----------
## Zombie groan: jittery low glottal saw through two vowel formants (f1/f2 glide a->b), breathy noise,
## pitch curve f0 -> f1 over dur. Shared by spawn/burst/grab/release/die.
func _zgroan(rng: RandomNumberGenerator, dur: float, f0: float, f1: float, va: Vector2, vb: Vector2, breath := 0.35, gurgle := 0.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var ph := 0.0
	var jit := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.004
		var f := lerpf(f0, f1, k) * (1.0 + 0.12 * jit + gurgle * 0.18 * sin(TAU * 23.0 * t))
		ph = fmod(ph + f / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var e := minf(t / 0.05, 1.0) * minf((dur - t) / 0.12, 1.0)
		src[i] = (Synth.osc(3, ph) * (1.0 - breath) + lp * breath * 2.0) * e
	var a := Synth.resonate(src.duplicate(), va.x, vb.x, 120.0)
	var b := Synth.resonate(src, va.y, vb.y, 200.0)
	for i in n:
		a[i] = tanh((a[i] + 0.6 * b[i]) * 1.6)
	return a
