extends Node
## Ses yöneticisi. Tüm sesler tools/gen_audio.py ile üretildi.
const LOOPS := ["ambience", "chase", "menu", "generator", "buzz", "breath"]
const NAMES := ["step1", "step2", "step3", "step4", "mstep1", "mstep2", "heart", "growl", "scream", "jumpscare", "ui", "click", "hit", "drip", "creak", "whisper", "win", "lose", "ring", "dialtick", "handset", "beep", "ding", "stamp", "flash", "doorslam", "knock", "bang", "static", "powerdown"]
var lib := {}
var pool: Array[AudioStreamPlayer] = []
var tracks := {}  # ad -> [player, hedef ses]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES + LOOPS:
		var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % n)
		s.loop = n in LOOPS
		lib[n] = s
	add_child(vox)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)

func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	for p in pool:
		if not p.playing:
			p.stream = lib[n]
			p.volume_db = linear_to_db(maxf(vol, 0.001))
			p.pitch_scale = pitch
			p.play()
			return

func at(parent: Node, n: String, pos: Vector3, vol := 1.0, dist := 22.0, pitch := 1.0) -> void:
	var p := make3d(n, vol, dist)
	p.pitch_scale = pitch
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func make3d(n: String, vol := 1.0, dist := 18.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = lib[n]
	p.volume_db = linear_to_db(maxf(vol, 0.001))
	p.max_distance = dist
	p.unit_size = 5.0
	p.attenuation_filter_cutoff_hz = 6000
	return p

## Müzik/ambiyans kanalları: yumuşak geçişli
func track(n: String, vol: float) -> void:
	if not tracks.has(n):
		if vol <= 0.0: return
		var p := AudioStreamPlayer.new()
		p.stream = lib[n]
		p.volume_db = -60
		add_child(p)
		tracks[n] = [p, vol]
	tracks[n][1] = vol

## Konuşma: aynı anda tek ses; süreyi döndürür
var vox := AudioStreamPlayer.new()
func say(key: String, pitch := 1.0, vol := 1.0) -> float:
	var s: AudioStream = load("res://audio/vo/%s/%s.ogg" % ["tr" if Cfg.lang == "tr" else "en", key])
	vox.stream = s
	vox.pitch_scale = pitch
	vox.volume_db = linear_to_db(vol) + 3
	vox.play()
	return s.get_length() / pitch
func hush() -> void: vox.stop()

func stop_tracks() -> void:
	for k in tracks: tracks[k][1] = 0.0

func _process(d: float) -> void:
	for k in tracks:
		var p: AudioStreamPlayer = tracks[k][0]
		var v := move_toward(db_to_linear(p.volume_db), tracks[k][1], d * 0.8)
		p.volume_db = linear_to_db(maxf(v, 0.0005))
		if v > 0.002 and not p.playing: p.play()
		elif v <= 0.002 and p.playing: p.stop()
