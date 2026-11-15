## BusSetup – creates the HICKS! audio buses + protective effects if missing.
##   Master  <- HardLimiter (ceiling -3.3 dBFS)  – 4 players at full chaos stay <= -3 dBFS
##   SFX     -> Master, Compressor (thr -6 dB, 3:1, 2 ms attack) – tames stacked hiccups/shots
##   Music   -> Master, Phaser (disabled; sfx.gd enables it mildly as boss-music heat shimmer),
##              LowPass (disabled; pause-menu sweep), HighShelf (disabled; boss-phase intensity lift)
##   Ambient -> Master   (arena ambience loop)
## Idempotent: safe to call repeatedly (sfx.gd _enter_tree, bake_audio.gd for the .tres).
extends RefCounted

const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
const AMBIENT_BUS := &"Ambient"
const LIMITER_CEILING_DB := -3.3


static func ensure() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_ensure_bus(AMBIENT_BUS)
	var master := AudioServer.get_bus_index(&"Master")
	if master != -1:   # older layouts had a -0.5 dB ceiling: update in place
		for i in AudioServer.get_bus_effect_count(master):
			var e := AudioServer.get_bus_effect(master, i)
			if e.get_class().contains("Limiter") and "ceiling_db" in e:
				e.set("ceiling_db", LIMITER_CEILING_DB)
	if master != -1 and not _has_effect(master, "Limiter"):
		var lim: AudioEffect
		if ClassDB.class_exists("AudioEffectHardLimiter"):
			lim = ClassDB.instantiate("AudioEffectHardLimiter")
			lim.set("ceiling_db", LIMITER_CEILING_DB)
		else:
			lim = AudioEffectLimiter.new()
			lim.ceiling_db = LIMITER_CEILING_DB
		AudioServer.add_bus_effect(master, lim)
	var sfx := AudioServer.get_bus_index(SFX_BUS)
	if sfx != -1 and not _has_effect(sfx, "Compressor"):
		var c := AudioEffectCompressor.new()
		c.threshold = -6.0
		c.ratio = 3.0
		c.attack_us = 2000.0
		c.release_ms = 150.0
		c.gain = 0.0
		AudioServer.add_bus_effect(sfx, c)
	var music := AudioServer.get_bus_index(MUSIC_BUS)
	if music != -1 and not _has_effect(music, "Phaser"):
		var ph := AudioEffectPhaser.new()
		ph.range_min_hz = 500.0
		ph.range_max_hz = 3000.0
		ph.rate_hz = 0.35
		ph.feedback = 0.2
		ph.depth = 0.1
		AudioServer.add_bus_effect(music, ph)
		AudioServer.set_bus_effect_enabled(music, AudioServer.get_bus_effect_count(music) - 1, false)
	if music != -1 and not _has_effect(music, "LowPass"):
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		lp.resonance = 0.6
		AudioServer.add_bus_effect(music, lp)
		AudioServer.set_bus_effect_enabled(music, AudioServer.get_bus_effect_count(music) - 1, false)
	if music != -1 and not _has_effect(music, "HighShelf"):
		var hs := AudioEffectHighShelfFilter.new()
		hs.cutoff_hz = 2500.0
		hs.gain = 1.0
		AudioServer.add_bus_effect(music, hs)
		AudioServer.set_bus_effect_enabled(music, AudioServer.get_bus_effect_count(music) - 1, false)


static func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, &"Master")


static func _has_effect(bus: int, needle: String) -> bool:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i).get_class().contains(needle):
			return true
	return false
