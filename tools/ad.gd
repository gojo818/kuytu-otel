extends Node
## Reklam filmi: oyunun gerçek sahneleri, modelleri ve sesleriyle çekilir (tools/make_ad.sh)
const T := {
	"en": {"night": "NIGHT SHIFT", "a": "EVERY GUEST LOOKS NORMAL.", "b": "SOME OF THEM AREN'T.", "c": "6 TESTS.\nONE MISTAKE IS ENOUGH.", "d": "WATCH THE ELEVATOR.", "e": "THEY KNOW YOUR ROOM.", "f": "VISIT YOUR FRIENDS.\nSURVIVE.", "g": "1-6 PLAYERS ONLINE", "h": "PC  +  MOBILE  +  META QUEST 3", "i": "Not every guest is who they seem."},
	"tr": {"night": "GECE VARDİYASI", "a": "HER MİSAFİR NORMAL GÖRÜNÜR.", "b": "BAZILARI DEĞİLDİR.", "c": "6 TEST.\nTEK HATA YETER.", "d": "ASANSÖRÜ İZLE.", "e": "ODANI BİLİYORLAR.", "f": "ARKADAŞININ ODASINA GİT.\nHAYATTA KAL.", "g": "1-6 OYUNCU ÇEVRİMİÇİ", "h": "PC  +  MOBİL  +  META QUEST 3", "i": "Her misafir göründüğü kişi değildir."}}
var main: Node
var g: Game
var cam: Camera3D
var tall := false
var ui := Control.new()
var cap := Label.new()
var sub := Label.new()
var big := Label.new()
var black := ColorRect.new()
var white := ColorRect.new()
var band := ColorRect.new()  # yazının arkasındaki koyu şerit
var from := Transform3D.IDENTITY
var to := Transform3D.IDENTITY
var st := 0.0
var sd := 1.0
var shake := 0.0
var cap_t := 0.0
var ticks: Array[Callable] = []
var tx: Dictionary

func nap(s: float) -> void: await get_tree().create_timer(s).timeout

func _label(l: Label, fs: int, y: float, h: float, c: Color) -> void:
	ui.add_child(l)
	l.add_theme_font_override("font", load("res://fonts/VT323.ttf"))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_constant_override("outline_size", 18)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = c
	l.position = Vector2(30, ui.size.y * y - h / 2)
	l.size = Vector2(ui.size.x - 60, h)

func _ready() -> void:
	process_priority = 100
	main = get_parent()
	set_process(false)
	get_window().content_scale_size = Vector2i(1280, 720)
	for i in 3: await get_tree().process_frame
	set_process(true)
	tx = T["tr" if Cfg.lang == "tr" else "en"]
	Cfg.bright = 1.25
	Net.start_solo()
	Net.in_game = false
	Net.players = {Net.my_id: ["Ada", 0], 900: ["Mert", 1], 901: ["Zoe", 6]}
	main._begin(5)
	g = main.game
	g._start_night()
	g.speed = 0
	main.pause_btn.visible = false
	main.hud.visible = false
	main.hud.intro = 0
	Sfx.stop_tracks()
	cam = g.cam
	tall = main.root.size.y > main.root.size.x
	main.vp.size = Vector2i(644, int(644 * main.root.size.y / main.root.size.x)) if tall else Vector2i(1145, 644)
	main.root.add_child(ui)
	ui.size = main.root.size
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for q in [[white, Color.WHITE], [black, Color.BLACK]]:
		ui.add_child(q[0])
		q[0].color = q[1]
		q[0].size = ui.size
	white.modulate.a = 0
	ui.add_child(band)
	band.color = Color(0, 0, 0, 0.62)
	_label(cap, 116 if tall else 84, 0.2 if tall else 0.14, 300, Color("ffe9c0"))
	_label(sub, 58 if tall else 40, 0.8 if tall else 0.9, 160, Color("ffffff"))
	_label(big, 190 if tall else 150, 0.42, 700, Color("ff4a34"))
	_run()

func say(k: String) -> void:
	Sfx.say(k)
	sub.text = Cfg.line(k)

func caption(t: String) -> void:
	cap.text = t if tall else t.replace("\n", " ")
	cap_t = 0
	Sfx.play("stamp", 0.8, 0.7)

## Kamera: a -> b yavaş kayma
func shot(p: Vector3, look: Vector3, p2: Vector3, look2: Vector3, sec: float, fov: float) -> void:
	from = Transform3D(Basis.looking_at(look - p), p)
	to = Transform3D(Basis.looking_at(look2 - p2), p2)
	st = 0
	sd = sec
	cam.global_transform = from
	cam.fov = fov + (12.0 if tall else 0.0)

func actor(k: String, c: int, p: Vector3) -> Actor:
	var a := Actor.new().setup(k, c)
	g.add_child(a)
	a.position = p
	a.base_y = p.y
	return a

func _process(d: float) -> void:
	if g == null: return
	st += d
	cap_t += d
	cam.global_transform = from.interpolate_with(to, smoothstep(0, 1, clampf(st / sd, 0, 1)))
	if shake > 0:
		shake = maxf(0, shake - d * 0.6)
		cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.05
	white.modulate.a = maxf(0, white.modulate.a - d * 3)
	cap.scale = Vector2.ONE * (1 + 0.25 * maxf(0, 1 - cap_t * 9))
	cap.pivot_offset = cap.size / 2
	for f in ticks: f.call(d)
	band.visible = cap.text != "" and big.text == ""
	var bh := cap.get_line_count() * cap.get_line_height() + 26.0
	band.position = Vector2(0, cap.position.y + cap.size.y / 2 - bh / 2)
	band.size = Vector2(ui.size.x, bh)

func _dark(k: float) -> void: black.modulate.a = k

## Sahne zamanı: kısa kurgu bu satırlara göre kesilir
func mark(n: String) -> void: print("SAHNE %s %.2f" % [n, Engine.get_process_frames() / 30.0])

func _run() -> void:
	var h := g.hotel
	# 1 — lobi: normal bir misafir
	shot(Vector3(-0.9, 1.5, 3.0), Vector3(-1.2, 1.35, -3), Vector3(-1.0, 1.55, 2.7), Vector3(-1.2, 1.42, -3), 5, 50)
	await nap(0.3)
	Sfx.play("ding", 0.8)
	big.text = "00:00\n" + tx["night"]
	big.modulate = Color("ffe9c0")
	await nap(1.5)
	big.text = ""
	Sfx.track("ambience", 0.7)
	create_tween().tween_property(black, "modulate:a", 0.0, 0.6)
	var m := actor("guest", 0, Vector3(-1.2, 0, -5.4))
	m.moving = true
	var tw := create_tween()
	tw.tween_property(m, "position:z", 1.0, 3.2)
	var gt := create_tween()
	gt.tween_method(h.open_gate, 0.0, 1.0, 0.7)
	gt.tween_interval(1.0)
	gt.tween_method(h.open_gate, 1.0, 0.0, 0.6)
	for i in 8: get_tree().create_timer(0.2 + i * 0.38).timeout.connect(Sfx.play.bind("step%d" % (1 + i % 4), 0.7))
	await nap(1.0)
	caption(tx["a"])
	await nap(2.2)
	m.moving = false
	say("c0_hi")
	await nap(2.7)
	# 2 — portreler, biri bir anlığına açılır
	sub.text = ""
	m.visible = false
	var c := 0
	for q in [7, 4, 3, 9]:
		m.visible = true
		m.setup("guest", q)
		m.position = Vector3(-1.2, 0, 0.4)
		shot(Vector3(-1.05, 1.62, 1.75), Vector3(-1.2, 1.5, 0.4), Vector3(-1.1, 1.6, 1.5), Vector3(-1.2, 1.53, 0.4), 0.8, 46)
		Sfx.play("stamp", 0.8, 0.9)
		if c == 0: caption(tx["b"])
		c += 1
		await nap(0.62)
		if q in [4, 9]:
			m.mut = 2
			shake = 0.7
			Sfx.play("static", 1)
			Sfx.play("growl", 0.7, 1.3)
			await nap(0.28)
			m.mut = 0
	m.visible = false
	# 3 — testler (oyunun gerçek arayüzü)
	mark("test")
	shot(Vector3(-0.9, 1.5, 3.0), Vector3(-1.2, 1.35, -3), Vector3(-0.9, 1.5, 2.8), Vector3(-1.2, 1.35, -3), 5, 50)
	var hud: Hud = main.hud
	hud.visible = true
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = Vector2(1280, 720)
	hud.scale = Vector2.ONE * (1.0 if tall else 0.84)
	hud.position = Vector2((main.root.size.x - 1280 * hud.scale.x) / 2, main.root.size.y / 2 - 360 if tall else 92.0)
	hud.bar.modulate.a = 0
	hud.top.modulate.a = 0
	g.assign = [Net.my_id, Net.my_id, Net.my_id, Net.my_id, Net.my_id, Net.my_id]
	g.v = [4, 1, 63, Game.DESK, 3.0, 60.0, 4, Pix.SMILE]
	cap.text = ""
	for i in [0, 2, 1, 5]:
		hud.panel = "test"
		hud._pick_test(i)
		hud.light_on = i == 2
		hud.scan = 0.25 if i == 5 else 0.0
		Sfx.play("click")
		Sfx.play("static", 0.3)
		if i == 0: caption(tx["c"])
		await nap(1.15)
	hud.panel = ""
	hud.visible = false
	g.v = []
	# 4 — asansör
	mark("asansor")
	caption(tx["d"])
	var r := actor("guest", 0, Vector3(5.05, 0, 0.15))
	g.oper.position = Vector3(4.85, 0, 1.2)
	shot(Vector3(6.4, 1.75, -0.3), Vector3(4.95, 1.35, 0.6), Vector3(6.2, 1.7, -0.2), Vector3(4.95, 1.4, 0.6), 4, 58)
	Sfx.play("ding", 0.6, 1.3)
	await nap(0.3)
	say("op_floor")
	await nap(2.3)
	r.mut = 1
	cap.text = ""
	Sfx.play("creak", 1, 0.7)
	shot(Vector3(6.2, 1.7, -0.2), Vector3(4.95, 1.4, 0.5), Vector3(5.75, 1.62, -0.02), Vector3(5.05, 1.55, 0.15), 0.7, 58)
	await nap(0.9)
	r.mut = 2
	shake = 1.6
	white.modulate.a = 0.5
	Sfx.play("scream")
	say("burst_m")
	Sfx.track("chase", 0.6)
	await nap(2.4)
	shot(Vector3(6.4, 1.75, -0.3), Vector3(4.95, 1.35, 0.6), Vector3(6.4, 1.75, -0.3), Vector3(4.95, 1.35, 0.6), 1, 62)
	say("op_fear")
	await nap(1.7)
	Sfx.play("flash", 1)
	white.modulate.a = 1.6
	r.visible = false
	await nap(0.7)
	sub.text = ""
	mark("koridor")
	# 5 — koridor: her ışık kesilmesinde yaklaşır
	Sfx.track("chase", 0.0)
	caption(tx["e"])
	var b := actor("beast", 0, Vector3(-0.1, 0, -56.5))
	shot(Vector3(0.25, 1.35, -44.6), Vector3(-0.05, 1.3, -56), Vector3(0.15, 1.35, -45.2), Vector3(-0.05, 1.3, -56), 3, 48)
	for z in [-56.5, -53.0, -50.0, -47.6]:
		b.position.z = z
		_dark(0)
		Sfx.play("mstep1", 1)
		await nap(0.55)
		_dark(1)
		Sfx.play("static", 0.5)
		await nap(0.14)
	mark("kapi")
	# kapı
	cap.text = ""
	var rp := h.room_pos(g.my_room)
	b.position = rp + Vector3(-2.85, 0, -0.36)
	_dark(0)
	shot(rp + Vector3(0.4, 1.4, 0.5), rp + Vector3(-2.5, 1.35, -0.4), rp + Vector3(-0.2, 1.4, 0.2), rp + Vector3(-2.5, 1.4, -0.4), 2.2, 52)
	Sfx.play("knock", 1)
	await nap(0.4)
	say("m_0")
	await nap(1.7)
	g.pl[Net.my_id][1] = 1
	h.set_door(g.my_room, true)
	Sfx.play("doorslam", 1)
	shake = 0.8
	sub.text = ""
	await nap(0.7)
	Sfx.play("bang", 1)
	shake = 1.4
	await nap(0.9)
	b.visible = false
	h.set_door(g.my_room, false, true)
	# 6 — arkadaşlar
	for id in [900, 901]:
		g.pl[id][3] = g.my_room * 8 + (1 if id == 900 else 2)
		g.avs[id].tag.visible = false
	var clk := [0.0]
	var dx := 0.4 if tall else 0.75
	var move := func(d: float) -> void:
		clk[0] += d
		var s: Array = [Vector3(-dx, 1.56, 0.1), PI]
		g.avs[900].pose(Avatar.flat_pose(s[0], s[1] - 0.25, 0.05 * sin(clk[0] * 3), false, clk[0] + 0.01))
		g.avs[900].fresh = 1
		s = [Vector3(dx, 1.56, 0.25), PI + 0.25]
		var p := Avatar.flat_pose(s[0], s[1], 0.0, false, 0)
		var a: float = clk[0] * 6
		for q in [[6, Vector3(dx + 0.3 + 0.05 * sin(a), 1.75 + 0.18 * sin(a), 0.45)], [12, Vector3(dx - 0.3 + 0.05 * sin(a), 1.75 - 0.18 * sin(a), 0.5)]]:
			for i in 3: p[q[0] + i] = q[1][i]
			p[q[0] + 3] = 1.3
			p[q[0] + 5] = 0.0
		p[5] = 0.18 * sin(a)
		g.avs[901].pose(p)
		g.avs[901].fresh = 1
	ticks.append(move)
	caption(tx["f"])
	Sfx.play("creak", 0.8)
	shot(rp + Vector3(0, 1.45, 2.3), rp + Vector3(0, 1.42, 0), rp + Vector3(0, 1.45, 1.95), rp + Vector3(0, 1.46, 0), 3.4, 56)
	await nap(3.2)
	mark("sessiz")
	# 7 — sessizlik ve korkutma
	ticks.clear()
	_dark(1)
	cap.text = ""
	Sfx.stop_tracks()
	for i in 3:
		Sfx.play("heart", 1)
		await nap(0.5)
	var f := actor("face", 0, rp + Vector3(0, 1.5, 0))
	shot(rp + Vector3(0, 1.5, 1.5), rp + Vector3(0, 1.5, 0), rp + Vector3(0, 1.5, 0.72 if not tall else 0.9), rp + Vector3(0, 1.5, 0), 0.25, 60)
	for id in [900, 901]: g.pl[id][3] = g.order.find(id) * 8
	_dark(0)
	shake = 2.5
	Sfx.play("jumpscare", 1)
	await nap(1.0)
	_dark(1)
	f.queue_free()
	# 8 — başlık
	await nap(0.5)
	Sfx.play("bang", 0.8)
	big.modulate = Color("ff4a34")
	big.text = "DON'T\nLET THEM\nUP" if tall else "DON'T LET THEM UP"
	Sfx.track("menu", 0.7)
	await nap(0.8)
	sub.text = tx["i"]
	await nap(0.9)
	cap.position.y = ui.size.y * (0.66 if tall else 0.68) - 150
	cap.add_theme_font_size_override("font_size", 84 if tall else 60)
	caption("")
	cap.text = tx["g"] + "\n" + tx["h"]
	await nap(2.6)
	mark("son")
	get_tree().quit()
