## Synth – tiny procedural sound helpers for HICKS! (no external assets).
## All functions are static; use via `const Synth = preload("res://scripts/audio/synth.gd")`.
## Buffers are PackedFloat32Array mono samples in [-1, 1] at Synth.RATE.
extends RefCounted

const RATE := 22050


static func buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	b.fill(0.0)
	return b


## Mix `src` into `dst` starting at sample `offset` with gain.
static func mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, offset: int = 0, gain: float = 1.0) -> void:
	var n := mini(src.size(), dst.size() - offset)
	for i in n:
		if offset + i >= 0:
			dst[offset + i] += src[i] * gain


## Exponential-ish AD envelope value at time t.
static func env_ad(t: float, attack: float, decay: float) -> float:
	if t < attack:
		return t / maxf(attack, 0.0001)
	return exp(-(t - attack) / maxf(decay, 0.0001))


## Oscillator sample for phase in [0,1). wave: 0 sine, 1 square, 2 triangle, 3 saw.
## dt = Phasenschritt pro Sample (f / RATE). Mit dt > 0 werden Rechteck und Saegezahn per PolyBLEP
## bandbegrenzt: die harten Spruenge erzeugten bei 22 kHz starkes Aliasing (kratziger, "billiger" Klang).
static func osc(wave: int, phase: float, duty: float = 0.5, dt: float = 0.0) -> float:
	match wave:
		0:
			return sin(TAU * phase)
		1:
			var sq := 1.0 if phase < duty else -1.0
			if dt > 0.0:
				sq += _blep(phase, dt) - _blep(fposmod(phase - duty, 1.0), dt)
			return sq
		2:
			return 4.0 * absf(phase - 0.5) - 1.0
		_:
			var sw := 2.0 * phase - 1.0
			if dt > 0.0:
				sw -= _blep(phase, dt)
			return sw


## PolyBLEP-Korrektur an einer Sprungstelle (phase 0), Breite dt auf beiden Seiten.
static func _blep(t: float, dt: float) -> float:
	dt = minf(dt, 0.5)
	if t < dt:
		var x := t / dt
		return x + x - x * x - 1.0
	if t > 1.0 - dt:
		var y := (t - 1.0) / dt
		return y * y + y + y + 1.0
	return 0.0


## Pitch sweep tone: frequency glides exponentially from f0 to f1 over the duration.
static func sweep(seconds: float, f0: float, f1: float, wave: int, attack: float, decay: float, duty: float = 0.5) -> PackedFloat32Array:
	var b := buf(seconds)
	var ph := 0.0
	var n := b.size()
	for i in n:
		var t := float(i) / RATE
		var k := float(i) / maxf(n - 1, 1)
		var f := f0 * pow(f1 / f0, k)
		ph = fmod(ph + f / RATE, 1.0)
		b[i] = osc(wave, ph, duty, f / RATE) * env_ad(t, attack, decay)
	return b


## White noise with AD envelope and one-pole lowpass (cutoff 0..1, 1 = bright).
static func noise(seconds: float, attack: float, decay: float, cutoff: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := buf(seconds)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += (rng.randf_range(-1.0, 1.0) - y) * cutoff
		b[i] = y * env_ad(t, attack, decay)
	return b


## Two-pole resonator (formant filter) applied in place; freq can glide f0->f1.
static func resonate(b: PackedFloat32Array, f0: float, f1: float, bw: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(b.size())
	var y1 := 0.0
	var y2 := 0.0
	var r := exp(-PI * bw / RATE)
	var n := b.size()
	var g := (1.0 - r * r) * 0.5
	for i in n:
		var k := float(i) / maxf(n - 1, 1)
		var f := lerpf(f0, f1, k)
		var a1 := 2.0 * r * cos(TAU * f / RATE)
		var y := g * b[i] + a1 * y1 - r * r * y2
		y2 = y1
		y1 = y
		out[i] = y
	return out


## Normalise to peak and soft-clip.
static func normalize(b: PackedFloat32Array, peak: float = 0.9) -> PackedFloat32Array:
	var m := 0.0001
	for v in b:
		m = maxf(m, absf(v))
	var s := peak / m
	for i in b.size():
		b[i] = clampf(b[i] * s, -1.0, 1.0)
	return b


## Short fade out at the end to avoid clicks.
static func fade_tail(b: PackedFloat32Array, seconds: float = 0.01) -> PackedFloat32Array:
	var n := mini(int(seconds * RATE), b.size())
	for j in n:
		b[b.size() - 1 - j] *= float(j) / n
	return b


## Convert to 16-bit PCM bytes (thread-safe, no Resource creation).
static func to_pcm16(b: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	return bytes


## Wrap PCM16 bytes in an AudioStreamWAV (optionally looping over the whole buffer).
static func pcm_to_wav(bytes: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = bytes.size() / 2
	return w


static func to_wav(b: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	return pcm_to_wav(to_pcm16(b), loop)


static func midi_hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


## Mix with wrap-around (for loops): tails past the end continue at the start,
## so loop boundaries are seamless and click-free.
static func mix_wrap(dst: PackedFloat32Array, src: PackedFloat32Array, offset: int = 0, gain: float = 1.0) -> void:
	var n := dst.size()
	if n == 0:
		return
	for i in src.size():
		dst[posmod(offset + i, n)] += src[i] * gain


static func peak(b: PackedFloat32Array) -> float:
	var m := 0.0
	for v in b:
		m = maxf(m, absf(v))
	return m


static func rms(b: PackedFloat32Array) -> float:
	if b.is_empty():
		return 0.0
	var acc := 0.0
	for v in b:
		acc += v * v
	return sqrt(acc / b.size())


## Short-term loudness: highest RMS over 50 ms windows (hop 25 ms).
static func rms_short_max(b: PackedFloat32Array) -> float:
	var win := int(0.05 * RATE)
	if b.size() <= win:
		return rms(b)
	var best := 0.0
	var i := 0
	while i + win <= b.size():
		var acc := 0.0
		for j in win:
			var v := b[i + j]
			acc += v * v
		best = maxf(best, sqrt(acc / win))
		i += win / 2
	return best


static func to_db(lin: float) -> float:
	return linear_to_db(maxf(lin, 0.000001))


## Scale so the short-term max RMS hits target_db (dBFS), then soft-limit peaks to ceiling.
static func loudness(b: PackedFloat32Array, target_db: float, ceiling: float = 0.95) -> PackedFloat32Array:
	var st := rms_short_max(b)
	if st <= 0.0:
		return b
	var g := db_to_linear(target_db) / st
	for i in b.size():
		b[i] = soft_limit(b[i] * g, ceiling)
	return b


static func soft_limit(x: float, ceiling: float) -> float:
	var knee := ceiling * 0.7
	var a := absf(x)
	if a <= knee:
		return x
	var over := (a - knee) / (ceiling - knee)
	return signf(x) * (knee + (ceiling - knee) * tanh(over))


static func fade_head(b: PackedFloat32Array, seconds: float = 0.001) -> PackedFloat32Array:
	var n := mini(int(seconds * RATE), b.size())
	for j in n:
		b[j] *= float(j) / n
	return b


## Laptop-Bass ("fehlender Grundton"): Kleine Lautsprecher (z. B. ThinkPad) geben unter ~250 Hz kaum etwas
## wieder -> Explosionen/Stampfer verschwanden. Der Tiefbass (< ~180 Hz) wird verzerrt; die dabei entstehenden
## Obertoene (2f, 3f, 4f ...) werden bandbegrenzt (200 Hz .. 1.5 kHz) beigemischt. Das Ohr ergaenzt den
## Grundton, auf Kopfhoerern bleibt der echte Bass erhalten. Staerke nach Bassanteil des Sounds (0 bei wenig Bass).
static func laptop_bass(b: PackedFloat32Array, strength: float = 2.0) -> PackedFloat32Array:
	var n := b.size()
	if n == 0:
		return b
	var a_lp := 1.0 - exp(-TAU * 180.0 / RATE)
	var a_hp := 1.0 - exp(-TAU * 250.0 / RATE)
	var a_lp2 := 1.0 - exp(-TAU * 1500.0 / RATE)
	var low := PackedFloat32Array()
	low.resize(n)
	var l1 := 0.0
	var l2 := 0.0
	var e_low := 0.0
	var e_all := 0.0
	var pk_in := 0.0
	for i in n:
		l1 += (b[i] - l1) * a_lp
		l2 += (l1 - l2) * a_lp
		low[i] = l2
		e_low += l2 * l2
		e_all += b[i] * b[i]
		pk_in = maxf(pk_in, absf(b[i]))
	var ratio := e_low / maxf(e_all, 1e-9)
	var amt := strength * clampf((ratio - 0.4) / 0.45, 0.0, 1.0)
	if amt <= 0.0:
		return b
	var pk := 1e-4
	for i in n:
		pk = maxf(pk, absf(low[i]))
	# stark + asymmetrisch verzerren (viele Obertoene bis in den Laptop-Bereich), dann 2-polig 250 Hz..1.5 kHz
	var bias := tanh(0.35)
	var h1 := 0.0
	var h2 := 0.0
	var o1 := 0.0
	var o2 := 0.0
	var pk_out := 1e-4
	for i in n:
		var s := (tanh(low[i] / pk * 12.0 + 0.35) - bias) * pk
		h1 += (s - h1) * a_hp
		var x1 := s - h1
		h2 += (x1 - h2) * a_hp
		var x2 := x1 - h2
		o1 += (x2 - o1) * a_lp2
		o2 += (o1 - o2) * a_lp2
		b[i] += o2 * amt
		pk_out = maxf(pk_out, absf(b[i]))
	# gleiche Spitze wie vorher (Lautheits-Normierung folgt in SfxGen.make)
	var g := pk_in / pk_out
	for i in n:
		b[i] *= g
	return b
