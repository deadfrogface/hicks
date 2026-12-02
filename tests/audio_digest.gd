## Prüfsumme über alle per Code erzeugten Klänge (und optional Musik).
## Dient als Vorher/Nachher-Vergleich bei Umbauten an sfx_gen.gd:
##   godot --headless --path . -s res://tests/audio_digest.gd            # nur Klänge
##   HICKS_DIGEST_MUSIC=1 godot --headless --path . -s res://tests/audio_digest.gd   # mit Musik
extends SceneTree

const SfxGen = preload("res://scripts/audio/sfx_gen.gd")


static func digest_keys(gen: RefCounted, keys: Array) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for k: String in keys:
		var b: PackedFloat32Array = gen.make(k)
		ctx.update(k.to_utf8_buffer())
		ctx.update(b.to_byte_array())
	return ctx.finish().hex_encode()


## Plattformfester Fingerabdruck: Länge exakt, mittlerer Betrag und Energie gerundet auf 6 Stellen.
## Exakte Prüfsummen über Float-Samples weichen zwischen Windows und Linux ab (sin/exp der C-Bibliothek).
static func fingerprint(gen: RefCounted, keys: Array) -> Dictionary:
	var out := {}
	for k: String in keys:
		var b: PackedFloat32Array = gen.make(k)
		var sa := 0.0
		var sq := 0.0
		for s in b:
			sa += absf(s)
			sq += s * s
		var n := maxi(b.size(), 1)
		out[k] = [b.size(), snappedf(sa / n, 0.000001), snappedf(sq / n, 0.000001)]
	return out


static func all_keys() -> Array:
	var keys := []
	for arr: Array in SfxGen.hicks_keys():
		keys.append_array(arr)
	for arr: Array in SfxGen.hicks_pickle_keys():
		keys.append_array(arr)
	var groups: Dictionary = SfxGen.sfx_keys()
	for n: String in groups:
		keys.append_array(groups[n])
	return keys


func _initialize() -> void:
	var gen := SfxGen.new()
	var keys := all_keys()
	var t0 := Time.get_ticks_msec()
	print("SFX %d Schluessel: %s (%d ms)" % [keys.size(), digest_keys(gen, keys), Time.get_ticks_msec() - t0])
	if OS.get_environment("HICKS_DIGEST_MUSIC") == "1":
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		var tracks: Array = SfxGen.MUSIC_TRACKS.keys()
		tracks.sort()
		for tr_name: String in tracks:
			ctx.update(tr_name.to_utf8_buffer())
			ctx.update(gen.render_music_pcm(tr_name))
		print("MUSIK %d Spuren: %s (%d ms)" % [tracks.size(), ctx.finish().hex_encode(), Time.get_ticks_msec() - t0])
	if OS.get_environment("HICKS_DIGEST_FP") == "1":
		print(JSON.stringify(fingerprint(gen, keys), "", false))
	quit()
