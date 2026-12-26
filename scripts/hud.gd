class_name Hud extends Control
## Oyun arayüzü: üst bilgi, alt düğmeler, tam ekran cihaz panelleri
const INK := Color("9dffc0")
var g: Game
var panel := ""
var ended := false
var static_t := 0.0
var frame := Control.new()  # panel çizimi
var over := Control.new()  # kamera üstü çizim
var feed := TextureRect.new()
var top := Control.new()
var bar := HBoxContainer.new()
var side := VBoxContainer.new()
var acts := HBoxContainer.new()
var jobs := GridContainer.new()  # görev seçme düğmeleri
var white := 0.0  # pilotun flaşı
var btn := {}
var msgs: Array = []
var test_i := 0
var big := Label.new()
var F: Font
var intro := 9.0
var fade := 0.0  # oda değiştirirken karartma
var sub := ["", "", 0.0]  # altyazı: konuşan, söz, kalan süre
var ask_len := 1.6
# göz / ses / röntgen durumu
var light_on := false
var pupil := 0.0
var ask_t := -1.0
var scan := 0.0
var beep_t := 0.0
# kadran
var dial_n := -1
var dial_rot := 0.0
var dial_auto := false
var dial_hit := false
var grab := 0.0
var _sig_state := ""
var _tick := 0

func _ready() -> void:
	F = load("res://fonts/VT323.ttf")
	_full(self)
	for c in [frame, feed, over, top]:
		add_child(c)
		_full(c)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.visible = c == top
	feed.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	feed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	feed.stretch_mode = TextureRect.STRETCH_SCALE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cctv.gdshader")
	feed.material = m
	frame.draw.connect(_draw_panel)
	over.draw.connect(_draw_over)
	top.draw.connect(_draw_top)
	frame.gui_input.connect(_frame_input)
	for c in [bar, side, acts]:
		add_child(c)
		c.add_theme_constant_override("separation", 10)
		c.mouse_filter = MOUSE_FILTER_IGNORE
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(jobs)
	jobs.columns = 2
	jobs.add_theme_constant_override("h_separation", 10)
	jobs.add_theme_constant_override("v_separation", 10)
	add_child(big)
	big.add_theme_font_size_override("font_size", 64)
	big.add_theme_constant_override("outline_size", 12)
	big.add_theme_color_override("font_outline_color", Color.BLACK)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	big.offset_top = 150
	big.mouse_filter = MOUSE_FILTER_IGNORE

func _full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE

func setup(game: Game) -> void:
	g = game
	feed.texture = g.feed.get_texture()
	for e in [["door", "KAPI", "Boşluk"], ["cam", "KAMERA", "1"], ["test", "TESTLER", "2"], ["elev", "ASANSÖR", "3"], ["phone", "TELEFON", "4"], ["flash", "FLAŞ", "F"], ["visit", "ODALAR", "5"], ["home", "ODANA DÖN", "6"], ["wave", "EL SALLA", "G"], ["mic", "MİKROFON", "M"]]:
		var n: String = e[0]
		var b := mk(bar, e[1] if Cfg.is_touch() else "%s [%s]" % [tr(e[1]), e[2]], func() -> void: action(n), 150)
		btn[n] = b

func mk(p: Node, t: String, f: Callable, w := 150, h := 58) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(f)
	p.add_child(b)
	return b

func action(n: String) -> void:
	if g == null or ended: return
	if g.stage == Game.PLAN and n != "mic": return
	if n == "door":
		g.toggle_door()
		return
	if n == "flash":
		if g.is_pilot(): g.ask("flash")
		return
	if n == "wave":
		g.wave()
		return
	if n == "mic":
		g.phone.voice.muted = not g.phone.voice.muted
		return
	if n == "home":
		if not g.at_home(): g.ask("go", g.my_room)
		return
	if n == "visit" and (g.order.size() < 2 or g.is_pilot()): return
	if n in ["test", "elev", "phone"] and not g.at_home() and g.me_alive():
		toast("Bunun için kendi odanda olmalısın")
		return
	if n == "elev" and (not g.is_op() or g.is_pilot() and g.phase() in [Game.BOARD, Game.RIDE]): return
	if n == "test" and g.my_tests().is_empty(): return
	if panel == n: close()
	else: open(n)

func open(n: String) -> void:
	if g.scare_t > 0 or (g.power() <= 0 and g.me_alive() and not n in ["phone", "visit"]): return
	if n != "cam" and not g.me_alive(): return
	Sfx.play("click")
	Sfx.play("static", 0.25)
	panel = n
	static_t = 0.2
	if n == "cam": g.set_feed(g.feed_i if g.feed_i in range(g.hotel.cams.size()) else 0)
	elif n == "elev": g.set_feed(1 if g.phase() in [Game.BOARD, Game.RIDE] or g.opr[0] in [1, 2] else 0)
	elif n == "test":
		var mt := g.my_tests()
		var un := mt.filter(func(i: int) -> bool: return g.marks[i] < 0)
		_pick_test(un[0] if not un.is_empty() else (test_i if test_i in mt else mt[0]))
	_sig_state = ""

func close() -> void:
	if panel == "plan" and g and g.stage == Game.PLAN: return
	if panel != "": Sfx.play("click")
	panel = ""
	light_on = false

func _pick_test(i: int) -> void:
	test_i = i
	scan = 0
	ask_t = -1
	light_on = false
	pupil = 0
	_sig_state = ""

## Konuşma + altyazı
func say(key: String, who: String, pitch := 1.0) -> void:
	sub = [who, Cfg.line(key), Sfx.say(key, pitch) + 0.9]

func toast(t: String, dur := 3.2, c := Color("ffd9a0")) -> void:
	msgs.append([tr(t), dur, c])
	if msgs.size() > 3: msgs.pop_front()

func rect() -> Rect2: return Rect2(size.x / 2 - 520, 72, 1040, size.y - 168)

# ---------- yenileme ----------
func refresh() -> void:
	var d := get_process_delta_time()
	intro -= d
	static_t -= d
	fade = maxf(0, fade - d * 0.9)
	sub[2] -= d
	if g.rig:
		g.rig.fade.visible = fade > 0
		g.rig.fade.material_override.albedo_color.a = clampf(fade * 1.6, 0, 1)
	for m in msgs: m[1] -= d
	msgs = msgs.filter(func(m: Array) -> bool: return m[1] > 0)
	white = maxf(0, white - d * 2.5)
	if (g.stage == Game.PLAN) != (panel == "plan") and (g.stage == Game.PLAN or panel == "plan"):
		panel = "plan" if g.stage == Game.PLAN and not ended else ""
		_sig_state = ""
	var r := rect()
	if panel == "elev":
		if not g.is_op() or g.is_pilot() and g.phase() in [Game.BOARD, Game.RIDE]: close()
		else:
			var want := 1 if g.phase() in [Game.BOARD, Game.RIDE] or g.opr[0] in [1, 2] else 0
			if g.feed_i != want:
				g.set_feed(want)
				static_t = 0.25
	if panel == "test" and not test_i in g.my_tests():
		if g.my_tests().is_empty(): close()
		else: _pick_test(g.my_tests()[0])
	bar.position = Vector2(0, size.y - 74)
	bar.size = Vector2(size.x, 58)
	bar.visible = not ended
	var al := g.me_alive() and g.stage == Game.PLAY
	btn["door"].visible = al
	var hm := g.at_home()
	var nr := not g.near_ids().is_empty()
	btn["test"].visible = al and hm and not g.my_tests().is_empty()
	btn["elev"].visible = al and hm and g.is_op()
	btn["phone"].visible = al and hm
	btn["cam"].visible = g.stage == Game.PLAY
	btn["flash"].visible = al and g.is_pilot()
	btn["flash"].modulate = Color("707a80") if g.flash_cd > 0 else (Color("ffe060") if g.revealed() else Color("b0e0ff"))
	btn["visit"].visible = al and g.order.size() > 1 and not g.is_pilot()
	btn["home"].visible = al and not hm
	btn["wave"].visible = al and nr and not g.rig
	btn["mic"].visible = not g.talkers().is_empty() and (al and nr or g.stage == Game.PLAN)
	btn["mic"].modulate = Color("ff8070") if g.phone.voice.muted else Color("80ffa0")
	var closed: bool = g.pl[g.owner_here()][1] == 1
	btn["door"].text = ("KAPI: KAPALI" if closed else "KAPI: AÇIK")
	btn["door"].modulate = Color("80ffa0") if closed else Color("ffb0a0")
	btn["phone"].modulate = Color("ffe060") if g.phone.state == Phone.RINGING and int(Cfg.ms() / 200) % 2 else Color.WHITE
	btn["test"].modulate = Color("ffe060") if g.phase() == Game.DESK and g.my_tests().any(func(i: int) -> bool: return g.marks[i] < 0) else Color.WHITE
	btn["elev"].modulate = Color("ffe060") if g.phase() in [Game.BOARD, Game.RIDE] or g.opr[0] in [1, 2] or (g.phase() == Game.DESK and not g.marks.has(-1)) else Color.WHITE
	frame.visible = panel != ""
	feed.visible = panel in ["cam", "elev"] or (panel == "test" and test_i == 0 and g.phase() == Game.DESK)
	over.visible = panel != ""
	frame.mouse_filter = MOUSE_FILTER_STOP if panel != "" else MOUSE_FILTER_IGNORE
	if panel == "cam":
		feed.position = r.position + Vector2(10, 10)
		feed.size = Vector2(r.size.x - 240, r.size.y - 20)
	elif panel == "elev":
		feed.position = r.position + Vector2(10, 10)
		feed.size = Vector2(r.size.x - 330, r.size.y - 90)
	elif panel == "test":
		feed.visible = false
	feed.material.set_shader_parameter("noise", 0.9 if static_t > 0 else 0.06)
	_controls(r)
	_tests_tick(d)
	_dial_tick(d)
	for c in [frame, over, top]: c.queue_redraw()

func _clear(c: Node) -> void:
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()

## Panel düğmelerini yalnızca durum değişince kurar
func _controls(r: Rect2) -> void:
	var s := panel
	match panel:
		"cam": s += str(g.feed_i) + str(g.order.size())
		"test": s += "%d%s%s%d" % [test_i, g.marks, g.my_tests(), g.phase()]
		"elev": s += "%d%s" % [g.phase(), g.marks.has(-1)]
		"phone": s += "%d%s" % [g.phone.state, g.phone.voice.muted]
		"plan": s += "%s%d%d%s%d" % [g.assign, g.op, g.inside, g.ready_ids, g.alive_ids().size()]
		"visit": s += "%d%s" % [g.my_loc(), g.order.map(func(i: int) -> Array: return [g.room_at(i), g.pl[i][1]])]
	if s != _sig_state:
		_sig_state = s
		_clear(side)
		_clear(acts)
		_clear(jobs)
		match panel:
			"cam":
				for i in g.hotel.cams.size():
					var n: String = Hotel.CAMS[i] if i < 6 else tr("ODA %d") % (i - 5)
					if i == g.my_loc() + 6 and g.me_alive(): continue
					var b := mk(side, n, func() -> void:
						Sfx.play("static", 0.4)
						static_t = 0.18
						g.set_feed(i), 206, 40)
					if i == g.feed_i: b.modulate = Color("ffe060")
			"test":
				for i in g.my_tests():
					var b := mk(side, Game.TESTS[i], func() -> void: _pick_test(i), 206, 50)
					b.modulate = Color("ffe060") if i == test_i else (Color.WHITE if g.marks[i] < 0 else Color(0.6, 0.6, 0.6))
				if g.phase() == Game.DESK:
					if test_i == 2:
						var b := mk(acts, "IŞIK TUT", func() -> void: pass, 170)
						b.button_down.connect(func() -> void:
							light_on = true
							Sfx.play("click"))
						b.button_up.connect(func() -> void: light_on = false)
					elif test_i == 3: mk(acts, "SORU SOR", _ask_voice, 170)
					elif test_i == 5: mk(acts, "TARA", func() -> void: scan = 0.001, 170)
					mk(acts, "TEMİZ", func() -> void: _mark(0), 190).modulate = Color("80ffa0")
					mk(acts, "ANOMALİ", func() -> void: _mark(1), 190).modulate = Color("ff8070")
			"elev":
				if g.phase() == Game.DESK:
					var b := mk(acts, "ASANSÖRE AL", func() -> void: g.ask("board"), 220)
					b.disabled = g.marks.has(-1)
					mk(acts, "KOV", func() -> void: g.ask("reject"), 150).modulate = Color("ffb080")
				mk(acts, "FLAŞ ÇEK [F]", func() -> void: g.ask("flash"), 200).modulate = Color("b0e0ff")
				mk(acts, "KAPIYI KAPAT [C]", func() -> void: g.ask("edoor"), 230).modulate = Color("ff8070")
			"plan": _plan_buttons()
			"visit":
				for i in g.order.size():
					if i == g.my_loc(): continue
					var b := mk(side, "ODANA DÖN" if i == g.my_room else tr("ODA %d") % (i + 1), func() -> void: g.ask("go", i), 206, 58)
					if i == g.my_room: b.modulate = Color("80ffa0")
			"phone":
				match g.phone.state:
					Phone.RINGING: mk(acts, "AHİZEYİ KALDIR", func() -> void: g.phone.answer(), 260).modulate = Color("80ffa0")
					Phone.CALLING: mk(acts, "KAPAT", func() -> void: g.phone.hang(), 200)
					Phone.TALK:
						for i in Phone.PHRASES.size(): mk(side, Phone.PHRASES[i], func() -> void: g.phone.say(i), 230, 40)
						mk(acts, tr("MİKROFON: ") + tr("KAPALI" if g.phone.voice.muted else "AÇIK"), func() -> void: g.phone.voice.muted = not g.phone.voice.muted, 240)
						mk(acts, "KAPAT", func() -> void: g.phone.hang(), 160).modulate = Color("ff8070")
	side.visible = panel in ["cam", "test", "phone", "visit"]
	side.add_theme_constant_override("separation", 5 if panel == "cam" else 8)
	side.position = Vector2(r.end.x - (242 if panel == "phone" else 220), r.position.y + 12)
	jobs.visible = panel == "plan"
	jobs.position = r.position + Vector2(24, 100)
	acts.visible = panel in ["test", "elev", "phone", "plan"]
	acts.position = Vector2(r.position.x + 10, r.end.y - 68)
	acts.size = Vector2(r.size.x - (250 if not panel in ["elev", "plan"] else 20), 58)

## Görev seçimi: boş işe dokun al, kendi işine dokun bırak
func _plan_buttons() -> void:
	var pick := func(t: String, who: int, k: int) -> void:
		var b := mk(jobs, "%s: %s" % [tr(t), g.pname(who) if who else tr("BOŞ")], func() -> void:
			Sfx.play("stamp", 0.5)
			g.ask("take", k), 325, 62)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.clip_text = true
		b.disabled = who != 0 and who != Net.my_id
		b.modulate = Cfg.COLORS[Net.players[who][1]].lightened(0.45) if Net.players.has(who) else Color(0.75, 0.75, 0.75)
	for i in 6: pick.call(Game.TESTS[i], g.assign[i], i)
	pick.call("ASANSÖR", g.op, 6)
	var w := mk(jobs, "PİLOT: ASANSÖRÜN İÇİNDE" if g.inside else "PİLOT: ODADAN KAMERAYLA", func() -> void:
		Sfx.play("click")
		g.ask("inside", 1 - g.inside), 325, 62)
	w.disabled = not g.is_op()
	w.modulate = Color("ff9080") if g.inside else Color("b0e0ff")
	if Net.is_host and g.order.size() > 1: mk(acts, "BOŞLARI DAĞIT", func() -> void: g.ask("fill"), 240)
	mk(acts, "HAZIR, BEKLENİYOR..." if Net.my_id in g.ready_ids else "HAZIRIM", func() -> void: g.ask("ready"), 300).modulate = Color("80ffa0")

func _draw_plan(r: Rect2) -> void:
	txt(frame, r.position + Vector2(28, 48), tr("GECE %d / %d  -  GÖREVİNİ SEÇ") % [g.night, Game.NIGHTS], 38, Color("ffd070"))
	txt(frame, r.position + Vector2(28, 82), "Boş işe dokun al, kendi işine dokun bırak. Boş kalanlar otomatik dağıtılır.", 24, Color("a8a898"))
	var x := r.position.x + 710
	txt(frame, Vector2(x, r.position.y + 128), "OYUNCULAR", 28, Color("ffd070"))
	for i in g.order.size():
		var id: int = g.order[i]
		if not Net.players.has(id): continue
		var y := r.position.y + 168 + i * 38
		var rd: bool = id in g.ready_ids
		frame.draw_circle(Vector2(x + 10, y - 9), 9, Color("50e070") if rd else Color("565a52"))
		txt(frame, Vector2(x + 30, y), g.pname(id), 28, Cfg.COLORS[Net.players[id][1]].lightened(0.35))
	if g.order.size() > 1: txt(frame, Vector2(r.end.x - 330, r.position.y + 48), tr("Başlamasına: %d sn") % ceili(g.stage_t), 28, Color("ffe9c0"), HORIZONTAL_ALIGNMENT_RIGHT, 302)
	txt(frame, r.position + Vector2(28, 420), "Pilot misafirle baş başadır. Kafası açılırsa FLAŞ ÇEK, yoksa ölürsün!" if g.inside else "Asansörü alan, kimin yukarı çıkacağını seçer.", 25, Color("ff9080") if g.inside else INK)

func _mark(b: int) -> void:
	if g.phase() != Game.DESK: return
	g.ask("mark", test_i, b)
	var left := g.my_tests().filter(func(i: int) -> bool: return i != test_i and g.marks[i] < 0)
	if not left.is_empty(): _pick_test(left[0])

func _ask_voice() -> void:
	ask_t = 0
	var c := clampi(g.v[6], 0, 11)
	var k := "c%d_a%d" % [c, g.v[0] % 4]
	var p := 1.0
	if g.v[2] & 8:  # sahte: ya saçmalar ya da doğru sözü bozuk sesle söyler
		if (g.v[0] / 19) % 2 == 0: k = "c%d_bad" % c
		else: p = 0.66
	say(k, Pix.NAMES[c], p)
	ask_len = sub[2] - 0.9

func _tests_tick(d: float) -> void:
	if panel != "test" or g.phase() != Game.DESK: return
	if ask_t >= 0: ask_t += d
	if scan > 0: scan = minf(1, scan + d * 0.6)
	pupil = move_toward(pupil, 1.0 if light_on else 0.0, d * 2.5)
	if test_i == 1:
		beep_t -= d
		if beep_t <= 0:
			var b := _beat(Cfg.ms() / 1000.0)
			beep_t = b
			if b < 4: Sfx.play("beep", 0.5, 0.8 if g.v[2] & 2 else 1.0)

## Kalp aralığı. Anomali: yok / düzensiz / çok hızlı
func _beat(t: float) -> float:
	if g.v[2] & 2 == 0: return 60.0 / (62 + g.v[0] % 30)
	match (g.v[0] / 7) % 3:
		0: return 9.0
		1: return 0.24
	return [0.25, 1.5, 0.35, 0.9, 2.1][int(t * 1.7) % 5]

# ---------- çizim ----------
func txt(c: Control, p: Vector2, s: String, fs := 26, col := INK, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if s != "": s = tr(s)
	c.draw_string_outline(F, p, s, al, w, fs, 6, Color(0, 0, 0, 0.8))
	c.draw_string(F, p, s, al, w, fs, col)

func _draw_top() -> void:
	if g == null: return
	var h := g.hour()
	txt(top, Vector2(50, 44), "0%d:00" % h if h > 0 else "00:00", 44, Color("ffe9c0"))
	var st := ""
	for i in 5: st += "*" if i < g.stars else "."
	for i in 5:
		var c := Vector2(190 + i * 28, 32)
		var pts := PackedVector2Array()
		for k in 10: pts.append(c + Vector2.from_angle(-PI / 2 + k * PI / 5) * (12.0 if k % 2 == 0 else 5.0))
		top.draw_colored_polygon(pts, Color("ffc840") if i < g.stars else Color(0.2, 0.2, 0.2, 0.8))
	txt(top, Vector2(346, 42), tr("Gece %d/5   Misafir %d   Anomali %d") % [g.night, g.guests, g.kills], 28, Color("d8d8c8"))
	if g.me_alive():
		var x := size.x - 330
		var p := g.power()
		txt(top, Vector2(x - 180, 42), "GÜÇ", 28, Color("d8d8c8"), HORIZONTAL_ALIGNMENT_RIGHT, 152)
		for k in 12: top.draw_rect(Rect2(x - 20 + k * 17, 21, 13, 22), (Color("7dffa0") if p > 25 else Color("ff5040")) if k < ceili(p / 100 * 12) else Color(0, 0, 0, 0.5))
	var y := 100.0 if panel == "" else size.y - 118
	for m in msgs:
		txt(top, Vector2(0, y), m[0], 32, Color(m[2], clampf(m[1] * 2, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		y += 34 if panel == "" else -34
	var ph := g.phone
	if ph.state == Phone.RINGING and panel != "phone": txt(top, Vector2(0, 250), tr("TELEFON ÇALIYOR: %s") % g.pname(ph.from), 38, Color("ffe060"), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if ph.said_t > 0 and panel != "phone": txt(top, Vector2(0, size.y - 160), "\"%s\"" % ph.said, 34, Color("ffffff"), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if ph.state == Phone.TALK and panel != "phone": txt(top, Vector2(50, 78), tr("TELEFONDA: ") + ", ".join(ph.peers.map(g.pname)), 24, Color("a0ffb8"))
	var nr := g.near_ids()
	if not nr.is_empty() and panel == "": txt(top, Vector2(50, 78 if ph.state != Phone.TALK else 104), tr("YANINDA: ") + ", ".join(nr.map(g.pname)) + (" (%s)" % tr("mikrofon kapalı") if ph.voice.muted else ""), 24, Color("ffd9a0"))
	if sub[2] > 0:
		var line: String = "%s: %s" % [tr(sub[0]), sub[1]]
		var fs := 30 if line.length() < 74 else 25
		var w := F.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 30
		var y1 := size.y - (208 if panel != "" else 130)
		var cx: float = size.x / 2 - {"": 0, "test": 118, "cam": 110, "elev": 155}.get(panel, 0)
		if panel == "test": y1 = rect().position.y + (136 if test_i == 3 else 92)
		elif panel == "phone": y1 = rect().end.y - 14
		cx = maxf(cx, w / 2 + 8)
		top.draw_rect(Rect2(cx - w / 2, y1 - 28, w, 40), Color(0, 0, 0, 0.78))
		txt(top, Vector2(cx - w / 2, y1), line, fs, Color("fff2d8"), HORIZONTAL_ALIGNMENT_CENTER, w)
	if white > 0 and not g.rig: top.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, white * 0.75))
	if fade > 0 and not g.rig: top.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, clampf(fade * 1.6, 0, 1)))
	if not g.me_alive() and g.scare_t <= 0 and not ended: txt(top, Vector2(size.x - 330, 42), "ÖLDÜN - İZLİYORSUN", 28, Color("ff6050"))
	if intro > 0 and panel == "" and not ended:
		var r := Rect2(size.x / 2 - 330, 120, 660, 110 + 36 * g.order.size())
		top.draw_rect(r, Color(0.02, 0.03, 0.03, 0.88))
		top.draw_rect(r, Color("c8a050"), false, 4)
		txt(top, r.position + Vector2(0, 40), tr("GECE %d GÖREVLERİ") % g.night, 36, Color("ffd070"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_duties(top, r.position + Vector2(26, 82))
		txt(top, r.position + Vector2(0, r.size.y - 14), "Sabah 6'ya kadar dayanın", 24, Color("a8a898"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _duties(c: Control, p: Vector2) -> void:
	for i in g.order.size():
		var id: int = g.order[i]
		var ts := []
		for k in 6: if g.assign[k] == id: ts.append(tr(Game.TESTS[k]))
		var t := ", ".join(ts) if ts.size() < 6 else tr("BÜTÜN TESTLER")
		if id == g.op: t = tr("ASANSÖR PİLOTU" if g.inside else "ASANSÖR") + ("" if ts.is_empty() else " + " + t)
		if not g.alive(id): t = tr("ÖLÜ")
		var col: Color = Cfg.COLORS[Net.players[id][1]].lightened(0.35) if Net.players.has(id) else Color.GRAY
		txt(c, p + Vector2(0, i * 36), "%d  %s: %s" % [i + 1, g.pname(id), t], 27 if t.length() < 34 else 22, col)

func _draw_panel() -> void:
	if g == null or panel == "": return
	var r := rect()
	frame.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	frame.draw_rect(r.grow(12), Color("2a2c28"))
	frame.draw_rect(r.grow(12), Color("5c6056"), false, 4)
	frame.draw_rect(r, Color("07100c"))
	for y in range(int(r.position.y), int(r.end.y), 4): frame.draw_rect(Rect2(r.position.x, y, r.size.x, 1), Color(0.3, 1, 0.6, 0.035))
	if panel == "phone": _draw_phone(r)
	elif panel == "test": _draw_test(r)
	elif panel == "visit": _draw_visit(r)
	elif panel == "plan": _draw_plan(r)

func _draw_over() -> void:
	if panel == "" or g == null: return
	var r := rect()
	if panel == "cam":
		var i := g.feed_i
		txt(over, r.position + Vector2(28, 48), Hotel.CAMS[i] if i < 6 else tr("ODA %d - %s") % [i - 5, g.pname(g.order[i - 6])], 36, Color.WHITE)
		if int(Cfg.ms() / 600) % 2: over.draw_circle(r.position + Vector2(r.size.x - 262, 36), 8, Color("ff3020"))
	elif panel == "elev": _draw_elev(r)

func _draw_elev(r: Rect2) -> void:
	var ph := g.phase()
	var p := r.position
	txt(over, p + Vector2(28, 48), "LOBİ" if g.feed_i == 0 else "ASANSÖR KAMERASI", 34, Color.WHITE)
	var x := r.end.x - 304
	txt(over, Vector2(x, p.y + 38), "TEST SONUÇLARI (ODA)", 28, Color("ffd070"))
	for i in 6:
		var m: int = g.marks[i] if ph != Game.NO else -1
		var y := p.y + 76 + i * 40
		var c: Color = [Color("565a52"), Color("50e070"), Color("ff4030")][m + 1]
		over.draw_circle(Vector2(x + 12, y - 8), 11, c)
		txt(over, Vector2(x + 34, y), "%s: %s (%d)" % [tr(Game.TESTS[i]), tr(["...", "temiz", "ANOMALİ"][m + 1]), g.room_of(g.assign[i])], 26, c.lightened(0.3))
	var y := p.y + 330
	var s := ""
	match ph:
		Game.NO: s = "Misafir bekleniyor..."
		Game.ARRIVE: s = "Misafir geliyor..."
		Game.DESK: s = tr("Sabır: %d sn") % maxi(0, int(g.v[5] - g.v[4]))
		Game.BOARD: s = "BİNİYOR! Eşikteyken kapıyı\nkapatırsan ezilir."
		Game.RIDE: s = "YUKARI ÇIKIYOR...\nAnomaliyse FLAŞ çek!"
		Game.LEAVE: s = "Misafir gidiyor."
	if g.opr[0] == 1: s = "Asansörcü hasta!\nKafasına dikkat et."
	elif g.opr[0] == 2: s = "ASANSÖRCÜ DÖNÜŞTÜ!\nHEMEN FLAŞ ÇEK!"
	for l in tr(s).split("\n"):
		txt(over, Vector2(x, y), l, 24, Color("ffe9c0"))
		y += 26
	txt(over, Vector2(x, y + 4), tr("Flaş: ") + (tr("HAZIR") if g.flash_cd <= 0 else tr("%d sn") % ceili(g.flash_cd)), 26, Color("b0e0ff") if g.flash_cd <= 0 else Color("707a80"))
	if ph == Game.BOARD and g.v[4] >= Game.DOORWAY[0] and g.v[4] <= Game.DOORWAY[1]: txt(over, p + Vector2(0, 120), "EŞİKTE!", 60, Color("ff5040"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 330)

func _draw_test(r: Rect2) -> void:
	var p := r.position
	var a := Rect2(p + Vector2(14, 14), Vector2(r.size.x - 250, r.size.y - 92))
	txt(frame, p + Vector2(28, 48), "TEST: " + tr(Game.TESTS[test_i]), 36, Color("ffd070"))
	if g.phase() != Game.DESK:
		txt(frame, Vector2(a.position.x, a.get_center().y), "Lobide test edilecek misafir yok", 34, Color("6a9a7c"), HORIZONTAL_ALIGNMENT_CENTER, a.size.x)
		return
	txt(frame, p + Vector2(a.size.x - 180, 46), tr("Sabır %d sn") % maxi(0, int(g.v[5] - g.v[4])), 28, Color("ffe9c0"))
	var bad: bool = g.v[2] & (1 << test_i) != 0
	var vr: int = g.v[0]
	var c := a.get_center() + Vector2(0, 20)
	match test_i:
		0: _t_record(a)
		1: _t_pulse(a, bad)
		2: _t_eye(c, bad, vr)
		3: _t_voice(a, bad, vr)
		4: _t_heat(c, bad, vr)
		5: _t_xray(c, bad, vr)
	if g.marks[test_i] >= 0: txt(frame, Vector2(a.position.x, a.end.y - 8), tr("KARAR: ") + tr(["TEMİZ", "ANOMALİ"][g.marks[test_i]]), 34, [Color("60ff80"), Color("ff5040")][g.marks[test_i]], HORIZONTAL_ALIGNMENT_CENTER, a.size.x)

func _t_record(a: Rect2) -> void:
	var h := a.size.y - 76
	var w := h * 0.48
	for i in 2:
		var x := a.position.x + a.size.x * (0.27 + 0.46 * i)
		var b := Rect2(x - w * 0.72, a.position.y + 44, w * 1.44, h)
		frame.draw_rect(b, Color("c8bc9c") if i == 0 else Color("76877a"))
		frame.draw_rect(b, Color("4a3c28") if i == 0 else Color("2c3a30"), false, 6)
		frame.draw_texture_rect(Pix.tex(g.v[6], 0 if i == 0 else g.v[7]), Rect2(x - w / 2, b.position.y + 8, w, h - 16), false)
		txt(frame, Vector2(b.position.x, b.end.y + 26), tr("OTEL KAYDI: ") + tr(Pix.NAMES[g.v[6]]) if i == 0 else "LOBİDEKİ", 24, Color("ffe9c0"), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)

func _t_pulse(a: Rect2, _bad: bool) -> void:
	var t := Cfg.ms() / 1000.0
	var y0 := a.get_center().y + 10
	for i in 12: frame.draw_line(Vector2(a.position.x, a.position.y + 50 + i * 30), Vector2(a.end.x, a.position.y + 50 + i * 30), Color(0.2, 0.6, 0.4, 0.16))
	var pv := Vector2.ZERO
	var flat: bool = g.v[2] & 2 != 0 and (g.v[0] / 7) % 3 == 0
	var irr: bool = g.v[2] & 2 != 0 and (g.v[0] / 7) % 3 == 2
	var per: float = 0.24 if g.v[2] & 2 and not irr else 60.0 / (62 + g.v[0] % 30)
	for i in int(a.size.x / 4):
		var s := t - (a.size.x / 4 - i) * 0.016
		var u: float = fposmod(s, per) / per
		if irr:
			var q := fposmod(s, 5.1)
			u = 1.0
			for k in [0.0, 0.25, 1.75, 2.1, 3.0]: if q >= k and q < k + 0.6: u = (q - k) / 0.8
		var y := 0.0
		if not flat:
			y = -14 * exp(-pow((u - 0.1) / 0.04, 2)) + 20 * exp(-pow((u - 0.2) / 0.012, 2)) - 130 * exp(-pow((u - 0.24) / 0.016, 2)) + 40 * exp(-pow((u - 0.28) / 0.014, 2)) - 26 * exp(-pow((u - 0.5) / 0.07, 2))
			if irr: y *= 0.6 + 0.7 * sin(floorf(s * 1.3) * 7)
		else: y = sin(s * 40) * 1.5
		var n := Vector2(a.position.x + i * 4, y0 + roundf(y / 4) * 4)
		if i > 0: frame.draw_line(pv, n, INK, 4)
		pv = n
	var bpm := "0" if flat else ("~%d" % (int(t * 3) * 37 % 160 + 20) if irr else str(int(60 / per)))
	txt(frame, a.position + Vector2(20, a.size.y - 16), tr("ATIŞ: %s /dk      normal: 60-95, düzenli") % bpm, 30)

func _pxl(o: Vector2, s: float, x: float, y: float, w: float, h: float, c: Color) -> void: frame.draw_rect(Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s), c)

func _t_eye(c: Vector2, bad: bool, vr: int) -> void:
	var s := 9.0
	var iris: Color = [Color("4a8ab8"), Color("8a5a30"), Color("5a9a54"), Color("7a7a88")][vr % 4]
	var kind := (vr / 11) % 3
	var base := 5.0
	var rad := lerpf(base, 2.0, pupil)
	if bad: rad = [lerpf(base, 8.5, pupil), base, base][kind]
	for y in range(-17, 18):
		for x in range(-30, 31):
			var lid := 16.0 * sqrt(maxf(0, 1 - pow(x / 30.0, 2))) - (0 if y < 0 else 2)
			if absf(y) > lid: continue
			var q := Vector2(x, y).length()
			var col := Color("d8d4c4") if q < 24 else Color("b0a49a")
			if absf(y) > lid - 1.5: col = Color("3a2420")
			elif q < 12: col = iris if (x + y) % 3 else iris.darkened(0.25)
			if q >= 10.5 and q < 12: col = iris.darkened(0.6)
			var pq := q
			if bad and kind == 1: pq = Vector2(x * 3.2, y * 0.55).length()
			if q < 11 and pq < rad: col = Color("060406")
			if light_on: col = col.lightened(0.16)
			elif q < 12 and x in range(-6, -3) and y in range(-7, -4): col = Color.WHITE
			if (x * 7 + y * 13) % 41 == 0 and q > 14: col = Color("a03a34")
			_pxl(c, s, x, y - 1, 1, 1, col)
	txt(frame, c + Vector2(-380, 188), "Işık tutunca göz bebeği yuvarlak kalmalı ve KÜÇÜLMELİ", 27, INK, HORIZONTAL_ALIGNMENT_CENTER, 760)

func _t_voice(a: Rect2, bad: bool, vr: int) -> void:
	var n := 64
	var w := (a.size.x - 40) / n
	var y0 := a.get_center().y + 20
	for i in n:
		var u := float(i) / n
		var h := 5.0
		if ask_t >= 0 and u < ask_t / ask_len:
			h = 26 + 95 * absf(sin(u * 23 + vr % 9)) * sin(u * PI)
			if bad: h = 30 + 150 * fposmod(sin(i * 91.7 + vr % 100) * 4375.5, 1.0)
			h *= 0.85 + 0.2 * randf() if ask_t < ask_len + 0.2 else 1.0
		h = roundf(h / 6) * 6
		var col := INK if h < 130 else Color("ff6050")
		frame.draw_rect(Rect2(a.position.x + 20 + i * w, y0 - h, w - 3, h), col)
		var h2 := h if not bad or ask_t < 0 else 30 + 110 * fposmod(sin(i * 37.1) * 953.1, 1.0) * float(u < ask_t / ask_len)
		frame.draw_rect(Rect2(a.position.x + 20 + i * w, y0, w - 3, h2), col.darkened(0.35))
	var q: String = ["Adınız nedir?", "Kaç gece kalacaksınız?", "Yolculuk nasıldı?", "Bavulunuzda ne var?"][vr % 4]
	txt(frame, Vector2(a.position.x, a.position.y + 78), ("\"%s\"" % tr(q)) if ask_t >= 0 else "Soru sor ve sesi dinle", 30, Color("ffe9c0"), HORIZONTAL_ALIGNMENT_CENTER, a.size.x)
	txt(frame, a.position + Vector2(0, a.size.y - 16), "Temiz ses: yumuşak dalga, altı üstüyle aynı", 27, INK, HORIZONTAL_ALIGNMENT_CENTER, a.size.x)

func _t_heat(c: Vector2, bad: bool, vr: int) -> void:
	var im := Pix.tex(g.v[6]).get_image()
	var s := (rect().size.y - 160) / 100.0
	var o := c - Vector2(24, 50) * s
	var kind := (vr / 13) % 3
	var ramp := [Color("0a0a30"), Color("2a1a80"), Color("8a20a0"), Color("e04040"), Color("ffa020"), Color("fff080")]
	var tt := int(Cfg.ms() / 160)
	for y in range(0, 100, 2):
		for x in range(0, 48, 2):
			var h := 0.06
			if im.get_pixel(x * 4 / 3, y * 34 / 25).a > 0 or im.get_pixel((x + 1) * 4 / 3, (y + 1) * 34 / 25).a > 0:
				h = 0.62 + 0.3 * exp(-Vector2((x - 24) / 8.0, (y - 42) / 14.0).length_squared()) + 0.2 * exp(-Vector2((x - 24) / 6.0, (y - 21) / 6.0).length_squared()) - maxf(0, y - 62) * 0.006
				if bad:
					match kind:
						0: h = 0.2 + 0.05 * sin(y * 0.4)
						1: h -= 0.9 * exp(-Vector2((x - 24) / 7.0, (y - 42) / 9.0).length_squared())
						2: h = 0.3 + 0.7 * exp(-Vector2((x - 24) / 3.0, (y - 64) / 5.0).length_squared()) + 0.6 * exp(-Vector2((x - 24) / 3.0, (y - 48) / 3.0).length_squared())
			h += 0.05 * fposmod(sin(x * 12.9 + y * 78.2 + tt) * 437.5, 1.0)
			frame.draw_rect(Rect2(o + Vector2(x, y) * s, Vector2(2, 2) * s + Vector2.ONE * 0.5), ramp[clampi(int(h * 6), 0, 5)])
	for i in 6: frame.draw_rect(Rect2(c + Vector2(220, 120 - i * 40), Vector2(26, 40)), ramp[i])
	txt(frame, c + Vector2(256, -66), "SICAK", 24, Color("fff080"))
	txt(frame, c + Vector2(256, 156), "SOĞUK", 24, Color("8a80ff"))
	for i in 3: txt(frame, c + Vector2(-385, -20 + i * 28), ["Temiz misafirin", "göğsü ve başı", "SICAK olmalı"][i], 27)

func _t_xray(c: Vector2, bad: bool, vr: int) -> void:
	var s := (rect().size.y - 160) / 100.0
	var o := c - Vector2(24, 50) * s
	var kind := (vr / 17) % 4
	var bone := Color("c8f0ff")
	var lim := scan * 100
	_pxl(o, s, -4, 0, 56, 100, Color("06121c"))
	if scan <= 0:
		txt(frame, Vector2(o.x - 40, c.y), "TARA'ya bas", 34, Color("80c0e0"), HORIZONTAL_ALIGNMENT_CENTER, 48 * s + 80)
		return
	var im := Pix.tex(g.v[6]).get_image()
	for y in int(lim): for x in 48: if im.get_pixel(x * 4 / 3, y * 34 / 25).a > 0 and (x + y) % 2 == 0: _pxl(o, s, x, y, 1, 1, Color("16384c"))
	var L := func(x0: float, y0: float, x1: float, y1: float, w := 1.6) -> void:
		var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
		for i in n + 1:
			var q := Vector2(x0, y0).lerp(Vector2(x1, y1), float(i) / n)
			if q.y < lim: _pxl(o, s, q.x - w / 2, q.y, w, 1, bone)
	for y in range(12, 25): for x in range(18, 31): if y < lim and Vector2((x - 24) / 6.0, (y - 18) / 6.8).length() < 1: _pxl(o, s, x, y, 1, 1, bone)
	for e in [[20, 17, 3, 3], [25, 17, 3, 3], [23, 21, 2, 2]]: if lim > 22: _pxl(o, s, e[0], e[1], e[2], e[3], Color("06121c"))
	L.call(24, 25, 24, 58, 2.0)
	for i in 6:
		var y := 33 + i * 3.4
		L.call(24, y, 17 + i * 0.4, y + 1.6, 1.0)
		L.call(24, y, 31 - i * 0.4, y + 1.6, 1.0)
	L.call(15, 31, 33, 31)
	for e in [-1, 1]:
		L.call(24 + e * 9, 31, 24 + e * 12, 45)
		L.call(24 + e * 12, 45, 24 + e * 12, 57, 1.2)
		for k in 3: L.call(24 + e * 12 + k - 1, 58, 24 + e * 12 + (k - 1) * 1.6, 62 + (10 if bad and kind == 2 else 0), 0.7)
		L.call(24, 57, 24 + e * 5, 60, 2.4)
		L.call(24 + e * 4, 60, 24 + e * 4, 77)
		L.call(24 + e * 4, 78, 24 + e * 4, 95, 1.3)
	if bad:
		match kind:
			0:
				for k in 7:
					L.call(18 + k * 2, 52, 18 + k * 2, 54.5 + (k % 2), 1.1)
					L.call(18 + k * 2, 59, 18 + k * 2, 57.0 - (k % 2), 1.1)
			1:
				L.call(28, 26, 30, 58, 2.0)
				L.call(20, 26, 18, 58, 2.0)
			3:
				for y in range(41, 51): for x in range(19, 30): if y < lim and Vector2((x - 24) / 5.0, (y - 46) / 5.0).length() < 1: _pxl(o, s, x, y, 1, 1, bone)
				for e in [[21, 45, 2, 2], [25, 45, 2, 2], [22, 48, 5, 1]]: if lim > 50: _pxl(o, s, e[0], e[1], e[2], e[3], Color("06121c"))
	if scan < 1: _pxl(o, s, -4, lim, 56, 1, Color("60ffff"))
	for i in 4: txt(frame, c + Vector2(-385, -30 + i * 28), ["1 kafatası,", "1 omurga,", "kısa parmaklar,", "karında kemik YOK"][i], 27)

## Kat planı: kim hangi odada, kapılar
func _draw_visit(r: Rect2) -> void:
	txt(frame, r.position + Vector2(28, 48), "ODALAR", 36, Color("ffd070"))
	for i in g.order.size():
		var b := Rect2(r.position + Vector2(24 + (i % 3) * 258, 72 + (i / 3) * 216), Vector2(246, 202))
		var id: int = g.order[i]
		var c: Color = Cfg.COLORS[Net.players[id][1]] if Net.players.has(id) else Color.GRAY
		frame.draw_rect(b, c.darkened(0.78))
		frame.draw_rect(b, Color("ffe060") if i == g.my_loc() else c.darkened(0.3), false, 5)
		txt(frame, b.position + Vector2(12, 30), tr("ODA %d - %s") % [i + 1, g.pname(id)], 26, c.lightened(0.45))
		var cl: bool = g.pl[id][1] == 1 or id == g.pilot()
		txt(frame, b.position + Vector2(12, 192), "kapı kapalı" if cl else "kapı açık", 24, Color("ff8070") if cl else Color("80ffa0"))
		var k := 0
		for q in g.order:
			if g.room_at(q) != i or not g.alive(q): continue
			var qc: Color = Cfg.COLORS[Net.players[q][1]] if Net.players.has(q) else Color.GRAY
			frame.draw_texture_rect_region(Pix.staff(6, qc), Rect2(b.position + Vector2(10 + (k % 3) * 76, 40 + (k / 3) * 58), Vector2(80, 112) * (1.0 if g.in_room(i).size() <= 3 else 0.55)), Rect2(18, 8, 28, 39))
			k += 1
	txt(frame, Vector2(r.position.x, r.end.y - 18), "Kapısı açık odalara gidebilirsin. Aynı odada mikrofonla konuşulur.", 25, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 220)

# ---------- çevirmeli kadran ----------
const STOP := 0.9
func _dial_c() -> Vector2: return rect().position + Vector2(300, 215)
func _hole(i: int) -> float: return STOP - 0.42 - (i if i > 0 else 10) * 0.505

func _draw_phone(r: Rect2) -> void:
	var c := _dial_c()
	var ph := g.phone
	frame.draw_circle(c, 206, Color("1c1618"))
	frame.draw_arc(c, 204, 0, TAU, 40, Color("6a5a50"), 5)
	frame.draw_circle(c, 190, Color("d8ceb4"))
	for i in 10: txt(frame, c + Vector2.from_angle(_hole(i)) * 145 + Vector2(-9, 13), str(i), 42, Color("2a1c18"))
	for i in 10:
		var hc := c + Vector2.from_angle(_hole(i) + dial_rot) * 145
		frame.draw_arc(hc, 33, 0, TAU, 20, Color("a07c3c"), 12)
	frame.draw_arc(c, 184, 0, TAU, 40, Color("a07c3c"), 12)
	frame.draw_circle(c, 104, Color("a07c3c"))
	frame.draw_circle(c, 92, Color("c09a50"))
	frame.draw_circle(c, 62, Color("e8e0cc"))
	txt(frame, c + Vector2(-60, 4), "ODA", 26, Color("4a3428"), HORIZONTAL_ALIGNMENT_CENTER, 120)
	txt(frame, c + Vector2(-60, 34), str(g.my_room + 1), 40, Color("a02820"), HORIZONTAL_ALIGNMENT_CENTER, 120)
	var sd := Vector2.from_angle(STOP)
	frame.draw_line(c + sd * 200, c + Vector2.from_angle(STOP - 0.08) * 118, Color("d8dce0"), 10)
	var x := r.position.x + 535
	var y := r.position.y + 44
	txt(frame, Vector2(x, y), "ODA REHBERİ", 32, Color("ffd070"))
	if ph.state != Phone.TALK:
		_duties(frame, Vector2(x, y + 40))
		txt(frame, Vector2(x, y + 50 + g.order.size() * 36), "0  SANTRAL (herkesi arar)", 27, Color("e8e0cc"))
	else:
		txt(frame, Vector2(x, y + 40), "Hatta:", 26)
		for i in ph.peers.size(): txt(frame, Vector2(x, y + 72 + i * 32), g.pname(ph.peers[i]), 30, Color("80ffa0"))
		frame.draw_rect(Rect2(x, y + 250, 210, 16), Color("16281e"))
		frame.draw_rect(Rect2(x, y + 250, 210 * clampf(ph.voice.level * 2, 0, 1), 16), INK)
		txt(frame, Vector2(x, y + 240), "Mikrofonun", 22)
	var s: String = ph.note
	match ph.state:
		Phone.IDLE: if s == "": s = "Numarayı tut, durdurucuya kadar çevir ve bırak"
		Phone.RINGING: s = g.pname(ph.from) + tr(" arıyor!")
	if ph.said_t > 0: s = "\"%s\"" % ph.said
	txt(frame, Vector2(r.position.x, r.end.y - 84), s, 28, Color("ffe9c0"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 240)

func _frame_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not rect().grow(16).has_point(e.position):
		close()
		return
	if panel != "phone" or g.phone.state != Phone.IDLE: return
	var c := _dial_c()
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and dial_n < 0 and dial_rot == 0:
			for i in 10:
				if e.position.distance_to(c + Vector2.from_angle(_hole(i)) * 145) < 38:
					dial_n = i
					grab = (e.position - c).angle()
					dial_hit = false
					dial_auto = false
		elif not e.pressed and dial_n >= 0 and not dial_auto:
			if dial_rot < 0.12: dial_auto = true  # kısa dokunuş: kendisi çevirir
			else: _release()
	elif e is InputEventMouseMotion and dial_n >= 0 and not dial_auto:
		var na: float = (e.position - c).angle()
		var dl := angle_difference(grab, na)
		grab = na
		var mx := STOP - 0.3 - _hole(dial_n)
		dial_rot = clampf(dial_rot + dl, 0, mx)
		if dial_rot > mx - 0.14: dial_hit = true

func _release() -> void:
	var n := dial_n
	dial_n = -2 - n if dial_hit else -1
	dial_auto = false

func _dial_tick(d: float) -> void:
	if dial_auto and dial_n >= 0:
		var mx := STOP - 0.3 - _hole(dial_n)
		dial_rot = minf(mx, dial_rot + d * 7)
		if dial_rot >= mx:
			dial_hit = true
			_release()
	elif dial_n < 0 and dial_rot > 0:
		dial_rot = maxf(0, dial_rot - d * 4.5)
		if dial_rot == 0 and dial_n <= -2:
			var n := -2 - dial_n
			dial_n = -1
			g.phone.dial(n)
	var tk := int(dial_rot / 0.22)
	if tk != _tick:
		_tick = tk
		Sfx.play("dialtick", 0.8, 1.0 if dial_n >= 0 else 1.3)
