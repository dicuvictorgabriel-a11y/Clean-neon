extends Node
## Procedural 16-bit PCM WAV Audio Synthesizer & Spatial 3D Voice Pool.
## Generates impactful explosion, fracture, glass shatter, steel clang, weapon,
## and tool audio at startup with zero external audio files required.

const SAMPLE_RATE := 22050
const MAX_3D_VOICES := 24
const MAX_2D_VOICES := 8

var streams: Dictionary = {}
var pool_3d: Array[AudioStreamPlayer3D] = []
var pool_2d: Array[AudioStreamPlayer] = []
var voice_idx_3d: int = 0
var voice_idx_2d: int = 0
var last_play_time_ms: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 424242
	_synthesize_all_sounds()
	_init_pools()


func _init_pools() -> void:
	for i in MAX_3D_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 110.0
		p.unit_size = 6.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		pool_3d.append(p)
	for i in MAX_2D_VOICES:
		var p2 := AudioStreamPlayer.new()
		add_child(p2)
		pool_2d.append(p2)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var s := clampf(samples[i], -1.0, 1.0)
		var v := int(round(s * 32767.0))
		if v < 0:
			v += 65536
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	return wav


func _synthesize_all_sounds() -> void:
	streams["explosion"] = _synth_explosion()
	streams["concrete_break"] = _synth_concrete_break()
	streams["concrete_hit"] = _synth_impact(110.0, 0.16, 0.65)
	streams["brick_break"] = _synth_brick_break()
	streams["wood_break"] = _synth_wood_break()
	streams["wood_hit"] = _synth_impact(210.0, 0.13, 0.45)
	streams["glass_break"] = _synth_glass_break()
	streams["metal_hit"] = _synth_metal_clang()
	streams["shotgun"] = _synth_shotgun()
	streams["sledge_swing"] = _synth_whoosh(0.22, 180.0, 90.0)
	streams["rpg_fire"] = _synth_rpg_fire()
	streams["c4_plant"] = _synth_beep(1350.0, 0.11, true)
	streams["c4_beep"] = _synth_beep(1980.0, 0.06, false)
	streams["physgun_grab"] = _synth_sweep(220.0, 560.0, 0.18, 0.45)
	streams["physgun_punt"] = _synth_punt()
	streams["propane_hiss"] = _synth_hiss(0.75)
	streams["vortex_hum"] = _synth_vortex(1.4)
	streams["tether_snap"] = _synth_sweep(580.0, 940.0, 0.12, 0.35)
	streams["collapse_creak"] = _synth_collapse_creak()
	streams["ui_click"] = _synth_beep(880.0, 0.035, false)


func _synth_explosion() -> AudioStreamWAV:
	var dur := 1.45
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var env_boom := exp(-t * 3.8)
		var env_crack := exp(-t * 14.0)
		var env_rumble := exp(-t * 2.1)
		var freq := 34.0 + 95.0 * exp(-t * 11.0)
		phase += TAU * freq / SAMPLE_RATE
		var sub := sin(phase) * env_boom * 0.95
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.18)
		lp2 = lerpf(lp2, white, 0.045)
		var crack := white * env_crack * 0.85
		var mid_blast := lp * exp(-t * 5.2) * 0.78
		var rumble := lp2 * env_rumble * 0.85
		var raw := sub + crack + mid_blast + rumble
		data[i] = tanh(raw * 1.45) * 0.92
	return _make_wav(data)


func _synth_concrete_break() -> AudioStreamWAV:
	var dur := 0.42
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var thump_freq := 60.0 + 110.0 * exp(-t * 24.0)
		phase += TAU * thump_freq / SAMPLE_RATE
		var thump := sin(phase) * exp(-t * 15.0) * 0.75
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.25)
		var grit := (w * 0.4 + lp * 0.6) * exp(-t * 8.5) * (0.65 + 0.35 * sin(t * 95.0))
		data[i] = tanh((thump + grit * 0.85) * 1.25) * 0.85
	return _make_wav(data)


func _synth_brick_break() -> AudioStreamWAV:
	var dur := 0.34
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.34)
		var clack := sin(TAU * (260.0 + 180.0 * exp(-t * 30.0)) * t) * exp(-t * 22.0) * 0.6
		var crunch := lp * exp(-t * 11.0) * 0.8
		data[i] = tanh((clack + crunch) * 1.2) * 0.8
	return _make_wav(data)


func _synth_wood_break() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var snap := sin(TAU * 420.0 * t) * exp(-t * 36.0) * 0.7
		var body := sin(TAU * 165.0 * t) * exp(-t * 18.0) * 0.5
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.42)
		var splinter := (w - lp * 0.4) * exp(-t * 16.0) * 0.75
		# Secondary crackle 45ms later
		var snap2 := 0.0
		if t > 0.045:
			var t2 := t - 0.045
			snap2 = sin(TAU * 510.0 * t2) * exp(-t2 * 40.0) * 0.45
		data[i] = tanh((snap + body + splinter + snap2) * 1.15) * 0.82
	return _make_wav(data)


func _synth_glass_break() -> AudioStreamWAV:
	var dur := 0.55
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var freqs := [2450.0, 3180.0, 4120.0, 5290.0, 6480.0, 7910.0]
	var prev_w := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev_w
		prev_w = w
		var burst := hp * exp(-t * 22.0) * 0.45
		var chime := 0.0
		for f_idx in freqs.size():
			var delay := float(f_idx) * 0.018
			if t >= delay:
				var dt := t - delay
				chime += sin(TAU * freqs[f_idx] * dt) * exp(-dt * (12.0 + float(f_idx) * 2.2)) * 0.16
		data[i] = tanh((burst + chime) * 1.15) * 0.75
	return _make_wav(data)


func _synth_metal_clang() -> AudioStreamWAV:
	var dur := 0.48
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var mod := sin(TAU * 837.0 * t) * 2.6 * exp(-t * 14.0)
		var c1 := sin(TAU * 318.0 * t + mod) * exp(-t * 6.5) * 0.5
		var c2 := sin(TAU * 712.0 * t) * exp(-t * 10.0) * 0.32
		var c3 := sin(TAU * 1340.0 * t) * exp(-t * 18.0) * 0.22
		var hit := rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.4
		data[i] = tanh((c1 + c2 + c3 + hit) * 1.1) * 0.8
	return _make_wav(data)


func _synth_impact(base_freq: float, dur: float, grit_amt: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.25)
		var tone := sin(TAU * (base_freq + 80.0 * exp(-t * 35.0)) * t) * exp(-t * 22.0) * 0.65
		var noise := lp * exp(-t * 20.0) * grit_amt
		data[i] = tanh((tone + noise) * 1.1) * 0.78
	return _make_wav(data)


func _synth_shotgun() -> AudioStreamWAV:
	var dur := 0.46
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var f := 55.0 + 180.0 * exp(-t * 26.0)
		phase += TAU * f / SAMPLE_RATE
		var punch := sin(phase) * exp(-t * 13.0) * 0.85
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.28)
		var blast := (w * 0.55 + lp * 0.45) * exp(-t * 9.5) * 0.95
		data[i] = tanh((punch + blast) * 1.5) * 0.88
	return _make_wav(data)


func _synth_whoosh(dur: float, f_start: float, f_end: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := sin(u * PI)
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, lerpf(0.06, 0.22, env))
		var tone := sin(TAU * lerpf(f_start, f_end, u) * float(i) / SAMPLE_RATE) * 0.22
		data[i] = (lp * 0.75 + tone) * env * 0.75
	return _make_wav(data)


func _synth_rpg_fire() -> AudioStreamWAV:
	var dur := 0.68
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var pop := sin(TAU * (90.0 + 140.0 * exp(-t * 20.0)) * t) * exp(-t * 14.0) * 0.7
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.22)
		var jet := (w * 0.35 + lp * 0.65) * sin(minf(t / 0.12, 1.0) * PI * 0.5) * exp(-t * 3.2) * 0.85
		data[i] = tanh((pop + jet) * 1.2) * 0.85
	return _make_wav(data)


func _synth_beep(freq: float, dur: float, with_click: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * (18.0 if dur > 0.05 else 35.0))
		var s := sin(TAU * freq * t) * env * 0.45
		if with_click and t < 0.025:
			s += rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.55
		data[i] = clampf(s, -0.9, 0.9)
	return _make_wav(data)


func _synth_sweep(f0: float, f1: float, dur: float, vol: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, u)
		phase += TAU * f / SAMPLE_RATE
		var env := sin(u * PI)
		data[i] = sin(phase) * env * vol
	return _make_wav(data)


func _synth_punt() -> AudioStreamWAV:
	var dur := 0.32
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var f := 45.0 + 360.0 * exp(-t * 18.0)
		phase += TAU * f / SAMPLE_RATE
		var s := sin(phase) * exp(-t * 11.0) * 0.85
		var z := rng.randf_range(-1.0, 1.0) * exp(-t * 25.0) * 0.35
		data[i] = tanh((s + z) * 1.3) * 0.85
	return _make_wav(data)


func _synth_hiss(dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev * 0.65
		prev = w
		var env := minf(t * 20.0, 1.0) * exp(-t * 1.4)
		data[i] = clampf(hp * env * 0.55, -0.9, 0.9)
	return _make_wav(data)


func _synth_vortex(dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var u := t / dur
		var freq := lerpf(75.0, 290.0, u * u) + sin(TAU * 9.0 * t) * 18.0
		phase += TAU * freq / SAMPLE_RATE
		var env := sin(minf(u * 4.0, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, (u - 0.85) / 0.15))
		data[i] = (sin(phase) * 0.65 + sin(phase * 1.5) * 0.3) * env * 0.65
	return _make_wav(data)


func _synth_collapse_creak() -> AudioStreamWAV:
	var dur := 0.58
	var n := int(SAMPLE_RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var f := lerpf(95.0, 48.0, t / dur) + sin(TAU * 16.0 * t) * 14.0
		phase += TAU * f / SAMPLE_RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.14)
		var env := sin(minf(t / 0.08, 1.0) * PI * 0.5) * exp(-t * 3.4)
		data[i] = tanh((sin(phase) * 0.7 + lp * 0.85) * env * 1.35) * 0.85
	return _make_wav(data)


func play_3d(sound_name: String, world_pos: Vector3, volume_db: float = 0.0, pitch_jitter: float = 0.12, min_interval_ms: int = 32) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not streams.has(sound_name):
		return
	var now := Time.get_ticks_msec()
	var prev: int = last_play_time_ms.get(sound_name, -9999)
	if now - prev < min_interval_ms:
		return
	last_play_time_ms[sound_name] = now

	var player: AudioStreamPlayer3D = pool_3d[voice_idx_3d]
	voice_idx_3d = (voice_idx_3d + 1) % MAX_3D_VOICES
	player.global_position = world_pos
	player.stream = streams[sound_name]
	var vol_offset := linear_to_db(maxf(GameManager.master_volume, 0.001))
	player.volume_db = volume_db + vol_offset
	var slow_factor := lerpf(1.0, 0.55, 1.0 - Engine.time_scale)
	player.pitch_scale = clampf((1.0 + rng.randf_range(-pitch_jitter, pitch_jitter)) * slow_factor, 0.35, 1.6)
	player.play()


func play_2d(sound_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not streams.has(sound_name):
		return
	var player: AudioStreamPlayer = pool_2d[voice_idx_2d]
	voice_idx_2d = (voice_idx_2d + 1) % MAX_2D_VOICES
	player.stream = streams[sound_name]
	var vol_offset := linear_to_db(maxf(GameManager.master_volume, 0.001))
	player.volume_db = volume_db + vol_offset
	var slow_factor := lerpf(1.0, 0.65, 1.0 - Engine.time_scale)
	player.pitch_scale = clampf((1.0 + rng.randf_range(-pitch_jitter, pitch_jitter)) * slow_factor, 0.4, 1.6)
	player.play()


func play_material_break(sound_type: String, pos: Vector3, intensity: float = 1.0) -> void:
	var key := "concrete_break"
	match sound_type:
		"brick":
			key = "brick_break"
		"wood":
			key = "wood_break"
		"glass":
			key = "glass_break"
		"metal":
			key = "metal_hit"
	var db := lerpf(-10.0, 2.5, clampf(intensity, 0.0, 1.0))
	play_3d(key, pos, db, 0.16, 40)


func play_material_hit(sound_type: String, pos: Vector3, intensity: float = 0.6) -> void:
	var key := "concrete_hit"
	match sound_type:
		"wood":
			key = "wood_hit"
		"glass":
			key = "glass_break"
		"metal":
			key = "metal_hit"
	var db := lerpf(-16.0, -2.0, clampf(intensity, 0.0, 1.0))
	play_3d(key, pos, db, 0.18, 55)
