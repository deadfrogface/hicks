extends "res://scripts/audio/sfx_gen_teile/sfx_gen_3.gd"
## Teil 4 von res://scripts/audio/sfx_gen.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx_gen.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

## Game-over jingle (~3 s, not looping): sad chromatic "wah wah wah wahhh", sinking bass,
## then a tiny embarrassed hiccup.
func _gen_game_over(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(3.6)
	var mel := [67, 66, 65, 64]
	var lens := [0.36, 0.36, 0.36, 1.3]
	var at := 0.0
	for i in mel.size():
		var n := int(lens[i] * R)
		var tone := PackedFloat32Array()
		tone.resize(n)
		var ph := 0.0
		for q in n:
			var t := float(q) / R
			var f := Synth.midi_hz(mel[i])
			if i == 3:
				f *= 1.0 + 0.03 * sin(TAU * 5.5 * t) * minf(t / 0.2, 1.0) - 0.04 * t / lens[i]
			else:
				f *= 1.0 - 0.05 * t / lens[i]     # each note sags ("wah")
			ph = fmod(ph + f / R, 1.0)
			var e := minf(t / 0.02, 1.0) * minf(float(n - q) / (0.05 * R), 1.0) * (0.8 + 0.2 * sin(PI * minf(t / 0.3, 1.0)))
			tone[q] = (Synth.osc(1, ph, 0.25) * 0.6 + Synth.osc(3, ph) * 0.4) * e
		Synth.mix_into(b, tone, int(at * R), 0.5)
		var bass := Synth.sweep(lens[i] - 0.02, Synth.midi_hz(mel[i] - 24), Synth.midi_hz(mel[i] - 25), 2, 0.01, lens[i] * 0.8)
		Synth.mix_into(b, bass, int(at * R), 0.6)
		Synth.mix_into(b, Synth.sweep(0.12, 150.0, 45.0, 0, 0.001, 0.05), int(at * R), 0.5)
		at += lens[i]
	# embarrassed hiccup + smaller echo
	Synth.mix_into(b, Synth.sweep(0.08, 520.0, 1400.0, 1, 0.002, 0.03, 0.3), int((at + 0.15) * R), 0.55)
	Synth.mix_into(b, Synth.sweep(0.06, 620.0, 1600.0, 1, 0.002, 0.025, 0.3), int((at + 0.42) * R), 0.3)
	# soft A-minor pillow under the hiccups: the final E resolves into the stats loop (A minor)
	var pil := int((at - 0.1) * R)
	Synth.mix_into(b, _soft_pad([57.0, 60.0, 64.0], int(0.9 * R), 0.25, 0.5), pil, 0.22)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(76), 0.6), int((at + 0.62) * R), 0.12)
	return Synth.fade_tail(b, 0.08)


## Stats done: two-note music-box "ding-ding" (v1: + sparkle and fifth, record run).
func _gen_stats_done(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(76), 0.8), 0, 0.5)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(81), 0.9), int(0.11 * R), 0.55)
	Synth.mix_into(b, _bell(Synth.midi_hz(93), 0.9, 0.35), int(0.11 * R), 0.12)
	if v == 1:
		for i in 4:
			Synth.mix_into(b, _musicbox(Synth.midi_hz([84, 88, 91, 96][i]), 0.4), int((0.22 + 0.06 * i) * R), 0.22)
	return Synth.fade_tail(b, 0.05)


## Mini-boss rage phase ("WUT!"): angry low growl rising + brass tritone stab + steam blast.
func _gen_miniboss_rage(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var f0 := 70.0 + 8.0 * v
	var growl := Synth.sweep(0.6, f0, f0 * 1.9, 1, 0.02, 0.25, 0.5)
	for q in growl.size():   # rough: amplitude flutter + soft clip
		growl[q] = tanh(growl[q] * 2.5 * (0.75 + 0.25 * sin(TAU * 31.0 * float(q) / R)))
	Synth.mix_into(b, Synth.resonate(growl, 650.0, 900.0, 260.0), 0, 0.5)   # "aaah" formant
	Synth.mix_into(b, growl, 0, 0.25)
	var root: int = 50 + int([0, 1, 3][v % 3])
	for n in [root, root + 6, root + 12]:
		Synth.mix_into(b, _tuba(Synth.midi_hz(n), int(0.32 * R)), int(0.12 * R), 0.22)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.32, 0.28, 0.03, 1.0, rng), 900.0, 5200.0, 1800.0), 0, 0.3)   # riser
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.55, 0.01, 0.35, 1.0, rng), 4200.0, 2600.0, 2200.0), int(0.32 * R), 0.22)
	Synth.mix_into(b, Synth.sweep(0.22, 120.0, 40.0, 0, 0.003, 0.12), int(0.3 * R), 0.55)   # bass hit on the peak
	return Synth.fade_tail(b, 0.05)


## Title: own silly-happy theme in C, ~132 BPM, 16 bars of 8ths (STEP = one 8th, 128 steps).
## Hook: "da-da-HIC!" – two pickup notes and an up-leap that starts with a hiccup blip, answered
## by a falling run. Form A A' B A'' (bar 12 = triple hic gag, bar 16 = drum fill into the loop).
## Oom-pah: triangle bass on 1/3, square chord "pah" on 2/4, kick/snare/shaker-hats.
func _song_title(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator) -> void:
	# 0 = rest, -1 = hold previous; notes with a "hic" blip are listed in HIC
	var mel := [
		[67, 67, 72, 0, 76, 74, 72, 0],     # C   hook
		[71, 0, 74, 0, 79, 77, 74, 0],      # G
		[72, 72, 76, 0, 81, 79, 76, 74],    # Am
		[72, 0, 69, 71, 72, 74, 0, 0],      # F (G)
		[67, 67, 72, 0, 76, 74, 72, 0],     # C   hook again
		[71, 0, 74, 0, 79, 77, 74, 0],      # G
		[77, 76, 74, 72, 74, 76, 77, 0],    # F
		[79, 0, 74, 0, 71, 0, 67, 0],       # G
		[81, -1, 79, 77, 76, -1, 77, 0],    # F   B part
		[76, -1, 72, 74, 76, 0, 72, 0],     # C
		[74, -1, 77, 81, 79, 77, 76, 74],   # Dm
		[79, 0, 79, 0, 79, 0, 83, 0],       # G   hic hic hic!
		[67, 67, 72, 0, 76, 74, 72, 0],     # C   hook
		[69, 72, 76, 0, 81, 79, 76, 0],     # Am
		[77, 76, 74, 72, 71, 72, 74, 0],    # F
		[74, -1, 71, 74, 79, 0, 0, 0],      # G   turnaround
	]
	var hic := {0: [2], 1: [2], 2: [2], 3: [5], 4: [2], 5: [2], 6: [6], 7: [6], 9: [6],
		11: [0, 2, 4], 12: [2], 13: [2], 14: [2], 15: [4]}
	var roots := [36, 43, 45, 41, 36, 43, 41, 43, 41, 36, 38, 43, 36, 45, 41, 43]
	var minor := [false, false, true, false, false, false, false, false, false, false, true, false, false, true, false, false]
	for bar in 16:
		var bar_off: int = bar * 8 * STEP
		var r: int = roots[bar]
		# lead: square 25 %, hold (-1) extends the previous note
		for e in 8:
			var note: int = mel[bar][e]
			if note <= 0:
				continue
			var len := 1
			while e + len < 8 and mel[bar][e + len] == -1:
				len += 1
			var is_hic: bool = hic.has(bar) and e in hic[bar]
			var tone := _chip_note(Synth.midi_hz(note), STEP * len - 300, 1, 0.25, is_hic)
			Synth.mix_wrap(out, tone, bar_off + e * STEP, 0.24)
			if bar >= 8 and bar < 12:   # B part: harmony a third/sixth below (triangle)
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(note - (3 if minor[bar] else 4)), STEP * len - 300, 2, 0.5, false), bar_off + e * STEP, 0.12)
			if is_hic:
				_hic_gag(out, bar_off + e * STEP, 0.12)
		# oom-pah: bass on 1/3 (bar 3 + 15: second half moves to the fifth), chord on 2/4
		var third := 3 if minor[bar] else 4
		for beat in 4:
			var at: int = bar_off + beat * 2 * STEP
			if beat % 2 == 0:
				var bn: int = r + (7 if beat == 2 and (bar == 3 or bar == 15) else 0)
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(bn), STEP * 2 - 400, 2, 0.5, false), at, 0.42)
			else:
				for iv in [12, 12 + third, 19]:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r + iv), STEP - 600, 1, 0.5, false), at, 0.06)
			# drums
			if beat % 2 == 0:
				Synth.mix_wrap(out, _kick(), at, 0.55)
			else:
				Synth.mix_wrap(out, _snare(rng), at, 0.24)
			Synth.mix_wrap(out, _hat(rng, 0.012), at, 0.1)
			Synth.mix_wrap(out, _hat(rng, 0.03), at + STEP, 0.07)
		if bar == 15:   # snare fill back into the hook
			for k in 4:
				Synth.mix_wrap(out, _snare(rng), bar_off + 6 * STEP + k * STEP / 2, 0.15 + 0.04 * k)
		# ---- design pass (Build a7319bd: warm chili/orange/gold palette, bubbles, pop-in cards, "Doener-Schluckauf")
		# warm pad: soft detuned saw triad under the oom-pah (body instead of only thin square "pah")
		for iv in [12, 12 + third, 19]:
			var fp := Synth.midi_hz(r + iv)
			var pad := Synth.sweep(float(8 * STEP) / Synth.RATE, fp, fp, 3, 0.12, 2.0)
			var pad2 := Synth.sweep(float(8 * STEP) / Synth.RATE, fp * 1.006, fp * 1.006, 3, 0.12, 2.0)
			for q in pad.size():
				pad[q] = (pad[q] + pad2[q]) * 0.5
			Synth.mix_wrap(out, Synth.resonate(pad, 900.0, 700.0, 500.0), bar_off, 0.035)
		# B part (bars 9-12): darbuka doum/tek groove -> Doener flavour, contrast to the A part
		if bar >= 8 and bar < 12:
			for e in 8:
				if e == 0 or e == 5:
					Synth.mix_wrap(out, _darbuka(rng, true), bar_off + e * STEP, 0.3)
				elif e == 2 or e == 3 or e == 6:
					Synth.mix_wrap(out, _darbuka(rng, false), bar_off + e * STEP, 0.13 if e != 3 else 0.08)
		# A'' (bars 13-16): marimba offbeat arpeggio lifts the last round
		if bar >= 12:
			for e in [1, 3, 5, 7]:
				var iv2: int = [12, 12 + third, 19, 24][(e / 2) % 4]
				Synth.mix_wrap(out, _marimba(Synth.midi_hz(r + iv2 + 12), STEP - 200), bar_off + e * STEP, 0.09)
		# bubbles (the title's floating bubbles): two tiny pops per bar on off-16ths
		for k in 2:
			var bb := _bubble(rng, 700.0, 1400.0)
			Synth.mix_wrap(out, bb, bar_off + (rng.randi_range(0, 7) * 2 + 1) * STEP / 2, 0.06)
		# bar 12 (triple hic gag): the four players' own hiccups answer in turn (Hickser-Motiv)
		if bar == 11:
			for k in 4:
				var hv := Synth.normalize(_hicks_once(rng, HICKS_PITCH[k], k, 0.09), 0.5)
				Synth.mix_wrap(out, hv, bar_off + (k * 2 + 1) * STEP, 0.16)


## Fight: driving A-minor arpeggios, four-on-the-floor, ~165 BPM.
## stem: "all" (full mix) or one of FIGHT_STEMS – stems are sample-aligned, equal-length loops:
##   base  = bass + kick + snare + 8th hats      lead = 16th square arpeggio
##   extra = counter-melody + 16th offbeat hats + claps     gag = hiccup blips / burp bass layer
## tr = transpose (semitones), endless = endless stage (0 = normal): 16th hats, tom fills, lead up an octave from 4.
func _song_fight(out: PackedFloat32Array, STEP: int, _rng: RandomNumberGenerator, stem: String = "all", tr: int = 0, endless: int = 0, night: bool = false, ice: bool = false) -> void:
	var all := stem == "all"
	var do_base := all or stem == "base"
	var do_lead := all or stem == "lead"
	var do_extra := all or stem == "extra"
	var do_gag := all or stem == "gag"
	var do_heat := stem == HEAT_STEM   # never in the full mix
	var do_chili := stem == CHILI_STEM
	var do_water := stem == WATER_STEM
	var rh := RandomNumberGenerator.new()
	rh.seed = 303
	# separate deterministic RNGs per stem so the full mix == sum of stems
	var rb := RandomNumberGenerator.new()
	rb.seed = 101
	var re := RandomNumberGenerator.new()
	re.seed = 202
	# Am F C G Am F G E
	var roots := [45, 41, 48, 43, 45, 41, 43, 40]
	var minor := [true, false, false, false, true, false, false, false]
	var arp := [0, 1, 2, 3, 2, 1, 2, 3, 0, 1, 2, 3, 4, 3, 2, 1]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = roots[bar] + tr
		var third := 3 if minor[bar] else 4
		var lo := 12 if endless >= 4 else 0
		var tones := [r + 24 + lo, r + 24 + third + lo, r + 31 + lo, r + 36 + lo, r + 36 + third + lo]
		for s in 16:
			var at: int = bar_off + s * STEP
			if do_lead:
				var n: int = tones[arp[(s + bar) % 16] % tones.size()]
				var g := 0.2 if s % 4 == 0 else 0.13
				if night:   # pipa-ish plucked arp, softer – the erhu carries the tune
					Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(n), STEP * 2), at, g * 0.8)
				elif ice:   # celesta arp an octave up, crystalline
					Synth.mix_wrap(out, _celesta(Synth.midi_hz(n + 12), float(STEP * 3) / Synth.RATE), at, g * 0.9)
				else:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n), STEP - 150, 1, 0.125, s % 8 == 0), at, g)
			if do_base:
				if s % 2 == 0:
					var bn: int = r - 12 + (12 if s % 4 == 2 else 0)
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(bn), STEP * 2 - 250, 2, 0.5, false), at, 0.42)
				if s % 4 == 0:
					Synth.mix_wrap(out, _kick(), at, 0.65)
				if s == 4 or s == 12 or (bar == 7 and s >= 12):
					Synth.mix_wrap(out, _snare(rb), at, 0.3)
				if s % 2 == 0 and not night and not ice:
					Synth.mix_wrap(out, _hat(rb, 0.01), at, 0.08)
				if ice:   # spoon-on-glass tinks instead of hats, sleigh-ish shimmer on the offbeats
					if s % 2 == 0:
						Synth.mix_wrap(out, _tink(rb, s % 4 == 0), at, 0.09 if s % 4 == 0 else 0.06)
					if s % 4 == 2:
						Synth.mix_wrap(out, _shaker(rb), at, 0.05)
				if night:   # street-food percussion: wok clang, woodblock, pan-sizzle shaker
					if s == 10 or (s == 3 and bar % 2 == 1):
						Synth.mix_wrap(out, _wok(rb), at, 0.22)
					if s % 4 == 2:
						Synth.mix_wrap(out, _woodblock(s % 8 == 2), at, 0.14)
					if s % 2 == 0:
						Synth.mix_wrap(out, _shaker(rb), at, 0.1 if s % 4 == 0 else 0.07)
			if do_base and endless > 0:
				if s % 2 == 1:
					Synth.mix_wrap(out, _hat(rb, 0.008), at, 0.05)
				if (bar == 3 or bar == 7) and s >= 12:   # tom fill
					Synth.mix_wrap(out, Synth.sweep(0.1, Synth.midi_hz(float(r) + 12.0 - float(s - 12) * 3.0), Synth.midi_hz(float(r) + 5.0 - float(s - 12) * 3.0), 0, 0.002, 0.05), at, 0.3)
				if endless >= 3 and s % 4 == 2:
					Synth.mix_wrap(out, _kick(), at, 0.35)
			if do_extra:
				if s % 2 == 1:
					Synth.mix_wrap(out, _hat(re, 0.02), at, 0.08)
				if (s == 6 or s == 14) and bar % 2 == 1:
					Synth.mix_wrap(out, _snare(re), at, 0.16)   # clap-ish
		if do_extra:
			var mel := [r + 36 + 7, r + 36 + third]
			for h in 2:
				if ice:   # glockenspiel line + soft sparkle
					Synth.mix_wrap(out, _bell(Synth.midi_hz(mel[h] + 12), 0.9, 0.45), bar_off + h * 8 * STEP, 0.09)
					Synth.mix_wrap(out, _bell(Synth.midi_hz(mel[h] + 24), 0.5, 0.2), bar_off + h * 8 * STEP + 3 * STEP, 0.035)
					Synth.mix_wrap(out, _celesta(Synth.midi_hz(r + 48 + (4 if h == 1 else 7)), 0.6), bar_off + h * 8 * STEP + 6 * STEP, 0.05)
				elif night:   # erhu line (slides into each note) + lantern bells
					var prev_n: int = mel[h - 1] if h > 0 else r + 36
					Synth.mix_wrap(out, _erhu(Synth.midi_hz(mel[h] - 12), Synth.midi_hz(prev_n - 12), STEP * 8 - 300), bar_off + h * 8 * STEP, 0.16)
					Synth.mix_wrap(out, _bell(Synth.midi_hz(r + 48 + (7 if h == 1 else 0)), 0.6, 0.25), bar_off + h * 8 * STEP + 4 * STEP, 0.05)
				else:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(mel[h]), STEP * 8 - 300, 1, 0.5, true), bar_off + h * 8 * STEP, 0.1)
		if do_heat:
			_heat_bar(out, STEP, bar, bar_off, r, third, rh)
		if do_chili:
			_chili_bar(out, STEP, bar, bar_off, rh)
		if do_water:
			_water_bar(out, STEP, bar, bar_off, r, third, rh)
		if do_gag:
			# hiccup blips answering the beat + a burpy low "bwomp" every 2 bars
			_hic_gag(out, bar_off + 15 * STEP, 0.22)
			if bar % 2 == 0:
				_hic_gag(out, bar_off + 7 * STEP, 0.15)
			else:
				Synth.mix_wrap(out, Synth.sweep(0.18, Synth.midi_hz(r - 5), Synth.midi_hz(r - 17), 3, 0.005, 0.08), bar_off + 10 * STEP, 0.25)


## Boss (Dönermann / Diaphragm): menacing E-phrygian; same notes per phase, only tempo/density rise.
## Identity layer: saz + darbuka (_doener_layer), escalating per phase.
func _song_boss(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, phase: int) -> void:
	# E-phrygian riff; phase 3 is +1 semitone (F), phase 4 +2 (F#) – see BOSS_TRANSPOSE.
	#   P1 reduced: triangle 8th bass, kick on 1+3, sparse lead, no hats
	#   P2 + 16th square bass chug, four-on-the-floor + snare, 8th hats, full lead
	#   P3 + high 16th arpeggio, 16th hats, lead an octave up, transposed +1
	#   P4 + siren, hiccup gags every bar, snare rolls, tritone stabs, transposed +2
	var tr: int = BOSS_TRANSPOSE[clampi(phase, 1, 4) - 1]
	var roots := [40, 40, 41, 40, 40, 40, 43, 42]
	var lead := [
		[64, 0, 0, 67, 0, 65, 0, 64],
		[71, 0, 70, 0, 67, 0, 65, 0],
		[65, 0, 0, 69, 0, 68, 0, 65],
		[64, 64, 0, 76, 0, 75, 74, 71],
		[64, 0, 0, 67, 0, 65, 0, 64],
		[71, 0, 70, 0, 67, 0, 70, 71],
		[67, 0, 71, 0, 74, 0, 79, 0],
		[78, 77, 76, 75, 74, 73, 72, 71],
	]
	var arp := [0, 7, 12, 13, 12, 7, 0, 7, 12, 15, 13, 12, 7, 12, 13, 7]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = roots[bar] + tr
		for s in 16:
			var at: int = bar_off + s * STEP
			# bass
			if phase == 1:
				if s % 2 == 0:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r - 12), STEP * 2 - 250, 2, 0.5, false), at, 0.42)
			else:
				var bn: int = r - 12 + (7 if s % 8 == 6 else 0)
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(bn), STEP - 200, 1, 0.5, false), at, 0.2)
				if s % 4 == 0:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r - 24), STEP * 3, 2, 0.5, false), at, 0.3)
			# drums
			var kick := (s == 0 or s == 8) if phase == 1 else (s % 4 == 0 or (s == 14 and phase >= 2) or (s == 7 and phase >= 3))
			if kick:
				Synth.mix_wrap(out, _kick(), at, 0.7)
			if phase >= 2 and (s == 4 or s == 12):
				Synth.mix_wrap(out, _snare(rng), at, 0.34)
			if phase >= 4 and (s >= 13 and bar % 2 == 1):
				Synth.mix_wrap(out, _snare(rng), at, 0.22)   # rolls
			if (phase == 2 and s % 2 == 0) or phase >= 3:
				Synth.mix_wrap(out, _hat(rng, 0.01), at, 0.09 if s % 2 == 0 else 0.06)
			# high arpeggio
			if phase >= 3:
				var an: int = r + 24 + arp[s]
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(an), STEP - 150, 1, 0.125, false), at, 0.09)
		# lead
		for e in 8:
			var note: int = lead[bar][e]
			if note == 0 or (phase == 1 and e % 2 == 1):
				continue
			var oct := 12 if phase >= 3 else 0
			var tone := _chip_note(Synth.midi_hz(note + tr + oct), STEP * 2 - 200, 1, 0.25, false)
			Synth.mix_wrap(out, tone, bar_off + e * 2 * STEP, 0.2 if phase < 3 else 0.15)
		# tritone stab
		if phase >= 2:
			Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r + 18), STEP * 3, 3, 0.5, false), bar_off, 0.08 + 0.03 * phase)
		# gags
		if phase >= 4 or bar == 7 or (phase >= 3 and bar == 3):
			_hic_gag(out, bar_off + 14 * STEP, 0.22)
		if phase >= 4 and bar % 2 == 0:
			_hic_gag(out, bar_off + 6 * STEP, 0.15)
	_doener_layer(out, STEP, rng, phase, roots, tr)
	# phase 4 siren: slow up/down square sweep, 2 cycles per loop (seamless)
	if phase >= 4:
		var n := out.size()
		var ph := 0.0
		for i in n:
			var k := float(i) / n
			var f := Synth.midi_hz(76 + tr) * (1.0 + 0.25 * (0.5 - 0.5 * cos(TAU * 4.0 * k)))
			ph = fmod(ph + f / Synth.RATE, 1.0)
			out[i] += Synth.osc(1, ph, 0.5) * 0.04 * (0.5 + 0.5 * sin(TAU * 2.0 * k))


## Frost status loop: ice crackle + cold wind + teeth chattering (twice per loop).
## Whole-cycle LFOs + wrap-mixed events -> seamless; pitch per player via pitch_scale at runtime.
func _frost_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var lp := 0.0
	var lp2 := 0.0
	var gust := roundf(0.75 * loop_s) / loop_s
	for i in n:   # wind
		var t := float(i) / R
		var c := 0.06 + 0.05 * (0.5 + 0.5 * sin(TAU * gust * t))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * c
		lp2 += (lp - lp2) * 0.5
		out[i] += (lp - lp2) * 1.6 * (0.5 + 0.5 * sin(TAU * gust * t + 1.0))
	for k in 40:  # crackle
		Synth.mix_wrap(out, _hat(rng, rng.randf_range(0.0015, 0.004)), int(rng.randf_range(0.0, 1.0) * n), rng.randf_range(0.08, 0.25))
	for burst in 2:   # teeth: ~14 Hz clicks for 0.45 s
		var at := int((0.15 + 0.5 * burst) * n)
		for c in 6:
			var click := Synth.resonate(Synth.noise(0.012, 0.0003, 0.003, 0.9, rng), 1900.0, 1700.0, 250.0)
			Synth.mix_wrap(out, click, at + int(c * R / 14.0), 3.0)
	for k in 3:   # glints
		Synth.mix_wrap(out, _bell(rng.randf_range(3000.0, 4200.0), 0.25, 0.06), int(rng.randf_range(0.0, 1.0) * n), 0.1)


## ---- arena change stingers ------------------------------------------------------
## One bar of the target arena's music (same key A minor + stage transpose, same tempo:
## v = endless stage 0..6, STEP of the target track) + ring-out tail; played on the bar
## line where the new track starts. kueche: chip fanfare, nachtmarkt: wok + pipa run + erhu,
## eisdiele: celesta glissando + glockenspiel + waffle crack.
func _stinger_step(family: String, v: int) -> int:
	var k := "fight" if family == "kueche" and v == 0 else ("endless_s%d" % v if family == "kueche" else family + "_s%d" % v)
	return int(MUSIC_TRACKS.get(k, 2000))


func _gen_arena_kueche(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var STEP := _stinger_step("kueche", v)
	var b := Synth.buf(16.0 * STEP / Synth.RATE + 0.35)
	var r := 45 + v
	var run := [r + 24, r + 27, r + 31, r + 36, r + 39, r + 43, r + 48, r + 43]
	for s in 8:
		Synth.mix_into(b, _chip_note(Synth.midi_hz(run[s]), STEP - 120, 1, 0.25, false), s * STEP, 0.26 if s % 2 == 0 else 0.2)
	for s in [0, 4, 8]:
		Synth.mix_into(b, _kick(), s * STEP, 0.7)
	Synth.mix_into(b, _snare(rng), 6 * STEP, 0.25)
	Synth.mix_into(b, _snare(rng), 7 * STEP, 0.32)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.9, rng), 0, 0.14)   # crash
	# bass: root on 1, octave pickup, final root on 9
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 4 - 250, 2, 0.5, false), 0, 0.42)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r), STEP * 2 - 250, 2, 0.5, false), 4 * STEP, 0.35)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 8, 2, 0.5, false), 8 * STEP, 0.45)
	# final A-minor stab with the hic blip, then a cheeky high hiccup on the "and" of 4
	for n in [r + 24, r + 27, r + 31, r + 36]:
		Synth.mix_into(b, _chip_note(Synth.midi_hz(n), STEP * 6, 1, 0.5, n == r + 36), 8 * STEP, 0.16)
	Synth.mix_into(b, Synth.sweep(0.07, 520.0, 1500.0, 1, 0.002, 0.03, 0.3), 14 * STEP, 0.35)
	return b


func _gen_arena_nachtmarkt(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var STEP := _stinger_step("night", v)
	var b := Synth.buf(16.0 * STEP / Synth.RATE + 0.4)
	var r := 45 + v
	Synth.mix_into(b, _wok(rng), 0, 0.5)
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 12), 1.4, 0.7), 0, 0.22)   # gong-ish low bell
	Synth.mix_into(b, _kick(), 0, 0.6)
	var pent := [0, 3, 5, 7, 10, 12, 15, 17]   # A minor pentatonic run
	for s in 8:
		Synth.mix_into(b, _water_pluck(Synth.midi_hz(r + 24 + pent[s]), STEP * 2), s * STEP, 0.28)
		if s % 2 == 0:
			Synth.mix_into(b, _shaker(rng), s * STEP, 0.1)
	Synth.mix_into(b, _woodblock(true), 4 * STEP, 0.25)
	Synth.mix_into(b, _woodblock(false), 6 * STEP, 0.2)
	Synth.mix_into(b, _wok(rng), 8 * STEP, 0.35)
	Synth.mix_into(b, _kick(), 8 * STEP, 0.6)
	Synth.mix_into(b, _erhu(Synth.midi_hz(r + 24), Synth.midi_hz(r + 22), STEP * 8), 8 * STEP, 0.3)
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 48), 0.8, 0.3), 8 * STEP, 0.09)   # lantern bell
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 55), 0.6, 0.25), 12 * STEP, 0.06)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 8, 2, 0.5, false), 8 * STEP, 0.35)
	return b


func _gen_arena_eisdiele(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var STEP := _stinger_step("ice", v)
	var b := Synth.buf(16.0 * STEP / Synth.RATE + 0.5)
	var r := 45 + v
	var pent := [0, 3, 7, 10, 12, 15, 19, 22, 24, 27, 31, 36]   # glittering upward glissando (32nds)
	for i in pent.size():
		Synth.mix_into(b, _celesta(Synth.midi_hz(r + 36 + pent[i]), 0.5), i * STEP / 2, 0.16)
	for s in [0, 2, 4, 6, 8, 10, 12, 14]:
		Synth.mix_into(b, _tink(rng, s % 4 == 0), s * STEP, 0.12 if s % 4 == 0 else 0.08)
	Synth.mix_into(b, _kick(), 0, 0.45)
	Synth.mix_into(b, Synth.noise(6.0 * STEP / Synth.RATE, 6.0 * STEP / Synth.RATE, 0.03, 1.0, rng), 2 * STEP, 0.08)   # frost swell
	# landing on beat 3: glockenspiel A-minor chord + soft kick + bass, waffle-crack punchline
	for n in [r + 48, r + 51, r + 55, r + 60]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 1.1, 0.5), 8 * STEP, 0.1)
	Synth.mix_into(b, _celesta(Synth.midi_hz(r + 36), 1.0), 8 * STEP, 0.2)
	Synth.mix_into(b, _kick(), 8 * STEP, 0.5)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 8, 2, 0.5, false), 8 * STEP, 0.3)
	Synth.mix_into(b, _waffle_crack(rng, 0.1), 13 * STEP, 0.45)
	return b


## ---- Eiskoenig mini boss (eisdiele W14/W29) ----------------------------------------
## Intro jingle (~2.6 s): celesta/glockenspiel fanfare in A minor + deep ice gong + frost shimmer.
func _gen_eiskoenig_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.7)
	var root := 57 + (2 if v == 1 else 0)
	var beat := 0.18
	var mel := [[0, 0, 1], [1, 3, 1], [2, 7, 1], [3, 12, 2], [5, 10, 1], [6, 12, 1], [7, 15, 3]]
	for m in mel:
		var at := int(int(m[0]) * beat * R)
		Synth.mix_into(b, _celesta(Synth.midi_hz(root + 12 + int(m[1])), 0.4 + 0.25 * int(m[2])), at, 0.32)
		Synth.mix_into(b, _bell(Synth.midi_hz(root + 24 + int(m[1])), 0.5, 0.25), at, 0.1)
	for k in 8:   # sleigh-ish tinks on the 8ths
		Synth.mix_into(b, _tink(rng, k % 2 == 0), int(k * beat * R), 0.12 if k % 2 == 0 else 0.07)
	Synth.mix_into(b, Synth.noise(1.2, 1.1, 0.04, 1.0, rng), 0, 0.07)   # frost swell into the gong
	var g_at := int(10 * beat * R)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 24), 0.9, 0.7), g_at, 0.75)   # deep ice gong (A1-ish)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 17) * 1.012, 0.9, 0.5), g_at, 0.3)
	Synth.mix_into(b, Synth.sweep(0.5, 70.0, 48.0, 0, 0.004, 0.25), g_at, 0.5)   # sub thump (budget: short)
	for n in [root + 24, root + 27, root + 31, root + 36]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 0.9, 0.45), g_at, 0.08)
	Synth.mix_into(b, _waffle_crack(rng, 0.14), g_at + int(0.05 * R), 0.35)
	return b


## Frost warning (~0.9 s): rising crystal clinks + howling wind.
func _gen_eiskoenig_frost_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.9
	var b := Synth.buf(dur)
	var n := b.size()
	var ph := 0.0
	var wind := Synth.noise(dur, dur * 0.8, 0.08, 1.0, rng)
	var howl := Synth.resonate(wind, 500.0 + 60.0 * v, 1700.0 + 100.0 * v, 250.0)
	Synth.mix_into(b, howl, 0, 1.2)
	for i in n:   # whistling partial on top of the wind
		var t := float(i) / R
		ph = fmod(ph + (700.0 + 1100.0 * t / dur) * (1.0 + 0.01 * sin(TAU * 6.0 * t)) / R, 1.0)
		b[i] += sin(TAU * ph) * 0.12 * (t / dur) * minf(float(n - i) / (0.05 * R), 1.0)
	for k in 9:   # rising clinks, accelerating
		var t_at := dur * (1.0 - pow(0.78, k + 1)) * 1.05
		Synth.mix_into(b, _celesta(Synth.midi_hz(81 + k * 2 + v), 0.25), int(minf(t_at, dur - 0.2) * R), 0.2 + 0.03 * k)
	return b


## Frost wave (~1.1 s): whoosh + spreading ice crackle, low "frrmp" kept short (bass budget).
func _gen_eiskoenig_frost(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.15)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.02, 0.25, 1.0, rng), 2400.0, 500.0, 900.0), 0, 1.0)   # whoosh down
	Synth.mix_into(b, Synth.sweep(0.25, 95.0 + 5.0 * v, 50.0, 0, 0.003, 0.1), 0, 0.55)
	var c := int(0.05 * R)
	var end := int(1.05 * R)
	while c < end:   # crackle spreading, getting sparser
		var x := float(c) / end
		Synth.mix_into(b, Synth.noise(0.004, 0.0001, 0.0012, 1.0, rng), c, rng.randf_range(0.25, 0.7) * (1.0 - x * 0.7))
		if rng.randf() < 0.15:
			Synth.mix_into(b, _tink(rng, false), c, 0.12)
		c += int(rng.randf_range(0.004, 0.012 + 0.03 * x) * R)
	var frz := Synth.resonate(Synth.noise(0.9, 0.05, 0.4, 1.0, rng), 5200.0, 6800.0, 2000.0)
	Synth.mix_into(b, frz, int(0.1 * R), 0.35)
	return b


## Ice chunk throw: grunt-less heave whoosh + tumbling clink.
func _gen_eiskoenig_throw(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.resonate(Synth.noise(0.42, 0.06, 0.15, 1.0, rng), 450.0, 1900.0 + 150.0 * v, 650.0)
	for k in 3:
		Synth.mix_into(b, _tink(rng, k == 0), int((0.12 + 0.08 * k) * R), 0.25)
	Synth.mix_into(b, Synth.sweep(0.12, 180.0, 90.0, 0, 0.002, 0.05), 0, 0.35)
	return b


## Hit: glassy knock (short, many per second -> throttled at runtime).
func _gen_eiskoenig_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.25)
	var f := 1500.0 + 260.0 * v
	Synth.mix_into(b, _bell(f, 0.22, 0.06), 0, 0.55)
	Synth.mix_into(b, _bell(f * 1.53, 0.15, 0.04), 0, 0.3)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0003, 0.012, 1.0, rng), 3800.0, 2500.0, 1500.0), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.1, 210.0 + 20.0 * v, 110.0, 0, 0.001, 0.035), 0, 0.4)
	return b


## Defeated (~2 s): big shatter, glass shards raining, then melting drips.
func _gen_eiskoenig_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.1)
	Synth.mix_into(b, Synth.sweep(0.35, 120.0 + 10.0 * v, 40.0, 0, 0.002, 0.14), 0, 0.8)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.4, 0.001, 0.12, 1.0, rng), 3500.0, 1800.0, 2500.0), 0, 1.0)   # shatter
	for k in 22:   # shards
		var at := int(rng.randf_range(0.02, 0.8) * R)
		Synth.mix_into(b, _bell(rng.randf_range(2600.0, 6200.0), 0.18, 0.04), at, rng.randf_range(0.08, 0.22))
	for k in 5:   # melting drips (water pluck bloops, slowing down)
		var at := int((1.0 + 0.2 * k + 0.03 * k * k) * R)
		Synth.mix_into(b, _water_pluck(Synth.midi_hz(76 - k * 2 + v), int(0.18 * R)), mini(at, b.size() - int(0.2 * R)), 0.35 - 0.04 * k)
	return b


## ---- Suppenkasper mini boss (kueche W4/W19) -------------------------------------------
## Pot lid: inharmonic metal partials + wobble (lid rocking) + clatter noise.
func _pot_lid(rng: RandomNumberGenerator, f0: float, dur: float = 0.7, wob: float = 9.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	for pt in [[1.0, 1.0], [2.31, 0.6], [3.87, 0.4], [5.62, 0.25], [7.1, 0.15]]:
		var f: float = f0 * float(pt[0])
		if f > R * 0.45:
			continue
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * float(pt[1]) * exp(-t / (dur * 0.35 / sqrt(float(pt[0])))) * (0.7 + 0.3 * sin(TAU * wob * t))
	Synth.mix_into(b, Synth.noise(0.04, 0.0003, 0.012, 1.0, rng), 0, 0.8)
	return b


func _tuba(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		ph = fmod(ph + freq * (1.0 - 0.03 * exp(-t / 0.02)) / R, 1.0)
		var e := minf(t / 0.025, 1.0) * (0.8 + 0.2 * exp(-t / 0.08))
		var rel := samples - i
		if rel < 300:
			e *= float(rel) / 300.0
		b[i] = (Synth.osc(2, ph) * 0.65 + Synth.osc(1, ph, 0.4) * 0.2 + sin(TAU * ph) * 0.4) * e
	return Synth.resonate(b, 300.0, 300.0, 400.0)


func _bassoon(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		ph = fmod(ph + freq * (1.0 + 0.008 * sin(TAU * 5.0 * t) * minf(t / 0.2, 1.0)) / R, 1.0)
		var e := minf(t / 0.03, 1.0)
		var rel := samples - i
		if rel < 300:
			e *= float(rel) / 300.0
		b[i] = Synth.osc(1, ph, 0.18) * e
	var a := Synth.resonate(b, 480.0, 480.0, 160.0)
	var c := Synth.resonate(b, 1150.0, 1150.0, 300.0)
	for i in samples:
		b[i] = a[i] + c[i] * 0.4 + b[i] * 0.05
	return b


func _bubble(rng: RandomNumberGenerator, lo: float, hi: float) -> PackedFloat32Array:
	var f := rng.randf_range(lo, hi)
	return Synth.sweep(rng.randf_range(0.03, 0.06), f, f * rng.randf_range(1.6, 2.4), 0, 0.002, 0.018)


## Intro jingle (~2.5 s): pot-lid crash, oompah tuba + bassoon tune (A minor, v1 D), lid "cymbal" finale.
func _gen_suppenkasper_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.6)
	var root := 45 + (5 if v == 1 else 0)
	var beat := 0.2
	Synth.mix_into(b, _pot_lid(rng, 640.0, 0.5, 14.0), 0, 0.5)
	Synth.mix_into(b, _pot_lid(rng, 590.0, 0.4, 11.0), int(0.1 * R), 0.35)
	var tune := [[1, 12, 1], [2, 15, 1], [3, 19, 1], [4, 17, 1], [5, 15, 1], [6, 14, 1], [7, 12, 2]]
	for m in tune:   # bassoon, slightly cheeky
		Synth.mix_into(b, _bassoon(Synth.midi_hz(root + 12 + int(m[1])), int(int(m[2]) * beat * R) - 150), int(int(m[0]) * beat * R), 0.4)
	for k in 9:   # tuba oom-pah
		var at := int(k * beat * R)
		if k % 2 == 0:
			Synth.mix_into(b, _tuba(Synth.midi_hz(root - 12 + (7 if k % 4 == 2 else 0)), int(beat * R * 0.85)), at, 0.55)
			Synth.mix_into(b, _kick(), at, 0.3)
		else:
			Synth.mix_into(b, _pot_lid(rng, 1300.0, 0.12, 0.0), at, 0.12)   # tin "pah"
	var f_at := int(9 * beat * R)
	Synth.mix_into(b, _tuba(Synth.midi_hz(root - 12), int(0.6 * R)), f_at, 0.6)
	Synth.mix_into(b, _bassoon(Synth.midi_hz(root + 12), int(0.6 * R)), f_at, 0.35)
	Synth.mix_into(b, _pot_lid(rng, 520.0, 0.75, 7.0), f_at, 0.6)
	for k in 4:   # lid rattle tail
		Synth.mix_into(b, _pot_lid(rng, 700.0 + 40.0 * k, 0.1, 0.0), f_at + int((0.35 + 0.09 * k) * R), 0.18 - 0.03 * k)
	return b


## Ladle throw: swing whoosh + soup slosh in the ladle.
func _gen_suppenkasper_throw(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.resonate(Synth.noise(0.4, 0.07, 0.14, 1.0, rng), 380.0, 1500.0 + 150.0 * v, 600.0)
	for k in 6:
		Synth.mix_into(b, _bubble(rng, 250.0, 500.0), int(rng.randf_range(0.02, 0.25) * R), 0.25)
	Synth.mix_into(b, _pot_lid(rng, 1100.0 + 80.0 * v, 0.12, 0.0), 0, 0.15)   # ladle tink on the rim
	return b


## Soup splash: wet splat + bubbly droplets.
func _gen_suppenkasper_splash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.22, 0.001, 0.06, 1.0, rng), 900.0 + 100.0 * v, 380.0, 700.0), 0, 1.2)
	Synth.mix_into(b, Synth.sweep(0.1, 140.0, 70.0, 0, 0.002, 0.04), 0, 0.35)
	for k in 12:
		Synth.mix_into(b, _bubble(rng, 400.0, 1100.0), int(rng.randf_range(0.03, 0.45) * R), rng.randf_range(0.1, 0.3))
	return b


## Pot starts to boil (~1.0 s): bubbles get faster/higher, lid rattles, hiss rises.
func _gen_suppenkasper_steam_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.0
	var b := Synth.buf(dur)
	var t := 0.0
	while t < dur - 0.08:
		var x := t / dur
		Synth.mix_into(b, _bubble(rng, 180.0 + 500.0 * x, 300.0 + 800.0 * x), int(t * R), 0.2 + 0.2 * x)
		t += lerpf(0.11, 0.025, x) * rng.randf_range(0.7, 1.3)
	t = 0.35
	while t < dur - 0.06:   # lid rattle accelerating
		Synth.mix_into(b, _pot_lid(rng, 760.0 + 30.0 * v, 0.06, 0.0), int(t * R), 0.12 + 0.12 * (t / dur))
		t += lerpf(0.12, 0.04, t / dur)
	Synth.mix_into(b, Synth.resonate(Synth.noise(dur, dur * 0.9, 0.05, 1.0, rng), 2500.0, 6000.0, 2500.0), 0, 0.5)
	return b


## Steam blast (~0.9 s): lid pop + high hissing jet (little bass).
func _gen_suppenkasper_steam(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	Synth.mix_into(b, _pot_lid(rng, 820.0 + 40.0 * v, 0.3, 18.0), 0, 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.01, 0.35, 1.0, rng), 6500.0, 3800.0 + 300.0 * v, 3000.0), int(0.02 * R), 1.1)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.005, 0.15, 1.0, rng), 1200.0, 700.0, 800.0), 0, 0.4)   # whoosh body
	return b


## Hit: tinny pot bonk.
func _gen_suppenkasper_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := _pot_lid(rng, 420.0 + 70.0 * v, 0.22, 0.0)
	Synth.mix_into(b, Synth.sweep(0.1, 190.0 + 15.0 * v, 100.0, 0, 0.001, 0.035), 0, 0.5)
	return b


## Defeat (~2.3 s): pot tips over (big clang), soup glugs out, lid rolls/spins out (Euler-disk rattle).
func _gen_suppenkasper_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.4)
	Synth.mix_into(b, _pot_lid(rng, 300.0 + 20.0 * v, 0.9, 5.0), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.3, 110.0, 45.0, 0, 0.002, 0.12), 0, 0.6)
	for k in 7:   # glug glug, getting lower
		var at := int((0.2 + 0.13 * k) * R)
		var f := 260.0 - 18.0 * k + 10.0 * v
		Synth.mix_into(b, Synth.sweep(0.09, f, f * 1.8, 0, 0.004, 0.035), at, 0.45)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.003, 0.02, 0.8, rng), 500.0, 350.0, 300.0), at, 0.3)
	var t := 1.05
	var gap := 0.11
	while t < 2.3:   # lid spinning out: rattles faster and softer, then a final clack
		var x := (t - 1.05) / 1.25
		Synth.mix_into(b, _pot_lid(rng, 900.0 + 300.0 * x, 0.05, 0.0), int(t * R), 0.3 * (1.0 - 0.7 * x))
		gap *= 0.86
		t += maxf(gap, 0.012)
	Synth.mix_into(b, _pot_lid(rng, 1000.0, 0.15, 0.0), int(2.25 * R), 0.25)
	return b


## Steam zone loop: seamless hiss with whole-loop swell + simmer bubbles (wrap-mixed, highpassed bass).
func _hiss_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev   # high-passed white: steam, no bass
		prev = w
		lp += (hp - lp) * 0.45
		out[i] += lp * 0.5 * (0.75 + 0.25 * sin(TAU * 2.0 * k))
	for c in 40:
		Synth.mix_wrap(out, _bubble(rng, 220.0, 600.0), rng.randi_range(0, n - 1), rng.randf_range(0.08, 0.22))
	for c in 6:
		Synth.mix_wrap(out, _pot_lid(rng, 780.0, 0.05, 0.0), rng.randi_range(0, n - 1), 0.06)


## ---- Zuckerwatte-Zausel mini boss (nachtmarkt W8/W23) ---------------------------------
## Calliope pipe: breathy square-ish pipe + octave, steam tremolo and a slightly wild vibrato.
func _calliope(freq: float, samples: int, seed_v: int = 1) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	var ph2 := 0.0
	var nz := 0.0
	var sv := seed_v
	for i in samples:
		var t := float(i) / R
		var f := freq * (1.0 + 0.011 * sin(TAU * 6.3 * t) - 0.02 * exp(-t / 0.02))
		ph = fmod(ph + f / R, 1.0)
		ph2 = fmod(ph2 + 2.003 * f / R, 1.0)
		sv = (sv * 1103515245 + 12345) & 0x7fffffff
		nz += (float(sv % 2001) / 1000.0 - 1.0 - nz) * 0.2
		var e := minf(t / 0.015, 1.0) * (0.85 + 0.15 * sin(TAU * 7.5 * t))
		var rel := samples - i
		if rel < 250:
			e *= float(rel) / 250.0
		b[i] = (Synth.osc(1, ph, 0.42) * 0.45 + sin(TAU * ph) * 0.4 + sin(TAU * ph2) * 0.25 + nz * 0.08) * e
	return b


## Music box tine: bright sine + inharmonic partial, quick decay.
func _musicbox(freq: float, dur: float = 0.6) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	for i in b.size():
		var t := float(i) / R
		b[i] = (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 3.98 * t) * exp(-t / 0.03)) * exp(-t / (dur * 0.35)) * minf(t / 0.001, 1.0)
	return b


## Intro jingle (~2.6 s): fairground waltz – calliope oom-pa-pa + music-box tune (night key + stage), fluffy sparkle end.
func _gen_zuckerwatte_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.7)
	var root := 45 + (6 if v == 1 else 0)
	var beat := 0.21
	var tune := [[0, 12, 2], [2, 15, 1], [3, 19, 2], [5, 24, 1], [6, 22, 1], [7, 19, 1], [8, 15, 1], [9, 19, 3]]
	for m in tune:
		var at := int(int(m[0]) * beat * R)
		Synth.mix_into(b, _musicbox(Synth.midi_hz(root + 24 + int(m[1])), 0.7), at, 0.28)
		Synth.mix_into(b, _calliope(Synth.midi_hz(root + 12 + int(m[1])), int(int(m[2]) * beat * R) - 120, 7 + int(m[0])), at, 0.22)
	for k in 12:   # waltz: oom (bass) - pa - pa (chord)
		var at := int(k * beat * R)
		if k % 3 == 0:
			Synth.mix_into(b, _calliope(Synth.midi_hz(root - 12 + (7 if k % 6 == 3 else 0)), int(beat * R * 0.9), 3 + k), at, 0.35)
		else:
			for n in [root + 12, root + 15, root + 19]:
				Synth.mix_into(b, _calliope(Synth.midi_hz(n), int(beat * R * 0.5), n + k), at, 0.08)
	var e_at := int(12 * beat * R)
	for k in 7:   # sugar sparkle
		Synth.mix_into(b, _musicbox(Synth.midi_hz(root + 48 + [0, 3, 7, 12, 15, 19, 24][k]), 0.35), e_at - int(0.25 * R) + int(k * 0.035 * R), 0.12)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.4, 0.05, 0.15, 1.0, rng), 1800.0, 900.0, 1200.0), e_at - int(0.1 * R), 0.25)   # fluff puff
	return b


## Fluffy blow-up warning (~0.8 s): breathy inhale-ish swell + soft rising whistle.
func _gen_zuckerwatte_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.8
	var b := Synth.resonate(Synth.noise(dur, dur * 0.85, 0.06, 1.0, rng), 500.0 + 50.0 * v, 2200.0 + 200.0 * v, 900.0)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / R
		ph = fmod(ph + (500.0 + 700.0 * pow(t / dur, 1.5) + 40.0 * v) / R, 1.0)
		b[i] += sin(TAU * ph) * 0.18 * (t / dur) * minf(float(b.size() - i) / (0.04 * R), 1.0)
	return b


## Soft puff: muffled air burst + tiny pop.
func _gen_zuckerwatte_puff(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.35, 0.008, 0.12, 0.6, rng), 900.0 - 60.0 * v, 350.0, 600.0)
	Synth.mix_into(b, Synth.sweep(0.12, 160.0 + 15.0 * v, 80.0, 0, 0.004, 0.05), 0, 0.5)
	return b


## Cotton-soft hit: short "fff" + muffled thud.
func _gen_zuckerwatte_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.14, 0.002, 0.04, 0.7, rng), 1400.0 + 150.0 * v, 700.0, 900.0)
	Synth.mix_into(b, Synth.sweep(0.09, 150.0 + 12.0 * v, 90.0, 0, 0.003, 0.03), 0, 0.45)
	return b


## Split: pluck + pop (cotton tears into three flakes).
func _gen_zuckerwatte_split(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	Synth.mix_into(b, Synth.sweep(0.05, 300.0 + 40.0 * v, 1300.0, 0, 0.001, 0.02), 0, 0.7)   # pop
	Synth.mix_into(b, _water_pluck(Synth.midi_hz(69 + 3 * v), int(0.3 * R)), int(0.02 * R), 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.15, 0.002, 0.05, 1.0, rng), 2500.0, 1200.0, 1200.0), 0, 0.4)
	return b


## Defeat (~1.5 s): cotton frays (crackly fibre tearing, falling filter) + sugar glitter.
func _gen_zuckerwatte_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.02, 0.35, 1.0, rng), 3000.0, 600.0, 1400.0), 0, 0.8)
	var c := 0
	while c < int(0.8 * R):   # fibres tearing
		Synth.mix_into(b, Synth.noise(0.003, 0.0001, 0.001, 0.8, rng), c, rng.randf_range(0.15, 0.5) * (1.0 - float(c) / (0.8 * R)))
		c += int(rng.randf_range(0.004, 0.02) * R)
	for k in 14:   # glitter
		var at := int(rng.randf_range(0.15, 1.1) * R)
		Synth.mix_into(b, _musicbox(Synth.midi_hz(84 + [0, 3, 7, 10, 12, 15][rng.randi() % 6] + v), 0.3), at, rng.randf_range(0.06, 0.15))
	Synth.mix_into(b, Synth.sweep(0.15, 140.0, 70.0, 0, 0.004, 0.06), 0, 0.4)
	return b


## Flock dies: tiny pop (many at once -> short, light, no bass).
func _gen_zuckerwatte_flock_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.05, 500.0 + 120.0 * v, 1600.0 + 200.0 * v, 0, 0.001, 0.015)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.015, 1.0, rng), 3500.0, 2000.0, 1500.0), 0, 0.3)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(91 + 2 * v), 0.12), int(0.01 * Synth.RATE), 0.15)
	return b


## Sticky cloud loop: airy band-limited rustle, whole-loop swell (seamless), faint sugar twinkles.
func _cloud_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := out.size()
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var k := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		lp2 += (lp - lp2) * 0.05
		out[i] += (lp - lp2) * 0.9 * (0.7 + 0.3 * sin(TAU * 2.0 * k))
	for c in 10:
		Synth.mix_wrap(out, _musicbox(Synth.midi_hz(88 + [0, 3, 7, 12][rng.randi() % 4]), 0.25), rng.randi_range(0, n - 1), 0.05)


## ---- Perks (every 3 waves) ---------------------------------------------------------------
## Offer (~1.0 s): magic harp/celesta sweep up an A-minor add9 (same pitch class set as C -> runtime
## transpose like chain_chord), bell bloom + sparkle shimmer.
func _gen_perk_offer(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.05)
	var notes := [57, 60, 64, 67, 71, 72, 76, 79, 83, 84]
	var step := 0.032 + 0.004 * v
	for i in notes.size():
		Synth.mix_into(b, _celesta(Synth.midi_hz(notes[i] + 12), 0.45), int(i * step * R), 0.22)
		Synth.mix_into(b, _water_pluck(Synth.midi_hz(notes[i]), int(0.3 * R)), int(i * step * R), 0.12)
	var land := int(notes.size() * step * R)
	for n in [69 + 12, 72 + 12, 76 + 12, 83 + 12]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 0.7, 0.35), land, 0.12)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.7, 0.25, 0.2, 1.0, rng), 6000.0, 9000.0, 3000.0), int(0.05 * R), 0.18)
	for k in 6:
		Synth.mix_into(b, _musicbox(Synth.midi_hz(96 + [0, 4, 7, 11][rng.randi() % 4]), 0.25), land + int(rng.randf_range(0.0, 0.45) * R), 0.07)
	return b


## Pick: affirmative two-note pling (fifth up), pitch rises with level at runtime.
func _gen_perk_pick(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, _bell(Synth.midi_hz(76 + v), 0.3, 0.12), 0, 0.4)
	Synth.mix_into(b, _celesta(Synth.midi_hz(83 + v), 0.45), int(0.07 * R), 0.5)
	Synth.mix_into(b, _bell(Synth.midi_hz(95 + v), 0.4, 0.15), int(0.07 * R), 0.15)
	Synth.mix_into(b, Synth.sweep(0.03, 900.0, 1800.0, 0, 0.001, 0.01), 0, 0.15)   # click
	return b


## Countdown tick: dry wood tick + tiny clock bell.
func _gen_perk_timeout(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.14)
	Synth.mix_into(b, _woodblock(v == 0), 0, 0.8)
	Synth.mix_into(b, _bell(2600.0 + 150.0 * v, 0.12, 0.03), 0, 0.25)
	return b


## "aah" choir pad: detuned saws through two vowel formants (~700 / 1150 Hz), slow attack/release.
func _choir(notes: Array, samples: int) -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	raw.resize(samples)
	for nt in notes:
		for dt in [-0.08, 0.0, 0.09]:
			var f := Synth.midi_hz(float(nt) + dt)
			var ph := float(nt % 7) / 7.0
			for i in samples:
				ph = fmod(ph + f / Synth.RATE, 1.0)
				raw[i] += (2.0 * ph - 1.0) * 0.1
	var a := Synth.resonate(raw, 700.0, 700.0, 220.0)
	var b2 := Synth.resonate(raw, 1150.0, 1150.0, 260.0)
	var out := PackedFloat32Array()
	out.resize(samples)
	var att := 0.25 * samples
	var rel := 0.3 * samples
	for i in samples:
		var e := minf(float(i) / att, 1.0) * minf(float(samples - i) / rel, 1.0)
		out[i] = (a[i] + 0.6 * b2[i]) * e
	return out


## ---- game-over / stats screen loop ---------------------------------------------------------------
## Calm A-minor loop (Am F C G Am F G E, 2 bars each, STEP = 8th), soft pad, music-box melody,
## round sine bass on 1 + 3, brushed noise on 2 + 4. Wrap-mixed: loops seamlessly.
func _song_stats(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator) -> void:
	var roots := [45, 41, 48, 43, 45, 41, 43, 40]
	var minor := [true, false, false, false, true, false, false, false]
	# melody per 2 bars (16 eighths): degree offsets over root+24, -99 = rest
	var mel := [[7, -99, 12, -99, 10, 7, -99, -99, 3, -99, 5, 7, -99, -99, -99, -99],
		[12, -99, 11, -99, 7, -99, 4, -99, 7, -99, -99, -99, 9, -99, 7, -99],
		[4, -99, 7, -99, 12, -99, 11, 7, -99, -99, 4, -99, 2, -99, -99, -99],
		[7, -99, 11, -99, 14, -99, 12, -99, 11, -99, 7, -99, -99, -99, 2, -99],
		[7, -99, 12, -99, 10, 7, -99, -99, 3, -99, 5, 7, -99, -99, -99, -99],
		[12, -99, 16, -99, 12, -99, 9, -99, 7, -99, -99, -99, 4, -99, 7, -99],
		[11, -99, 7, -99, 5, -99, 2, -99, 7, -99, -99, -99, -99, -99, -99, -99],
		[8, -99, 7, -99, 4, -99, 2, -99, -1, -99, -99, -99, -99, -99, -99, -99]]
	for c in 8:
		var off: int = c * 16 * STEP
		var r: int = roots[c]
		var third := 3 if minor[c] else 4
		Synth.mix_wrap(out, _soft_pad([float(r + 12), float(r + 12 + third), float(r + 19)], 16 * STEP + STEP, 0.8, 0.9), off, 0.3)
		for beat in 8:
			if beat % 2 == 0:
				Synth.mix_wrap(out, Synth.sweep(0.5, Synth.midi_hz(r - 12 + (7 if beat == 2 or beat == 6 else 0)), Synth.midi_hz(r - 12 + (7 if beat == 2 or beat == 6 else 0)), 0, 0.01, 0.35), off + beat * 2 * STEP, 0.28)
			else:
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.14, 0.02, 0.09, 1.0, rng), 5000.0, 4200.0, 3000.0), off + beat * 2 * STEP, 0.05)
		var m: Array = mel[c]
		for s in 16:
			if m[s] == -99:
				continue
			var n: int = r + 24 + int(m[s])
			Synth.mix_wrap(out, _musicbox(Synth.midi_hz(n), 0.9), off + s * STEP, 0.16)
			if s % 4 == 0:
				Synth.mix_wrap(out, _celesta(Synth.midi_hz(n + 12), 0.5), off + s * STEP + STEP / 2, 0.035)


## ---- Laternen-Geist (lantern ghost, nachtmarkt) -------------------------------------------------
## Glassy ghost tone: sine + soft 2nd/3rd partial with slow shimmer, pitch glide f0 -> f1.
func _glass(f0: float, f1: float, dur: float, att: float, rel: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		ph = fmod(ph + f0 * pow(f1 / f0, k) / R, 1.0)
		var e := minf(t / att, 1.0) * minf(float(n - i) / (rel * R), 1.0)
		b[i] = (sin(TAU * ph) + 0.35 * sin(TAU * ph * 2.0 + 0.5) + 0.18 * sin(TAU * ph * 3.01) * (0.6 + 0.4 * sin(TAU * 7.0 * t))) * e * 0.65
	return b


## Paper rustle (lantern body): band-limited crackly noise.
func _paper(rng: RandomNumberGenerator, dur: float, amp: float) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(dur, 0.005, dur * 0.6, 1.0, rng), 3200.0, 2600.0, 2200.0)
	for i in b.size():
		if rng.randf() < 0.004:
			b[i] += rng.randf_range(-1.0, 1.0) * amp
	return b


## Spawn (~0.8 s): paper rustle + rising "whooo" glass ghost + lantern flame catching.
func _gen_laternengeist_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var f: float = [520.0, 587.0, 466.0][v % 3]
	Synth.mix_into(b, _paper(rng, 0.3, 0.6), 0, 0.3)
	Synth.mix_into(b, _glass(f * 0.75, f * 1.5, 0.7, 0.12, 0.3), int(0.08 * R), 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.4, 0.15, 0.2, 1.0, rng), 900.0, 1800.0, 900.0), int(0.3 * R), 0.25)   # flame "fwoo"
	return Synth.fade_tail(b, 0.03)


## Blink (teleport, ~0.32 s): glassy fade out (pitch dives, filtered whoosh) + glassy fade in (pitch rises) with a tiny gap.
func _gen_laternengeist_blink(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.34)
	var f: float = [1320.0, 1480.0, 1175.0][v % 3]
	Synth.mix_into(b, _glass(f, f * 0.45, 0.13, 0.004, 0.08), 0, 0.42)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.002, 0.07, 1.0, rng), 5000.0, 1500.0, 1600.0), 0, 0.22)
	Synth.mix_into(b, _glass(f * 0.5, f * 1.1, 0.16, 0.06, 0.05), int(0.17 * R), 0.4)
	Synth.mix_into(b, Synth.sweep(0.03, f * 2.0, f * 2.1, 0, 0.001, 0.015), int(0.31 * R), 0.15)   # "tink" on arrival
	return Synth.fade_tail(b, 0.01)


## Tell (0.5 s, before the orb): flame gathers – rising flicker + swelling glass tone, ends just before the shot.
func _gen_laternengeist_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.48)
	var f: float = [392.0, 440.0, 349.0][v % 3]
	var fl := Synth.resonate(Synth.noise(0.48, 0.35, 0.03, 1.0, rng), 700.0, 2400.0, 700.0)
	for i in fl.size():
		fl[i] *= 0.6 + 0.4 * sin(TAU * 13.0 * float(i) / Synth.RATE)
	Synth.mix_into(b, fl, 0, 0.45)
	Synth.mix_into(b, _glass(f, f * 1.5, 0.46, 0.35, 0.03), 0, 0.25)
	return Synth.fade_tail(b, 0.01)


## Shot: orb leaves the lantern – hiss ("zisch") + soft flame whoomp + glass ping.
func _gen_laternengeist_shot(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.35, 0.004, 0.18, 1.0, rng), 6500.0, 3500.0, 3000.0), 0, 0.4)
	Synth.mix_into(b, Synth.sweep(0.18, 220.0 + 20.0 * v, 90.0, 0, 0.005, 0.08), 0, 0.45)
	Synth.mix_into(b, _glass(880.0 + 110.0 * v, 1320.0 + 110.0 * v, 0.2, 0.004, 0.15), 0, 0.18)
	return Synth.fade_tail(b, 0.02)


## Orb hits a player: sizzle hiss + small pop.
func _gen_laternengeist_ember_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.22)
	var hs := Synth.resonate(Synth.noise(0.2, 0.002, 0.08, 1.0, rng), 6000.0, 4000.0, 3500.0)
	for i in hs.size():   # crackle
		hs[i] *= 0.3 + 0.7 * float(rng.randf() < 0.25)
	Synth.mix_into(b, hs, 0, 0.4)
	for k in 4:   # embers popping
		Synth.mix_into(b, Synth.sweep(0.008, 2500.0 + 400.0 * k + 150.0 * v, 2000.0, 0, 0.0005, 0.003), int(rng.randf_range(0.0, 0.15) * Synth.RATE), 0.17)   # mix pass: lower crest (st_max hit the soft limit)
	return Synth.fade_tail(b, 0.02)


## Hit: paper lantern "pomf" + glass tink.
func _gen_laternengeist_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.2)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.001, 0.035, 1.0, rng), 1400.0 + 200.0 * v, 900.0, 900.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.06, 260.0, 140.0, 0, 0.001, 0.025), 0, 0.4)
	Synth.mix_into(b, Synth.sweep(0.05, 2400.0 + 180.0 * v, 2350.0, 0, 0.001, 0.02), 0, 0.15)
	return Synth.fade_tail(b, 0.02)


## Die (~0.9 s): paper crumple + flame puff out + descending ghost wail.
func _gen_laternengeist_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	Synth.mix_into(b, _paper(rng, 0.35, 0.9), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.003, 0.15, 1.0, rng), 1200.0, 400.0, 700.0), 0, 0.4)   # puff
	var f: float = [660.0, 740.0, 587.0][v % 3]
	var w := _glass(f, f * 0.4, 0.7, 0.03, 0.35)
	for i in w.size():   # wobbly wail
		w[i] *= 0.75 + 0.25 * sin(TAU * 6.0 * float(i) / R)
	Synth.mix_into(b, w, int(0.12 * R), 0.32)
	return Synth.fade_tail(b, 0.04)


## Orb hum loop: hovering two-tone hum (beats) + flame flutter + sparse crackles. All periodic terms
## use whole cycles over the loop -> seamless.
func _irrlicht_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var L := float(n) / R
	var f1 := roundf(330.0 * L) / L
	var f2 := roundf(333.5 * L) / L
	var f3 := roundf(660.0 * L) / L
	var wob := roundf(5.0 * L) / L
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
		var hum := sin(TAU * f1 * t) * 0.5 + sin(TAU * f2 * t) * 0.4 + sin(TAU * f3 * t) * 0.12
		out[i] += hum * (0.75 + 0.25 * sin(TAU * wob * t)) * 0.5 + lp * 0.5
	for c in 14:
		Synth.mix_wrap(out, Synth.sweep(0.01, 3000.0, 2500.0, 0, 0.0005, 0.004), rng.randi_range(0, n - 1), 0.12)


## ---- Versus (2-4P hicks duel) -----------------------------------------------------------------
## Round start: v0..v2 = count "3", "2", "1" (woodblock + bell, rising), v3 = "LOS!" (brass stab + crash).
func _gen_versus_round_start(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	if v < 3:
		var b := Synth.buf(0.35)
		Synth.mix_into(b, _woodblock(v == 2), 0, 0.6)
		Synth.mix_into(b, _bell(Synth.midi_hz(76 + [0, 2, 4][v]), 0.3, 0.12), 0, 0.3 + 0.05 * v)
		Synth.mix_into(b, Synth.sweep(0.1, 140.0, 60.0, 0, 0.001, 0.04), 0, 0.35)
		return Synth.fade_tail(b, 0.02)
	var b := Synth.buf(0.9)
	for n in [69, 73, 76, 81]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(0.42 * R), true), 0, 0.16)
	Synth.mix_into(b, Synth.sweep(0.25, 130.0, 40.0, 0, 0.002, 0.1), 0, 0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.8, 0.002, 0.35, 1.0, rng), 7000.0, 5000.0, 4000.0), 0, 0.3)
	return Synth.fade_tail(b, 0.05)


## Round win (~1.0 s): "ta-daa!" in the winner's voice colour (v = pid: motif + register follow
## HICKS_PITCH, P2 high/squeaky, P3 low/tuba-ish), proud hiccup at the end. v4 = draw ("womp").
func _gen_versus_round_win(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.05)
	var hp: float = HICKS_PITCH[v % HICKS_PITCH.size()]
	var tr := int(round(12.0 * log(hp) / log(2.0)))
	var mot: Array = [[0, 7, 12], [0, 4, 7, 12], [0, 12], [0, 5, 9, 12]][v % 4]
	var at := 0.0
	for i in mot.size():
		var last: bool = i == mot.size() - 1
		var ln := 0.5 if last else 0.11
		var f := Synth.midi_hz(67 + tr + int(mot[i]))
		if v == 2:
			Synth.mix_into(b, _tuba(f, int(ln * R)), int(at * R), 0.45)
		else:
			Synth.mix_into(b, _trumpet(f, int(ln * R), last), int(at * R), 0.32)
		at += ln if not last else 0.0
		if not last:
			at += 0.0
	Synth.mix_into(b, Synth.sweep(0.12, 150.0, 50.0, 0, 0.001, 0.05), int(at * R), 0.5)
	Synth.mix_into(b, Synth.sweep(0.08, 500.0 * hp, 1300.0 * hp, 1, 0.002, 0.03, 0.3), int((at + 0.55) * R), 0.4)   # hiccup
	return Synth.fade_tail(b, 0.04)


## Round draw (~0.9 s): questioning two-note "hm?" (rising fourth on a bassoon-ish tone, second
## note bends up at the end) + tiny shrug tick. v = register.
func _gen_versus_round_draw(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var r: int = 55 + [0, 2, -2][v % 3]
	Synth.mix_into(b, _bassoon(Synth.midi_hz(r), int(0.22 * R)), 0, 0.5)
	var q := _bassoon(Synth.midi_hz(r + 5), int(0.5 * R))
	var bend := Synth.sweep(0.5, Synth.midi_hz(r + 17), Synth.midi_hz(r + 19), 2, 0.05, 0.3)
	Synth.mix_into(b, q, int(0.26 * R), 0.5)
	Synth.mix_into(b, bend, int(0.26 * R), 0.12)
	Synth.mix_into(b, _woodblock(false), int(0.8 * R), 0.2)
	return Synth.fade_tail(b, 0.04)
