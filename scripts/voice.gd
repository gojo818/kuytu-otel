class_name Voice extends Node
## Telefon sesi: mikrofon -> 8 kHz -> IMA ADPCM -> ağ -> hoparlör
const RATE := 8000
const STEPS: Array[int] = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const IDX: Array[int] = [-1, -1, -1, -1, 2, 4, 6, 8]
signal chunk(data: Array)
var mic: AudioStreamPlayer
var cap: AudioEffectCapture
var live := false
var muted := false
var level := 0.0
var players := {}
var _acc := PackedFloat32Array()
var _frac := 0.0
var _pred := 0
var _index := 0

func _ready() -> void:
	if AudioServer.get_bus_index("Mic") < 0:
		AudioServer.add_bus()
		var b := AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, "Mic")
		AudioServer.add_bus_effect(b, AudioEffectCapture.new())
		AudioServer.set_bus_mute(b, true)
	cap = AudioServer.get_bus_effect(AudioServer.get_bus_index("Mic"), 0)

func start() -> void:
	if live: return
	if OS.get_name() == "Android": OS.request_permission("android.permission.RECORD_AUDIO")
	live = true
	_acc.clear()
	cap.clear_buffer()
	mic = AudioStreamPlayer.new()
	mic.stream = AudioStreamMicrophone.new()
	mic.bus = "Mic"
	add_child(mic)
	mic.play()

func stop() -> void:
	live = false
	level = 0
	if mic: mic.queue_free()
	mic = null
	for p in players.values(): p.queue_free()
	players.clear()

func _process(_d: float) -> void:
	if not live: return
	var n := cap.get_frames_available()
	if n > 0:
		var fr := cap.get_buffer(n)
		if not muted: feed(fr, AudioServer.get_mix_rate())

## Kaynak kareleri 8 kHz'e ortalayarak indirger, 100 ms'lik paketler üretir
func feed(fr: PackedVector2Array, rate: float) -> void:
	var step := rate / RATE
	var i := _frac
	while i + step <= fr.size():
		var a := int(i)
		var b := maxi(a + 1, int(i + step))
		var s := 0.0
		for k in range(a, b): s += fr[k].x + fr[k].y
		_acc.append(s * 0.5 / (b - a))
		i += step
	_frac = maxf(0.0, i - fr.size())
	while _acc.size() >= 800:
		var pcm := _acc.slice(0, 800)
		_acc = _acc.slice(800)
		var pk := 0.0
		for v in pcm: pk = maxf(pk, absf(v))
		level = pk
		if pk > 0.012: chunk.emit(encode(pcm))  # sessizlikte veri yollanmaz

func encode(pcm: PackedFloat32Array) -> Array:
	var out := PackedByteArray()
	out.resize(pcm.size() / 2)
	var p0 := _pred
	var i0 := _index
	for i in pcm.size():
		var st := STEPS[_index]
		var df := int(clampf(pcm[i] * 1.6, -1, 1) * 32000) - _pred
		var c := 0
		if df < 0:
			c = 8
			df = -df
		c |= mini(7, df * 4 / st)
		_advance(c)
		if i % 2 == 0: out[i / 2] = c
		else: out[i / 2] |= c << 4
	return [p0, i0, out]

func _advance(c: int) -> void:
	var st := STEPS[_index]
	var dl := (((c & 7) * 2 + 1) * st) >> 3
	_pred = clampi(_pred - dl if c & 8 else _pred + dl, -32768, 32767)
	_index = clampi(_index + IDX[c & 7], 0, 88)

func decode(d: Array) -> PackedFloat32Array:
	var sp := _pred
	var si := _index
	_pred = clampi(d[0], -32768, 32767)
	_index = clampi(d[1], 0, 88)
	var b: PackedByteArray = d[2]
	var out := PackedFloat32Array()
	for x in b:
		_advance(x & 15)
		out.append(_pred / 32768.0)
		_advance(x >> 4)
		out.append(_pred / 32768.0)
	_pred = sp
	_index = si
	return out

func receive(from: int, d: Array) -> void:
	var pcm := decode(d)
	if not players.has(from):
		var p := AudioStreamPlayer.new()
		var g := AudioStreamGenerator.new()
		g.mix_rate = RATE
		g.buffer_length = 0.8
		p.stream = g
		p.volume_db = 5
		add_child(p)
		p.play()
		players[from] = p
		var pad := PackedVector2Array()  # titreme payı
		pad.resize(1000)
		p.get_stream_playback().push_buffer(pad)
	var pb: AudioStreamGeneratorPlayback = players[from].get_stream_playback()
	if pb == null: return
	var o := PackedVector2Array()
	for v in pcm: o.append(Vector2(v, v))
	if pb.can_push_buffer(o.size()): pb.push_buffer(o)
