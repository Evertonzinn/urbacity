extends Node
## Audio procedural leve em memoria (AudioStreamWAV 16-bit mono, 22050 Hz).
## Zero arquivos externos, funciona igual em Linux e Windows.

const MIX_RATE := 22050
const POOL_SIZE := 6
const BASE_DB := -6.0

var _muted := false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 42071
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%d" % i
		p.volume_db = BASE_DB
		add_child(p)
		_players.append(p)
	_build_all_streams()


func is_muted() -> bool:
	return _muted


func toggle_mute() -> bool:
	_muted = not _muted
	return _muted


func play(sound_name: String, pitch_jitter: float = 0.04, db_offset: float = 0.0) -> void:
	if _muted or not is_inside_tree() or not _streams.has(sound_name) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[sound_name]
	p.pitch_scale = 1.0 + (_rng.randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	p.volume_db = BASE_DB + db_offset
	p.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var s: float = clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(roundf(s * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _add_tone(buf: PackedFloat32Array, start_s: float, dur_s: float, f0: float, f1: float, amp: float, wave: int = 0) -> void:
	var n: int = buf.size()
	var i0: int = clampi(int(roundf(start_s * MIX_RATE)), 0, n)
	var len_i: int = int(roundf(dur_s * MIX_RATE))
	var i1: int = mini(i0 + len_i, n)
	var phase := 0.0
	for i in range(i0, i1):
		var t: float = float(i - i0) / maxf(float(len_i - 1), 1.0)
		var env: float = minf(t / 0.08, 1.0) * pow(1.0 - t, 1.65)
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(MIX_RATE)
		var sample := 0.0
		if wave == 0:
			sample = sin(phase)
		else:
			sample = 2.0 * absf(2.0 * fmod(phase / TAU, 1.0) - 1.0) - 1.0
		buf[i] += sample * env * amp


func _add_noise(buf: PackedFloat32Array, start_s: float, dur_s: float, amp: float, smooth: float = 0.28) -> void:
	var n: int = buf.size()
	var i0: int = clampi(int(roundf(start_s * MIX_RATE)), 0, n)
	var len_i: int = int(roundf(dur_s * MIX_RATE))
	var i1: int = mini(i0 + len_i, n)
	var lp := 0.0
	for i in range(i0, i1):
		var t: float = float(i - i0) / maxf(float(len_i - 1), 1.0)
		var env: float = minf(t / 0.06, 1.0) * pow(1.0 - t, 1.9)
		var raw: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, smooth)
		buf[i] += lp * env * amp


func _buf(dur_s: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(maxi(1, int(roundf(dur_s * MIX_RATE))))
	return b


func _build_all_streams() -> void:
	# Clique curto de UI
	var b := _buf(0.06)
	_add_tone(b, 0.0, 0.055, 720.0, 520.0, 0.28)
	_streams["click"] = _make_wav(b)

	# Alternancia (Raio-X, horario, qualidade)
	b = _buf(0.07)
	_add_tone(b, 0.0, 0.065, 520.0, 740.0, 0.24, 1)
	_streams["toggle"] = _make_wav(b)

	# Asfalto / nova via
	b = _buf(0.18)
	_add_tone(b, 0.0, 0.14, 130.0, 54.0, 0.44)
	_add_noise(b, 0.0, 0.17, 0.36, 0.20)
	_streams["road"] = _make_wav(b)

	# Inicio de obra (dupla batida de martelo)
	b = _buf(0.22)
	_add_tone(b, 0.0, 0.075, 195.0, 92.0, 0.42)
	_add_noise(b, 0.0, 0.055, 0.28, 0.48)
	_add_tone(b, 0.095, 0.085, 225.0, 108.0, 0.38)
	_add_noise(b, 0.095, 0.06, 0.24, 0.48)
	_streams["build"] = _make_wav(b)

	# Mudanca de estagio da obra
	b = _buf(0.12)
	_add_tone(b, 0.0, 0.11, 880.0, 860.0, 0.16)
	_add_tone(b, 0.0, 0.07, 1320.0, 1300.0, 0.10)
	_streams["stage"] = _make_wav(b)

	# Obra concluida
	b = _buf(0.36)
	_add_tone(b, 0.0, 0.20, 523.25, 523.25, 0.28)
	_add_tone(b, 0.095, 0.25, 783.99, 783.99, 0.30)
	_streams["complete"] = _make_wav(b)

	# Evolucao de nivel
	b = _buf(0.46)
	_add_tone(b, 0.0, 0.18, 523.25, 523.25, 0.26)
	_add_tone(b, 0.085, 0.20, 659.25, 659.25, 0.28)
	_add_tone(b, 0.17, 0.28, 1046.50, 1046.50, 0.30)
	_streams["upgrade"] = _make_wav(b)

	# Demolicao
	b = _buf(0.36)
	_add_tone(b, 0.0, 0.24, 108.0, 38.0, 0.42)
	_add_noise(b, 0.0, 0.34, 0.50, 0.14)
	_streams["demolish"] = _make_wav(b)

	# Compra de area
	b = _buf(0.55)
	_add_tone(b, 0.0, 0.42, 293.66, 293.66, 0.22)
	_add_tone(b, 0.06, 0.42, 369.99, 369.99, 0.20)
	_add_tone(b, 0.12, 0.42, 440.00, 440.00, 0.20)
	_add_tone(b, 0.18, 0.36, 587.33, 587.33, 0.24)
	_streams["buy_tile"] = _make_wav(b)

	# Fanfarra de marco atingido
	b = _buf(0.68)
	_add_tone(b, 0.0, 0.22, 523.25, 523.25, 0.26)
	_add_tone(b, 0.10, 0.22, 659.25, 659.25, 0.26)
	_add_tone(b, 0.20, 0.24, 783.99, 783.99, 0.28)
	_add_tone(b, 0.30, 0.36, 1046.50, 1046.50, 0.32)
	_streams["milestone"] = _make_wav(b)

	# Aviso de erro / acao bloqueada
	b = _buf(0.19)
	_add_tone(b, 0.0, 0.075, 200.0, 175.0, 0.28, 1)
	_add_tone(b, 0.095, 0.085, 160.0, 128.0, 0.28, 1)
	_streams["error"] = _make_wav(b)