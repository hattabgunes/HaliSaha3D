extends Node

const SAMPLE_RATE: int = 22050

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(10):
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -4.0
		add_child(ap)
		_players.append(ap)

	_streams["kick_soft"] = _gen_kick(0.11, 165.0, 58.0, 0.72)
	_streams["kick_hard"] = _gen_kick(0.17, 230.0, 44.0, 0.98)
	_streams["post_hit"] = _gen_post_hit(0.45)
	_streams["whistle_short"] = _gen_whistle(0.38)
	_streams["whistle_long"] = _gen_whistle(0.85)
	_streams["skill_whoosh"] = _gen_whoosh(0.24)
	_streams["tackle_slide"] = _gen_slide(0.26)
	_streams["goal_cheer"] = _gen_goal_cheer(1.9)
	_streams["save_block"] = _gen_kick(0.14, 310.0, 95.0, 0.85)

func play(sound_name: String, volume_offset_db: float = 0.0, pitch_jitter: float = 0.06) -> void:
	if muted or not _streams.has(sound_name):
		return
	var stream := _streams[sound_name] as AudioStreamWAV
	if stream == null:
		return
	var ap: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	ap.stream = stream
	ap.volume_db = -5.0 + volume_offset_db
	ap.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	ap.play()

func toggle_mute() -> bool:
	muted = not muted
	if muted:
		for ap in _players:
			ap.stop()
	return muted

func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _gen_kick(duration: float, start_freq: float, end_freq: float, gain: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var env: float = pow(1.0 - t, 2.4)
		var freq: float = lerpf(start_freq, end_freq, pow(t, 0.45))
		phase += TAU * freq / float(SAMPLE_RATE)
		var thump: float = sin(phase)
		var click: float = randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.45
		samples[i] = clampf((thump + click) * env * gain, -1.0, 1.0)
	return _make_wav(samples)

func _gen_post_hit(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 7.5)
		var s: float = (
			sin(TAU * 420.0 * t) * 0.55 +
			sin(TAU * 685.0 * t) * 0.30 +
			sin(TAU * 1190.0 * t) * 0.15
		)
		samples[i] = clampf(s * env * 0.9, -1.0, 1.0)
	return _make_wav(samples)

func _gen_whistle(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(count)
		var env: float = smoothstep(0.0, 0.08, u) * smoothstep(1.0, 0.85, u)
		var trill: float = 0.75 + 0.25 * sin(TAU * 36.0 * t)
		var tone: float = sin(TAU * 2760.0 * t) * 0.65 + sin(TAU * 2960.0 * t) * 0.35
		var air: float = randf_range(-1.0, 1.0) * 0.08
		samples[i] = clampf((tone * trill + air) * env * 0.55, -1.0, 1.0)
	return _make_wav(samples)

func _gen_whoosh(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var u: float = float(i) / float(count)
		var env: float = sin(PI * u)
		var noise: float = randf_range(-1.0, 1.0)
		var alpha: float = lerpf(0.06, 0.38, sin(PI * u))
		lp = lp + alpha * (noise - lp)
		samples[i] = clampf(lp * env * 0.95, -1.0, 1.0)
	return _make_wav(samples)

func _gen_slide(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var u: float = float(i) / float(count)
		var env: float = smoothstep(0.0, 0.12, u) * pow(1.0 - u, 1.5)
		var noise: float = randf_range(-1.0, 1.0)
		lp = lp + 0.22 * (noise - lp)
		samples[i] = clampf(lp * env * 0.78, -1.0, 1.0)
	return _make_wav(samples)

func _gen_goal_cheer(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(count)
		var env: float = smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.45, u)
		# Kalabalik ugultusu (iki katmanli yumusak gurultu)
		var n: float = randf_range(-1.0, 1.0)
		lp1 = lp1 + 0.14 * (n - lp1)
		lp2 = lp2 + 0.04 * (lp1 - lp2)
		var crowd: float = (lp1 * 0.6 + lp2 * 1.4) * (0.85 + 0.15 * sin(TAU * 6.5 * t))
		# Stadyum kutlama kornasi akoru (C5 + E5 + G5)
		var horn_env: float = smoothstep(0.02, 0.10, u) * smoothstep(0.68, 0.30, u)
		var horn: float = (
			sin(TAU * 523.25 * t) * 0.16 +
			sin(TAU * 659.25 * t) * 0.12 +
			sin(TAU * 783.99 * t) * 0.10
		) * horn_env
		samples[i] = clampf((crowd * 0.85 + horn) * env, -1.0, 1.0)
	return _make_wav(samples)
