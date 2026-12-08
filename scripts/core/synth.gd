extends RefCounted
## Sintetizador sencillo: crea la música y los efectos de sonido por código,
## sin archivos de audio externos (así no hay problemas de derechos de autor).

const RATE := 22050
const BPM := 128.0


static func _wav_from_floats(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampf(samples[i], -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


## Bucle de 4 compases a 128 BPM: bombo, caja, platillo, bajo y arpegio.
## Acordes: La menor, Fa, Do, Sol.
static func make_music_loop() -> AudioStreamWAV:
	var spb := RATE * 60.0 / BPM            # muestras por tiempo
	var total := int(round(spb * 16.0))     # 4 compases de 4 tiempos
	var bass := [110.0, 87.31, 130.81, 98.0]
	var chords := [
		[440.0, 523.25, 659.25],
		[349.23, 440.0, 523.25],
		[523.25, 659.25, 783.99],
		[392.0, 493.88, 587.33],
	]
	var arp := [0, 1, 2, 1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var out := PackedFloat32Array()
	out.resize(total)
	var beat_len := 60.0 / BPM
	for i in total:
		var t := float(i) / RATE
		var beat_f := t / beat_len
		var beat := int(beat_f)
		var tb := (beat_f - beat) * beat_len
		var bar := (beat / 4) % 4
		var s := 0.0
		# Bombo en cada tiempo
		if tb < 0.3:
			s += sin(TAU * (50.0 * tb + 3.0 * (1.0 - exp(-30.0 * tb)))) * exp(-tb * 12.0) * 0.75
		# Caja en los tiempos 2 y 4
		if beat % 2 == 1 and tb < 0.25:
			s += (rng.randf() * 2.0 - 1.0) * exp(-tb * 25.0) * 0.22
			s += sin(TAU * 190.0 * tb) * exp(-tb * 20.0) * 0.15
		# Platillo en los contratiempos
		var eighth_f := beat_f * 2.0
		var eighth := int(eighth_f)
		var te := (eighth_f - eighth) * beat_len * 0.5
		if eighth % 2 == 1 and te < 0.08:
			s += (rng.randf() * 2.0 - 1.0) * exp(-te * 80.0) * 0.12
		# Bajo en corcheas
		var bf: float = bass[bar]
		s += (1.0 if sin(TAU * bf * t) >= 0.0 else -1.0) * 0.08 * exp(-te * 5.0)
		# Arpegio en semicorcheas
		var six_f := beat_f * 4.0
		var six := int(six_f)
		var ts := (six_f - six) * beat_len * 0.25
		var chord: Array = chords[bar]
		var nf: float = chord[arp[six % 4]]
		s += (2.0 / PI) * asin(sin(TAU * nf * t)) * 0.07 * exp(-ts * 10.0)
		out[i] = s
	return _wav_from_floats(out, true)


## Tono con barrido de frecuencia. wave: "sine", "square", "tri" o "noise".
static func tone(f0: float, f1: float, dur: float, wave := "sine", vol := 0.5) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 10.0 + dur * 1000.0)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		var f := lerpf(f0, f1, k)
		phase += TAU * f / RATE
		var v := 0.0
		match wave:
			"square":
				v = 1.0 if sin(phase) >= 0.0 else -1.0
				v *= 0.5
			"tri":
				v = (2.0 / PI) * asin(sin(phase))
			"noise":
				v = rng.randf() * 2.0 - 1.0
			_:
				v = sin(phase)
		var env := minf(1.0, k * 40.0) * pow(1.0 - k, 2.0)
		out[i] = v * env * vol
	return _wav_from_floats(out, false)


## Varias notas seguidas (campanita).
static func chime(freqs: Array, note_dur := 0.08, vol := 0.4) -> AudioStreamWAV:
	var per := int(note_dur * RATE)
	var tail := int(0.25 * RATE)
	var n := per * freqs.size() + tail
	var out := PackedFloat32Array()
	out.resize(n)
	for idx in freqs.size():
		var f: float = freqs[idx]
		var start := idx * per
		for i in range(start, n):
			var t := float(i - start) / RATE
			out[i] += sin(TAU * f * t) * exp(-t * 9.0) * vol * 0.6
	return _wav_from_floats(out, false)
