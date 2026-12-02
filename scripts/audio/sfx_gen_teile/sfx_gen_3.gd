extends "res://scripts/audio/sfx_gen_teile/sfx_gen_2.gd"
## Teil 3 von res://scripts/audio/sfx_gen.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx_gen.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

## Victory jingle (~2.3 s): upward arpeggio, trill, major chord, proud hiccup.
func _gen_victory(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.4)
	var arp := [60, 64, 67, 72, 76, 79]
	for i in arp.size():
		Synth.mix_into(b, _chip_note(Synth.midi_hz(arp[i]), int(0.11 * R), 1, 0.25, false), int(i * 0.09 * R), 0.45)
	var t0 := 0.6
	for i in 6:   # trill
		Synth.mix_into(b, _chip_note(Synth.midi_hz(84 if i % 2 == 0 else 86), int(0.06 * R), 1, 0.125, false), int((t0 + i * 0.06) * R), 0.35)
	var c0 := t0 + 0.4
	for n in [72, 76, 79, 84]:
		Synth.mix_into(b, Synth.sweep(1.1, Synth.midi_hz(n), Synth.midi_hz(n), 1, 0.01, 0.5, 0.5), int(c0 * R), 0.18)
	Synth.mix_into(b, Synth.sweep(1.1, Synth.midi_hz(48), Synth.midi_hz(48), 2, 0.01, 0.6), int(c0 * R), 0.6)
	Synth.mix_into(b, Synth.sweep(0.15, 160.0, 45.0, 0, 0.001, 0.06), int(c0 * R), 0.7)
	Synth.mix_into(b, Synth.sweep(0.08, 600.0, 1600.0, 1, 0.002, 0.03, 0.3), int((c0 + 1.05) * R), 0.5)
	return b


## ---- Welt-Elites (world_elite.gd, ab W6): tells end right at the action (TELL walze 0.8 / boeller 0.85 / frost 0.7 s).
## NUDELHOLZ-ELITE tell (0.78 s): wooden roll-pin wind-up – low rumble rising, wood clacks accelerating, whistle up at the end.
func _gen_elite_walze_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	var k: float = [1.0, 1.06][v % 2]
	var rum := Synth.sweep(0.78, 55.0 * k, 150.0 * k, 3, 0.25, 0.4)
	Synth.mix_into(b, Synth.resonate(rum, 300.0, 700.0, 250.0), 0, 0.55)
	Synth.mix_into(b, Synth.sweep(0.78, 50.0 * k, 90.0 * k, 0, 0.3, 0.3), 0, 0.35)
	var t := 0.0
	var gap := 0.16
	while t < 0.62:
		var wb := _woodblock(gap < 0.08)
		Synth.mix_into(b, wb, int(t * R), 0.35 + 0.25 * t)
		t += gap
		gap = maxf(0.045, gap * 0.78)
	Synth.mix_into(b, Synth.sweep(0.22, 900.0 * k, 2200.0 * k, 0, 0.05, 0.12), int(0.55 * R), 0.22)
	return Synth.fade_tail(b, 0.02)


## NUDELHOLZ-ELITE charge (0.45 s sprint + hit): rolling wooden grind (18 Hz roll), rumble, crash at the end.
func _gen_elite_walze(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var gr := Synth.resonate(Synth.noise(0.47, 0.01, 0.35, 0.7, rng), 450.0 + 60.0 * v, 900.0, 500.0)
	for q in gr.size():
		gr[q] *= 0.55 + 0.45 * sin(TAU * (16.0 + 4.0 * float(q) / gr.size() + v) * float(q) / R)
	Synth.mix_into(b, gr, 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.47, 70.0 + 6.0 * v, 95.0, 3, 0.02, 0.4), 0, 0.25)
	var hit := int(0.44 * R)
	Synth.mix_into(b, Synth.sweep(0.32, 120.0 - 10.0 * v, 38.0, 0, 0.001, 0.12), hit, 0.95)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.0005, 0.04, 1.0, rng), 1400.0, 700.0, 900.0), hit, 0.55)
	Synth.mix_into(b, _woodblock(true), hit, 0.4)
	return Synth.fade_tail(b, 0.05)


## ---- UI (Build design pass a7319bd/ce97a89/de90848: warm chili/orange/gold pills, pop-in cards, bubbles).
## Sound family: round wooden marimba "pops" in C-major pentatonic + bubble blips, nothing harsh/chippy-thin.
## ui_move (= ui_nav): tiny soft marimba tick, 4 pentatonic pitches (no-repeat bag in Sfx), very short.
func _gen_ui_move(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var f := Synth.midi_hz([84, 86, 88, 91][v % 4])
	var b := Synth.buf(0.07)
	Synth.mix_into(b, _marimba(f, int(0.06 * R)), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.012, f * 2.0, f * 2.4, 0, 0.0005, 0.004), 0, 0.15)   # tiny tap
	return Synth.fade_tail(b, 0.02)


## UI confirm (ui_select / ui_confirm): bubble "pop" + marimba up a major third + fifth sparkle (card pop-in).
func _gen_ui_select(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.26)
	Synth.mix_into(b, Synth.sweep(0.04, 380.0, 900.0, 0, 0.001, 0.015), 0, 0.5)   # pop
	Synth.mix_into(b, _marimba(Synth.midi_hz(79), int(0.12 * R)), int(0.015 * R), 0.6)
	Synth.mix_into(b, _marimba(Synth.midi_hz(84), int(0.18 * R)), int(0.07 * R), 0.65)
	Synth.mix_into(b, _bell(Synth.midi_hz(103), 0.14, 0.04), int(0.07 * R), 0.12)
	return Synth.fade_tail(b, 0.03)


## UI back: soft muffled two-note marimba fall + little "pff" (card slides away).
func _gen_ui_back(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.24)
	Synth.mix_into(b, _marimba(Synth.midi_hz(81), int(0.1 * R)), 0, 0.6)
	Synth.mix_into(b, _marimba(Synth.midi_hz(74), int(0.16 * R)), int(0.06 * R), 0.55)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.005, 0.03, 0.6, rng), 1200.0, 600.0, 600.0), int(0.04 * R), 0.12)
	return Synth.fade_tail(b, 0.03)


## UI error: rounded low "nuh-uh" (two short dull marimba thuds, second lower) + a tiny hiccup at the end.
func _gen_ui_error(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	Synth.mix_into(b, _marimba(Synth.midi_hz(55), int(0.09 * R)), 0, 0.8)
	Synth.mix_into(b, _marimba(Synth.midi_hz(54), int(0.12 * R)), int(0.11 * R), 0.8)
	Synth.mix_into(b, Synth.sweep(0.04, 500.0, 1100.0, 1, 0.001, 0.015, 0.3), int(0.24 * R), 0.12)
	return Synth.fade_tail(b, 0.03)


## Spieler tritt bei (Inputs.player_joined): his own hiccup (player voice/pitch) + rising arpeggio in his key.
## v = pid.
func _gen_ui_join(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := v % PLAYER_VOICES.size()
	var mul: float = HICKS_PITCH[p]
	var b := Synth.buf(0.55)
	Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul, p, 0.11), 0.55), 0)
	var root: int = 72 + [0, 4, -5, 2][p]
	var notes := [0, 4, 7, 12]
	for i in notes.size():
		Synth.mix_into(b, _marimba(Synth.midi_hz(root + notes[i]), int(0.16 * R)), int((0.13 + 0.05 * i) * R), 0.4 + 0.05 * i)
	Synth.mix_into(b, _bell(Synth.midi_hz(root + 24), 0.2, 0.06), int(0.3 * R), 0.12)
	return Synth.fade_tail(b, 0.04)


## Spieler geht (Inputs.player_left): falling arpeggio in his key + small sad hiccup. v = pid.
func _gen_ui_leave(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := v % PLAYER_VOICES.size()
	var mul: float = HICKS_PITCH[p]
	var b := Synth.buf(0.5)
	var root: int = 72 + [0, 4, -5, 2][p]
	var notes := [12, 7, 4, 0]
	for i in notes.size():
		Synth.mix_into(b, _marimba(Synth.midi_hz(root + notes[i] - 5), int(0.14 * R)), int((0.05 * i) * R), 0.45)
	Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul * 0.85, p, 0.09), 0.35), int(0.24 * R))
	return Synth.fade_tail(b, 0.04)


## Whale crashes down/out of the floor: massive boom, water slam, tiles rattling, spray.
func _gen_whale_crash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.8)
	Synth.mix_into(b, Synth.sweep(0.9, 85.0 + 8.0 * v, 28.0, 0, 0.002, 0.35), 0, 1.0)                       # sub boom
	Synth.mix_into(b, _taiko(rng, 0.8), 0, 0.8)
	Synth.mix_into(b, Synth.noise(0.7, 0.002, 0.22, 0.85, rng), 0, 0.9)                                      # slam
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.0, 0.05, 0.35, 1.0, rng), 2200.0, 1200.0, 900.0), int(0.08 * R), 0.9)   # spray
	for c in 14:
		var at := int(rng.randf_range(0.05, 0.8) * R)
		var f := rng.randf_range(1800.0, 3500.0)
		Synth.mix_into(b, Synth.sweep(0.04, f, f * 0.9, 0, 0.0005, 0.01), at, rng.randf_range(0.1, 0.25))  # tile rattle
	return b


## Whale boss phase stinger (v = phase-1): taiko volley + "in"-scale shakuhachi cry + gong swell.
func _gen_whale_stinger(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var phase := v + 1
	var dur := 1.3 + 0.2 * phase
	var b := Synth.buf(dur)
	var root: int = 50 + WHALE_TRANSPOSE[v % 4]
	for h in phase + 1:
		Synth.mix_into(b, _taiko(rng, 1.0 if h % 2 == 0 else 1.4), int(h * 0.11 * R), 0.9)
	var at := int((phase + 1) * 0.11 * R)
	var cry := [root + 12, root + 13, root + 17, root + 20]
	for ci in cry.size():
		var tone := _shaku(Synth.midi_hz(cry[ci] + (12 if phase >= 3 else 0)), int(0.16 * R) if ci < 3 else int((dur - 0.6 - 0.11 * phase) * R), rng)
		Synth.mix_into(b, tone, at + int(ci * 0.1 * R), 0.5)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 12), dur - 0.2, 0.9), int(0.08 * R), 0.35)   # gong-ish
	Synth.mix_into(b, Synth.noise(0.4, 0.3, 0.05, 1.0, rng), 0, 0.15)
	return b


## Tutorial step done: quick "check" jingle (two rising notes + sparkle).
func _gen_tutorial_done(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(76), int(0.08 * R), 1, 0.25, false), 0, 0.4)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(84), int(0.22 * R), 1, 0.25, false), int(0.08 * R), 0.45)
	Synth.mix_into(b, _bell(Synth.midi_hz(96), 0.4, 0.15), int(0.1 * R), 0.25)
	Synth.mix_into(b, _bell(Synth.midi_hz(100), 0.35, 0.12), int(0.16 * R), 0.18)
	return b


## Night market ambience: murmuring crowd (formant babble), lantern hum, distant wok sizzles and bells.
func _night_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var vowels := [[300.0, 2300.0], [400.0, 2000.0], [600.0, 1700.0], [700.0, 1200.0], [450.0, 900.0], [350.0, 700.0]]
	# crowd babble: many short random "syllables" from ~12 voices, lowpassed (distance)
	var babble := PackedFloat32Array()
	babble.resize(n)
	for v in 12:
		var f0 := rng.randf_range(100.0, 240.0)
		var at := rng.randf_range(0.0, loop_s)
		while at < loop_s * 3.0:
			var dur := rng.randf_range(0.08, 0.22)
			var vw: Array = vowels[rng.randi() % vowels.size()]
			var src := PackedFloat32Array()
			src.resize(int(dur * R))
			var ph := 0.0
			var fg := f0 * rng.randf_range(0.85, 1.2)
			for i in src.size():
				var t := float(i) / R
				ph = fmod(ph + fg * (1.0 + 0.1 * sin(PI * t / dur)) / R, 1.0)
				src[i] = Synth.osc(3, ph) * sin(PI * t / dur)
			var syl := Synth.resonate(src, vw[0], vw[0] * rng.randf_range(0.9, 1.1), 120.0)
			var syl2 := Synth.resonate(src, vw[1], vw[1], 200.0)
			for i in syl.size():
				syl[i] += syl2[i] * 0.5
			Synth.mix_wrap(babble, syl, int(fmod(at, loop_s) * R), rng.randf_range(0.04, 0.09))
			at += dur + rng.randf_range(0.02, 0.4)
	var lp := 0.0
	for i in n:   # distance lowpass, wraps fine (slow filter)
		lp += (babble[i] - lp) * 0.25
		out[i] += lp * (0.85 + 0.15 * sin(TAU * 2.0 * float(i) / n))
	# lantern hum: 100 Hz buzz + faint whine (whole cycles per loop)
	var fh := roundf(100.0 * loop_s) / loop_s
	var fw := roundf(4200.0 * loop_s) / loop_s
	for i in n:
		var t := float(i) / R
		out[i] += (sin(TAU * fh * t) * 0.02 + sin(TAU * 2.0 * fh * t) * 0.01 + sin(TAU * fw * t) * 0.002)
	# distant wok sizzles + tiny bells
	for k in 6:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		var hiss := Synth.noise(rng.randf_range(0.4, 0.9), 0.02, 0.3, 1.0, rng)
		Synth.mix_wrap(out, Synth.resonate(hiss, 4200.0, 3600.0, 2000.0), at, 0.12)
	for k in 5:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		Synth.mix_wrap(out, _bell(Synth.midi_hz([84, 86, 88, 91, 93][k]), 0.8, 0.3), at, 0.05)
	for k in 3:
		Synth.mix_wrap(out, _wok(rng), int(rng.randf_range(0.0, loop_s) * R), 0.06)
	_fire_far(out, rng, 0.22)   # ferne Grillfeuer


## Intro jingle (~2.4 s): oompah brass fanfare (tuba + trumpets) and a big "grill gong".
func _gen_grillmeister_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.6)
	var beat := 0.2
	var root := 48 + (2 if v == 1 else 0)
	var mel := [[0, 7, 1], [1, 12, 1], [2, 16, 1], [3, 19, 2], [5, 16, 1], [6, 19, 3]]
	for m in mel:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + 12 + int(m[1])), int(int(m[2]) * beat * R) - 200, int(m[2]) > 1), int(int(m[0]) * beat * R), 0.35)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + 12 + int(m[1]) - 5), int(int(m[2]) * beat * R) - 200), int(int(m[0]) * beat * R), 0.15)
	for k in 9:   # oom-pah
		var at := int(k * beat * R)
		if k % 2 == 0:
			Synth.mix_into(b, _trumpet(Synth.midi_hz(root - 12 + (7 if k % 4 == 2 else 0)), int(beat * R * 0.8)), at, 0.4)
			Synth.mix_into(b, _kick(), at, 0.4)
		else:
			Synth.mix_into(b, _snare(rng), at, 0.15)
	var g_at := int(9 * beat * R)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 12), 0.75, 0.6), g_at, 0.7)   # gong
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 5) * 1.01, 0.75, 0.5), g_at, 0.3)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.7, rng), g_at, 0.25)
	return b


## Overheat one-shot. v0/v1: steam burst + short whistle (>=70 %),
## v2/v3: kettle shriek + three alarm beeps (>=90 %).
func _gen_overheat(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.75)
	var hiss := Synth.noise(0.55, 0.01, 0.2, 1.0, rng)
	var prev := 0.0
	for i in hiss.size():   # highpass
		var x := hiss[i]
		hiss[i] = x - prev
		prev = x
	Synth.mix_into(b, hiss, 0, 0.6)
	var p := (v / 2) % PLAYER_VOICES.size()
	var vc: Dictionary = PLAYER_VOICES[p]
	var wm: float = vc.whistle   # player colour: whistle pitch + timbre
	var wave := 2 if vc.sub > 0.0 else (1 if vc.rasp > 0.0 else 0)
	if v % 2 == 0:
		Synth.mix_into(b, Synth.sweep(0.3, rng.randf_range(1600.0, 1900.0) * wm, rng.randf_range(2400.0, 2800.0) * wm, wave, 0.03, 0.15, 0.3), int(0.08 * R), 0.35 if wave == 0 else 0.25)
	else:
		var f := rng.randf_range(2300.0, 2600.0) * wm
		var wh := PackedFloat32Array()
		wh.resize(int(0.55 * R))
		for i in wh.size():
			var t := float(i) / R
			var vib: float = 0.01 + 0.02 * float(vc.vib[1]) / 0.07
			var w0 := sin(TAU * f * t * (1.0 + vib * sin(TAU * float(vc.vib_rate[0]) * 0.3 * t)))
			if wave == 1:
				w0 = signf(w0) * 0.6 + w0 * 0.4   # raspy
			wh[i] = (w0 + 0.5 * sin(TAU * f * 1.012 * t)) * minf(t / 0.05, 1.0) * minf((0.55 - t) / 0.05, 1.0)
		Synth.mix_into(b, wh, 0, 0.25)
		for k in 3:
			Synth.mix_into(b, _chip_note(1050.0, int(0.07 * R), 1, 0.5, false), int((0.05 + k * 0.15) * R), 0.35)
	return b


## WAVE! – v = wave number - 1 (0..7): key rises a semitone per wave, more layers with intensity.
func _gen_announce_wave(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var tr := float(v)
	var b := Synth.buf(1.5)
	var step := 0.07
	# snare pickup -> hit
	for k in 4:
		Synth.mix_into(b, _snare(rng), int(k * step * R), 0.2 + 0.08 * k)
	var hit := int(4 * step * R)
	Synth.mix_into(b, _kick(), hit, 0.9)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.9, rng), hit, 0.18 + 0.02 * v)   # crash
	var root := 60.0 + tr
	for iv in [0.0, 4.0, 7.0, 12.0]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + iv), int(0.32 * R)), hit, 0.16)
	if v >= 4:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + 24.0), int(0.32 * R)), hit, 0.1)
	# voice "WAVE!" on top of the hit
	var f := 150.0 * pow(2.0, tr / 12.0)
	var vo := _vox([
		[0.0, f, 300.0, 700.0, 2200.0, 0.0, 0.0, 0.0],
		[0.04, f, 300.0, 700.0, 2200.0, 0.9, 0.0, 0.0],
		[0.12, f * 1.12, 600.0, 1700.0, 2500.0, 1.0, 0.0, 0.0],
		[0.34, f * 1.26, 520.0, 1850.0, 2600.0, 1.0, 0.0, 0.0],
		[0.46, f * 1.12, 300.0, 2250.0, 2900.0, 0.8, 0.0, 0.0],
		[0.52, f, 300.0, 1500.0, 2500.0, 0.25, 0.3, 0.0],
		[0.62, f, 300.0, 1500.0, 2500.0, 0.0, 0.0, 0.0]], rng, 0.3)
	Synth.mix_into(b, vo, hit + int(0.05 * R), 1.0)
	# rising chip arpeggio tail, longer / with drums on higher waves
	var arp := [0.0, 4.0, 7.0, 12.0, 16.0, 19.0]
	var cnt := 3 + mini(v, 3)
	for k in cnt:
		Synth.mix_into(b, _chip_note(Synth.midi_hz(root + 12.0 + arp[k]), int(0.06 * R), 1, 0.25, false), hit + int((0.72 + k * 0.06) * R), 0.2)
	if v >= 2:
		Synth.mix_into(b, _kick(), hit + int(0.72 * R), 0.6)
		Synth.mix_into(b, _kick(), hit + int(0.9 * R), 0.6)
	return b


## BOSS! – gong, deep voice, low minor brass fanfare.
func _gen_announce_boss(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 2.6
	var b := Synth.buf(dur)
	# gong: inharmonic partials with slow beating + strike
	var g0 := 72.0
	var parts := [[1.0, 1.0, 2.4], [1.47, 0.7, 2.0], [2.09, 0.5, 1.6], [2.76, 0.4, 1.2], [3.41, 0.3, 0.9], [4.17, 0.2, 0.7]]
	var gong := PackedFloat32Array()
	gong.resize(int(dur * R))
	for pt in parts:
		var fr: float = g0 * pt[0]
		for i in gong.size():
			var t := float(i) / R
			gong[i] += sin(TAU * fr * t * (1.0 + 0.002 * sin(TAU * 0.7 * t))) * float(pt[1]) * exp(-t / float(pt[2])) * minf(t / 0.03, 1.0) * (0.8 + 0.2 * sin(TAU * 3.0 * t))
	Synth.mix_into(b, gong, 0, 0.35)
	Synth.mix_into(b, Synth.noise(0.4, 0.001, 0.12, 0.4, rng), 0, 0.3)
	Synth.mix_into(b, Synth.sweep(0.8, 70.0, 40.0, 0, 0.003, 0.4), 0, 0.6)
	# voice "BOSS!" (deep)
	var f := 78.0
	var vo := _vox([
		[0.0, f, 400.0, 800.0, 2400.0, 0.0, 0.0, 0.0],
		[0.012, f, 420.0, 820.0, 2400.0, 1.0, 0.0, 0.0],
		[0.14, f * 1.06, 520.0, 880.0, 2450.0, 1.0, 0.0, 0.0],
		[0.48, f * 0.94, 500.0, 860.0, 2400.0, 1.0, 0.0, 0.0],
		[0.56, f * 0.9, 480.0, 1100.0, 2500.0, 0.15, 0.45, 0.0],
		[0.88, f * 0.9, 480.0, 1100.0, 2500.0, 0.0, 0.4, 0.0],
		[0.98, f * 0.9, 480.0, 1100.0, 2500.0, 0.0, 0.0, 0.0]], rng, 0.2)
	var at := int(0.35 * R)
	_plosive(b, 0.35, 0.15, 0.6, rng)
	Synth.mix_into(b, vo, at, 1.1)
	# brass fanfare: E minor, low saw stack
	var notes := [[0.0, 40.0, 0.25], [0.28, 43.0, 0.25], [0.56, 47.0, 0.25], [0.84, 52.0, 0.8]]
	for nt in notes:
		var len := int(float(nt[2]) * R)
		for iv in [0.0, 7.0, 12.0]:
			var tone := _chip_note(Synth.midi_hz(float(nt[1]) + iv), len, 3, 0.5, false)
			var brass := Synth.resonate(tone, 500.0, 900.0, 300.0)
			Synth.mix_into(b, brass, int((1.15 + float(nt[0])) * R), 0.9)
	return b


## LAST ONE! – heartbeat + two-tone alarm + tense voice; v 0..3 ends with that player's hicks
## (player colour), v 4 = neutral.
func _gen_announce_last_player(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.1)
	for beat in 3:   # lub-dub
		var t0 := 0.05 + beat * 0.62
		Synth.mix_into(b, Synth.sweep(0.12, 75.0, 45.0, 0, 0.004, 0.05), int(t0 * R), 0.9)
		Synth.mix_into(b, Synth.sweep(0.1, 65.0, 40.0, 0, 0.004, 0.04), int((t0 + 0.17) * R), 0.65)
	for k in 6:   # alarm
		var fq := 988.0 if k % 2 == 0 else 740.0
		Synth.mix_into(b, _chip_note(fq, int(0.11 * R), 1, 0.5, false), int((0.1 + k * 0.13) * R), 0.12)
	var f := 140.0
	var vo := _vox([
		[0.0, f, 350.0, 1100.0, 2500.0, 0.0, 0.0, 0.0],
		[0.03, f, 350.0, 1100.0, 2500.0, 0.7, 0.0, 0.0],
		[0.1, f * 1.06, 750.0, 1250.0, 2600.0, 1.0, 0.0, 0.0],
		[0.26, f * 1.06, 700.0, 1300.0, 2600.0, 1.0, 0.0, 0.0],
		[0.3, f, 600.0, 1500.0, 2600.0, 0.0, 0.45, 0.0],
		[0.4, f, 600.0, 1500.0, 2600.0, 0.0, 0.0, 0.0],
		[0.46, f * 1.19, 300.0, 700.0, 2300.0, 0.0, 0.0, 0.0],
		[0.5, f * 1.19, 300.0, 700.0, 2300.0, 0.8, 0.0, 0.0],
		[0.6, f * 1.26, 680.0, 1100.0, 2500.0, 1.0, 0.0, 0.0],
		[0.82, f * 1.19, 620.0, 1150.0, 2500.0, 1.0, 0.0, 0.0],
		[0.9, f * 1.12, 260.0, 1700.0, 2600.0, 0.55, 0.0, 0.0],
		[1.02, f * 1.12, 260.0, 1700.0, 2600.0, 0.0, 0.0, 0.0]], rng, 0.3)
	_plosive(b, 0.75 + 0.4, 0.7, 0.35, rng)   # the "t" of LAST
	Synth.mix_into(b, vo, int(0.75 * R), 1.0)
	if v < PLAYER_VOICES.size():
		var hic := _hicks_once(rng, HICKS_PITCH[v], v, 0.18)
		Synth.normalize(hic, 0.7)
		Synth.mix_into(b, hic, int(1.85 * R), 1.0)
	else:
		Synth.mix_into(b, _chip_note(988.0, int(0.18 * R), 1, 0.5, false), int(1.85 * R), 0.2)
	return b


## REVIVE! – happy rising arpeggio + sparkle + voice; v 0..3 ends with that player's hicks.
func _gen_announce_revive(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.7)
	var root := 67.0
	var arp := [0.0, 4.0, 7.0, 12.0, 16.0, 19.0, 24.0]
	for k in arp.size():
		Synth.mix_into(b, _chip_note(Synth.midi_hz(root + arp[k]), int(0.09 * R), 2 if k % 2 == 0 else 1, 0.25, false), int(k * 0.055 * R), 0.22)
	for k in 8:
		Synth.mix_into(b, Synth.sweep(0.05, rng.randf_range(3000.0, 4200.0), rng.randf_range(4500.0, 5500.0), 0, 0.002, 0.03), int(rng.randf_range(0.0, 1.3) * R), 0.07)
	var f := 190.0
	var vo := _vox([
		[0.0, f, 350.0, 1300.0, 1700.0, 0.0, 0.0, 0.0],
		[0.03, f, 350.0, 1300.0, 1700.0, 0.8, 0.0, 0.8],
		[0.1, f * 1.12, 300.0, 2300.0, 3000.0, 1.0, 0.0, 0.0],
		[0.18, f * 1.12, 300.0, 2300.0, 3000.0, 0.9, 0.0, 0.0],
		[0.22, f * 1.12, 300.0, 1500.0, 2500.0, 0.3, 0.2, 0.0],
		[0.27, f * 1.33, 750.0, 1200.0, 2600.0, 1.0, 0.0, 0.0],
		[0.48, f * 1.5, 450.0, 1900.0, 2700.0, 1.0, 0.0, 0.0],
		[0.58, f * 1.5, 300.0, 2300.0, 3000.0, 0.8, 0.0, 0.0],
		[0.63, f * 1.5, 300.0, 1500.0, 2500.0, 0.25, 0.25, 0.0],
		[0.72, f * 1.5, 300.0, 1500.0, 2500.0, 0.0, 0.0, 0.0]], rng, 0.35)
	Synth.mix_into(b, vo, int(0.36 * R), 1.0)
	# major chord bloom
	for iv in [0.0, 4.0, 7.0, 12.0]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + iv), int(0.45 * R)), int(1.08 * R), 0.1)
	if v < PLAYER_VOICES.size():
		var hic := _hicks_once(rng, HICKS_PITCH[v] * 1.1, v, 0.16)
		Synth.normalize(hic, 0.7)
		Synth.mix_into(b, hic, int(1.1 * R), 0.9)
	return b


## Highscore: triumphant-silly fanfare (~3.5 s): drum roll, brass march in C, kazoo-ish
## hiccup gags, cymbal and a big final chord with a happy hic on top.
func _gen_highscore(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(3.6)
	var q := 0.2   # 8th at 150 BPM
	for k in 10:   # snare roll crescendo
		Synth.mix_into(b, _snare(rng), int(k * 0.04 * R), 0.08 + 0.025 * k)
	var t0 := 0.42
	Synth.mix_into(b, _kick(), int(t0 * R), 0.9)
	Synth.mix_into(b, Synth.noise(1.0, 0.002, 0.4, 0.9, rng), int(t0 * R), 0.15)
	# melody: G C E G | E G C' (hold) – ta-ta-ta-TAAA, ta-ta-TAAAA
	var mel := [[0, 67, 1], [1, 72, 1], [2, 76, 1], [3, 79, 2], [5, 76, 1], [6, 79, 1], [7, 84, 4]]
	for m in mel:
		var at := int((t0 + float(m[0]) * q) * R)
		var len := int(float(m[2]) * q * R) - 200
		Synth.mix_into(b, _trumpet(Synth.midi_hz(float(m[1])), len, int(m[2]) >= 2), at, 0.2)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(float(m[1]) - 4.0 if int(m[1]) != 67 else 64.0), len), at, 0.11)
		Synth.mix_into(b, _snare(rng), at, 0.12)
	# oom-pah under it
	for k in 6:
		var at := int((t0 + k * 2 * q) * R)
		Synth.mix_into(b, _chip_note(Synth.midi_hz(36.0 if k % 2 == 0 else 43.0), int(q * R), 2, 0.5, false), at, 0.4)
	# hiccup gags answering
	_hic_gag(b, int((t0 + 4.0 * q) * R), 0.3)
	_hic_gag(b, int((t0 + 4.5 * q) * R), 0.25)
	# final: chord C major + cymbal + happy hic
	var tf := t0 + 7.0 * q
	for iv in [48.0, 60.0, 64.0, 67.0, 72.0]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(iv), int(1.3 * R), true), int(tf * R), 0.08)
	Synth.mix_into(b, Synth.noise(1.4, 0.002, 0.6, 0.95, rng), int(tf * R), 0.18)
	Synth.mix_into(b, _kick(), int(tf * R), 0.9)
	var hic := _hicks_once(rng, 1.25, 1, 0.16)
	Synth.normalize(hic, 0.6)
	Synth.mix_into(b, hic, int((tf + 1.05) * R), 0.8)
	for k in 6:   # sparkle
		Synth.mix_into(b, Synth.sweep(0.05, rng.randf_range(3000.0, 4000.0), 5000.0, 0, 0.002, 0.03), int((tf + rng.randf_range(0.0, 1.0)) * R), 0.07)
	return b


## Chili crate break: splintering wood + rustling chilies + sharp "tsss" fire puff.
func _gen_crate_break(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	Synth.mix_into(b, Synth.noise(0.12, 0.0005, 0.03, 0.7, rng), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.18, 160.0, 80.0, 0, 0.002, 0.06), 0, 0.6)
	for k in 12:   # splinters
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0003, 0.007, 0.9, rng), rng.randf_range(700.0, 2200.0), 600.0, 120.0), int(rng.randf_range(0.0, 0.25) * R), 4.0)
	for k in 16:   # chili rustle: tiny dry grains
		Synth.mix_into(b, _hat(rng, 0.006), int(rng.randf_range(0.08, 0.6) * R), 0.25)
	# fire puff: swelling hiss + low whoomp
	var puff := _bandnoise(0.45, 2600.0, 3600.0, 1400.0, 0.05, 0.15, rng)
	Synth.mix_into(b, puff, int(0.18 * R), 3.0)
	Synth.mix_into(b, Synth.noise(0.3, 0.02, 0.1, 0.12, rng), int(0.18 * R), 0.7)
	return b


## Frost touch on a player: icy clink + crackle + cold hiss.
func _gen_mint_frost_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.65)
	for k in 3:
		Synth.mix_into(b, _bell(rng.randf_range(2100.0, 3200.0), 0.35, 0.08), int(k * rng.randf_range(0.015, 0.04) * R), 0.35)
	var t := 0.0
	var dens := 0.008
	while t < 0.5:   # crackle, thinning out
		Synth.mix_into(b, _hat(rng, 0.002), int(t * R), rng.randf_range(0.2, 0.5))
		t += dens * rng.randf_range(0.5, 1.8)
		dens *= 1.12
	var hiss := Synth.noise(0.5, 0.01, 0.15, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 6000.0, 5000.0, 2500.0), 0, 1.6)
	Synth.mix_into(b, Synth.sweep(0.12, 300.0, 180.0, 0, 0.002, 0.05), 0, 0.35)   # body
	return b


## Peppermint ghost dies: "pfft" pop + shattering mint crystals (glass) + tinkling fall.
func _gen_mint_die(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, Synth.noise(0.12, 0.002, 0.04, 0.35, rng), 0, 1.0)                  # pfft
	Synth.mix_into(b, Synth.sweep(0.15, 220.0, 90.0, 0, 0.002, 0.05), 0, 0.5)
	for k in 14:   # shatter
		var at := rng.randf_range(0.0, 0.12)
		Synth.mix_into(b, _bell(rng.randf_range(2500.0, 5500.0), 0.15, 0.03), int(at * R), rng.randf_range(0.12, 0.25))
	Synth.mix_into(b, Synth.noise(0.15, 0.001, 0.05, 1.0, rng), 0, 0.3)
	for k in 8:    # crystals tinkling down
		var at := 0.15 + k * rng.randf_range(0.07, 0.11)
		Synth.mix_into(b, _bell(rng.randf_range(3000.0, 4500.0) * (1.0 - 0.04 * k), 0.2, 0.05), int(at * R), 0.15 * (1.0 - 0.08 * k))
	var br := Synth.noise(0.5, 0.05, 0.2, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(br, 2500.0, 900.0, 600.0), int(0.05 * R), 1.0)      # breath out
	return b


var _gain_cache := {}


func _hic_gag(out: PackedFloat32Array, at: int, gain: float = 0.25) -> void:
	Synth.mix_wrap(out, Synth.sweep(0.07, 500.0, 1300.0, 1, 0.002, 0.03, 0.3), at, gain)


## Wasabi whale boss theme in D "in" pentatonic (WHALE_TRANSPOSE per phase).
##   P1 heavy: slow quarter-note wobble bass, taiko "DON . . DON", sparse shakuhachi-ish lead, water drips
##   P2 + 8th wobble, water arps (8ths), woodblock offbeats, full lead
##   P3 + 16th water arps, taiko "doko-doko" rolls, 8th-triplet-ish wobble, +1 semitone
##   P4 + lead an octave up, whale-call siren, hiccup gags, double taiko, +3 semitones
func _song_whale(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, phase: int) -> void:
	var R := Synth.RATE
	phase = clampi(phase, 1, 4)
	var tr: int = WHALE_TRANSPOSE[phase - 1]
	var n := out.size()
	var bar_len := 16 * STEP
	var roots := [38, 38, 39, 38, 43, 44, 43, 39]   # D D Eb D G Ab G Eb (bass, MIDI)
	# --- wobble bass: saw through a 2-pole lowpass whose cutoff wobbles (whole cycles per beat)
	var wob_per_beat: float = [1.0, 2.0, 3.0, 4.0][phase - 1]
	var lp1 := 0.0
	var lp2 := 0.0
	var ph := 0.0
	var sub_ph := 0.0
	for i in n:
		var bar := i / bar_len
		var r: int = roots[bar % 8] + tr - 12
		var f := Synth.midi_hz(r)
		ph = fmod(ph + f / R, 1.0)
		sub_ph = fmod(sub_ph + f * 0.5 / R, 1.0)
		var beat_pos := float(i) / float(STEP * 4)
		var w := 0.5 - 0.5 * cos(TAU * wob_per_beat * beat_pos)
		var cut := (90.0 + 1100.0 * w * w) / R
		var c := 1.0 - exp(-TAU * cut)
		var x := Synth.osc(3, ph) * 0.8 + Synth.osc(1, ph, 0.5) * 0.2
		lp1 += (x - lp1) * c
		lp2 += (lp1 - lp2) * c
		var in_bar := float(i % bar_len) / bar_len
		var gate := minf(in_bar * bar_len / 200.0, 1.0)   # tiny re-attack per bar
		out[i] += (lp2 * 0.32 + sin(TAU * sub_ph) * 0.12) * gate
	# --- drums & arps per step
	var arp := [0, 2, 3, 4, 3, 2, 1, 2, 0, 3, 4, 2, 3, 1, 2, 4]   # IN_SCALE indices
	for bar in 8:
		var bar_off: int = bar * bar_len
		var r: int = roots[bar] + tr
		for st in 16:
			var at: int = bar_off + st * STEP
			# taiko: big DON on 1 (and 3 from P2), doko-doko from P3, double from P4
			var don := st == 0 or (phase >= 2 and st == 8) or (phase == 1 and st == 10 and bar % 2 == 1)
			if don:
				Synth.mix_wrap(out, _taiko(rng, 1.0), at, 0.75)
			if phase >= 3 and (st == 12 or st == 13 or st == 14 or (st == 15 and bar % 2 == 1)):
				Synth.mix_wrap(out, _taiko(rng, 1.5), at, 0.32)
			if phase >= 4 and st == 6:
				Synth.mix_wrap(out, _taiko(rng, 1.2), at, 0.5)
			# rim / kakko click
			if (phase >= 2 and st % 4 == 2) or (phase >= 3 and st % 2 == 1 and st % 4 != 1):
				Synth.mix_wrap(out, _woodblock(st % 8 == 2), at, 0.16)
			# water arps: pentatonic plinks with a bubble blip
			var arp_on := (phase >= 3) or (phase == 2 and st % 2 == 0) or (phase == 1 and st % 4 == 2 and bar % 2 == 0)
			if arp_on:
				var deg: int = IN_SCALE[arp[st] % 5]
				var octv := 24 + (12 if (st / 4) % 2 == 1 and phase >= 3 else 0)
				Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(r + octv + deg), STEP * 2), at, 0.1 if phase >= 3 else 0.12)
		# shakuhachi-ish lead (breathy sine + vibrato), 2-bar phrases
		var lead := [
			[[0, 7, 6], [8, 5, 2], [12, 7, 4]],
			[[0, 8, 8], [10, 7, 2], [12, 5, 4]],
			[[0, 3, 4], [4, 5, 4], [8, 7, 8]],
			[[0, 8, 4], [4, 7, 2], [6, 5, 2], [8, 3, 8]],
			[[0, 12, 6], [6, 13, 2], [8, 12, 4], [12, 10, 4]],
			[[0, 8, 8], [8, 7, 8]],
			[[0, 7, 4], [4, 12, 4], [8, 15, 4], [12, 13, 4]],
			[[0, 12, 6], [6, 8, 2], [8, 7, 8]],
		]
		for nt in lead[bar]:
			if phase == 1 and nt[0] % 8 != 0:
				continue
			var octl := 12 if phase >= 4 else 0
			var tone := _shaku(Synth.midi_hz(62 + tr + octl + int(nt[1])), int(nt[2]) * STEP - 150, rng)
			Synth.mix_wrap(out, tone, bar_off + int(nt[0]) * STEP, 0.16 if phase < 4 else 0.13)
		# hiccup gags
		if bar == 7 or (phase >= 4 and bar % 2 == 1):
			_hic_gag(out, bar_off + 14 * STEP, 0.2)
	# water drips (P1/P2 atmosphere)
	if phase <= 2:
		for k in 10:
			var at := int(rng.randf_range(0.0, float(n)))
			var fd := rng.randf_range(900.0, 1600.0)
			Synth.mix_wrap(out, Synth.sweep(0.05, fd, fd * 1.9, 0, 0.002, 0.02), at, 0.08)
	# P4 whale-call siren: slow moan, whole cycles per loop
	if phase >= 4:
		var wph := 0.0
		for i in n:
			var k := float(i) / n
			var f := Synth.midi_hz(57 + tr) * (1.0 + 0.33 * (0.5 - 0.5 * cos(TAU * 4.0 * k)))
			wph = fmod(wph + f / R, 1.0)
			out[i] += sin(TAU * wph) * 0.05 * (0.5 + 0.5 * sin(TAU * 2.0 * k))


## Dönermann identity on top of the boss riff: saz (plucked lute) in E Hijaz (E F G# A B C D – the
## phrygian riff plus the major third) and darbuka in maqsum (D T . T D . T .). Bars on F/G/F# roots get
## a root/fifth saz drone instead, so nothing clashes. Escalation per phase:
##   P1 saz call on bars 0+4 only, soft doums     P2 call+answer (bars 0,1,4,5), full maqsum
##   P3 every E bar, tremolo on long notes, tek fills   P4 + 16th tremolo everywhere, double-time fills
func _doener_layer(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, phase: int, roots: Array, tr: int) -> void:
	var call := [64, 65, 68, 65, 64, 0, 71, 69]
	var answer := [68, 69, 71, 72, 71, 69, 68, 65]
	var g_saz: float = [0.0, 0.22, 0.24, 0.26, 0.26][phase]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var root: int = roots[bar]
		var e_bar: bool = root == 40
		var play := false
		if phase == 1:
			play = bar == 0 or bar == 4
		elif phase == 2:
			play = bar in [0, 1, 4, 5]
		else:
			play = e_bar
		if play and e_bar:
			var mel: Array = call if bar % 2 == 0 else answer
			for e in 8:
				var nt: int = mel[e]
				if nt == 0:
					continue
				var hz := Synth.midi_hz(nt + tr)
				var trem: bool = phase >= 4 or (phase >= 3 and (e == 7 or mel[mini(e + 1, 7)] == 0))
				if trem:
					for k in 2:
						Synth.mix_wrap(out, _saz(hz, STEP + 400, rng), bar_off + (e * 2 + k) * STEP, g_saz * (1.0 if k == 0 else 0.7))
				else:
					Synth.mix_wrap(out, _saz(hz, STEP * 2 + 600, rng), bar_off + e * 2 * STEP, g_saz)
		elif phase >= 2 and not e_bar:
			# drone: root + fifth on the "and"s, keeps the colour without fighting the riff
			for e in [1, 3, 5, 7]:
				var dn: int = root + 24 + (7 if e == 3 or e == 7 else 0) + tr
				Synth.mix_wrap(out, _saz(Synth.midi_hz(dn), STEP * 2, rng), bar_off + e * 2 * STEP, g_saz * 0.6)
		# darbuka maqsum on the 16th grid: D=0, T=2, T=6, D=8, T=12 (+ fills)
		for s in 16:
			var at: int = bar_off + s * STEP
			if s == 0 or s == 8:
				Synth.mix_wrap(out, _darbuka(rng, true), at, 0.3 if phase == 1 else 0.4)
			elif phase >= 2 and (s == 2 or s == 6 or s == 12):
				Synth.mix_wrap(out, _darbuka(rng, false), at, 0.22)
			elif phase >= 3 and bar % 2 == 1 and s >= 13:
				Synth.mix_wrap(out, _darbuka(rng, false), at, 0.15)
			elif phase >= 4 and s % 2 == 1:
				Synth.mix_wrap(out, _darbuka(rng, false), at, 0.08)


## Saz: Karplus-Strong pluck with a bright metallic attack and a little string buzz.
func _saz(freq: float, samples: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(samples)
	var period: int = maxi(2, int(round(Synth.RATE / freq)))
	var ring := PackedFloat32Array()
	ring.resize(period)
	for i in period:
		ring[i] = rng.randf_range(-1.0, 1.0) * (0.6 + 0.4 * sin(PI * float(i) / period))
	var idx := 0
	var prev := 0.0
	for i in samples:
		var x: float = ring[idx]
		var nxt: float = ring[(idx + 1) % period]
		ring[idx] = (x * 0.62 + nxt * 0.38) * 0.9965
		idx = (idx + 1) % period
		var y := x - 0.55 * prev   # pre-emphasis: brighter, plectrum-like
		prev = x
		y = y + 0.18 * absf(y) * y   # mild buzz (asymmetric)
		b[i] = y * 0.5 * clampf(float(samples - i) / 300.0, 0.0, 1.0)
	return b


## Darbuka: doum = deep pitched centre hit, tek = bright rim click.
func _darbuka(rng: RandomNumberGenerator, doum: bool) -> PackedFloat32Array:
	if doum:
		var b := Synth.sweep(0.22, 150.0, 85.0, 0, 0.001, 0.09)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.015, 0.6, rng), 900.0, 700.0, 400.0), 0, 0.25)
		return b
	var t := Synth.resonate(Synth.noise(0.05, 0.0003, 0.018, 1.0, rng), 3200.0, 2800.0, 900.0)
	Synth.mix_into(t, Synth.sweep(0.03, 620.0, 540.0, 0, 0.0005, 0.01), 0, 0.3)
	return t


## Taiko: pitched membrane thump + skin noise; `hi` > 1 = smaller drum.
func _taiko(rng: RandomNumberGenerator, hi: float) -> PackedFloat32Array:
	var b := Synth.sweep(0.45 / hi, 120.0 * hi, 52.0 * hi, 0, 0.001, 0.16 / hi)
	Synth.mix_into(b, Synth.sweep(0.12, 240.0 * hi, 110.0 * hi, 2, 0.001, 0.04), 0, 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.02, 0.5, rng), 500.0 * hi, 300.0 * hi, 300.0), 0, 0.5)
	return b


func _woodblock(accent: bool) -> PackedFloat32Array:
	var f := 1250.0 if accent else 950.0
	var b := Synth.sweep(0.05, f, f * 0.96, 0, 0.0005, 0.012)
	Synth.mix_into(b, Synth.sweep(0.03, f * 2.7, f * 2.6, 0, 0.0005, 0.006), 0, 0.4)
	return b


## Water pluck: koto-ish triangle pluck with a short upward "bloop" at the start.
func _water_pluck(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var f := freq * (1.0 + 0.5 * exp(-t / 0.012))
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.002, 1.0) * exp(-t / 0.14)
		var rel := samples - i
		if rel < 150:
			e *= float(rel) / 150.0
		b[i] = (Synth.osc(2, ph) * 0.7 + sin(TAU * ph) * 0.3) * e
	return b


## Shakuhachi-ish: sine + 2nd/3rd partial, delayed vibrato, breath noise, "muraiki" attack chiff.
func _shaku(freq: float, samples: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var R := Synth.RATE
	samples = maxi(samples, 400)
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	var lp := 0.0
	for i in samples:
		var t := float(i) / R
		var vib := 0.012 * minf(maxf(t - 0.15, 0.0) / 0.2, 1.0) * sin(TAU * 5.2 * t)
		var f := freq * (1.0 - 0.03 * exp(-t / 0.04) + vib)
		ph = fmod(ph + f / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var e := minf(t / 0.05, 1.0)
		var rel := samples - i
		if rel < 600:
			e *= float(rel) / 600.0
		var breath := lp * (0.35 * exp(-t / 0.06) + 0.08)
		b[i] = (sin(TAU * ph) + sin(TAU * 2.0 * ph) * 0.18 + sin(TAU * 3.0 * ph) * 0.06 + breath) * e
	return b


## Whale suction loop: low roaring intake + swirling whirlpool band + gurgles (seamless).
func _suck_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var swirl := roundf(6.0 * loop_s)   # whole cycles per loop
	var lp := 0.0
	var lp2 := 0.0
	var bp_y1 := 0.0
	var bp_y2 := 0.0
	var hum := roundf(46.0 * loop_s) / loop_s
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.05
		lp2 += (lp - lp2) * 0.05
		# swirling resonant band 350..900 Hz
		var fc := 600.0 + 280.0 * sin(TAU * swirl * k)
		var r := 0.985
		var a1 := 2.0 * r * cos(TAU * fc / R)
		var y := w * 0.05 + a1 * bp_y1 - r * r * bp_y2
		bp_y2 = bp_y1
		bp_y1 = y
		out[i] += lp2 * 5.0 + y * 0.9 + sin(TAU * hum * t) * 0.18 * (0.8 + 0.2 * sin(TAU * 3.0 * k))
	for g in 9:
		var at := int(rng.randf_range(0.0, float(n)))
		var fb := rng.randf_range(120.0, 260.0)
		Synth.mix_wrap(out, Synth.sweep(0.09, fb, fb * 2.4, 0, 0.004, 0.035), at, 0.25)


## Arena ambience: breathing wind, a slowly beating cafeteria-fridge hum, distant echoed
## hiccups and bubbles. Everything wraps around, so the loop is seamless.
func _ambient_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	## Kueche: Dunstabzug (fan rush + blade hum), Brutzeln aus Pfannen (swelling sizzle + crackle), Geschirr
	## (plate clinks, cutlery rattles, one stack clatter), plus the distant hiccups + bubbles of the old bed.
	## All LFOs whole cycles per loop, one-shots mix_wrap -> seamless (loop_mode 2).
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	# Dunstabzug: steady low rush (two one-pole lowpasses) + blade-pass hum 96/192 Hz + faint motor whine
	var lp := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	var fb := roundf(96.0 * loop_s) / loop_s
	var fwh := roundf(1180.0 * loop_s) / loop_s
	for i in n:
		var ph := float(i) / n
		var t := float(i) / R
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.07
		lp2 += (lp - lp2) * 0.12
		lp3 += (lp2 - lp3) * 0.02   # ~70 Hz highpass: no sub rumble in the bed
		var sw := 0.9 + 0.1 * sin(TAU * 3.0 * ph + 0.4)
		out[i] += (lp2 - lp3) * 1.8 * sw
		out[i] += (sin(TAU * fb * t) * 0.022 + sin(TAU * 2.0 * fb * t) * 0.014 + sin(TAU * fwh * t) * 0.0025) * sw
	# Brutzeln: highpassed hiss swelling twice per loop (pans being stirred) + crackle grains + fat spits
	var prev := 0.0
	var hl := 0.0
	for i in n:
		var ph := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		hl += (hp - hl) * 0.45
		out[i] += hl * 0.07 * (0.55 + 0.45 * pow(0.5 + 0.5 * sin(TAU * 2.0 * ph + 1.1), 2.0))
	for c in 180:
		var ph := rng.randf()
		var g := 0.5 + 0.5 * pow(0.5 + 0.5 * sin(TAU * 2.0 * ph + 1.1), 2.0)
		Synth.mix_wrap(out, Synth.noise(0.005, 0.0002, 0.0012, 1.0, rng), int(ph * n), rng.randf_range(0.05, 0.16) * g)
	for sp in 8:
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.04, 0.001, 0.012, 1.0, rng), 2800.0, 1700.0, 1500.0), rng.randi_range(0, n - 1), 0.12)
	# Geschirr: ceramic clinks (inharmonic pair), cutlery rattles, one stack clatter - all a bit away (soft)
	for k in 6:
		Synth.mix_wrap(out, _plate_clink(rng), int(rng.randf_range(0.0, loop_s) * R), rng.randf_range(0.05, 0.09))
	for k in 3:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		for q in rng.randi_range(3, 5):
			Synth.mix_wrap(out, _tink(rng, q % 2 == 0), at + int(q * rng.randf_range(0.03, 0.07) * R), 0.03)
	var st_at := int(rng.randf_range(0.0, loop_s) * R)
	for q in 8:
		Synth.mix_wrap(out, _plate_clink(rng), st_at + int(q * rng.randf_range(0.025, 0.05) * R), 0.07 * (1.0 - q / 10.0))
	# distant hiccups: muffled, with two quiet echoes (the game's signature, kept from the old bed)
	for k in 4:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		var fh := rng.randf_range(350.0, 650.0)
		var hic := Synth.sweep(0.09, fh, fh * rng.randf_range(1.8, 2.6), 1, 0.003, 0.035, 0.3)
		hic = Synth.resonate(hic, 900.0, 900.0, 600.0)
		Synth.normalize(hic, 1.0)
		var g := rng.randf_range(0.1, 0.16)
		Synth.mix_wrap(out, hic, at, g)
		Synth.mix_wrap(out, hic, at + int(0.23 * R), g * 0.35)
		Synth.mix_wrap(out, hic, at + int(0.47 * R), g * 0.12)
	# bubbles (blubb) from the stock pots
	for k in 5:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		for q in rng.randi_range(2, 4):
			var fbb := rng.randf_range(250.0, 500.0)
			Synth.mix_wrap(out, Synth.sweep(0.06, fbb, fbb * 2.2, 0, 0.003, 0.02), at + int(q * rng.randf_range(0.05, 0.1) * R), 0.1)


## Loop seam: filtered-noise state does not wrap -> a small step at the loop point (click). Spread the
## mismatch (predicted next sample vs. the loop start) as a 30 ms ramp over the loop's tail.
func _seam_fix(out: PackedFloat32Array) -> void:
	var n := out.size()
	var k := mini(int(0.03 * Synth.RATE), n / 4)
	if n < 4 or k < 2:
		return
	var want_last := out[0] - (out[1] - out[0])
	var d := want_last - out[n - 1]
	for j in k:
		var x := float(j + 1) / k
		out[n - k + j] += d * x * x * (3.0 - 2.0 * x)


## Ceramic plate clink: two inharmonic partials, short, slightly dull (distance).
func _plate_clink(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.18)
	var f := rng.randf_range(2100.0, 3300.0)
	var r2 := rng.randf_range(1.38, 1.62)
	for i in b.size():
		var t := float(i) / R
		b[i] = (sin(TAU * f * t) + 0.5 * sin(TAU * f * r2 * t) + 0.25 * sin(TAU * f * 2.71 * t)) * exp(-t / 0.035) * minf(t / 0.0004, 1.0)
	Synth.mix_into(b, Synth.noise(0.01, 0.0002, 0.003, 1.0, rng), 0, 0.3)
	return b


## Distant charcoal grill fire: low breathing roar + sparse lowpassed pops/crackles (night market).
func _fire_far(out: PackedFloat32Array, rng: RandomNumberGenerator, gain: float) -> void:
	var R := Synth.RATE
	var n := out.size()
	var lp := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	for i in n:
		var ph := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.025
		lp2 += (lp - lp2) * 0.05
		lp3 += (lp2 - lp3) * 0.008
		out[i] += (lp2 - lp3) * 3.5 * gain * (0.7 + 0.3 * sin(TAU * 3.0 * ph + 2.0)) * (0.85 + 0.15 * sin(TAU * 7.0 * ph))
	for c in 140:
		var pop := Synth.resonate(Synth.noise(0.012, 0.0003, 0.004, 1.0, rng), rng.randf_range(700.0, 1600.0), 900.0, 700.0)
		Synth.mix_wrap(out, pop, rng.randi_range(0, n - 1), rng.randf_range(0.15, 0.5) * gain)
	for c in 5:   # bigger log snaps
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), 1100.0, 600.0, 900.0), rng.randi_range(0, n - 1), 0.6 * gain)


## Overheat steam loop: hissing (high-passed noise) with puffs pulsing ~4 Hz.
## Pulse/flutter rates are whole cycles per loop -> seamless; pitch_scale speeds it up.
func _steam_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := out.size()
	var loop_s := float(n) / Synth.RATE
	var pulse := roundf(4.0 * loop_s) / loop_s
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		lp += (hp - lp) * 0.5
		var puff := 0.55 + 0.45 * pow(0.5 + 0.5 * sin(TAU * pulse * t), 2.0)
		out[i] = lp * puff


## Overheat kettle loop: whistle with vibrato + alarm beeps twice per second.
func _kettle_bed(out: PackedFloat32Array, _rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var f := roundf(2400.0 * loop_s) / loop_s
	var vib := roundf(6.0 * loop_s) / loop_s
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		ph = fmod(ph + f * (1.0 + 0.012 * sin(TAU * vib * t)) / R, 1.0)
		out[i] = (sin(TAU * ph) + 0.35 * sin(TAU * 2.0 * ph)) * 0.25
	var beeps := int(roundf(2.0 * loop_s))
	for k in beeps:
		var at := int(float(k) / beeps * n)
		Synth.mix_wrap(out, _chip_note(1050.0, int(0.08 * R), 1, 0.5, false), at, 0.6)


## Burp mole dazed loop: cartoon birdies circling (tweets panning in/out via level) + soft whimper.
## All periodic parts have whole cycles per loop; events are wrap-mixed -> seamless.
func _dazed_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var circ := roundf(1.5 * loop_s) / loop_s   # "circling" level LFO
	var tweets := 10
	for k in tweets:
		var at := int(float(k) / tweets * n + rng.randf_range(-0.03, 0.03) * R)
		var fb := rng.randf_range(2600.0, 3600.0)
		var tw := Synth.sweep(0.07, fb, fb * rng.randf_range(1.25, 1.5), 0, 0.004, 0.05)
		var tw2 := Synth.sweep(0.05, fb * 1.3, fb * 0.95, 0, 0.003, 0.035)
		var lvl := 0.5 + 0.5 * sin(TAU * circ * float(at) / R)
		Synth.mix_wrap(out, tw, at, 0.25 + 0.35 * lvl)
		Synth.mix_wrap(out, tw2, at + int(0.075 * R), 0.2 + 0.3 * lvl)
	# whimper: two soft falling "mmh" moans per loop
	for k in 2:
		var at := int((0.2 + 0.5 * k) * n)
		var w := Synth.sweep(0.45, rng.randf_range(520.0, 600.0), 380.0, 2, 0.08, 0.3)
		var wv := Synth.resonate(w, 700.0, 500.0, 200.0)
		Synth.mix_wrap(out, wv, at, 0.35)
	# faint "spinning" whistle, whole cycles
	var f := roundf(1500.0 * loop_s) / loop_s
	var wob := roundf(3.0 * loop_s) / loop_s
	for i in n:
		var t := float(i) / R
		out[i] += sin(TAU * f * t + 3.0 * sin(TAU * wob * t)) * 0.025


## Heat layer, one bar: shaker 16ths, cowbell on son clave, conga slaps, mariachi chip trumpets
## (thirds-doubled stabs in bars 1/5, fast runs + vibrato hold as fills in bars 3/7).
func _heat_bar(out: PackedFloat32Array, STEP: int, bar: int, bar_off: int, r: int, third: int, rng: RandomNumberGenerator) -> void:
	var clave := [0, 3, 6, 10, 12]
	for st in 16:
		var at := bar_off + st * STEP
		Synth.mix_wrap(out, _shaker(rng), at, (0.07 if st % 4 == 2 else 0.04) * HEAT_GAIN)
		if st in clave:
			Synth.mix_wrap(out, _cowbell(st == 0), at, (0.14) * HEAT_GAIN)
		if st == 7 or st == 15:
			Synth.mix_wrap(out, Synth.sweep(0.09, 340.0, 270.0, 0, 0.002, 0.05), at, (0.22) * HEAT_GAIN)
		if st == 14:
			Synth.mix_wrap(out, Synth.sweep(0.12, 210.0, 175.0, 0, 0.002, 0.07), at, (0.22) * HEAT_GAIN)
	var tones := [r + 24, r + 24 + third, r + 31, r + 36, r + 36 + third, r + 43]
	if bar == 1 or bar == 5:
		for st in [10, 11, 14]:
			var len: int = STEP - 200 if st != 14 else STEP * 2 - 200
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[3]), len), bar_off + st * STEP, (0.13) * HEAT_GAIN)
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[2]), len), bar_off + st * STEP, (0.09) * HEAT_GAIN)
	elif bar == 3 or bar == 7:
		for k in 6:
			var st: int = 8 + k
			var hn: int = tones[maxi(k - 1, 0)] - (12 if k == 0 else 0)
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[k]), STEP - 150), bar_off + st * STEP, (0.12) * HEAT_GAIN)
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(hn), STEP - 150), bar_off + st * STEP, (0.07) * HEAT_GAIN)
		Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[5]), STEP * 2 - 100, true), bar_off + 14 * STEP, (0.14) * HEAT_GAIN)
		Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[4]), STEP * 2 - 100, true), bar_off + 14 * STEP, (0.09) * HEAT_GAIN)


func _song_rhythm(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, kind: String, roots: Array, minor: Array, tr: int = 0) -> void:
	var rh := RandomNumberGenerator.new()
	rh.seed = 404 if kind == CHILI_STEM else 505
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = int(roots[bar]) + tr
		var third := 3 if bool(minor[bar]) else 4
		if kind == CHILI_STEM:
			_chili_bar(out, STEP, bar, bar_off, rh)
		else:
			_water_bar(out, STEP, bar, bar_off, r, third, rh)


## Chili rhythm (bongo / guiro / shaker). Mid-high only (high-passed ~180 Hz) so it stays in the bass budget
## next to fight/heat/miniboss layers. Intensity is applied at runtime by player count.
func _chili_bar(out: PackedFloat32Array, STEP: int, bar: int, bar_off: int, rng: RandomNumberGenerator) -> void:
	var g := RHYTHM_GAIN
	for st in 16:
		var at := bar_off + st * STEP
		Synth.mix_wrap(out, _shaker(rng), at, (0.05 if st % 4 == 2 else 0.028) * g)
		if st == 0 or st == 10:
			Synth.mix_wrap(out, _bongo(false, rng), at, 0.16 * g)
		if st == 3 or st == 6 or st == 8 or st == 14:
			Synth.mix_wrap(out, _bongo(true, rng), at, 0.13 * g)
		if st == 4 or st == 12:
			Synth.mix_wrap(out, _guiro(st == 12, rng), at, 0.11 * g)
	if bar == 3 or bar == 7:
		Synth.mix_wrap(out, _guiro(true, rng), bar_off + 7 * STEP, 0.13 * g)


## Water / Gurke rhythm: drippy pluck + marimba 16ths on chord tones at r+24 and above (no bass).
func _water_bar(out: PackedFloat32Array, STEP: int, bar: int, bar_off: int, r: int, third: int, _rng: RandomNumberGenerator) -> void:
	var g := RHYTHM_GAIN
	var degs := [0, third, 7, 12, third + 12, 19]
	var pat := [0, -1, 2, 0, 1, -1, 4, 2, 0, -1, 3, 1, 2, -1, 5, 3]
	for st in 16:
		var at := bar_off + st * STEP
		var ix: int = int(pat[st])
		if ix < 0:
			if st % 4 == 3:
				Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(float(r + 36 + (7 if st == 15 else 12))), STEP), at, 0.045 * g)
			continue
		var n: int = r + 24 + int(degs[ix % degs.size()])
		if st % 4 == 0:
			Synth.mix_wrap(out, _marimba(Synth.midi_hz(float(n)), STEP * 2), at, 0.10 * g)
		else:
			Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(float(n)), STEP * 2), at, 0.07 * g)


func _hp(b: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * hz / float(Synth.RATE))
	var lp := 0.0
	for i in b.size():
		lp += (b[i] - lp) * a
		b[i] -= lp
	return b


## Open (high) or closed (low) bongo: mid tom + wood click, high-passed so it doesn't eat the bass budget.
func _bongo(high: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var f0 := 420.0 if high else 270.0
	var b := Synth.sweep(0.11 if high else 0.14, f0 * rng.randf_range(0.97, 1.04), f0 * 0.72, 0, 0.001, 0.045)
	Synth.mix_into(b, Synth.noise(0.02, 0.0004, 0.006, 0.55, rng), 0, 0.35)
	b[0] += 0.4 if high else 0.28
	return _hp(b, 180.0)


## Guiro scrape: amplitude-rippled mid-high noise. `long` = slightly longer rasp.
func _guiro(long: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 0.14 if long else 0.08
	var b := Synth.noise(dur, 0.004, dur * 0.55, 0.75, rng)
	var rate := 28.0 if long else 36.0
	for i in b.size():
		var t := float(i) / float(Synth.RATE)
		b[i] *= 0.55 + 0.45 * absf(sin(TAU * rate * t))
	return _hp(b, 400.0)


## Soft wooden marimba: fundamental + inharmonic partials, mid register, short decay.
func _marimba(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	samples = maxi(samples, 200)
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	for i in samples:
		var t := float(i) / R
		ph = fmod(ph + freq / R, 1.0)
		ph2 = fmod(ph2 + freq * 3.95 / R, 1.0)
		ph3 = fmod(ph3 + freq * 9.2 / R, 1.0)
		var e := minf(t / 0.003, 1.0) * exp(-t / 0.16)
		var rel := samples - i
		if rel < 200:
			e *= float(rel) / 200.0
		b[i] = (sin(TAU * ph) + 0.28 * sin(TAU * ph2) + 0.1 * sin(TAU * ph3)) * e
	return _hp(b, 160.0)


func _shaker(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.noise(0.05, 0.006, 0.025, 1.0, rng)
	var prev := 0.0
	for i in b.size():
		var x := b[i]
		b[i] = x - prev
		prev = x
	return b


func _cowbell(accent: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(0.12 * R)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var t := float(i) / R
		var e := exp(-t / (0.05 if accent else 0.035))
		b[i] = (Synth.osc(1, fmod(t * 587.0, 1.0)) + Synth.osc(1, fmod(t * 845.0, 1.0))) * 0.5 * e
	return b


## Chiptune mariachi trumpet: bright pulse/saw blend, quick swell, vibrato (stronger when `hold`).
func _trumpet(freq: float, samples: int, hold: bool = false) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var vib := (0.012 + (0.02 * minf(t / 0.15, 1.0) if hold else 0.0)) * sin(TAU * 6.5 * t)
		var f := freq * (1.0 + vib) * (1.0 - 0.04 * exp(-t / 0.015))   # little lip "scoop"
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.008, 1.0) * (0.85 + 0.15 * exp(-t / 0.04))
		var rel := samples - i
		if rel < 250:
			e *= float(rel) / 250.0
		b[i] = (Synth.osc(1, ph, 0.33) * 0.6 + Synth.osc(3, ph) * 0.4) * e
	return b


func _chip_note(freq: float, samples: int, wave: int, duty: float, hic: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var f := freq
		if hic and t < 0.018:
			f = freq * 2.0          # the "hic" blip
		f *= 1.0 + 0.006 * sin(TAU * 6.0 * t)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.003, 1.0) * (1.0 - 0.5 * float(i) / samples)
		var rel := samples - i
		if rel < 200:
			e *= float(rel) / 200.0
		b[i] = Synth.osc(wave, ph, duty) * e
	return b


func _kick() -> PackedFloat32Array:
	return Synth.sweep(0.12, 160.0, 45.0, 0, 0.001, 0.05)


func _snare(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.noise(0.1, 0.001, 0.035, 0.7, rng)
	Synth.mix_into(b, Synth.sweep(0.05, 260.0, 180.0, 2, 0.001, 0.02), 0, 0.5)
	return b


func _hat(rng: RandomNumberGenerator, decay: float) -> PackedFloat32Array:
	var b := Synth.noise(decay * 4.0, 0.0005, decay, 1.0, rng)
	var prev := 0.0
	for i in b.size():   # crude highpass
		var x := b[i]
		b[i] = x - prev
		prev = x
	return b
