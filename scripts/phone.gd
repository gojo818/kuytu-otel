class_name Phone extends Node
## Çevirmeli telefon: oda numarasını çevir, konuş. 0 = santral (herkes).
enum {IDLE, CALLING, RINGING, TALK}
const PHRASES := ["Alo?", "BU ANOMALİ!", "Bu temiz.", "KAPINI KAPAT!", "Bana geliyor!", "Asansöre al.", "Kov onu!", "Tamam."]
const CREEPY := ["...", "Bu otelde senden başka kimse yok.", "Arkana bakma.", "Altıncı misafir hâlâ içeride.", "Kapıyı neden kapattın?", "Ben de o odada kalmıştım."]
var g: Game
var state := IDLE
var call_id := 0
var peers: Array = []
var from := 0
var timer := 0.0
var ring_t := 0.0
var note := ""
var said := ""
var said_t := 0.0
var voice := Voice.new()

func _ready() -> void:
	add_child(voice)
	voice.chunk.connect(func(d: Array) -> void: Net.send("vo", [call_id if state == TALK else 0] + d, false))

func _sig(k: String, to := 0) -> void: Net.send("ph", [k, call_id, to])

func dial(n: int) -> void:
	if state != IDLE or not g.me_alive(): return
	note = ""
	if g.order.size() == 1:
		Sfx.play("whisper", 1)
		said = tr(CREEPY.pick_random())
		said_t = 5
		return
	var to := 0
	if n != 0:
		if n > g.order.size() or not g.alive(g.order[n - 1]):
			note = "Aradığınız oda cevap vermiyor..."
			Sfx.play("static", 0.6)
			return
		to = g.order[n - 1]
		if to == Net.my_id:
			note = "Kendi odanı arıyorsun. ...Biri açtı."
			Sfx.play("whisper", 1)
			return
	state = CALLING
	call_id = Net.my_id
	peers.clear()
	timer = 18
	ring_t = 0
	note = tr("Çalıyor: ") + (tr("HERKES") if n == 0 else g.pname(to))
	_sig("ring", to)

func answer() -> void:
	if state != RINGING: return
	Sfx.play("handset")
	_sig("ans")
	peers = [from]
	_talk()

func _talk() -> void:
	state = TALK
	note = ""

func hang() -> void:
	if state == IDLE: return
	_sig("hang")
	_end("")

func _end(why: String) -> void:
	if state == TALK: Sfx.play("handset", 0.8, 0.8)
	state = IDLE
	peers.clear()
	note = why

func say(i: int) -> void:
	if state != TALK: return
	Net.send("ph", ["say", call_id, i])
	_heard(tr("Sen"), i)

func _heard(who: String, i: int) -> void:
	said = "%s: %s" % [who, tr(PHRASES[clampi(i, 0, PHRASES.size() - 1)])]
	said_t = 5
	Sfx.play("beep", 0.5, 0.7)

func signal_in(id: int, k: String, c: int, to: int) -> void:
	match k:
		"ring":
			if to != 0 and to != Net.my_id: return
			if not g.me_alive(): return
			if state != IDLE:
				if to != 0: Net.send("ph", ["busy", c, id])
				return
			state = RINGING
			call_id = c
			from = id
			timer = 18
			ring_t = 0
		"busy": if to == Net.my_id and state == CALLING: _end("Meşgul...")
		"ans":
			if c != call_id or not state in [CALLING, TALK]: return
			if not id in peers: peers.append(id)
			if state == CALLING:
				Sfx.play("handset")
				_talk()
			else: _sig("here", id)
		"here": if c == call_id and state == TALK and to == Net.my_id and not id in peers: peers.append(id)
		"hang":
			if c != call_id: return
			if state == RINGING and id == from: _end(tr("Cevapsız arama: ") + g.pname(id))
			elif state == TALK:
				peers.erase(id)
				if peers.is_empty(): _end("Karşı taraf kapattı.")
		"say": if c == call_id and state == TALK: _heard(g.pname(id), to)

func voice_in(id: int, d: Array) -> void:
	if (state == TALK and d[0] == call_id) or id in g.near_ids(): voice.receive(id, [d[1], d[2], d[3]])

func _process(d: float) -> void:
	said_t -= d
	# telefonda ya da aynı odadayken mikrofon açık
	var on := state == TALK or not g.near_ids().is_empty()
	if on and not voice.live: voice.start()
	elif not on and voice.live: voice.stop()
	if state == CALLING or state == RINGING:
		timer -= d
		ring_t -= d
		if ring_t <= 0:
			ring_t = 2.6
			Sfx.play("ring", 0.8 if state == RINGING else 0.15, 1.0 if state == RINGING else 0.6)
		if timer <= 0:
			if state == CALLING: _sig("hang")
			_end("Cevap yok.")
	elif state == TALK:
		for id in peers.duplicate(): if not g.alive(id): peers.erase(id)
		if peers.is_empty(): _end("Hat kesildi.")
