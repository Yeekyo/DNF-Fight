extends Node
## Audio: synthesized placeholder sound effects + music.
## 音乐优先 res://assets/audio/music/<name>.ogg，其次原版音乐（Res.music：文件名或音效 ID）。
## 原版技能音效按 ani 帧 sound 字段走 play_dnf()（M4 接入）。

const RATE := 22050
## 通用音效名 → 原版音效 ID（找不到原版文件时用合成音）
const ORIGINAL := {
	"ui_move": "CLICK_MOVE", "ui_ok": "CLICK_BUTTON1", "ui_back": "CLICK_BUTTON2",
	"ko": "PVP_KO", "fight": "PVP_ENTRY",
}
const AMBIENT_DB := -8.0
var _cache: Dictionary = {}
var _players: Array = []
var _music: AudioStreamPlayer
var _music_name := ""
var _ambient: Array = []        # 循环环境音播放器
var _ambient_ids: Array = []


func _ready() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	apply_volumes()


func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(max(Settings.master_vol, 0.0001)))
	var m := AudioServer.get_bus_index("Music")
	var s := AudioServer.get_bus_index("SFX")
	if m >= 0:
		AudioServer.set_bus_volume_db(m, linear_to_db(max(Settings.music_vol, 0.0001)))
	if s >= 0:
		AudioServer.set_bus_volume_db(s, linear_to_db(max(Settings.sfx_vol, 0.0001)))


func play(name: String, pitch := 1.0) -> void:
	if name == "":
		return
	var st := _stream(name)
	if st == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = st
			p.pitch_scale = pitch
			p.play()
			return


## 原版音效（ani 帧 sound 字段 / 技能脚本里的音效 ID）。
func play_dnf(id: String) -> void:
	if id == "":
		return
	var st := Res.sound(id)
	if st == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = st
			p.pitch_scale = 1.0
			p.play()
			return


## loop：原版 audio.xml 里带 LOOP_DELAY 的 <MUSIC> 循环；结算的 M_RESULT 是不带 LOOP_DELAY 的 <EFFECT>，只播一遍。
func music(name: String, loop := true) -> void:
	if name == _music_name:
		return
	_music_name = name
	_music.stop()
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://assets/audio/music/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			_music.stream = load(path)
			if _music.stream is AudioStreamOggVorbis:
				_music.stream.loop = loop
			_music.play()
			return
	var st := Res.music(name)
	if st is AudioStreamOggVorbis:
		st.loop = loop
		_music.stream = st
		_music.play()


## 地图环境音（地图 [sound] 里除背景音乐外的 ID），循环播放；传空数组停止。
func ambient(ids: Array) -> void:
	if ids == _ambient_ids:
		return
	_ambient_ids = ids.duplicate()
	for p in _ambient:
		p.queue_free()
	_ambient.clear()
	for id in ids:
		var st := Res.sound(String(id))
		if st == null:
			continue
		if st is AudioStreamOggVorbis:
			st.loop = true
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.stream = st
		p.volume_db = AMBIENT_DB
		add_child(p)
		p.play()
		_ambient.append(p)


func _stream(name: String) -> AudioStream:
	if _cache.has(name):
		return _cache[name]
	var st: AudioStream = null
	if ORIGINAL.has(name):
		st = Res.sound(ORIGINAL[name])
		if st != null:
			_cache[name] = st
			return st
	for ext in ["ogg", "wav"]:
		var path := "res://assets/audio/sfx/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			st = load(path)
			break
	if st == null:
		st = _synth(name)
	_cache[name] = st
	return st


## Simple procedural sounds so the game is playable without audio assets.
func _synth(name: String) -> AudioStreamWAV:
	var dur := 0.12
	var kind := "noise"
	var f0 := 600.0
	var f1 := 200.0
	match name:
		"hit": dur = 0.10; kind = "noise_hit"; f0 = 900
		"hit_heavy": dur = 0.22; kind = "noise_hit"; f0 = 500
		"slash": dur = 0.14; kind = "sweep_noise"; f0 = 3000; f1 = 600
		"swing": dur = 0.10; kind = "sweep_noise"; f0 = 1800; f1 = 500
		"shot": dur = 0.12; kind = "noise_hit"; f0 = 1600
		"magic": dur = 0.35; kind = "tone_sweep"; f0 = 300; f1 = 1200
		"ice": dur = 0.30; kind = "tone_sweep"; f0 = 1800; f1 = 900
		"thunder": dur = 0.40; kind = "noise_hit"; f0 = 300
		"explode": dur = 0.45; kind = "noise_hit"; f0 = 180
		"grab": dur = 0.12; kind = "tone_sweep"; f0 = 200; f1 = 120
		"jump": dur = 0.08; kind = "tone_sweep"; f0 = 300; f1 = 600
		"land": dur = 0.06; kind = "noise_hit"; f0 = 200
		"down": dur = 0.18; kind = "noise_hit"; f0 = 150
		"ui_move": dur = 0.04; kind = "tone"; f0 = 880
		"ui_ok": dur = 0.10; kind = "tone_sweep"; f0 = 660; f1 = 990
		"ui_back": dur = 0.10; kind = "tone_sweep"; f0 = 660; f1 = 440
		"count": dur = 0.15; kind = "tone"; f0 = 520
		"fight": dur = 0.40; kind = "tone_sweep"; f0 = 400; f1 = 900
		"ko": dur = 0.70; kind = "tone_sweep"; f0 = 500; f1 = 80
		"awaken": dur = 0.80; kind = "tone_sweep"; f0 = 150; f1 = 1500
		"counter": dur = 0.20; kind = "tone_sweep"; f0 = 1200; f1 = 2400
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var env := pow(1.0 - t, 2.0) * minf(1.0, i / 40.0)
		var f := lerpf(f0, f1, t)
		phase += TAU * f / RATE
		var v := 0.0
		match kind:
			"tone": v = sin(phase)
			"tone_sweep": v = sin(phase) * 0.8 + sin(phase * 2.0) * 0.2
			"noise_hit":
				var nz := rng.randf_range(-1, 1)
				lp = lerpf(lp, nz, clamp(f / RATE * 4.0, 0.02, 1.0))
				v = lp * 1.6 + sin(phase * 0.5) * 0.4 * (1.0 - t)
			"sweep_noise":
				var nz2 := rng.randf_range(-1, 1)
				lp = lerpf(lp, nz2, clamp(f / RATE * 2.0, 0.02, 1.0))
				v = lp * 1.4
			_: v = rng.randf_range(-1, 1)
		var s := int(clampf(v * env * 0.5, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
