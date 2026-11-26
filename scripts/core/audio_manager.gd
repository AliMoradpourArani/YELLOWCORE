extends Node
## Lightweight synthesized SFX (no external audio assets required).

var volume := 0.8
var muted := false

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _streams: Dictionary = {}


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams["shoot"] = _tone(720.0, 0.055, 0.22, 260.0, 0.15)
	_streams["hit"] = _tone(220.0, 0.05, 0.16, -90.0, 0.35)
	_streams["death"] = _tone(150.0, 0.16, 0.30, -80.0, 0.45)
	_streams["boss"] = _tone(70.0, 0.55, 0.38, 40.0, 0.30)
	_streams["boss_die"] = _tone(120.0, 0.7, 0.42, -70.0, 0.25)
	_streams["click"] = _tone(1050.0, 0.035, 0.14, 120.0, 0.0)
	_streams["checkpoint"] = _tone(520.0, 0.30, 0.26, 420.0, 0.0)
	_streams["wave"] = _tone(360.0, 0.18, 0.20, 180.0, 0.0)
	_streams["enemy_shoot"] = _tone(420.0, 0.07, 0.13, -160.0, 0.2)
	_streams["buy"] = _tone(620.0, 0.12, 0.22, 240.0, 0.0)
	_streams["deny"] = _tone(180.0, 0.10, 0.18, -40.0, 0.0)
	_streams["emp"] = _tone(90.0, 0.5, 0.40, -50.0, 0.5)
	_streams["shield"] = _tone(310.0, 0.22, 0.26, 260.0, 0.15)
	_streams["reactor_die"] = _tone(64.0, 1.45, 0.5, -34.0, 0.65)
	_streams["type"] = _tone(1280.0, 0.022, 0.12, 180.0, 0.08)
	_apply_bus()


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_apply_bus()


func set_muted(m: bool) -> void:
	muted = m
	_apply_bus()


func toggle_mute() -> void:
	set_muted(not muted)


func _apply_bus() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, muted or volume <= 0.001)


func play(sound: String, pitch_jitter := 0.05) -> void:
	if muted or volume <= 0.001:
		return
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = clampf(1.0 + randf_range(-pitch_jitter, pitch_jitter), 0.85, 1.15)
	p.play()


func _tone(freq: float, dur: float, vol: float, sweep := 0.0, noise := 0.0) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * dur)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var f := freq + sweep * t
		var env := 1.0 - float(i) / float(count)
		var s := sin(TAU * f * t) * env * env
		if noise > 0.0:
			s = s * (1.0 - noise) + randf_range(-1.0, 1.0) * noise * env
		var v := int(clampf(s * vol, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = bytes
	return st
