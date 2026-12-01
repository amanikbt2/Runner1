extends Node

const VOICE_COUNT := 8
const SAMPLE_RATE := 22050
var voices: Array[AudioStreamPlayer] = []
var streams: Dictionary = {}
var muted := false
var sfx_volume := 0.8
var next_voice := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	streams["ui"] = _make_tone(720.0, 910.0, 0.055, 0.12)
	streams["coin"] = _make_tone(1040.0, 1560.0, 0.13, 0.18)
	streams["jump"] = _make_tone(260.0, 520.0, 0.16, 0.16)
	streams["slide"] = _make_tone(360.0, 190.0, 0.12, 0.12)
	streams["crash"] = _make_tone(180.0, 55.0, 0.28, 0.2)
	for index in range(VOICE_COUNT):
		var player := AudioStreamPlayer.new()
		player.name = "SFXVoice%d" % index
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.volume_db = -4.0
		add_child(player)
		voices.append(player)

func apply_settings(is_muted: bool, volume: float) -> void:
	muted = is_muted
	sfx_volume = clampf(volume, 0.0, 1.0)
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		AudioServer.set_bus_volume_db(master, -80.0 if muted or sfx_volume <= 0.001 else linear_to_db(sfx_volume))

func play_ui() -> void:
	_play("ui")

func play_coin() -> void:
	_play("coin")

func play_jump() -> void:
	_play("jump")

func play_slide() -> void:
	_play("slide")

func play_crash() -> void:
	_play("crash")

func stop_all() -> void:
	for voice: AudioStreamPlayer in voices:
		voice.stop()
		voice.stream = null
	streams.clear()

func _play(key: String) -> void:
	if muted or sfx_volume <= 0.001 or voices.is_empty():
		return
	for offset in range(voices.size()):
		var index := (next_voice + offset) % voices.size()
		if not voices[index].playing:
			voices[index].stream = streams[key]
			voices[index].play()
			next_voice = (index + 1) % voices.size()
			return
	voices[next_voice].stream = streams[key]
	voices[next_voice].play()
	next_voice = (next_voice + 1) % voices.size()

func _make_tone(start_frequency: float, end_frequency: float, duration: float, amplitude: float) -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var phase := 0.0
	for index in range(sample_count):
		var t := float(index) / float(sample_count)
		var envelope := (1.0 - t) * minf(1.0, t * 30.0)
		var frequency := lerpf(start_frequency, end_frequency, t)
		phase += TAU * frequency / float(SAMPLE_RATE)
		var value := int(clampf(sin(phase) * amplitude * envelope, -1.0, 1.0) * 32767.0)
		var unsigned_value := value if value >= 0 else value + 65536
		pcm.encode_u8(index * 2, unsigned_value & 255)
		pcm.encode_u8(index * 2 + 1, (unsigned_value >> 8) & 255)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	return stream
