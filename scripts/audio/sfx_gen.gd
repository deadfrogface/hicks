## SfxGen – deterministic procedural generators for every HICKS! sound.
## Used by bake_audio.gd (writes res://audio/*.wav) and by sfx.gd as runtime fallback.
## Each variant key ("shot_v1", "hicks_p2_v3", ...) is seeded by hash(key), so baking
## and fallback synthesis produce identical audio.
extends "res://scripts/audio/sfx_gen_teile/sfx_gen_5.gd"
## Aufgeteilt in 5 Teile unter res://scripts/audio/sfx_gen_teile (Vererbungskette, Code nur verschoben).

## Music loop as looping AudioStreamWAV (call from main thread).
func make_music_wav(track: String = "title") -> AudioStreamWAV:
	return Synth.pcm_to_wav(render_music_pcm(track), true)


# ---------------------------------------------------------------- music

## Renders a music track to PCM16 bytes (thread-safe; no Resources here).
## Every track is 8 bars x 16 steps; MUSIC_TRACKS[track] = samples per 16th step,
## so the loop is an exact sample length and bar boundaries line up across tracks.
func render_music_pcm(track: String = "title") -> PackedByteArray:
	if not MUSIC_TRACKS.has(track):
		track = "title"
	var out := _render_raw(track)
	var g := _track_gain(track, out)
	for i in out.size():
		out[i] = Synth.soft_limit(out[i] * g, PEAK_CEILING)
	return Synth.to_pcm16(out)


## Gain that brings the (full) track to LOUDNESS_DB.music; stems reuse the full-mix gain.
func _track_gain(track: String, raw: PackedFloat32Array) -> float:
	var key := "fight" if track.begins_with("fight") else track
	if track.ends_with("_heat") or track.ends_with("_chili") or track.ends_with("_water"):
		var parent := track.trim_suffix("_heat").trim_suffix("_chili").trim_suffix("_water")
		if parent == "versus":
			key = "versus_s0"
		elif parent.begins_with("endless_s") or parent.begins_with("boss_p") or parent.begins_with("whale_p"):
			key = parent
		# fight_* already mapped to "fight" above
	if not _gain_cache.has(key):
		var ref := raw if key == track else _render_raw(key)
		var target: float = LOUDNESS_DB.music
		if key == "ambient" or key == "steam" or key == "kettle":
			target = LOUDNESS_DB[key + "_loop"] if key != "ambient" else LOUDNESS_DB.ambient_loop
		elif key == "mole_dazed":
			target = LOUDNESS_DB.dazed_loop
		elif key == "frost":
			target = LOUDNESS_DB.frost_loop
		elif key == "whale_suck_loop":
			target = LOUDNESS_DB.suck_loop
		elif key.begins_with("sprint_p"):
			target = LOUDNESS_DB.sprint_loop
		elif key == "grill_sizzle_loop":
			target = LOUDNESS_DB.grill_loop
		elif key == "ambient_wind":
			target = LOUDNESS_DB.wind_loop
		elif key == "ambient_night" or key == "ambient_ice":
			target = LOUDNESS_DB.ambient_loop
		elif key == "ice_slide_loop":
			target = LOUDNESS_DB.slide_loop
		elif key == "scoop_roll_loop":
			target = LOUDNESS_DB.roll_loop
		elif key == "steam_hiss_loop":
			target = LOUDNESS_DB.hiss_loop
		elif key == "zw_cloud_loop":
			target = LOUDNESS_DB.cloud_loop
		elif key == "turbo_loop" or key == "schild_loop":
			target = LOUDNESS_DB[key]
		elif key == "laternengeist_irrlicht_loop":
			target = LOUDNESS_DB.irrlicht_loop
		elif key == "stats_loop":
			target = LOUDNESS_DB.stats_loop
		elif key.begins_with("versus_s"):
			target += 0.5 * float(key.substr(8).to_int())
		elif key.begins_with("mb_"):
			target = LOUDNESS_DB.mb_layer + 0.25 * float(key.substr(key.length() - 1).to_int())
		if key.begins_with("night_s") or (key.begins_with("ice_s") and key.length() == 6):
			target += 0.25 * float(key.substr(key.find("_s") + 2).to_int())
		if key == "whale_p4":
			target += 1.0
		if key == "boss_p4":
			target += 1.0   # final phase may be a touch hotter
		if key.begins_with("endless_s"):
			target += 0.25 * float(key.substr(9).to_int())
		_gain_cache[key] = db_to_linear(target) / maxf(Synth.rms(ref), 0.0001)
	# chili/water stems: consistent -28 dBFS loop RMS (under music -17, no bass)
	if track.ends_with("_chili") or track.ends_with("_water"):
		return db_to_linear(-28.0) / maxf(Synth.rms(raw), 0.0001)
	return _gain_cache[key]


## Raw (unscaled) loop; all notes are mixed with wrap-around so the loop is seamless.
func _render_raw(track: String) -> PackedFloat32Array:
	var STEP: int = MUSIC_TRACKS[track]
	var out := PackedFloat32Array()
	out.resize(STEP * MUSIC_STEPS)
	out.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	if track == "title":
		_song_title(out, STEP, rng)
	elif track.begins_with("fight"):
		_song_fight(out, STEP, rng, track.substr(6) if track.length() > 5 else "all")
	elif track.begins_with("endless_s"):
		var stage := track.substr(9, 1).to_int()
		var estem := HEAT_STEM if track.ends_with("_heat") else (CHILI_STEM if track.ends_with("_chili") else (WATER_STEM if track.ends_with("_water") else "all"))
		_song_fight(out, STEP, rng, estem, stage, stage)
	elif track == "frost":
		_frost_bed(out, rng)
	elif track.begins_with("whale_p") and (track.ends_with("_chili") or track.ends_with("_water")):
		var wph := track.substr(7, 1).to_int()
		var wtr: int = WHALE_TRANSPOSE[clampi(wph, 1, 4) - 1]
		_song_rhythm(out, STEP, rng, WATER_STEM if track.ends_with("_water") else CHILI_STEM, [50, 50, 51, 50, 50, 50, 53, 51], [true, true, false, true, true, true, false, false], wtr)
	elif track.begins_with("whale_p"):
		_song_whale(out, STEP, rng, int(track.substr(7)))
	elif track == "whale_suck_loop":
		_suck_bed(out, rng)
	elif track.begins_with("night_s"):
		var nst := track.substr(7, 1).to_int()
		_song_fight(out, STEP, rng, "all", nst, nst, true)
	elif track.begins_with("ice_s") and track.length() == 6:
		var ist := track.substr(5, 1).to_int()
		_song_fight(out, STEP, rng, "all", ist, ist, false, true)
	elif track == "ambient_ice":
		_ice_bed(out, rng)
		_seam_fix(out)
	elif track == "ambient_wind":
		_wind_bed(out, rng)
		_seam_fix(out)
	elif track == "ice_slide_loop":
		_slide_bed(out, rng)
	elif track == "scoop_roll_loop":
		_roll_bed(out, rng)
	elif track == "steam_hiss_loop":
		_hiss_bed(out, rng)
	elif track == "turbo_loop":
		_turbo_bed(out, rng)
	elif track == "schild_loop":
		_schild_bed(out, rng)
	elif track == "laternengeist_irrlicht_loop":
		_irrlicht_bed(out, rng)
	elif track == "zw_cloud_loop":
		_cloud_bed(out, rng)
	elif track == "stats_loop":
		_song_stats(out, STEP, rng)
	elif track == "versus_chili" or track == "versus_water":
		_song_rhythm(out, STEP, rng, WATER_STEM if track.ends_with("water") else CHILI_STEM, [45, 45, 41, 43, 45, 45, 41, 40], [true, true, false, false, true, true, false, false])
	elif track.begins_with("versus_s"):
		_song_versus(out, STEP, rng, track.substr(8).to_int())
	elif track.begins_with("mb_"):
		_song_mb(out, STEP, rng, track.substr(3, 2), track.substr(track.length() - 1).to_int())
	elif track == "grill_sizzle_loop":
		_sizzle_bed(out, rng)
	elif track == "ambient_night":
		_night_bed(out, rng)
		_seam_fix(out)
	elif track.begins_with("sprint_p"):
		_sprint_bed(out, rng, track.substr(8).to_int())
	elif track == "ambient":
		_ambient_bed(out, rng)
		_seam_fix(out)
	elif track == "steam":
		_steam_bed(out, rng)
	elif track == "kettle":
		_kettle_bed(out, rng)
	elif track == "mole_dazed":
		_dazed_bed(out, rng)
	elif track.begins_with("boss_p") and (track.ends_with("_chili") or track.ends_with("_water")):
		var bph := track.substr(6, 1).to_int()
		var btr: int = BOSS_TRANSPOSE[clampi(bph, 1, 4) - 1]
		_song_rhythm(out, STEP, rng, WATER_STEM if track.ends_with("_water") else CHILI_STEM, [40, 40, 41, 40, 40, 40, 43, 42], [true, true, false, true, true, true, false, false], btr)
	else:
		_song_boss(out, STEP, rng, int(track.substr(6)))
	return out


## ---- mini-boss music layers ------------------------------------------------------------------
## Same grid/harmony as _song_fight (Am F C G Am F G E, + tr semitones), 8 bars x 16 steps, wrap-mixed.
## kind: "sk" tuba/bassoon ostinato + pot percussion, "zw" calliope 3-3-2 waltz counter line + music box,
## "gm" brass riffs + sizzle hats, "ek" celesta/bell arpeggio + taiko-ish low drum (short, bass budget).
func _song_mb(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, kind: String, tr: int) -> void:
	var roots := [45, 41, 48, 43, 45, 41, 43, 40]
	var minor := [true, false, false, false, true, false, false, false]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = roots[bar] + tr
		var third := 3 if minor[bar] else 4
		match kind:
			"sk":
				var tuba := [0, 7, 12, 7]
				for q in 4:
					Synth.mix_wrap(out, _tuba(Synth.midi_hz(r + tuba[q]), STEP * 3 - 200), bar_off + q * 4 * STEP, 0.34)
				var bsn := [third, 7, 12, 7]
				for q in 4:
					Synth.mix_wrap(out, _bassoon(Synth.midi_hz(r + 12 + bsn[q]), STEP * 2 - 150), bar_off + (q * 4 + 2) * STEP, 0.24)
				for s in [2, 6, 10, 14]:
					Synth.mix_wrap(out, _pot_lid(rng, rng.randf_range(850.0, 950.0), 0.08, 0.0), bar_off + s * STEP, 0.13)
				if bar % 2 == 1:
					Synth.mix_wrap(out, _pot_lid(rng, 600.0, 0.18, 9.0), bar_off + 12 * STEP, 0.16)
					Synth.mix_wrap(out, _pot_lid(rng, 700.0, 0.06, 0.0), bar_off + 15 * STEP, 0.1)
			"zw":
				var pat := [0, 3, 6, 8, 11, 14]
				var nts := [24, 24 + third, 31, 36, 31, 24 + third]
				for i in pat.size():
					var ln: int = (3 if i % 3 != 2 else 2) * STEP - 150
					Synth.mix_wrap(out, _calliope(Synth.midi_hz(r + nts[i]), ln, bar * 7 + i), bar_off + pat[i] * STEP, 0.17 if i % 3 == 0 else 0.12)
				Synth.mix_wrap(out, _musicbox(Synth.midi_hz(r + 43), 0.6), bar_off, 0.09)
				Synth.mix_wrap(out, _musicbox(Synth.midi_hz(r + 36 + third), 0.5), bar_off + 8 * STEP, 0.06)
			"gm":
				var stabs := [0, 3, 6, 10, 12]
				for i in stabs.size():
					for n in [r + 12, r + 12 + third, r + 19]:
						Synth.mix_wrap(out, _trumpet(Synth.midi_hz(n), int(STEP * (2.5 if i == 0 else 1.4))), bar_off + stabs[i] * STEP, 0.1 if i == 0 else 0.075)
				if bar % 4 == 3:   # run up into the next phrase
					var run := [0, third, 7, 12]
					for k in 4:
						Synth.mix_wrap(out, _trumpet(Synth.midi_hz(r + 24 + run[k]), STEP - 100), bar_off + (12 + k) * STEP, 0.09)
				for s in 16:   # sizzle hats on the offbeats
					if s % 2 == 1:
						Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.001, 0.02, 1.0, rng), 6500.0, 5500.0, 3000.0), bar_off + s * STEP, 0.06)
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.3, 0.01, 0.12, 1.0, rng), 5200.0, 4200.0, 2500.0), bar_off + 14 * STEP, 0.07)
			"zh":   # ZOMBIE-HORDE: dragging toms (1, 3 + late drag), low groan drone, bassoon grumbling down
				for h in [[0, 0.3], [7, 0.12], [8, 0.26], [15, 0.1]]:
					var at: int = bar_off + int(h[0]) * STEP
					Synth.mix_wrap(out, Synth.sweep(0.32, 95.0, 55.0, 0, 0.004, 0.12), at, float(h[1]))
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.1, 0.002, 0.04, 0.6, rng), 260.0, 170.0, 220.0), at, float(h[1]) * 0.5)
				Synth.mix_wrap(out, _zgroan(rng, float(STEP * 15) / Synth.RATE, Synth.midi_hz(r - 12), Synth.midi_hz(r - 12) * 0.97, Vector2(380, 850), Vector2(450, 950), 0.3, 0.3), bar_off, 0.12)
				var gr: Array = [12, 11, 10, third + 7] if bar % 2 == 0 else [7, 6, 5, 3]
				for q in 4:
					Synth.mix_wrap(out, _bassoon(Synth.midi_hz(r + gr[q]), STEP * 3 - 150), bar_off + (q * 4 + 2) * STEP, 0.16)
			"gs":   # GEISTERSTUNDE: theremin glides chord tone to chord tone, clock ticks, airy pad
				var gl: Array = [[24, 24 + third], [24 + third, 31], [31, 36], [36, 31]][bar % 4]
				Synth.mix_wrap(out, _glass(Synth.midi_hz(r + int(gl[0])), Synth.midi_hz(r + int(gl[1])), float(STEP * 16) / Synth.RATE, 0.25, 0.35), bar_off, 0.13)
				for q in 4:   # tick-tock
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), 3800.0 if q % 2 == 0 else 3000.0, 3000.0, 900.0), bar_off + q * 4 * STEP, 0.09)
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(float(STEP * 16) / Synth.RATE, 0.3, 0.5, 1.0, rng), 2200.0, 4200.0, 1500.0), bar_off, 0.05)
				if bar % 4 == 0:
					Synth.mix_wrap(out, _bell(Synth.midi_hz(r + 12), 1.2, 0.6), bar_off, 0.1)
			"i1":   # W11 GLITZERFROST: glass-harmonica chord swells + sleigh-bell 8ths (offbeats)
				if bar % 2 == 0:
					for nt in [r + 24, r + 24 + third, r + 31]:
						Synth.mix_wrap(out, _glass(Synth.midi_hz(nt), Synth.midi_hz(nt), float(STEP * 32) / Synth.RATE, 0.6, 1.0), bar_off, 0.07)
				for s in [2, 6, 10, 14]:
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.09, 0.002, 0.05, 1.0, rng), 7200.0, 6400.0, 1800.0), bar_off + s * STEP, 0.12 if s == 6 or s == 14 else 0.08)
				Synth.mix_wrap(out, _celesta(Synth.midi_hz(r + 43), 0.6), bar_off + 12 * STEP, 0.06)
			"i2":   # W12 EISKRISTALL: 16th pizzicato ostinato (triangle plucks) + snow crunch on 2 and 4
				var piz := [0, 7, 12, 7, third + 12, 7, 12, 19, 0, 7, 12, 7, third + 12, 12, 19, 24]
				for s in 16:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r + 12 + piz[s]), STEP - 250, 2, 0.5, false), bar_off + s * STEP, 0.14 if s % 4 == 0 else 0.09)
				for s in [4, 12]:
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.07, 0.001, 0.04, 1.0, rng), 1600.0, 1100.0, 900.0), bar_off + s * STEP, 0.16)
			"i3":   # W13 SCHNEESTURM: "aah" choir pad, wind swell every 2 bars, low tom fill into bars 4 + 8
				Synth.mix_wrap(out, _choir([r + 12, r + 12 + third, r + 19], STEP * 16 + STEP), bar_off, 0.5)
				if bar % 2 == 0:
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(float(STEP * 32) / Synth.RATE, 0.9, 0.4, 1.0, rng), 500.0, 2400.0, 700.0), bar_off, 0.3)
				if bar == 3 or bar == 7:
					for k in 6:
						Synth.mix_wrap(out, Synth.sweep(0.22, 140.0 - 8.0 * k, 70.0, 0, 0.002, 0.08), bar_off + (10 + k) * STEP, 0.08 + 0.012 * k)
			"wv":   # W14 -> W15 WAL-VORLAUF: deep water drone, whale call glide, sonar pings, slow heartbeat
				Synth.mix_wrap(out, _soft_pad([float(r - 12), float(r - 5)], STEP * 16 + STEP, 0.9, 0.9), bar_off, 0.16)
				Synth.mix_wrap(out, Synth.sweep(0.12, 1250.0, 1180.0, 0, 0.002, 0.08), bar_off, 0.08)
				Synth.mix_wrap(out, Synth.sweep(0.12, 1250.0, 1180.0, 0, 0.002, 0.08), bar_off + 3 * STEP, 0.03)   # echo
				Synth.mix_wrap(out, Synth.sweep(0.3, 70.0, 48.0, 0, 0.004, 0.12), bar_off, 0.12)
				Synth.mix_wrap(out, Synth.sweep(0.25, 64.0, 46.0, 0, 0.004, 0.1), bar_off + 3 * STEP, 0.08)
				if bar % 4 == 1:
					Synth.mix_wrap(out, _glass(Synth.midi_hz(r + 7), Synth.midi_hz(r + 15), float(STEP * 12) / Synth.RATE, 0.5, 0.6), bar_off + 4 * STEP, 0.09)
				elif bar % 4 == 3:
					Synth.mix_wrap(out, _glass(Synth.midi_hz(r + 15), Synth.midi_hz(r + 3), float(STEP * 12) / Synth.RATE, 0.4, 0.8), bar_off + 4 * STEP, 0.08)
			"ek":
				var tones := [r + 36, r + 36 + third, r + 43, r + 48]
				var arp := [0, 1, 2, 3, 2, 1, 2, 3, 0, 1, 2, 3, 3, 2, 1, 2]
				for s in 16:
					Synth.mix_wrap(out, _celesta(Synth.midi_hz(tones[arp[s]]), float(STEP * 2) / Synth.RATE), bar_off + s * STEP, 0.11 if s % 4 == 0 else 0.075)
				Synth.mix_wrap(out, _bell(Synth.midi_hz(r + 55), 0.9, 0.45), bar_off, 0.06)
				for h in [[0, 0.24], [8, 0.2], [14, 0.09], [15, 0.11]]:   # taiko: short low skin hit
					var at: int = bar_off + int(h[0]) * STEP
					Synth.mix_wrap(out, Synth.sweep(0.3, 105.0, 52.0, 0, 0.006, 0.11), at, float(h[1]))
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.08, 0.001, 0.025, 0.8, rng), 300.0, 180.0, 250.0), at, float(h[1]) * 0.6)


## Dirt: low rumble + crumbling soil grains + a few pebbles.
func _zdirt(rng: RandomNumberGenerator, dur: float, grains: int, thump := 0.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	Synth.mix_into(b, Synth.noise(dur, 0.01, dur * 0.4, 0.06, rng), 0, 1.6)
	if thump > 0.0:
		Synth.mix_into(b, Synth.sweep(0.28, rng.randf_range(95.0, 120.0), 40.0, 0, 0.002, 0.12), 0, thump)
	for k in grains:
		var t := pow(rng.randf(), 1.4) * (dur - 0.05)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.008, 0.7, rng), rng.randf_range(1500.0, 2800.0), 1200.0, 700.0), int(t * R), rng.randf_range(0.15, 0.4))
	for k in 3:
		Synth.mix_into(b, Synth.sweep(0.02, rng.randf_range(900.0, 1600.0), 600.0, 2, 0.001, 0.012), int(rng.randf_range(0.0, dur - 0.05) * R), 0.2)
	return b


## Spawn (~0.8 s): drawn-out "uuurrgh" + shuffling knees on the tiles.
func _gen_gr_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var f := 78.0 + 9.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.75, f, f * 0.82, Vector2(380, 900), Vector2(520, 1100), 0.3, 0.4), 0, 0.8)
	for k in 3:   # crawl shuffle
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.07, 0.01, 0.03, 0.5, rng), 1300.0, 900.0, 800.0), int((0.1 + 0.2 * k + rng.randf_range(0.0, 0.05)) * R), 0.35)
	return Synth.fade_tail(b, 0.04)


## Dig in (0.4 s DIG): grunt + quick frantic scratching into the soil.
func _gen_gr_dig(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, _zgroan(rng, 0.22, 110.0 + 10.0 * v, 85.0, Vector2(600, 1000), Vector2(450, 900), 0.45), 0, 0.5)
	var t := 0.04
	while t < 0.42:
		var sc := Synth.resonate(Synth.noise(rng.randf_range(0.03, 0.05), 0.002, 0.025, 0.5, rng), rng.randf_range(1700.0, 2500.0), 1000.0, 600.0)
		Synth.mix_into(b, sc, int(t * R), rng.randf_range(0.3, 0.5))
		t += rng.randf_range(0.04, 0.07)
	Synth.mix_into(b, _zdirt(rng, 0.4, 8), int(0.12 * R), 0.6)
	return Synth.fade_tail(b, 0.03)


## Earth crack warning (exactly the 0.8 s CRACK, ends right before gr_burst): ground rumble swelling up,
## crack clicks accelerating, muffled groan from below. Positional = where the player will get grabbed.
const GR_CRACK_S := 0.8
func _gen_gr_crack(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int((GR_CRACK_S - 0.015) * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		ph = fmod(ph + lerpf(38.0, 70.0, k) * (1.0 + 0.05 * v) / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.02, 0.07, k)
		b[i] = (Synth.osc(2, ph) * 0.7 + lp * 2.2) * lerpf(0.2, 1.0, k * k)
	var t := 0.05
	var gap := 0.16
	while t < GR_CRACK_S - 0.05:   # cracks speed up toward the burst
		var c := Synth.resonate(Synth.noise(0.025, 0.0003, 0.01, 1.0, rng), rng.randf_range(2200.0, 3600.0), 1600.0, 900.0)
		Synth.mix_into(b, c, int(t * R), lerpf(0.3, 0.75, t / GR_CRACK_S))
		t += gap * rng.randf_range(0.8, 1.2)
		gap = maxf(gap * 0.8, 0.04)
	var g := _zgroan(rng, 0.5, 70.0, 95.0, Vector2(300, 700), Vector2(380, 800), 0.4)
	var lp2 := 0.0
	for i in g.size():   # muffled: under the floor
		lp2 += (g[i] - lp2) * 0.08
		g[i] = lp2
	Synth.mix_into(b, g, int(0.25 * R), 1.4)
	return Synth.fade_tail(b, 0.01)


## Burst out (~0.7 s): dirt eruption thump + crumbling + short "RAAH!".
func _gen_gr_burst(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.75)
	Synth.mix_into(b, _zdirt(rng, 0.6, 14, 0.9), 0, 0.9)
	var f := 120.0 + 12.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.38, f * 1.25, f * 0.9, Vector2(700, 1150), Vector2(650, 1050), 0.35, 0.3), int(0.04 * R), 0.75)
	return Synth.fade_tail(b, 0.04)


## Grab (~0.6 s): wet slap on the ankle, grip squeeze, greedy "hnnngh".
func _gen_gr_grab(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.65)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), 900.0, 600.0, 700.0), 0, 0.9)   # slap
	Synth.mix_into(b, Synth.sweep(0.1, 220.0, 120.0, 0, 0.001, 0.04), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.05, 0.08, 0.4, rng), 500.0, 1400.0, 500.0), int(0.05 * R), 0.3)   # squeeze
	var f := 95.0 + 10.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.45, f, f * 1.15, Vector2(280, 2000), Vector2(300, 2200), 0.2, 0.6), int(0.12 * R), 0.6)   # "hnngh" (nasal)
	return Synth.fade_tail(b, 0.04)


## Release (~0.4 s): sticky "schlupp" pull-off + disappointed grunt down.
func _gen_gr_release(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.45)
	Synth.mix_into(b, Synth.sweep(0.08, 300.0, 900.0, 0, 0.002, 0.03), 0, 0.45)   # pop
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.02, 0.8, rng), 1200.0, 2400.0, 800.0), 0, 0.3)
	Synth.mix_into(b, _zgroan(rng, 0.3, 100.0 + 8.0 * v, 70.0, Vector2(500, 950), Vector2(400, 800), 0.4), int(0.08 * R), 0.55)
	return Synth.fade_tail(b, 0.03)


## Die (~0.9 s): groan sinking away + collapsing into a dirt pile.
func _gen_gr_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var f := 105.0 + 10.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.6, f, f * 0.55, Vector2(650, 1050), Vector2(350, 750), 0.35, 0.5), 0, 0.75)
	Synth.mix_into(b, _zdirt(rng, 0.5, 12, 0.4), int(0.35 * R), 0.7)
	return Synth.fade_tail(b, 0.05)


## Grabscher: player tears free ("LOSGERISSEN!", ~0.55 s): dirt/cloth rip noise sweeping up, whoosh,
## bright rising pluck (relief), the zombie's surprised "uh?" underneath.
func _gen_gr_break(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.16, 0.005, 0.06, 1.0, rng), 900.0, 4200.0, 900.0), 0, 0.8)   # rip
	for k in 5:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.006, 1.0, rng), rng.randf_range(2000.0, 3500.0), 1500.0, 900.0), int(rng.randf_range(0.0, 0.12) * R), 0.4)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.06, 0.1, 1.0, rng), 600.0, 2600.0, 1200.0), int(0.05 * R), 0.35)   # whoosh
	var r: int = 72 + [0, 2, 4][v % 3]
	for i in 3:
		Synth.mix_into(b, _marimba(Synth.midi_hz(r + [0, 4, 7][i]), int(0.18 * R)), int((0.08 + 0.06 * i) * R), 0.32)
	Synth.mix_into(b, _zgroan(rng, 0.2, 120.0, 170.0, Vector2(500, 1300), Vector2(600, 1500), 0.4), int(0.12 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## Theme wave "ZOMBIE-HORDE!" (~2 s): low brass "dun-dun-DUUN" (A minor, like the wave announcer),
## a choir of zombie groans swelling in, dirt thump on the hit.
func _gen_wave_zombies(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.1)
	var hits := [[0.0, 45, 0.22], [0.25, 45, 0.22], [0.55, 44, 1.1]]
	for h in hits:
		var at := int(float(h[0]) * R)
		var ln := int(float(h[2]) * R)
		Synth.mix_into(b, _tuba(Synth.midi_hz(int(h[1]) - 12), ln), at, 0.45)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(int(h[1])), ln, float(h[2]) > 0.5), at, 0.18)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(int(h[1]) + 3), ln, float(h[2]) > 0.5), at, 0.12)
	Synth.mix_into(b, Synth.sweep(0.4, 90.0, 38.0, 0, 0.002, 0.18), int(0.55 * R), 0.6)
	Synth.mix_into(b, _zdirt(rng, 0.6, 10), int(0.55 * R), 0.5)
	for i in 4:   # groan choir
		var f: float = [70.0, 84.0, 98.0, 62.0][i]
		Synth.mix_into(b, _zgroan(rng, 1.3, f, f * 0.85, Vector2(400 + 60 * i, 900), Vector2(520, 1100 - 40 * i), 0.35, 0.4), int((0.5 + 0.08 * i) * R), 0.28)
	return Synth.fade_tail(b, 0.1)


## Theme wave "GEISTERSTUNDE!" (~2.2 s): midnight clock (3 deep bell strikes), theremin "uuuuo" glide
## above, airy whisper noise.
func _gen_wave_geister(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.3)
	for i in 3:
		Synth.mix_into(b, _bell(Synth.midi_hz(57 if i < 2 else 52), 1.4, 0.7), int(i * 0.42 * R), 0.4 if i < 2 else 0.5)
	var n := int(1.7 * R)
	var th := PackedFloat32Array()
	th.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := Synth.midi_hz(lerpf(76.0, 81.0, smoothstep(0.0, 0.4, k)) - 7.0 * smoothstep(0.55, 1.0, k)) * (1.0 + 0.012 * sin(TAU * 5.5 * t))
		ph = fmod(ph + f / R, 1.0)
		th[i] = sin(TAU * ph) * minf(t / 0.3, 1.0) * minf((1.7 - t) / 0.4, 1.0)
	Synth.mix_into(b, th, int(0.35 * R), 0.22)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.6, 0.5, 0.6, 1.0, rng), 2500.0, 5500.0, 1800.0), int(0.3 * R), 0.18)
	return Synth.fade_tail(b, 0.1)
