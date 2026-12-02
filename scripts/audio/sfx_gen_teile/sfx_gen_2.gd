extends "res://scripts/audio/sfx_gen_teile/sfx_gen_1.gd"
## Teil 2 von res://scripts/audio/sfx_gen.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx_gen.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

## Generate the float buffer for a variant key (e.g. "boss_v2", "hicks_p1_v4").
func make(key: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	if key.begins_with("hicks_pickle_p"):
		var pp := key.split("_")   # hicks, pickle, pN, vM
		var h := _gen_hicks_pickle(rng, int(pp[2].substr(1)), int(pp[3].substr(1)))
		return Synth.fade_tail(Synth.loudness(Synth.fade_head(h, 0.0005), LOUDNESS_DB.voice, PEAK_CEILING), 0.005)
	if key.begins_with("hicks_p"):
		var parts := key.split("_")   # hicks, pN, vM
		var p := int(parts[1].substr(1))
		var v := int(parts[2].substr(1))
		var h := _gen_hicks(rng, HICKS_PITCH[p % HICKS_PITCH.size()], p, v)
		return Synth.fade_tail(Synth.loudness(Synth.fade_head(h, 0.0005), LOUDNESS_DB.voice, PEAK_CEILING), 0.005)
	var cut := key.rfind("_v")
	var sname := key.substr(0, cut)
	var vv := int(key.substr(cut + 2))
	if not has_method("_gen_" + sname):
		push_warning("SfxGen: no generator for '%s'" % key)
		return Synth.buf(0.05)
	var b: PackedFloat32Array = call("_gen_" + sname, rng, vv)
	Synth.normalize(b)
	Synth.fade_head(b)
	Synth.loudness(b, LOUDNESS_DB[CATEGORY.get(sname, "impact")], PEAK_CEILING)
	return Synth.fade_tail(b)


func make_wav(key: String) -> AudioStreamWAV:
	return Synth.to_wav(make(key))


## FROST-ELITE tell (0.68 s): ice crystals growing – ascending glass chimes accelerating + creaking ice.
func _gen_elite_frost_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.7)
	var notes := [76, 79, 83, 86, 88, 91, 95, 98]
	var t := 0.0
	var gap := 0.11
	var i := 0
	while t < 0.6 and i < notes.size():
		Synth.mix_into(b, _bell(Synth.midi_hz(notes[i] + (1 if v == 1 else 0)), 0.25, 0.08), int(t * R), 0.16 + 0.03 * i)
		t += gap
		gap = maxf(0.05, gap * 0.85)
		i += 1
	var cr := Synth.resonate(Synth.noise(0.68, 0.2, 0.3, 1.0, rng), 1800.0, 5200.0, 600.0)
	for q in cr.size():
		cr[q] *= 0.5 + 0.5 * sin(TAU * 23.0 * float(q) / R)
	Synth.mix_into(b, cr, 0, 0.3)
	Synth.mix_into(b, Synth.sweep(0.68, 2000.0 + 100.0 * v, 4200.0, 0, 0.5, 0.05), 0, 0.05)
	return Synth.fade_tail(b, 0.01)


## FROST-ELITE nova: whoosh outwards, shattering ice, low thump, glassy ring-out.
func _gen_elite_frost(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, Synth.sweep(0.35, 105.0 + 8.0 * v, 40.0, 0, 0.001, 0.13), 0, 0.85)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.005, 0.25, 1.0, rng), 4000.0, 900.0, 1500.0), 0, 0.6)
	for i in 14:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0002, 0.006, 1.0, rng), rng.randf_range(3000.0, 9000.0), 4000.0, 1200.0), int(rng.randf_range(0.0, 0.35) * R), rng.randf_range(0.2, 0.5))
	Synth.mix_into(b, _bell(Synth.midi_hz(95 + [0, 2, -2][v % 3]), 0.8, 0.35), int(0.03 * R), 0.12)
	Synth.mix_into(b, _bell(Synth.midi_hz(88 + [0, 2, -2][v % 3]), 0.8, 0.4), int(0.06 * R), 0.1)
	return Synth.fade_tail(b, 0.05)


## Voiced tone in player p's timbre: f_curve(k 0..1) -> Hz, vowel formants glide (f1a,f2a) -> (f1b,f2b).
func _voiced(rng: RandomNumberGenerator, p: int, dur: float, f_curve: Callable, f1a: float, f2a: float,
		f1b: float, f2b: float, vib_depth := 0.03, vib_rate := 6.0, trem := 0.0, trem_rate := 0.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var vc: Dictionary = PLAYER_VOICES[p % PLAYER_VOICES.size()]
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var ph := 0.0
	var duty: float = (float(vc.duty[0]) + float(vc.duty[1])) * 0.5
	var saw: float = vc.saw
	var rasp: float = vc.rasp
	var odd := false
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f: float = f_curve.call(k) * (1.0 + vib_depth * sin(TAU * vib_rate * t) * minf(t / 0.08, 1.0))
		var prev := ph
		ph = fmod(ph + f / R, 1.0)
		var x := Synth.osc(3, ph) * saw + (Synth.osc(1, ph, duty) - (2.0 * duty - 1.0)) * (1.0 - saw)
		if rasp > 0.0:
			if ph < prev:
				odd = not odd
			x *= 1.0 - rasp * (0.5 if odd else 0.0)
			x += rng.randf_range(-1.0, 1.0) * rasp * 0.25
		var e := minf(t / 0.012, 1.0) * minf((dur - t) / 0.05, 1.0)
		if trem > 0.0:
			e *= 1.0 - trem * (0.5 + 0.5 * sin(TAU * trem_rate * t))
		src[i] = x * e
	var a := Synth.resonate(src, f1a, f1b, 90.0)
	var b := Synth.resonate(src, f2a, f2b, 170.0)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = a[i] + b[i] * 0.6 * float(vc.f2_gain) + src[i] * 0.05
	return Synth.normalize(out, 0.85)


## Emote taunt in player voice. v = 3*player + k.
##   k0 "hic-hic-HUI!": two hiccups + yodel flip (chest -> head voice), "u" -> "i"
##   k1 giggle: 6-7 fast falling "hi-hi-hi" hiccups with breathy gaps
##   k2 raspberry: tongue-out lip trill "pfrrrt" + bubbly "blubb-blubb" + cheeky hic
func _gen_emote(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := (v / 3) % PLAYER_VOICES.size()
	var k := v % 3
	var vc: Dictionary = PLAYER_VOICES[p]
	var mul: float = HICKS_PITCH[p]
	var f0: float = (float(vc.f0[0]) + float(vc.f0[1])) * 0.5 * mul
	var vw: Array = vc.vowels[0]
	var b := Synth.buf(1.25)
	match k:
		0:
			Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul, p, 0.11), 0.6), 0)
			Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul * 1.15, p, 0.11), 0.7), int(0.16 * R))
			var lo := f0 * 1.05
			var hi := f0 * rng.randf_range(1.85, 2.05)
			var fc := func(x: float) -> float:
				if x < 0.2: return lo
				if x < 0.27: return lerpf(lo, hi, smoothstep(0.2, 0.27, x))
				return hi * (1.0 - 0.18 * maxf(0.0, x - 0.8) / 0.2)
			var hui := _voiced(rng, p, 0.6, fc, 320.0 * sqrt(mul), 800.0 * sqrt(mul), float(vw[0]) * 0.9, float(vw[1]) * 1.1, 0.035, 6.5)
			Synth.mix_into(b, hui, int(0.36 * R), 1.0)
		1:
			var at := 0.0
			var cnt := 6 + rng.randi() % 2
			for i in cnt:
				var m := mul * lerpf(1.4, 0.95, float(i) / (cnt - 1)) * rng.randf_range(0.97, 1.03)
				var h := Synth.normalize(_hicks_once(rng, m, p, rng.randf_range(0.055, 0.075)), rng.randf_range(0.55, 0.8))
				Synth.mix_into(b, h, int(at * R))
				Synth.mix_into(b, Synth.noise(0.05, 0.005, 0.03, 0.7, rng), int((at + 0.06) * R), 0.12)   # breath
				at += rng.randf_range(0.075, 0.095)
			# final squeal
			var sq := func(x: float) -> float: return f0 * 1.6 * (1.0 + 0.35 * sin(PI * x))
			Synth.mix_into(b, _voiced(rng, p, 0.22, sq, 300.0, 2600.0, 280.0, 3000.0, 0.06, 14.0), int((at + 0.02) * R), 0.7)
		2:
			var lipf := 85.0 * sqrt(mul)
			var lf := func(x: float) -> float: return lipf * (1.0 + 0.25 * sin(PI * x))
			var rr := _voiced(rng, p, 0.42, lf, 450.0, 1100.0, 380.0, 900.0, 0.08, 9.0, 0.85, 27.0)
			var spit := Synth.noise(0.42, 0.005, 0.3, 0.6, rng)
			for i in spit.size():
				spit[i] *= 0.5 + 0.5 * sin(TAU * 27.0 * float(i) / R)
			Synth.mix_into(b, rr, 0, 0.9)
			Synth.mix_into(b, spit, 0, 0.25)
			var at := int(0.47 * R)
			for i in 3:
				var f := f0 * rng.randf_range(1.2, 1.5) * (1.0 - 0.15 * i)
				Synth.mix_into(b, Synth.sweep(rng.randf_range(0.07, 0.09), f * 1.8, f, 0, 0.003, 0.04), at, 0.7)
				at += int(rng.randf_range(0.08, 0.1) * R)
			Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul * 1.25, p, 0.1), 0.7), at + int(0.03 * R))
	return b


## Whale suck one-shot (~1.6 s): roaring intake whose pitch and band rise, whirlpool swirl, gulp.
func _gen_whale_suck(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.5 + 0.15 * v
	var n := int(dur * R)
	var b := Synth.buf(dur + 0.25)
	var lp := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var ph := 0.0
	var swirl := rng.randf_range(5.0, 8.0)
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * (0.03 + 0.12 * k)
		var fc := (250.0 + 900.0 * k * k) * (1.0 + 0.25 * sin(TAU * swirl * t))
		var r := 0.98
		var y := w * 0.06 + 2.0 * r * cos(TAU * fc / R) * y1 - r * r * y2
		y2 = y1
		y1 = y
		ph = fmod(ph + (45.0 + 60.0 * k) / R, 1.0)
		var e := minf(t / 0.3, 1.0) * minf((dur - t) / 0.08, 1.0)
		b[i] = (lp * 3.0 + y * 0.8 + sin(TAU * ph) * 0.3) * e
	# gulp at the end
	Synth.mix_into(b, Synth.sweep(0.18, 220.0, 70.0, 0, 0.004, 0.07), n - int(0.04 * R), 0.8)
	return b


## Wasabi meets water: hot sizzle + bubbling, then a long sharp "Tssss".
func _gen_whale_steam(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.2 + 0.1 * v
	var b := Synth.buf(dur)
	# sharp hiss: highpassed noise, bright band ~6 kHz, slow decay
	var hiss := Synth.noise(dur - 0.05, 0.015, 0.45, 1.0, rng)
	var prev := 0.0
	for i in hiss.size():
		var x := hiss[i]
		hiss[i] = x - prev
		prev = x
	Synth.mix_into(b, hiss, 0, 0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(dur - 0.1, 0.02, 0.4, 1.0, rng), 5200.0 + 400.0 * v, 6800.0, 1500.0), int(0.03 * R), 0.6)
	# sizzle crackles
	for c in 22:
		var at := rng.randi_range(0, int(0.6 * R))
		for j in 90:
			if at + j < b.size():
				b[at + j] += rng.randf_range(-1.0, 1.0) * exp(-j / 18.0) * 0.5
	# bubbling
	var at2 := int(0.05 * R)
	for q in 6 + v:
		var fb := rng.randf_range(300.0, 650.0)
		Synth.mix_into(b, Synth.sweep(rng.randf_range(0.05, 0.08), fb, fb * 2.3, 0, 0.003, 0.025), at2, 0.35)
		at2 += int(rng.randf_range(0.04, 0.08) * R)
	return b


## Whale surfaces: water surge + splash, then a long whale call (glide up/down, formant, vibrato).
func _gen_whale_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.3)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.25, 0.3, 0.6, rng), 300.0, 900.0, 500.0), 0, 1.4)     # surge
	Synth.mix_into(b, Synth.noise(0.5, 0.005, 0.18, 0.9, rng), int(0.32 * R), 0.6)                           # splash
	var f0: float = rng.randf_range(150.0, 190.0) * float([1.0, 0.85, 1.15][v % 3])
	var dur := 1.6
	var src := PackedFloat32Array()
	src.resize(int(dur * R))
	var ph := 0.0
	for i in src.size():
		var t := float(i) / R
		var k := float(i) / src.size()
		var f: float = f0 * (1.0 + 0.7 * sin(PI * minf(k * 1.3, 1.0))) * (1.0 + 0.015 * sin(TAU * 5.5 * t))
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.15, 1.0) * minf((dur - t) / 0.4, 1.0)
		src[i] = (Synth.osc(3, ph) * 0.4 + sin(TAU * ph) * 0.6) * e
	var call := Synth.resonate(src, 500.0, 800.0, 200.0)
	for i in call.size():
		call[i] = call[i] + src[i] * 0.25
	Synth.mix_into(b, Synth.normalize(call, 0.8), int(0.45 * R), 1.0)
	return b


## Blowhole fountain: pressure "pfff" burst + rising rush + droplets raining down.
func _gen_whale_spout(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.55, 0.01, 0.25, 1.0, rng), 700.0, 2600.0 + 300.0 * v, 900.0), 0, 1.6)
	Synth.mix_into(b, Synth.noise(0.12, 0.001, 0.05, 0.4, rng), 0, 0.6)    # pfff onset
	for d in 26:
		var at := int(rng.randf_range(0.45, 1.5) * R)
		var fd := rng.randf_range(1200.0, 2600.0)
		Synth.mix_into(b, Synth.sweep(0.03, fd, fd * 1.5, 0, 0.001, 0.01), at, rng.randf_range(0.1, 0.25))
	return b


## Rubbery hollow thud + squelch.
func _gen_whale_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.25, 140.0 + 20.0 * v, 60.0, 0, 0.001, 0.08)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.001, 0.04, 0.6, rng), 900.0, 400.0, 300.0), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.1, 320.0, 700.0, 0, 0.004, 0.04), int(0.05 * Synth.RATE), 0.35)   # squish
	return b


## Whale defeated: long sinking moan, big splash, bubbles and a steam tail.
func _gen_whale_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.8)
	var ph := 0.0
	var dur := 1.8
	var f0: float = rng.randf_range(210.0, 250.0) * float([1.0, 0.9, 1.1][v % 3])
	var src := PackedFloat32Array()
	src.resize(int(dur * R))
	for i in src.size():
		var t := float(i) / R
		var k := float(i) / src.size()
		ph = fmod(ph + f0 * (1.0 - 0.6 * k) * (1.0 + 0.02 * sin(TAU * 4.0 * t)) / R, 1.0)
		src[i] = (sin(TAU * ph) * 0.7 + Synth.osc(3, ph) * 0.3) * minf(t / 0.05, 1.0) * (1.0 - k)
	Synth.mix_into(b, Synth.resonate(src, 600.0, 350.0, 220.0), 0, 2.0)
	Synth.mix_into(b, Synth.sweep(0.6, 90.0, 30.0, 0, 0.003, 0.25), int(0.9 * R), 0.9)
	Synth.mix_into(b, Synth.noise(0.8, 0.005, 0.3, 0.9, rng), int(0.9 * R), 0.8)
	var at := int(1.1 * R)
	for q in 9:
		var fb := rng.randf_range(200.0, 500.0)
		Synth.mix_into(b, Synth.sweep(0.07, fb, fb * 2.2, 0, 0.003, 0.025), at, 0.3)
		at += int(rng.randf_range(0.05, 0.12) * R)
	var hiss := Synth.noise(1.0, 0.1, 0.4, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 5000.0, 6000.0, 1800.0), int(1.6 * R), 0.4)
	return b


## Whale dives: heavy plunge splash, sinking gurgle (falling pitch) and receding bubbles.
func _gen_whale_dive(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.7)
	Synth.mix_into(b, Synth.noise(0.45, 0.004, 0.16, 0.9, rng), 0, 0.9)                                     # splash
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.03, 0.35, 0.7, rng), 900.0, 180.0, 300.0), int(0.06 * R), 1.6)   # whoosh down
	Synth.mix_into(b, Synth.sweep(0.6, 160.0 + 15.0 * v, 45.0, 0, 0.01, 0.25), int(0.05 * R), 0.7)           # displacement
	var at := int(0.35 * R)
	for q in 10:
		var fb := rng.randf_range(260.0, 520.0) * (1.0 - 0.05 * q)
		Synth.mix_into(b, Synth.sweep(0.07, fb, fb * 2.0, 0, 0.003, 0.025), at, 0.35 * (1.0 - 0.08 * q))
		at += int(rng.randf_range(0.06, 0.12) * R)
	return b


## Chain zap: electric arc crackle + mains buzz + falling zap sweep (~0.4 s).
func _gen_chain_zap(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.38 + 0.04 * v
	var n := int(dur * R)
	var b := Synth.buf(dur + 0.05)
	var ph := 0.0
	var gate := 1.0
	var prev := 0.0
	var fb := rng.randf_range(90.0, 130.0)
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		if i % 90 == 0:
			gate = 1.0 if rng.randf() < 0.65 - 0.4 * k else 0.15
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		ph = fmod(ph + fb / R, 1.0)
		var buzz := Synth.osc(1, ph, 0.12) * 0.5
		var e := minf(t / 0.002, 1.0) * (1.0 - k) * (1.0 - k)
		b[i] = (hp * 0.9 * gate + buzz * (0.6 + 0.4 * gate)) * e
	Synth.mix_into(b, Synth.sweep(0.14, 3400.0 + 300.0 * v, 700.0, 1, 0.001, 0.05, 0.3), 0, 0.35)
	for c in 6:   # sparks
		var at := int(rng.randf_range(0.0, dur * 0.8) * R)
		Synth.mix_into(b, Synth.noise(0.008, 0.0002, 0.002, 1.0, rng), at, 0.8)
	return b


## Chain chord in C, tones sung by the 4 hiccup voices (P1..P4 timbres), quick hic-arpeggio then held.
## v = length-2: 0 = C+G (fifth), 1 = C-E-G, 2 = Cmaj9 (C-E-G-B-D) + glitter arp. Pitch-shifted at runtime.
func _gen_chain_chord(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var chords := [[60, 67, 72], [60, 64, 67, 72], [60, 64, 67, 71, 74]]
	var notes: Array = chords[clampi(v, 0, 2)]
	var dur: float = [0.9, 1.2, 1.8][clampi(v, 0, 2)]
	var b := Synth.buf(dur + 0.1)
	for i in notes.size():
		var p := i % PLAYER_VOICES.size()
		var vw: Array = PLAYER_VOICES[p].vowels[0]
		var f := Synth.midi_hz(notes[i])
		var at := i * 0.055
		var len_s: float = dur - at
		var fc := func(x: float) -> float: return f * (1.0 + 0.04 * exp(-x * 25.0))
		var tone := _voiced(rng, p, len_s, fc, float(vw[0]) * 1.4, float(vw[1]), float(vw[0]) * 1.4, float(vw[1]) * 1.1, 0.012, 5.5)
		for q in tone.size():   # long fade
			tone[q] *= exp(-float(q) / R / (len_s * 0.6))
		Synth.mix_into(b, tone, int(at * R), 0.5)
		Synth.mix_into(b, Synth.normalize(_hicks_once(rng, f / 180.0, p, 0.07), 0.35), int(at * R))   # hic onset
		Synth.mix_into(b, _bell(f * 2.0, 0.8, 0.35), int(at * R), 0.12)
	if v >= 2:   # glitter arp
		var arp := [84, 88, 91, 95, 98, 100, 103, 107]
		for k in arp.size():
			Synth.mix_into(b, _bell(Synth.midi_hz(arp[k]), 0.35, 0.12), int((0.25 + k * 0.06) * R), 0.18)
	return b


## Revive: rising hiccup arpeggio (all four voices hand it up) over a warm pad swell, in C.
func _gen_revive(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var arps := [[60, 64, 67, 72], [60, 62, 64, 67, 72], [55, 60, 64, 67, 72]]
	var arp: Array = arps[clampi(v, 0, 2)]
	var dur := 1.05
	var b := Synth.buf(dur + 0.05)
	# pad: C major (+ octave), detuned sine pairs with soft 2nd/3rd harmonics, slow swell
	var pad := [48, 55, 60, 64, 67] if v != 2 else [48, 52, 55, 60, 67]
	var n := int(dur * R)
	var padb := PackedFloat32Array()
	padb.resize(n)
	for m in pad:
		var f := Synth.midi_hz(m)
		for det in [0.997, 1.003]:
			var ph := rng.randf() * TAU
			var w: float = TAU * f * float(det) / R
			for i in n:
				var x: float = ph + w * i
				padb[i] += (sin(x) + 0.25 * sin(2.0 * x) + 0.08 * sin(3.0 * x)) * 0.1
	for i in n:
		var t := float(i) / R
		var env := smoothstep(0.0, 0.55, t) * clampf((dur - t) / 0.35, 0.0, 1.0)
		padb[i] *= env * (0.8 + 0.2 * sin(TAU * 4.5 * t))   # gentle shimmer
	Synth.mix_into(b, padb, 0, 0.55)
	# hiccup arp: each note a tiny pitched hic + bell glint, rising
	var step := 0.68 / float(arp.size())
	for k in arp.size():
		var f := Synth.midi_hz(arp[k])
		var pl := k % PLAYER_VOICES.size()
		var hic := Synth.normalize(_hicks_once(rng, f / 185.0 / float(PLAYER_VOICES[pl].pitch), pl, 0.11), 0.5)
		var at := int(k * step * R)
		Synth.mix_into(b, hic, at, 0.55 + 0.08 * k)
		Synth.mix_into(b, _bell(f * 2.0, 0.5, 0.25), at, 0.12)
	# final sparkle on the top note
	Synth.mix_into(b, _bell(Synth.midi_hz(arp[-1] + 12), 0.45, 0.3), int(0.72 * R), 0.15)
	return b


## Tutorial prompt: friendly glockenspiel "pling-pling" + a tiny echoing hic.
func _gen_tutorial_prompt(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var n1 := 79 if v == 0 else 81
	Synth.mix_into(b, _bell(Synth.midi_hz(n1), 0.6, 0.25), 0, 0.6)
	Synth.mix_into(b, _bell(Synth.midi_hz(84), 0.7, 0.3), int(0.1 * R), 0.7)
	var hic := Synth.normalize(_hicks_once(rng, 1.4, 1, 0.07), 0.3)
	for e in 3:
		Synth.mix_into(b, Synth.resonate(hic, 1800.0, 1800.0, 900.0), int((0.3 + e * 0.13) * R), 0.5 * pow(0.45, e))
	return b


## Erhu-ish: bowed saw with portamento from `from_f`, slow-onset vibrato, nasal bandpass, bow noise.
func _erhu(freq: float, from_f: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	samples = maxi(samples, 600)
	var src := PackedFloat32Array()
	src.resize(samples)
	var ph := 0.0
	var nz := 0.0
	var seed_v := int(freq * 10.0)
	for i in samples:
		var t := float(i) / R
		var slide := exp(-t / 0.05)
		var vib := 0.018 * minf(maxf(t - 0.12, 0.0) / 0.25, 1.0) * sin(TAU * 5.8 * t)
		var f := lerpf(freq, from_f, slide) * (1.0 + vib)
		ph = fmod(ph + f / R, 1.0)
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		nz += (float(seed_v % 2001) / 1000.0 - 1.0 - nz) * 0.3
		var e := minf(t / 0.06, 1.0) * (0.85 + 0.15 * sin(TAU * 1.3 * t))
		var rel := samples - i
		if rel < 800:
			e *= float(rel) / 800.0
		src[i] = (Synth.osc(3, ph) + nz * 0.15) * e
	var a := Synth.resonate(src, 900.0, 900.0, 300.0)
	var b := Synth.resonate(src, 2400.0, 2400.0, 600.0)
	for i in samples:
		src[i] = a[i] + b[i] * 0.5 + src[i] * 0.08
	return Synth.normalize(src, 0.8)


## Wok clang: inharmonic metal partials + scrape.
func _wok(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.buf(0.25)
	for pt in [[520.0, 1.0], [1310.0, 0.6], [2270.0, 0.35], [3450.0, 0.2]]:
		Synth.mix_into(b, Synth.sweep(0.25, pt[0], pt[0] * 0.995, 0, 0.0005, 0.06), 0, pt[1])
	Synth.mix_into(b, Synth.noise(0.05, 0.0005, 0.015, 1.0, rng), 0, 0.4)
	return b


## Grill sizzle loop: dense hot crackle + fat spits + hiss, whole-loop LFO (seamless).
func _sizzle_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		lp += (hp - lp) * 0.6
		out[i] += lp * 0.35 * (0.8 + 0.2 * sin(TAU * 3.0 * k))
	for c in 260:
		var at := rng.randi_range(0, n - 1)
		var cr := Synth.noise(0.006, 0.0002, 0.0015, 1.0, rng)
		Synth.mix_wrap(out, cr, at, rng.randf_range(0.2, 0.7))
	for sp in 14:
		var at := rng.randi_range(0, n - 1)
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.001, 0.015, 1.0, rng), 3000.0, 1800.0, 1500.0), at, 0.5)


## Celesta-ish: harmonic mallet partials (soft attack), upper partials die fast.
func _celesta(freq: float, dur: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	var parts := [[1.0, 1.0, 1.0], [2.0, 0.35, 0.35], [3.0, 0.12, 0.2], [4.02, 0.06, 0.12]]
	for pt in parts:
		var f: float = freq * float(pt[0])
		if f > R * 0.45:
			continue
		var dec: float = dur * 0.45 * float(pt[2])
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * float(pt[1]) * exp(-t / dec) * minf(t / 0.003, 1.0)
	return b


## Spoon on glass: short high sine ping + inharmonic partner.
func _tink(rng: RandomNumberGenerator, accent: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.12)
	var f := rng.randf_range(5200.0, 6400.0) if accent else rng.randf_range(6600.0, 8200.0)
	for i in b.size():
		var t := float(i) / R
		b[i] = (sin(TAU * f * t) + 0.4 * sin(TAU * f * 1.47 * t)) * exp(-t / 0.025) * minf(t / 0.0005, 1.0)
	return b


## Waffle cone crack: dry brittle crackle burst.
func _waffle_crack(rng: RandomNumberGenerator, dur: float = 0.12) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur + 0.02)
	var n := int(dur * R)
	var c := 0
	while c < n:
		Synth.mix_into(b, Synth.noise(0.004, 0.0001, 0.001, 1.0, rng), c, rng.randf_range(0.3, 1.0) * (1.0 - float(c) / n))
		c += int(rng.randf_range(0.004, 0.018) * R)
	return Synth.resonate(b, 2600.0, 1900.0, 1800.0)


## Eisdiele ambience: fridge/compressor hum (kept in the bass budget: 100/120 Hz, quiet), freezer
## whir, occasional waffle-cone cracks, faint glass tinks and a soft room tone.
func _ice_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var f1 := roundf(100.0 * loop_s) / loop_s
	var f2 := roundf(120.0 * loop_s) / loop_s
	var fw := roundf(2350.0 * loop_s) / loop_s
	var cyc := roundf(0.25 * loop_s) / loop_s   # slow compressor swell, whole cycles per loop
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		var sw := 0.8 + 0.2 * sin(TAU * cyc * t)
		var hum := sin(TAU * f1 * t) * 0.03 + sin(TAU * f2 * t) * 0.02 + sin(TAU * 2.0 * f2 * t) * 0.012 + sin(TAU * 3.0 * f1 * t) * 0.006
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08   # soft room/airflow
		out[i] += hum * sw + lp * 0.05 + sin(TAU * fw * t) * 0.0015 * sw
	for k in 5:
		Synth.mix_wrap(out, _waffle_crack(rng, rng.randf_range(0.08, 0.18)), int(rng.randf_range(0.0, loop_s) * R), rng.randf_range(0.18, 0.3))
	for k in 6:
		Synth.mix_wrap(out, _tink(rng, k % 2 == 0), int(rng.randf_range(0.0, loop_s) * R), 0.04)
	for k in 2:   # freezer lid thunk, far away
		var th := Synth.sweep(0.12, 160.0, 90.0, 0, 0.002, 0.05)
		Synth.mix_wrap(out, th, int(rng.randf_range(0.0, loop_s) * R), 0.12)
	# light wind through the open parlour (breathing lowpassed noise, whole-loop LFOs)
	var wl := 0.0
	var wl2 := 0.0
	var wl3 := 0.0
	for i in n:
		var ph := float(i) / n
		var c := 0.05 + 0.05 * (0.5 + 0.5 * sin(TAU * 2.0 * ph + 0.3)) + 0.025 * (0.5 + 0.5 * sin(TAU * 5.0 * ph + 1.9))
		wl += (rng.randf_range(-1.0, 1.0) - wl) * c
		wl2 += (wl - wl2) * c
		wl3 += (wl2 - wl3) * 0.035   # highpass ~120 Hz (wind = air, not rumble)
		out[i] += (wl2 - wl3) * 0.55 * (0.6 + 0.4 * sin(TAU * 3.0 * ph + 0.9))
	for k in 3:   # glasses clinking ("prost"): two tinks a few ms apart
		var at := int(rng.randf_range(0.0, loop_s) * R)
		Synth.mix_wrap(out, _tink(rng, true), at, 0.05)
		Synth.mix_wrap(out, _tink(rng, true), at + int(rng.randf_range(0.008, 0.02) * R), 0.04)


## Ice slide loop: smooth high hiss with icy scrape grains (seamless).
func _slide_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := out.size()
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		lp += (hp - lp) * 0.35
		out[i] += lp * 0.3 * (0.85 + 0.15 * sin(TAU * 4.0 * k))
	for c in 90:
		var g := Synth.resonate(Synth.noise(0.02, 0.002, 0.008, 1.0, rng), rng.randf_range(3500.0, 6000.0), rng.randf_range(3000.0, 5000.0), 900.0)
		Synth.mix_wrap(out, g, rng.randi_range(0, n - 1), rng.randf_range(0.1, 0.3))


## Scoop buddy rolling: soft wet-ish rumble with periodic "flump" of the scoop turning over.
func _roll_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		lp2 += (lp - lp2) * 0.3
		out[i] += lp2 * 0.9
	var turns := int(roundf(loop_s * 3.0))
	for k in turns:
		var at := int(float(k) / turns * n)
		Synth.mix_wrap(out, Synth.sweep(0.09, 210.0, 120.0, 0, 0.004, 0.04), at, 0.25)
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.003, 0.02, 1.0, rng), 900.0, 600.0, 400.0), at, 0.2)


func _gen_ice_slide(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var dur := 0.5 + 0.15 * v
	var b := Synth.buf(dur)
	var hiss := Synth.noise(dur - 0.02, 0.03, dur * 0.5, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 5200.0 - 500.0 * v, 3200.0, 2400.0), 0, 0.8)
	for c in 14:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.002, 0.008, 1.0, rng), rng.randf_range(3500.0, 6500.0), 3000.0, 900.0), rng.randi_range(0, int((dur - 0.05) * Synth.RATE)), rng.randf_range(0.2, 0.45))
	return b


func _gen_softserve_shot(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.42)
	# squelchy squirt: bandpassed noise with a wobbling formant + a gooey low sweep
	var sq := Synth.noise(0.28, 0.01, 0.12, 1.0, rng)
	var src := PackedFloat32Array()
	src.resize(sq.size())
	for i in sq.size():
		var t := float(i) / R
		src[i] = sq[i] * (0.6 + 0.4 * sin(TAU * (28.0 + 6.0 * v) * t))
	Synth.mix_into(b, Synth.resonate(src, 700.0 + 120.0 * v, 1500.0, 350.0), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.18, 180.0 + 20.0 * v, 380.0, 3, 0.005, 0.08), 0, 0.35)
	# pop at the nozzle
	Synth.mix_into(b, Synth.sweep(0.05, 900.0 + 150.0 * v, 260.0, 0, 0.0008, 0.015), int(0.2 * R), 0.6)
	Synth.mix_into(b, Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), int(0.2 * R), 0.3)
	return b


## Soft-serve cannon charging: machine whirr rising + gloopy pressure wobble + click.
func _gen_softserve_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.7
	var b := Synth.buf(dur + 0.05)
	var ph := 0.0
	for i in int(dur * R):
		var t := float(i) / R
		var f := lerpf(90.0, 260.0 + 30.0 * v, pow(t / dur, 1.5))
		ph = fmod(ph + f / R, 1.0)
		b[i] += Synth.osc(1, ph, 0.3) * 0.25 * minf(t / 0.05, 1.0)
	var gl := Synth.noise(dur, 0.1, dur, 1.0, rng)
	for i in gl.size():
		gl[i] *= 0.5 + 0.5 * sin(TAU * (9.0 + 14.0 * float(i) / gl.size()) * float(i) / R)
	Synth.mix_into(b, Synth.resonate(gl, 600.0, 1400.0 + 100.0 * v, 300.0), 0, 0.5)
	Synth.mix_into(b, Synth.noise(0.01, 0.0005, 0.003, 1.0, rng), int((dur - 0.02) * R), 0.4)
	return b


## Scoop buddy appears: happy gloopy "blup" + rising celesta pair.
func _gen_scoop_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, Synth.sweep(0.12, 180.0 + 20.0 * v, 520.0, 0, 0.003, 0.05), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.003, 0.03, 1.0, rng), 500.0, 900.0, 300.0), 0, 0.5)
	var nn: Array = [[79, 84], [81, 86], [76, 83]][clampi(v, 0, 2)]
	Synth.mix_into(b, _celesta(Synth.midi_hz(nn[0]), 0.3), int(0.1 * R), 0.2)
	Synth.mix_into(b, _celesta(Synth.midi_hz(nn[1]), 0.35), int(0.19 * R), 0.22)
	return b


func _gen_softserve_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.35)
	# wet splat + cold sparkle
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.16, 0.001, 0.05, 1.0, rng), 500.0 + 80.0 * v, 260.0, 300.0), 0, 1.0)
	Synth.mix_into(b, Synth.sweep(0.08, 320.0, 110.0, 0, 0.001, 0.03), 0, 0.45)
	for k in 3:
		Synth.mix_into(b, _tink(rng, false), int((0.04 + 0.03 * k) * R), 0.12)
	return b


func _gen_scoop_roll(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.6)
	var tmp := PackedFloat32Array()
	tmp.resize(b.size())
	_roll_bed(tmp, rng)
	for i in b.size():
		var t := float(i) / b.size()
		b[i] = tmp[i] * minf(t / 0.1, 1.0) * minf((1.0 - t) / 0.25, 1.0)
	Synth.mix_into(b, Synth.sweep(0.1, 260.0 - 30.0 * v, 140.0, 0, 0.003, 0.04), 0, 0.3)
	return b


func _gen_scoop_split(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	# gloopy tear + two small "plop"s flying apart (rising), crunchy cone bits
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.004, 0.05, 1.0, rng), 400.0, 1100.0, 300.0), 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.07, 300.0 + 30.0 * v, 700.0, 0, 0.002, 0.03), int(0.07 * R), 0.45)
	Synth.mix_into(b, Synth.sweep(0.07, 360.0 + 30.0 * v, 820.0, 0, 0.002, 0.03), int(0.13 * R), 0.4)
	Synth.mix_into(b, _waffle_crack(rng, 0.08), int(0.02 * R), 0.35)
	Synth.mix_into(b, _celesta(Synth.midi_hz(84 + 2 * v), 0.3), int(0.12 * R), 0.12)
	return b


func _gen_scoop_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	# big splat, melting slide-down, sad little celesta fall
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.25, 0.001, 0.08, 1.0, rng), 450.0, 200.0, 350.0), 0, 1.0)
	Synth.mix_into(b, Synth.sweep(0.12, 260.0, 80.0, 0, 0.001, 0.05), 0, 0.5)
	Synth.mix_into(b, Synth.sweep(0.45, 500.0 + 40.0 * v, 140.0, 3, 0.02, 0.25), int(0.12 * R), 0.18)
	var fall: Array = [[88, 84, 79], [86, 81, 77], [91, 86, 82]][clampi(v, 0, 2)]
	for k in 3:
		Synth.mix_into(b, _celesta(Synth.midi_hz(fall[k]), 0.35), int((0.18 + 0.11 * k) * R), 0.14)
	Synth.mix_into(b, _waffle_crack(rng, 0.14), int(0.03 * R), 0.4)
	return b


func _gen_grill_burn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.6)
	var hiss := Synth.noise(0.55, 0.003, 0.2, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 4500.0 + 400.0 * v, 3000.0, 2500.0), 0, 1.0)
	for c in 30:
		Synth.mix_into(b, Synth.noise(0.005, 0.0002, 0.0012, 1.0, rng), rng.randi_range(0, int(0.4 * Synth.RATE)), rng.randf_range(0.3, 0.8))
	Synth.mix_into(b, Synth.sweep(0.05, 500.0, 220.0, 0, 0.001, 0.02), 0, 0.4)   # "pft"
	return b


## Wooden stall creaking (stick-slip friction pulses through wood resonances), slowly tilting.
func _gen_stall_creak(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.9 + 0.15 * v
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var next := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var rate := lerpf(28.0, 70.0, k) * (1.0 + 0.3 * sin(TAU * 1.7 * t + v))
		if t >= next:
			next = t + 1.0 / rate * rng.randf_range(0.85, 1.15)
			src[i] = rng.randf_range(0.6, 1.0)
	var b := Synth.resonate(src, 380.0 + 40.0 * v, 520.0, 60.0)
	var c := Synth.resonate(src, 1150.0, 1350.0, 120.0)
	for i in n:
		var t := float(i) / R
		b[i] = (b[i] + c[i] * 0.5) * minf(t / 0.05, 1.0) * minf((dur - t) / 0.1, 1.0)
	return b


## Stall falls: heavy wooden thud, splinters, clattering bowls/pots, bouncing fruit.
func _gen_stall_crash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	Synth.mix_into(b, Synth.sweep(0.4, 120.0, 40.0, 0, 0.002, 0.15), 0, 1.0)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.001, 0.08, 1.0, rng), 300.0, 200.0, 250.0), 0, 1.2)
	for c in 9:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0003, 0.008, 1.0, rng), rng.randf_range(1500.0, 3000.0), 1200.0, 900.0), int(rng.randf_range(0.0, 0.25) * R), 0.6)
	for p in 5 + v:
		Synth.mix_into(b, _bell(rng.randf_range(700.0, 1800.0), 0.3, 0.07), int(rng.randf_range(0.15, 0.9) * R), 0.25)
	var at := 0.25
	for f in 4:
		Synth.mix_into(b, Synth.sweep(0.06, 220.0, 120.0, 0, 0.001, 0.02), int(at * R), 0.4 * (1.0 - 0.2 * f))
		at += rng.randf_range(0.1, 0.2) * (1.0 - 0.15 * f)
	return b


## Sausage throw: whoosh + wobbly floppy sausage flapping.
func _gen_grillmeister_throw(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.resonate(Synth.noise(0.45, 0.04, 0.18, 1.0, rng), 500.0, 1800.0 + 200.0 * v, 700.0)
	var n := int(0.4 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		var flap := 0.5 + 0.5 * sin(TAU * (13.0 + 3.0 * v) * t)
		ph = fmod(ph + (120.0 + 60.0 * flap) / R, 1.0)
		w[i] = Synth.osc(3, ph) * flap * minf(t / 0.03, 1.0) * (1.0 - float(i) / n)
	Synth.mix_into(b, Synth.resonate(w, 500.0, 700.0, 200.0), int(0.05 * R), 1.2)
	return b


## Big grill hiss + flame whoosh (flambé).
func _gen_grillmeister_sizzle(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(1.1)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.03, 0.35, 1.0, rng), 300.0, 1500.0, 600.0), 0, 1.4)   # whoomph
	var hiss := Synth.noise(1.0, 0.01, 0.4, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 5000.0, 4200.0 + 300.0 * v, 2500.0), int(0.05 * Synth.RATE), 0.9)
	for c in 45:
		Synth.mix_into(b, Synth.noise(0.005, 0.0002, 0.0015, 1.0, rng), rng.randi_range(0, int(0.9 * Synth.RATE)), rng.randf_range(0.3, 0.8))
	return b


## Flambé tell: igniter clicks + rising gas hiss.
func _gen_grillmeister_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	for c in 3:
		Synth.mix_into(b, Synth.noise(0.004, 0.0001, 0.001, 1.0, rng), int(c * 0.09 * R), 0.9)
		Synth.mix_into(b, _bell(3200.0 + 200.0 * v, 0.05, 0.01), int(c * 0.09 * R), 0.2)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.55, 0.4, 0.05, 1.0, rng), 900.0, 3200.0, 900.0), int(0.22 * R), 0.9)
	return b


## Grillmeister defeated: tongs clatter, fat flare sizzle, heavy plop.
func _gen_grillmeister_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.6)
	for c in 6:
		var at := int(rng.randf_range(0.0, 0.35) * R)
		Synth.mix_into(b, _bell(rng.randf_range(2200.0, 3800.0), 0.2, 0.05), at, 0.35)
		Synth.mix_into(b, Synth.noise(0.01, 0.0003, 0.003, 1.0, rng), at, 0.4)
	var hiss := Synth.noise(0.9, 0.01, 0.35, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 4800.0, 3800.0, 2400.0), int(0.15 * R), 0.8)
	Synth.mix_into(b, Synth.sweep(0.45, 110.0 + 10.0 * v, 38.0, 0, 0.003, 0.18), int(0.6 * R), 1.0)    # plumps
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.002, 0.07, 0.8, rng), 250.0, 150.0, 200.0), int(0.6 * R), 1.0)
	return b


func _gen_grillmeister_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.18, 170.0 + 15.0 * v, 70.0, 0, 0.001, 0.06)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.0005, 0.025, 1.0, rng), 1200.0, 700.0, 500.0), 0, 0.8)   # apron slap
	return b


## Pickle hiccup: faster, higher, shorter, with a sour squeak ("hik-iih"). Player voice.
func _gen_hicks_pickle(rng: RandomNumberGenerator, p: int, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var vc: Dictionary = PLAYER_VOICES[p % PLAYER_VOICES.size()]
	var mul: float = HICKS_PITCH[p % HICKS_PITCH.size()] * rng.randf_range(1.28, 1.4)
	var dur: float = rng.randf_range(float(vc.dur[0]), float(vc.dur[1])) * 0.6
	var b := Synth.buf(dur + 0.16)
	Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul, p, dur, v % 6), 0.85), 0)
	# sour squeak: narrow, wobbly high glide right after the stop
	var f0 := float(vc.f0[0]) * mul * rng.randf_range(3.6, 4.2)
	var n := int(rng.randf_range(0.06, 0.09) * R)
	var sq := PackedFloat32Array()
	sq.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		ph = fmod(ph + f0 * (1.0 - 0.18 * k) * (1.0 + 0.06 * sin(TAU * 38.0 * t)) / R, 1.0)
		sq[i] = (sin(TAU * ph) + 0.3 * Synth.osc(1, ph, 0.2)) * minf(t / 0.004, 1.0) * (1.0 - k)
	Synth.mix_into(b, sq, int(dur * 0.85 * R), 0.32 if v % 2 == 0 else 0.22)
	return b


## Sprint loop in player p's voice: 16 quick cartoon tippy-steps + 4 pant cycles ("hah-hh") per loop.
func _sprint_bed(out: PackedFloat32Array, rng: RandomNumberGenerator, p: int) -> void:
	var R := Synth.RATE
	var n := out.size()
	var vc: Dictionary = PLAYER_VOICES[p % PLAYER_VOICES.size()]
	var mul: float = HICKS_PITCH[p % HICKS_PITCH.size()]
	for st in 16:
		var at := st * n / 16
		var f := (380.0 if st % 2 == 0 else 330.0) * rng.randf_range(0.95, 1.05)
		var tap := Synth.sweep(0.04, f, f * 0.5, 0, 0.001, 0.012)
		Synth.mix_into(tap, Synth.noise(0.012, 0.0005, 0.003, 0.6, rng), 0, 0.5)
		Synth.mix_wrap(out, tap, at, 0.55)
	var f0: float = (float(vc.f0[0]) + float(vc.f0[1])) * 0.5 * mul * 0.85
	var vw: Array = vc.vowels[0]
	for c in 4:
		var at := c * n / 4
		# exhale "hah": breathy voiced, falling
		var fc := func(x: float) -> float: return f0 * (1.05 - 0.15 * x)
		var hah := _voiced(rng, p, 0.17, fc, 700.0 * sqrt(mul), 1300.0 * sqrt(mul), float(vw[0]) * 1.2, float(vw[1]) * 0.8, 0.02, 7.0)
		var br := Synth.resonate(Synth.noise(0.18, 0.01, 0.07, 1.0, rng), 1300.0 * sqrt(mul), 900.0, 600.0)
		Synth.mix_wrap(out, hah, at, 0.28)
		Synth.mix_wrap(out, br, at, 0.35)
		# inhale "hh": unvoiced, higher
		var inh := Synth.resonate(Synth.noise(0.12, 0.04, 0.04, 1.0, rng), 2000.0 * sqrt(mul), 2600.0 * sqrt(mul), 900.0)
		Synth.mix_wrap(out, inh, at + n / 8, 0.3)


func _gen_sprint_start(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.32, 0.02, 0.14, 1.0, rng), 500.0 + 100.0 * v, 2400.0, 700.0)
	Synth.mix_into(b, Synth.sweep(0.18, 300.0, 900.0, 2, 0.005, 0.06), 0, 0.15)   # cartoon zip
	for st in 3:
		Synth.mix_into(b, Synth.sweep(0.035, 420.0, 200.0, 0, 0.001, 0.01), int(st * 0.05 * Synth.RATE), 0.4)
	return b


## Generic pickup: bright plop + tiny sparkle.
func _gen_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.12, 380.0 + 40.0 * v, 900.0, 0, 0.002, 0.05)
	Synth.mix_into(b, _bell(1760.0 * (1.0 + 0.06 * v), 0.25, 0.08), int(0.05 * Synth.RATE), 0.3)
	Synth.mix_into(b, Synth.noise(0.01, 0.0005, 0.003, 0.7, rng), 0, 0.4)
	return b


## Pickle jar: lid "PLOPP" (vacuum pop), lip smack, then a sour "ääh-üüh" in player voice.
func _gen_pickle_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := (v / 2) % PLAYER_VOICES.size()
	var vc: Dictionary = PLAYER_VOICES[p]
	var mul: float = HICKS_PITCH[p]
	var b := Synth.buf(1.25)
	Synth.mix_into(b, Synth.noise(0.05, 0.002, 0.02, 0.9, rng), 0, 0.3)                    # lid twist hiss
	Synth.mix_into(b, Synth.sweep(0.09, 1100.0, 260.0, 0, 0.0008, 0.03), int(0.04 * R), 1.0)   # PLOPP
	Synth.mix_into(b, Synth.noise(0.006, 0.0002, 0.002, 1.0, rng), int(0.04 * R), 0.8)
	for sm in 2:                                                                            # smack
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.004, 1.0, rng), 1500.0, 1200.0, 500.0), int((0.2 + sm * 0.09) * R), 0.7)
	var f0: float = (float(vc.f0[0]) + float(vc.f0[1])) * 0.5 * mul * (1.1 if v % 2 == 0 else 0.95)
	var fc := func(x: float) -> float: return f0 * (1.15 - 0.35 * x + 0.06 * sin(TAU * 9.0 * x))
	var aeh := _voiced(rng, p, 0.6, fc, 620.0 * sqrt(mul), 1850.0 * sqrt(mul), 300.0 * sqrt(mul), 1700.0 * sqrt(mul), 0.04, 8.0)
	Synth.mix_into(b, aeh, int(0.38 * R), 0.9)
	return b


## Pretzel squad whistle: cheeky two-tone signal "fiu-FIET" (v: interval / contour).
func _gen_pretzel_whistle(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	var f1 := rng.randf_range(1700.0, 1900.0)
	var f2: float = f1 * float([1.335, 1.5, 1.26][v % 3])
	var notes := [[0.0, 0.13, f1 * 0.92, f1], [0.19, 0.24, f2, f2 * (0.9 if v != 1 else 1.05)]]
	for nt in notes:
		var n := int(float(nt[1]) * R)
		var ph := 0.0
		var lp := 0.0
		var tone := PackedFloat32Array()
		tone.resize(n)
		for i in n:
			var t := float(i) / R
			var k := float(i) / n
			ph = fmod(ph + lerpf(nt[2], nt[3], k) * (1.0 + 0.008 * sin(TAU * 11.0 * t)) / R, 1.0)
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
			tone[i] = (sin(TAU * ph) + lp * 0.12) * minf(t / 0.01, 1.0) * minf((float(nt[1]) - t) / 0.03, 1.0)
		Synth.mix_into(b, tone, int(float(nt[0]) * R), 0.8)
	return b


## Crunchy pretzel death: sharp cracks, crumbs trickling, salt grains tinkling.
func _gen_pretzel_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.0)
	for c in 3 + v:
		var at := int(rng.randf_range(0.0, 0.09) * R)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0003, 0.008, 1.0, rng), rng.randf_range(1800.0, 3200.0), 1500.0, 900.0), at, 1.0)
	Synth.mix_into(b, Synth.sweep(0.08, 260.0, 120.0, 0, 0.001, 0.03), 0, 0.5)                    # body knack
	for k in 40:                                                                                 # crumbs
		var t := 0.08 + pow(rng.randf(), 1.6) * 0.75
		Synth.mix_into(b, Synth.noise(0.004, 0.0002, 0.0012, 0.8, rng), int(t * R), rng.randf_range(0.15, 0.4) * (1.0 - t))
	for g in 7:                                                                                  # salt grains
		var t := rng.randf_range(0.12, 0.7)
		Synth.mix_into(b, _bell(rng.randf_range(5500.0, 8500.0), 0.12, 0.03), int(t * R), 0.12)
	return b


## Squad appears: whistle + crunchy hop-steps.
func _gen_pretzel_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.9)
	Synth.mix_into(b, _gen_pretzel_whistle(rng, (v + 1) % 3), 0, 0.8)
	for st in 4:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.001, 0.01, 0.9, rng), 1400.0, 1000.0, 600.0), int((0.5 + st * 0.08) * Synth.RATE), 0.5)
	return b


func _gen_pretzel_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.06, 0.0005, 0.018, 1.0, rng), 2200.0 + 300.0 * v, 1400.0, 900.0)
	Synth.mix_into(b, Synth.sweep(0.06, 300.0, 160.0, 0, 0.001, 0.02), 0, 0.5)
	return b


## Dash: quick rising whoosh + crunchy scrape.
func _gen_pretzel_dash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.4, 0.05, 0.15, 1.0, rng), 400.0, 2200.0 + 200.0 * v, 600.0)
	for c in 6:
		Synth.mix_into(b, Synth.noise(0.01, 0.0005, 0.003, 0.8, rng), int(rng.randf_range(0.0, 0.3) * Synth.RATE), 0.3)
	return b


## Rage: angry crunchy "grrr" + upward squeal whistle.
func _gen_pretzel_rage(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.75)
	var fc := func(x: float) -> float: return 110.0 * (1.0 + 0.2 * x) * (1.0 + 0.1 * float(v))
	var gr := _voiced(rng, 3, 0.45, fc, 550.0, 1300.0, 650.0, 1500.0, 0.08, 23.0, 0.6, 31.0)
	Synth.mix_into(b, gr, 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.18, 1500.0, 2600.0, 0, 0.005, 0.07), int(0.48 * R), 0.35)
	return b


## MEGA-HICKS: hic – hic – HIIICK (rising), the last one low and fat with sub-bass,
## distortion and a short explosion/shockwave. v = 2*player + k (player voice pitch).
func _gen_mega_hicks(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := (v / 2) % HICKS_PITCH.size()
	var mul: float = HICKS_PITCH[p] * (1.0 + 0.05 * (v % 2))
	var b := Synth.buf(1.5)
	var h1 := Synth.normalize(_hicks_once(rng, mul, p, 0.14), 0.5)
	var h2 := Synth.normalize(_hicks_once(rng, mul * 1.22, p, 0.14), 0.62)
	Synth.mix_into(b, h1, 0)
	Synth.mix_into(b, h2, int(0.2 * R))
	var big_at := int(0.42 * R)
	var h3 := _hicks_once(rng, mul * 0.72, p, 0.34)
	Synth.normalize(h3, 1.0)
	for i in h3.size():   # distortion
		h3[i] = tanh(h3[i] * 3.0) * 0.8
	Synth.mix_into(b, h3, big_at)
	Synth.mix_into(b, Synth.sweep(0.6, 95.0, 32.0, 0, 0.004, 0.25), big_at, 1.0)            # sub-bass
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.16, 0.2, rng), big_at + int(0.05 * R), 0.8)  # boom
	var wave := Synth.noise(0.5, 0.06, 0.12, 0.6, rng)                                      # shockwave whoosh
	Synth.mix_into(b, Synth.resonate(wave, 2500.0, 300.0, 400.0), big_at + int(0.04 * R), 1.6)
	return b


## Burp mole: earthy digging – scratchy claw scrapes over a dull rumble.
func _gen_mole_dig(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.55, 0.75)
	var b := Synth.buf(dur)
	var rum := Synth.noise(dur, 0.04, dur * 0.6, 0.03, rng)
	Synth.mix_into(b, rum, 0, 3.0)
	Synth.mix_into(b, Synth.sweep(dur * 0.8, rng.randf_range(60.0, 75.0), 40.0, 0, 0.03, dur * 0.4), 0, 0.6)
	var t := 0.0
	while t < dur - 0.08:
		var sc := Synth.noise(rng.randf_range(0.03, 0.06), 0.002, 0.03, rng.randf_range(0.3, 0.6), rng)
		var sc2 := Synth.resonate(sc, rng.randf_range(1800.0, 2600.0), rng.randf_range(900.0, 1400.0), 600.0)
		Synth.mix_into(b, sc2, int(t * R), rng.randf_range(0.25, 0.5))
		t += rng.randf_range(0.05, 0.11)
	for k in 4:   # pebbles
		Synth.mix_into(b, Synth.sweep(0.02, rng.randf_range(900.0, 1600.0), 600.0, 2, 0.001, 0.012), int(rng.randf_range(0.0, dur - 0.05) * R), 0.25)
	return b


## Burp mole surfacing: dirt eruption – thump, crumbling soil, pebbles.
func _gen_mole_emerge(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.sweep(0.3, rng.randf_range(95.0, 120.0), 38.0, 0, 0.002, 0.14), 0, 1.0)
	Synth.mix_into(b, Synth.noise(0.45, 0.004, 0.2, 0.1, rng), 0, 1.2)
	Synth.mix_into(b, Synth.noise(0.2, 0.001, 0.07, 0.5, rng), 0, 0.3)
	for k in 9:
		Synth.mix_into(b, Synth.sweep(0.025, rng.randf_range(800.0, 2000.0), 500.0, 2, 0.001, 0.015), int(rng.randf_range(0.05, 0.5) * R), rng.randf_range(0.1, 0.3))
	return b


## Burp mole warning: exactly WARN_S of rising belly rumble + gurgling bubbles, swelling to
## the burst and cut right before it (the burst itself is mole_burp).
const MOLE_WARN_S := 0.8
func _gen_mole_warn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int((MOLE_WARN_S - 0.015) * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := lerpf(42.0, 95.0, k * k) * (1.0 + 0.06 * v)
		ph = fmod(ph + f / R, 1.0)
		var trem := 0.65 + 0.35 * sin(TAU * lerpf(6.0, 22.0, k) * t)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.02, 0.08, k)
		b[i] = (Synth.osc(2, ph) * 0.8 + lp * 2.5) * trem * lerpf(0.25, 1.0, k * k)
	var t2 := 0.04
	while t2 < MOLE_WARN_S - 0.06:
		var k2 := t2 / MOLE_WARN_S
		var fb := rng.randf_range(180.0, 300.0) * lerpf(1.0, 1.8, k2)
		Synth.mix_into(b, Synth.sweep(0.05, fb, fb * 1.7, 0, 0.004, 0.035), int(t2 * R), lerpf(0.2, 0.55, k2))
		t2 += lerpf(0.11, 0.035, k2) * rng.randf_range(0.8, 1.2)
	return b


## Burp mole burst: huge low formant burp + sub boom + shockwave whoosh + dirt.
func _gen_mole_burp(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.9, 1.1)
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0 := rng.randf_range(48.0, 62.0)
	var ph := 0.0
	var jit := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.03
		var f := f0 * (1.0 + 0.35 * sin(PI * minf(k * 1.6, 1.0)) - 0.35 * k) * (1.0 + jit * 0.3)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.015, 1.0) * pow(1.0 - k, 0.7) * (0.7 + 0.3 * sin(TAU * 17.0 * t))
		src[i] = (Synth.osc(3, ph) * 0.75 + Synth.osc(1, ph, 0.25) * 0.25) * e
	var a := Synth.resonate(src, 420.0, 300.0, 110.0)
	var c := Synth.resonate(src, 850.0, 650.0, 160.0)
	var b := Synth.buf(dur + 0.2)
	for i in n:
		b[i] = tanh((a[i] + c[i] * 0.55 + src[i] * 0.12) * 1.8)
	Synth.mix_into(b, Synth.sweep(0.7, 85.0, 28.0, 0, 0.002, 0.3), 0, 1.3)     # sub boom
	var wh := Synth.noise(0.6, 0.03, 0.25, 0.6, rng)                            # shockwave whoosh
	Synth.mix_into(b, Synth.resonate(wh, 1800.0, 350.0, 450.0), int(0.02 * R), 1.0)
	Synth.mix_into(b, Synth.noise(0.4, 0.002, 0.15, 0.12, rng), 0, 0.9)        # dirt burst
	return b


## ---------------------------------------------------------------- announcer
## Silly chiptune formant "voice": keyframes [t, f0, F1, F2, F3, voiced, hiss, buzz] are linearly
## interpolated per sample; pulse/saw source (pitch quantised to semitones = chip feel) through three
## formant resonators + a raw-square chip layer; hiss = fricative noise (s/v), buzz = rolled "r".
func _vox(keys: Array, rng: RandomNumberGenerator, chip := 0.25, quant := true) -> PackedFloat32Array:
	var R := Synth.RATE
	var total: float = keys[keys.size() - 1][0]
	var n := int(total * R) + 1
	var src := PackedFloat32Array()
	src.resize(n)
	var chipb := PackedFloat32Array()
	chipb.resize(n)
	var hiss := PackedFloat32Array()
	hiss.resize(n)
	var f1a := PackedFloat32Array()
	f1a.resize(n)
	var f2a := PackedFloat32Array()
	f2a.resize(n)
	var f3a := PackedFloat32Array()
	f3a.resize(n)
	var ph := 0.0
	var ki := 0
	var prev := 0.0
	for i in n:
		var t := float(i) / R
		while ki < keys.size() - 2 and t > keys[ki + 1][0]:
			ki += 1
		var A: Array = keys[ki]
		var B: Array = keys[ki + 1]
		var k := clampf((t - A[0]) / maxf(B[0] - A[0], 0.0001), 0.0, 1.0)
		var f0: float = lerpf(A[1], B[1], k)
		if quant:
			f0 = Synth.midi_hz(roundf(12.0 * log(f0 / 440.0) / log(2.0) + 69.0))
		var voiced: float = lerpf(A[5], B[5], k)
		var hs: float = lerpf(A[6], B[6], k)
		var bz: float = lerpf(A[7], B[7], k)
		f0 *= 1.0 + 0.012 * sin(TAU * 5.5 * t)
		ph = fmod(ph + f0 / R, 1.0)
		var am := 1.0 - bz * (0.5 + 0.5 * sin(TAU * 28.0 * t))
		src[i] = (Synth.osc(3, ph) * 0.7 + (Synth.osc(1, ph, 0.25) + 0.5) * 0.3) * voiced * am
		chipb[i] = (Synth.osc(1, ph, 0.5)) * voiced * am
		var w := rng.randf_range(-1.0, 1.0)
		hiss[i] = (w - prev) * hs
		prev = w
		f1a[i] = lerpf(A[2], B[2], k)
		f2a[i] = lerpf(A[3], B[3], k)
		f3a[i] = lerpf(A[4], B[4], k)
	var out := PackedFloat32Array()
	out.resize(n)
	var fs := [f1a, f2a, f3a]
	var bws := [80.0, 120.0, 180.0]
	var gains := [1.0, 0.8, 0.45]
	for fi in 3:
		var y1 := 0.0
		var y2 := 0.0
		var r := exp(-PI * float(bws[fi]) / R)
		var g := (1.0 - r * r) * 0.5
		var arr: PackedFloat32Array = fs[fi]
		for i in n:
			var a1 := 2.0 * r * cos(TAU * arr[i] / R)
			var y := g * src[i] + a1 * y1 - r * r * y2
			y2 = y1
			y1 = y
			out[i] += y * float(gains[fi])
	Synth.normalize(out, 0.8)
	for i in n:
		out[i] += chipb[i] * chip * 0.25 + hiss[i] * 0.35
	return out


## plosive burst ("b"/"t"/"k") at `at` seconds
func _plosive(b: PackedFloat32Array, at: float, bright: float, gain: float, rng: RandomNumberGenerator) -> void:
	Synth.mix_into(b, Synth.noise(0.02, 0.0005, 0.006, bright, rng), int(at * Synth.RATE), gain)


func _bandnoise(dur: float, f0: float, f1: float, bw: float, attack: float, decay: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	return Synth.resonate(Synth.noise(dur, attack, decay, 1.0, rng), f0, f1, bw)


## Water barrel hit: hollow plastic/wood "bonk" + water sloshing inside.
func _gen_barrel_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	var f := rng.randf_range(150.0, 190.0)
	Synth.mix_into(b, Synth.sweep(0.25, f, f * 0.8, 0, 0.001, 0.08), 0, 0.9)
	var knock := Synth.noise(0.12, 0.0005, 0.02, 0.8, rng)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(380.0, 460.0), 360.0, 60.0), 0, 6.0)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(850.0, 1000.0), 820.0, 90.0), 0, 3.0)
	# slosh: band noise with 7 Hz wobble
	var sl := _bandnoise(0.45, 700.0, 450.0, 300.0, 0.03, 0.15, rng)
	for i in sl.size():
		sl[i] *= 0.5 + 0.5 * sin(TAU * rng.randf_range(6.5, 7.5) * float(i) / R)
	Synth.mix_into(b, sl, int(0.04 * R), 2.0)
	return b


## Water barrel break: crack + gush of water + splash.
func _gen_barrel_break(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.2)
	Synth.mix_into(b, Synth.noise(0.15, 0.0005, 0.04, 0.6, rng), 0, 0.8)                     # crack
	Synth.mix_into(b, Synth.sweep(0.3, 120.0, 55.0, 0, 0.002, 0.1), 0, 0.8)                 # body thump
	for k in 6:   # splinters
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0005, 0.008, 0.9, rng), rng.randf_range(1200.0, 2500.0), 1000.0, 200.0), int(rng.randf_range(0.0, 0.12) * R), 4.0)
	var gush := _bandnoise(1.0, 1600.0, 380.0, 500.0, 0.03, 0.35, rng)                        # gush
	Synth.mix_into(b, gush, int(0.05 * R), 2.5)
	Synth.mix_into(b, Synth.noise(0.35, 0.003, 0.12, 0.25, rng), int(0.3 * R), 0.9)          # splash
	for k in 10:   # bubbles / droplets
		var fb := rng.randf_range(500.0, 1100.0)
		Synth.mix_into(b, Synth.sweep(0.04, fb, fb * 1.8, 0, 0.002, 0.02), int(rng.randf_range(0.25, 1.05) * R), 0.18)
	return b


## Chili crate hit: dry wooden knock.
func _gen_crate_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.22)
	var knock := Synth.noise(0.1, 0.0003, 0.012, 0.9, rng)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(550.0, 680.0), 520.0, 70.0), 0, 6.0)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(1150.0, 1400.0), 1100.0, 120.0), 0, 3.5)
	Synth.mix_into(b, Synth.sweep(0.08, 230.0, 160.0, 0, 0.001, 0.03), 0, 0.5)
	return b


## Combo tick: very short soft blip (pitch set at runtime per level); v1 = glitter for high levels.
func _gen_combo_tick(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.12)
	Synth.mix_into(b, Synth.sweep(0.06, Synth.midi_hz(84.0), Synth.midi_hz(84.0), 2, 0.001, 0.02), 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.03, Synth.midi_hz(84.0), Synth.midi_hz(84.0), 1, 0.001, 0.01, 0.25), 0, 0.2)
	if v == 1:
		for k in 3:
			Synth.mix_into(b, Synth.sweep(0.03, Synth.midi_hz(96.0 + 4.0 * k), Synth.midi_hz(100.0 + 4.0 * k), 0, 0.001, 0.012), int((0.015 + k * 0.022) * Synth.RATE), 0.25)
	return b


## Bell/glass partial stack (inharmonic) – f, 2.76f, 5.4f, 8.9f.
func _bell(freq: float, dur: float, decay: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	var parts := [[1.0, 1.0], [2.76, 0.45], [5.4, 0.25], [8.93, 0.12]]
	for pt in parts:
		var f: float = freq * pt[0]
		if f > R * 0.45:
			continue
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * float(pt[1]) * exp(-t / (decay / float(pt[0]) * 1.5)) * minf(t / 0.001, 1.0)
	return b


## Peppermint ghost appears: fresh icy breath + ghostly "oooo" + glitter bells.
func _gen_mint_spawn(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.3
	var b := Synth.buf(dur)
	var br := Synth.noise(1.0, 0.25, 0.4, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(br, 900.0, 2600.0, 700.0), 0, 2.2)          # "hhhaaah"
	var f0 := rng.randf_range(520.0, 640.0)
	var ghost := PackedFloat32Array()
	ghost.resize(int(1.1 * R))
	for i in ghost.size():
		var t := float(i) / R
		var f := f0 * (1.0 - 0.18 * t) * (1.0 + 0.02 * sin(TAU * 5.0 * t))
		var e := minf(t / 0.3, 1.0) * minf((1.1 - t) / 0.4, 1.0)
		ghost[i] = (sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.007 * t + 1.0)) * e
	Synth.mix_into(b, ghost, int(0.1 * R), 0.22)
	var penta := [84, 86, 88, 91, 93, 96, 98, 100]
	for k in 6:
		var at := rng.randf_range(0.15, 0.95)
		Synth.mix_into(b, _bell(Synth.midi_hz(float(penta[rng.randi() % penta.size()])), 0.4, 0.12), int(at * R), 0.18)
	return b
