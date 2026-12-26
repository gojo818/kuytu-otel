extends Node
## Uçtan uca test: iki ayrı süreç gerçek ağ üzerinden bir maçı bitirir.
##   godot --headless -- --autotest --role=host|join|solo|shot|vr (--vrsim ile)|xr (OpenXR çalışma zamanı ile) --net=mqtt|lan [--broker=ws://..] --codefile=yol
var a := {}
var main: Node
func _arg(k: String, d := "") -> String: return a.get(k, d)
func fail(m: String) -> void:
	print("TEST FAIL [%s]: %s" % [_arg("role"), m])
	OS.kill(OS.get_process_id())
func wait(f: Callable, sec: float, what: String) -> void:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > sec * 1000:
			fail("zaman aşımı: " + what)
			await get_tree().create_timer(5).timeout
			return
		await get_tree().process_frame
	print("ok [%s] %s" % [_arg("role"), what])
func nap(s: float) -> void: await get_tree().create_timer(s).timeout
func done() -> void:
	print("TEST PASS [%s]" % _arg("role"))
	get_tree().quit(0)

func _ready() -> void:
	main = get_parent()
	for s in OS.get_cmdline_user_args():
		if "=" in s: a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	Cfg.broker = _arg("broker")
	Cfg.player_name = _arg("role")
	Net.closed.connect(func(w: String) -> void: if not _arg("role") in ["shot", "ad"]: fail("kapandı: " + w))
	await nap(0.3)
	match _arg("role"):
		"host": _host()
		"join": _join()
		"solo": _solo()
		"pilot": _pilot()
		"shot": _shots()
		"vr": _vr()
		"xr": _xr()
		"ad": main.add_child(load("res://tools/ad.gd").new())

func _host() -> void:
	if _arg("net") == "lan": Net.host_lan()
	else: Net.host_online()
	await wait(func() -> bool: return Net.in_lobby, 25, "oda açıldı")
	var f := FileAccess.open(_arg("codefile"), FileAccess.WRITE)
	f.store_string(Net.code)
	f.close()
	await wait(func() -> bool: return Net.players.size() == 2, 40, "ikinci oyuncu geldi")
	await nap(1)
	Net.begin_match()
	var g: Game = main.game
	var other: int = g.order[1 - g.my_room]
	# görev seçimi: herkes kendi alır, boş kalan dağıtılır
	if g.stage != Game.PLAN or main.hud.panel != "": print("   (ekran bir kare sonra açılır)")
	await wait(func() -> bool: return main.hud.panel == "plan" and g.assign.count(other) == 4 and other in g.ready_ids, 15, "istemci 4 test seçti ve hazır")
	g.ask("take", 0)
	if g.assign[0] != other: fail("başkasının işi alındı")
	g.ask("take", 6)
	if g.op != Net.my_id: fail("asansör alınamadı")
	await nap(0.3)
	g.ask("ready")
	if g.stage != Game.PLAY or g.assign[4] != Net.my_id or g.assign[5] != Net.my_id: fail("gece başlamadı %s" % [g.assign])
	print("ok [host] görevleri oyuncular dağıttı")
	g.native_t = [0.0, 0.0]
	g.next_t = 9999
	g.opr_at = 9999
	g.phone.voice.muted = true
	await nap(1.5)
	# telefon: çevir, konuş, ses gönder
	g.phone.dial(g.room_of(other))
	await wait(func() -> bool: return g.phone.state == Phone.TALK, 12, "telefon açıldı")
	for k in 20:
		var fr := PackedVector2Array()
		for i in 4800: fr.append(Vector2.ONE * 0.5 * sin(TAU * 440 * (k * 4800 + i) / 48000.0))
		g.phone.voice.feed(fr, 48000)
		await nap(0.05)
	g.phone.say(1)
	await wait(func() -> bool: return g.phone.state == Phone.IDLE, 12, "karşı taraf kapattı")
	# ziyaret: istemci odama gelir, duruşu ve kolları bende görünür, yüz yüze ses telefonsuz geçer
	await wait(func() -> bool: return g.room_at(other) == g.my_room, 12, "misafir oyuncu odamda")
	var av: Avatar = g.avs[other]
	await wait(func() -> bool: return av.fresh > 0 and av.cur.size() == 18, 4, "duruş verisi geldi")
	await nap(0.4)
	var low := av.hand_pos(1).y
	await wait(func() -> bool: return av.hand_pos(1).y > low + 0.5, 6, "el salladığı görüldü")
	if av.global_position.distance_to(g.hotel.room_pos(g.my_room)) > 0.01: fail("avatar yanlış odada")
	for k in 6:
		var fr := PackedVector2Array()
		for i in 4800: fr.append(Vector2.ONE * 0.5 * sin(TAU * 440 * (k * 4800 + i) / 48000.0))
		g.phone.voice.feed(fr, 48000)
		await nap(0.05)
	await wait(func() -> bool: return g.room_at(other) != g.my_room, 10, "misafir oyuncu döndü")
	g.toggle_door()
	await nap(3.2)
	if g.room_at(other) == g.my_room: fail("kapalı kapıdan girdi")
	g.toggle_door()
	# asansörcü dönüşür -> flaşla yok edilir
	g.opr_at = 0
	await wait(func() -> bool: return g.opr[0] == 1, 3, "asansörcü hastalandı")
	g.opr[1] = 6.9
	await wait(func() -> bool: return g.opr[0] == 2 and g.oper.mut == 2, 3, "asansörcü dönüştü")
	g.flash_cd = 0
	var k0 := g.kills
	g.ask("flash")
	if g.opr[0] != 3 or g.kills != k0 + 1: fail("asansörcü yok edilemedi")
	g.flash_cd = 0
	g.opr_at = 9999
	# 1: anomali -> testler -> asansör -> flaş   2: temiz -> odaya   3: anomali -> kapı
	for r in 3:
		g.next_t = 0.1
		await wait(func() -> bool: return not g.v.is_empty(), 5, "misafir %d" % r)
		g.v[1] = int(r != 1)
		g.v[2] = 0 if r == 1 else 0b100010
		g._send_world()
		await wait(func() -> bool: return g.phase() == Game.DESK, 8, "lobide")
		for i in [4, 5]: g.ask("mark", i, int(g.v[2] & (1 << i) != 0))
		await wait(func() -> bool: return not g.marks.has(-1), 12, "6 test tamam " + str(g.marks))
		if g.marks[1] != int(r != 1): fail("istemci testi yanlış geldi")
		g.next_t = 9999
		var k := g.kills
		var gs := g.guests
		g.ask("board")
		if r == 0:
			await wait(func() -> bool: return g.revealed(), 15, "asansörde ortaya çıktı")
			g.ask("flash")
			await wait(func() -> bool: return g.kills == k + 1, 3, "flaşla yok edildi")
		elif r == 1: await wait(func() -> bool: return g.guests == gs + 1, 16, "temiz misafir yerleşti")
		else:
			await wait(func() -> bool: return g.phase() == Game.BOARD and g.v[4] > 2.6, 6, "eşikte")
			g.ask("edoor")
			await wait(func() -> bool: return g.kills == k + 1, 3, "kapıyla yok edildi")
		g.next_t = 9999
	if g.stars != 5: fail("yıldız kaybı")
	# canavar: kapalı kapıda engellenir, açık kapıda öldürür
	g.mons.append([77, 3, other, 0.2, 0])
	await wait(func() -> bool: return g.pl[other][1] == 1, 8, "istemci kapıyı kapattı")
	await wait(func() -> bool: return g.mons[0][4] == 1, 12, "canavar engellendi")
	g.mons = [[78, 4, other, 6.0, 0]]
	g._send_world()
	await wait(func() -> bool: return g.pl[other][0] == 0, 12, "açık kapıda öldü")
	if g.assign.has(other): fail("görevler devredilmedi")
	g.mons.clear()
	g.time = Game.NIGHT - 1
	await wait(func() -> bool: return g.night == 2 and g.stage == Game.PLAN, 5, "ikinci gece")
	if not g.alive(other): fail("ölen geri dönmedi")
	# 2. gece: istemci asansörün içinde pilot, misafiri kendi flaşıyla yok eder
	g.ask("take", 6)
	await wait(func() -> bool: return g.op == other and g.inside == 1 and other in g.ready_ids, 10, "istemci pilotluğu aldı")
	g.ask("ready")
	g.native_t = [0.0, 0.0]
	if g.room_at(other) != g.cabin() or g.pilot() != other: fail("pilot kabinde değil")
	g.next_t = 0.1
	await wait(func() -> bool: return not g.v.is_empty(), 5, "pilota misafir")
	g.v[1] = 1
	g.v[2] = 1
	g.v[3] = Game.DESK
	g.v[4] = 0.0
	g.marks = [1, 0, 0, 0, 0, 0]
	g._send_world()
	var k2 := g.kills
	await wait(func() -> bool: return g.kills == k2 + 1, 25, "pilot flaşla yok etti")
	g.next_t = 9999
	g.night = 5
	g.time = Game.NIGHT - 1
	await wait(func() -> bool: return g.result == 1, 5, "beş gece bitti")
	await nap(1.5)
	Net.end_match()
	await wait(func() -> bool: return main.cur == "lobby" and not Net.in_game, 5, "odaya dönüş")
	await wait(func() -> bool: return Net.players.size() == 1, 15, "ayrılma algılandı")
	done()

func _join() -> void:
	await wait(func() -> bool: return FileAccess.file_exists(_arg("codefile")) and FileAccess.get_file_as_string(_arg("codefile")) != "", 40, "kod alındı")
	if _arg("net") == "lan":
		var hit := []
		Net.lan_found.connect(func(ip: String, _i: String) -> void: hit.append(ip))
		Net.scan_lan(true)
		await wait(func() -> bool: return hit.size() > 0, 6, "yerel oda keşfedildi")
		Net.scan_lan(false)
		Net.join_lan("127.0.0.1")
	else: Net.join_online(FileAccess.get_file_as_string(_arg("codefile")))
	await wait(func() -> bool: return Net.in_game and main.game != null, 30, "maç başladı")
	var g: Game = main.game
	await wait(func() -> bool: return main.hud.panel == "plan" and g.seen_stage == 2, 5, "görev ekranı")
	for i in 4: g.ask("take", i)
	g.ask("ready")
	await wait(func() -> bool: return g.stage == Game.PLAY and main.hud.panel == "", 15, "gece başladı")
	var got := []
	Net.packet.connect(func(_f: int, t: String, d: Variant) -> void: if t == "vo": got.append(d))
	await wait(func() -> bool: return g.phone.state == Phone.RINGING, 12, "telefon çalıyor")
	g.phone.answer()
	await wait(func() -> bool: return got.size() >= 15 and g.phone.said_t > 0, 12, "ses ve söz geldi")
	var pcm := g.phone.voice.decode([got[5][1], got[5][2], got[5][3]])
	var zc := 0
	for i in range(1, pcm.size()): zc += int(pcm[i - 1] < 0 and pcm[i] >= 0)
	if absi(zc - 44) > 2: fail("ses bozuk: %d Hz" % (zc * 10))
	print("   çözülen ses: %d Hz (beklenen 440)" % (zc * 10))
	g.phone.hang()
	await nap(0.5)
	var hr := 1 - g.my_room
	main.hud.action("visit")
	g.ask("go", hr)
	await wait(func() -> bool: return g.my_loc() == hr and g.near_ids().size() == 1, 5, "karşı odadayım")
	if g.cam.global_position.distance_to(g.hotel.room_pos(hr)) > 3: fail("kamera taşınmadı")
	main.hud.action("test")
	if main.hud.panel == "test": fail("başka odada test açıldı")
	var n0 := got.size()
	await nap(1.2)
	main.hud.action("wave")
	await wait(func() -> bool: return got.size() >= n0 + 3 and g.phone.voice.players.size() == 1, 6, "aynı odada telefonsuz ses")
	await nap(1.0)
	main.hud.action("home")
	await wait(func() -> bool: return g.at_home(), 5, "odama döndüm")
	await nap(1.9)
	g.ask("go", hr)
	await nap(1.0)
	if not g.at_home(): fail("kapalı kapı açıldı")
	await wait(func() -> bool: return g.opr[0] == 3, 15, "asansörcü olayı eşitlendi")
	for r in 3:
		await wait(func() -> bool: return g.phase() == Game.DESK and g.marks.has(-1), 30, "misafir %d testte" % r)
		await nap(0.7)
		for i in g.my_tests(): g.ask("mark", i, int(g.v[2] & (1 << i) != 0))
		await wait(func() -> bool: return g.phase() != Game.DESK, 15, "asansöre gitti")
	await wait(func() -> bool: return g.danger(), 40, "canavar kapımda")
	g.toggle_door()
	await wait(func() -> bool: return not g.danger(), 12, "kapı tuttu")
	g.toggle_door()
	await wait(func() -> bool: return not g.me_alive(), 15, "öldüm")
	await wait(func() -> bool: return g.night == 2 and g.stage == Game.PLAN and g.me_alive(), 10, "yeni gecede geri döndüm")
	await wait(func() -> bool: return g.op == 0, 6, "asansör boşaldı")
	g.ask("take", 6)
	g.ask("inside", 1)
	g.ask("ready")
	await wait(func() -> bool: return g.is_pilot() and g.my_loc() == g.cabin() and g.stage == Game.PLAY, 8, "asansörün içindeyim")
	if g.cam.global_position.distance_to(Hotel.CAB) > 3.5: fail("kamera kabinde değil")
	await wait(func() -> bool: return g.phase() == Game.DESK and not g.marks.has(-1), 10, "misafir hazır")
	g.ask("board")
	await wait(func() -> bool: return g.revealed(), 15, "kafası yanımda açıldı")
	main.hud.action("flash")
	await wait(func() -> bool: return g.result == 1, 15, "beş gece")
	await wait(func() -> bool: return main.cur == "lobby", 10, "odaya dönüş")
	Net.leave()
	await nap(0.5)
	done()

## Dağıtım kuralları + bot ile tam gece dengesi (hızlandırılmış)
func _solo() -> void:
	var g := Game.new()
	for n in range(1, 7):
		for k in 50:
			g.order = range(1, n + 1)
			g._first_assign()
			var cnt := g.order.map(func(i: int) -> int: return g.assign.count(i))
			if n >= 3 and (g.assign.count(g.op) != 0 or cnt.count(0) != 1): fail("dağıtım %d %s" % [n, cnt])
			if cnt.reduce(func(a: int, b: int) -> int: return a + b) != 6: fail("6 test değil")
	print("ok [solo] görev dağıtımı 1-6 kişi")
	g.free()
	await _bots([0, 1])
	done()

## Tek kişi, asansörün içinde: geç kalan ölür, gece yeniden oynanır, iyi oynayan 5 geceyi bitirir
func _pilot() -> void:
	Net.start_solo()
	var g: Game = main.game
	g.ask("inside", 1)
	g.ask("ready")
	await wait(func() -> bool: return g.is_pilot() and g.stage == Game.PLAY, 2, "tek başına pilot")
	g.native_t = [0.0, 0.0]
	g.next_t = 0.1
	g.speed = 6
	await wait(func() -> bool: return g.phase() == Game.DESK, 4, "misafir")
	g.v[1] = 1
	for i in 6: g.ask("mark", i, 0)
	g.ask("board")
	await wait(func() -> bool: return not g.me_alive() and g.result == 2, 6, "geç kalan pilot öldü")
	await wait(func() -> bool: return is_instance_valid(main.end_box), 2, "sonuç ekranı")
	g.retry()
	await get_tree().process_frame
	await get_tree().process_frame
	if g.result != 0 or main.hud.ended or not g.me_alive() or main.hud.panel != "plan" or g.night != 1: fail("gece yeniden başlamadı")
	print("ok [pilot] gece yeniden oynanıyor")
	g.ask("ready")
	g.mons = [[5, 4, Net.my_id, 60.0, 0]]
	g.ask("flash")
	if g.mons[0][1] != 1: fail("kapıdaki canavar kaçmadı")
	print("ok [pilot] flaş kapıdaki canavarı kaçırdı")
	await _bots([2])
	done()

## bot 0: hiçbir şey yapmaz, ölmeli/kovulmalı. 1: odadan, 2: asansörün içinden iyi oynar, 5 geceyi bitirmeli
func _bots(which: Array) -> void:
	for bot in which:
		Net.start_solo()
		var g: Game = main.game
		var seen := 0
		g.speed = 24
		var t0 := Time.get_ticks_msec()
		while g.result == 0:
			if g.stage == Game.PLAN:
				if g.night != seen: print("   bot %d: gece %d, yıldız %d, yok edilen %d" % [bot, g.night, g.stars, g.kills])
				seen = g.night
				if g.inside != int(bot == 2): g.ask("inside", int(bot == 2))
				g.ask("ready")
			if Time.get_ticks_msec() - t0 > 95000: fail("gece bitmedi")
			await get_tree().process_frame
			if bot == 0: continue
			var dg := g.danger()
			if dg != (g.pl[Net.my_id][1] == 1) and not (bot == 2 and g.phase() in [Game.BOARD, Game.RIDE]): g.toggle_door()
			if g.opr[0] == 2 and g.flash_cd <= 0: g.ask("flash")
			if g.phase() == Game.DESK and g.v[4] > 25:
				for i in 6: if g.marks[i] < 0: g.ask("mark", i, int(g.v[2] & (1 << i) != 0))
				g.ask("reject" if g.marks.has(1) and bot == 1 else "board")
			if g.revealed() and g.flash_cd <= 0: g.ask("flash")
		print("   bot %d: sonuç %d, saat %.1f, yıldız %d, misafir %d, enerji %.0f" % [bot, g.result, g.time / 60, g.stars, g.guests, g.power()])
		if (g.result == 1) != (bot >= 1): fail("denge: bot %d" % bot)
		await nap(0.2)

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_arg("out") + "/" + n + ".png")

func _shots() -> void:
	await nap(1.2)
	await _snap("01_menu")
	main._help()
	await nap(0.2)
	await _snap("01b_yardim")
	Net.start_solo()
	var g: Game = main.game
	var h: Hud = main.hud
	await nap(0.3)
	await _snap("01c_gorev")
	g.ask("ready")
	g.native_t = [0.0, 0.0]
	g.opr_at = 9999
	g.next_t = 0.1
	await nap(1.0)
	await _snap("02_oda")
	h.intro = 0
	g.v[1] = 1
	g.v[2] = 63
	g.v[6] = int(_arg("ch", "4"))
	g.v[7] = Pix.ARM
	g.guest_seed = -1
	await wait(func() -> bool: return g.phase() == Game.DESK, 8, "lobi")
	h.open("cam")
	await nap(0.8)
	await _snap("03_lobi")
	h.close()
	h.open("test")
	for i in 6:
		h._pick_test(i)
		if i == 2: h.light_on = true
		if i == 3: h._ask_voice()
		if i == 5: h.scan = 0.9
		await nap(1.0 if i == 3 else 0.5)
		await _snap("1%d_test" % i)
	h.close()
	for i in 6: g.ask("mark", i, int(i % 2 == 0))
	h.open("elev")
	await nap(0.5)
	g.ask("board")
	await nap(3.0)
	await _snap("21_esik")
	g.v[4] = 4.1
	await wait(func() -> bool: return g.phase() == Game.RIDE and g.v[4] > g.reveal_t() - 0.6, 8, "biniyor")
	await _snap("22_sisme")
	await wait(func() -> bool: return g.revealed(), 8, "patladı")
	await nap(0.4)
	await _snap("22_yuz")
	h.close()
	g.v = []
	g.next_t = 9999
	h.open("elev")
	g.opr = [2, 0.0]
	await nap(0.5)
	await _snap("23_asansorcu")
	g.opr = [0, 0.0]
	h.close()
	g.mons = [[1, 4, Net.my_id, 60.0, 0], [2, 3, Net.my_id, 60.0, 0], [3, 0, Net.my_id, 60.0, 0], [4, 1, Net.my_id, 60.0, 0]]
	g.tyaw = 1.2
	await nap(1.0)
	await _snap("24_kapi")
	h.open("cam")
	for i in [2, 4, 5]:
		g.set_feed(i)
		await nap(0.5)
		await _snap("3%d_cam" % i)
	h.close()
	g._on_event("dead", Net.my_id)
	await nap(0.8)
	await _snap("41_olum")
	main._quit_match()
	# üç kişilik sahte oda: ziyaret ekranı ve avatarlar
	await nap(0.3)
	Net.start_solo()
	g = main.game
	Net.in_game = false
	Net.players = {Net.my_id: ["Ada", 0], 900: ["Mert", 1], 901: ["Zoe", 6]}
	main._begin(5)
	g = main.game
	h = main.hud
	g.ask("take", 6)
	g.ask("inside", 1)
	g._plan_request(900, "take", 0)
	g._plan_request(900, "take", 3)
	g._plan_request(901, "take", 1)
	g._plan_request(901, "ready", 0)
	await nap(0.3)
	await _snap("60_gorev3")
	g.ask("ready")
	g._start_night()
	g.native_t = [0.0, 0.0]
	h.intro = 0
	g.next_t = 0.1
	await nap(1.5)
	g.v[1] = 1
	g.v[6] = int(_arg("ch", "4"))
	g.guest_seed = -1
	await wait(func() -> bool: return g.phase() == Game.DESK, 8, "pilota misafir")
	await nap(0.5)
	await _snap("61_pilot_lobi")
	g.marks = [1, 0, 0, 0, 0, 0]
	g.ask("board")
	await wait(func() -> bool: return g.revealed(), 15, "pilotun yanında açıldı")
	await nap(0.5)
	await _snap("62_pilot_yuz")
	g.ask("flash")
	await nap(0.1)
	await _snap("63_pilot_flas")
	g.tyaw = 0.7
	await nap(1.2)
	await _snap("64_pilot_masa")
	h.open("elev")
	g.next_t = 9999
	g.mons = [[9, 4, Net.my_id, 60.0, 0]]
	h.close()
	g.tyaw = 0
	await nap(1.0)
	await _snap("65_pilot_canavar")
	g.mons = []
	g._plan(2)
	g.ask("inside", 0)
	g._start_night()
	g.opr_at = 9999
	h.intro = 0
	g.next_t = 9999
	g.native_t = [0.0, 0.0]
	for id in Net.players: if id != Net.my_id: g.pl[id][3] = g.my_room * 8 + (1 if id == 900 else 2)
	g._send_world()
	var o := g.hotel.room_pos(g.my_room)
	var tick := func() -> void:
		var s: Array = Game.SEATS[2]
		var p := Avatar.flat_pose(s[0], s[1], 0.0, false, Time.get_ticks_msec() / 1000.0)
		g.avs[901].pose(p)
		g.avs[901].fresh = 1
		s = Game.SEATS[1]
		p = Avatar.flat_pose(s[0], s[1] - 0.3, 0.1, false, 0)
		for q in [[6, Vector3(-0.75, 1.75, 1.0)], [12, Vector3(-0.8, 1.2, 0.75)]]: for i in 3: p[q[0] + i] = q[1][i]
		p[5] = 0.3
		g.avs[900].pose(p)
		g.avs[900].fresh = 1
	get_tree().process_frame.connect(tick)
	g.tyaw = -0.75
	await nap(1.6)
	await _snap("50_ziyaret_sag")
	g.tyaw = 1.6
	await nap(1.0)
	await _snap("51_ziyaret_sol")
	h.action("visit")
	await nap(0.4)
	await _snap("52_kat")
	h.close()
	g.pl[Net.my_id][3] = 1 * 8 + 1 if g.my_room != 1 else 1
	g._send_world()
	await nap(1.6)
	await _snap("53_baska_oda")
	get_tree().process_frame.disconnect(tick)
	get_tree().quit()

# ---------- VR: lazerle gerçek girdi yolu ----------
var R: VRRig
func _aim_px(p: Vector2, i := 1) -> void:
	R.act = i
	var w := R.quad.global_transform * Vector3((p.x / 1280 - 0.5) * R.W, (0.5 - p.y / 720) * R.W * 720 / 1280, 0)
	_aim_at(w, i)
func _aim_at(w: Vector3, i := 1) -> void:
	var o := R.cam.global_position + R.cam.global_basis * Vector3(0.22 if i == 1 else -0.22, -0.3, -0.35)
	R.act = i
	R.hands_moved = true
	R.hands[i].global_transform = Transform3D(Basis.looking_at(w - o), o)
func _pull(i := 1) -> void:
	await get_tree().process_frame
	R.press(i, "trigger_click")
	await get_tree().process_frame
	R.release(i)
	await nap(0.15)
func _find(n: Node, t: String) -> Button:
	for b in n.find_children("*", "Button", true, false): if b.text.begins_with(t) and b.is_visible_in_tree(): return b
	return null
func _press_btn(t: String, i := 1) -> void:
	var b := _find(main.root, t)
	if b == null: fail("düğme yok: " + t)
	_aim_px(b.get_global_rect().get_center(), i)
	await _pull(i)
func _vsnap(n: String) -> void: if _arg("out") != "" and DisplayServer.get_name() != "headless": await _snap(n)

func _vr() -> void:
	R = main.rig
	if R == null:
		fail("VR kurulmadı")
		return
	R.cam.fov = 80
	_aim_px(Vector2(640, 360))
	await nap(0.8)
	await _vsnap("01_menu")
	await _press_btn("ODAYA KATIL")
	await wait(func() -> bool: return R.keys != null, 2, "klavye açıldı")
	for k in ["B", "7", "K", "K"]:
		var kb: Button = null
		for b in R.key_btns: if b.text == k: kb = b
		_aim_px(kb.get_global_rect().get_center())
		await _pull()
	await _vsnap("02_klavye")
	await _press_btn("SİL")
	if R.edit.text != "B7K": fail("klavye: " + R.edit.text)
	print("ok [vr] kod lazerle yazıldı")
	await _press_btn("GERİ")
	await wait(func() -> bool: return main.cur == "menu" and R.keys == null, 2, "klavye kapandı")
	await _press_btn("TEK BAŞINA", 0)
	await wait(func() -> bool: return main.game != null, 2, "sol elle oyun başladı")
	var g: Game = main.game
	var h: Hud = main.hud
	await nap(0.2)
	if h.panel != "plan": fail("görev ekranı yok")
	await _vsnap("02b_gorev")
	await _press_btn("HAZIRIM")
	await wait(func() -> bool: return g.stage == Game.PLAY, 2, "lazerle hazır denildi")
	g.native_t = [0.0, 0.0]
	g.next_t = 0.1
	g.opr_at = 9999
	h.intro = 0
	_aim_at(g.target_pos("cam"))
	var ps := g.my_pose()
	if not Avatar.valid(ps) or Vector3(ps[12], ps[13], ps[14]).distance_to(R.hands[1].global_position - g.hotel.room_pos(0)) > 0.001: fail("el duruşu yanlış")
	print("ok [vr] el ve baş duruşu paketi")
	_aim_at(g.target_pos("cam"))
	await nap(0.8)
	await _vsnap("03_oda")
	for k in ["cam", "test", "phone"]:
		_aim_at(g.target_pos(k))
		await _pull()
		if h.panel != k: fail("%s yerine '%s' açıldı" % [k, h.panel])
		R.press(1, "by_button")
		if h.panel != "": fail("B kapatmadı")
		await nap(0.1)
	print("ok [vr] masadaki cihazlar")
	var hd := R.cam.global_transform
	R.cam.look_at(g.target_pos("door"))
	_aim_at(g.target_pos("door"))
	await _pull()
	await wait(func() -> bool: return g.pl[Net.my_id][1] == 1, 1, "kapı lazerle kapandı")
	await nap(0.3)
	await _vsnap("04_kapi")
	R.press(0, "ax_button")
	await wait(func() -> bool: return g.pl[Net.my_id][1] == 0, 1, "kapı A ile açıldı")
	R.cam.global_transform = hd
	g.v[1] = 1
	g.v[2] = 63
	g.v[6] = 4
	g.v[7] = Pix.ARM
	g.guest_seed = -1
	await wait(func() -> bool: return g.phase() == Game.DESK, 8, "misafir lobide")
	_aim_at(g.target_pos("test"))
	await _pull()
	await nap(0.4)
	await _vsnap("05_test")
	var ti := h.test_i
	await _press_btn("ANOMALİ")
	if g.marks[ti] != 1: fail("işaret gitmedi")
	print("ok [vr] test işaretlendi")
	R.press(1, "by_button")
	await nap(0.1)
	await _press_btn("TELEFON")
	await nap(0.2)
	# kadranı lazerle çevir: 2 deliğinden dayanağa sürükle
	var c := h._dial_c()
	var a0 := h._hole(2)
	_aim_px(c + Vector2.from_angle(a0) * 145.0)
	await get_tree().process_frame
	R.press(1, "trigger_click")
	if h.dial_n != 2: fail("kadran tutulmadı: %d" % h.dial_n)
	for s in 40:
		_aim_px(c + Vector2.from_angle(a0 + (h.STOP - a0 + 0.1) * (s + 1) / 40.0) * 145.0)
		await get_tree().process_frame
		if s == 20: await _vsnap("06_telefon")
	if not h.dial_hit: fail("kadran dayanağa varmadı")
	R.release(1)
	print("ok [vr] kadran elle çevrildi")
	h.close()
	for i in 6: g.ask("mark", i, 1)
	await nap(0.1)
	await _press_btn("ASANSÖR")
	await nap(0.1)
	await _press_btn("ASANSÖRE AL")
	await nap(4.6)
	await _vsnap("07_asansor")
	await wait(func() -> bool: return g.revealed(), 6, "asansörde ortaya çıktı")
	R.press(1, "grip_click")
	await wait(func() -> bool: return g.kills == 1, 2, "yan tuşla flaş")
	h.close()
	# asansörün içinde pilot: elde fotoğraf makinesi, yan tuş flaş
	g._plan(2)
	await nap(0.2)
	await _press_btn("PİLOT")
	await _press_btn("HAZIRIM")
	await wait(func() -> bool: return g.is_pilot() and g.stage == Game.PLAY and h.panel == "", 2, "lazerle pilot olundu")
	h.intro = 0
	g.native_t = [0.0, 0.0]
	g.next_t = 0.1
	await nap(0.6)
	for k in ["cam", "test", "elev", "phone"]:
		R.cam.look_at(g.target_pos(k))
		_aim_at(g.target_pos(k))
		await _pull()
		if h.panel != k: fail("kabinde %s yerine '%s' açıldı" % [k, h.panel])
		R.press(1, "by_button")
		await nap(0.1)
	R.cam.global_transform = Transform3D(Basis.looking_at(Vector3.LEFT), g.hotel.room_pos(g.cabin()) + Game.CAB_SEAT[0])
	await wait(func() -> bool: return g.phase() == Game.DESK, 8, "pilota misafir")
	g.v[1] = 1
	for i in 6: g.ask("mark", i, 1)
	g.ask("board")
	await wait(func() -> bool: return g.revealed(), 14, "pilotun yanında açıldı")
	_aim_at(g.hotel.room_pos(g.cabin()) + Vector3(0.3, 1.2, 0.1))
	await nap(0.3)
	await _vsnap("07b_pilot")
	R.press(1, "grip_click")
	await wait(func() -> bool: return g.kills == 2, 2, "pilot yan tuşla flaş çekti")
	g._plan(3)
	g.ask("inside", 0)
	g.ask("ready")
	await nap(0.3)
	R.cam.global_transform = hd
	g.native_t = [0.0, 0.0]
	g.opr_at = 9999
	g.next_t = 9999
	g.mons = [[1, 4, Net.my_id, 60.0, 0]]
	R.cam.look_at(g.target_pos("door") + Vector3(0, 0, 0.6))
	_aim_at(g.target_pos("door"))
	await nap(0.6)
	await _vsnap("08_canavar")
	R.cam.global_transform = hd
	g._on_event("dead", Net.my_id)
	await nap(0.8)
	await _vsnap("09_olum")
	R.press(0, "menu_button")
	await wait(func() -> bool: return g.paused_ui, 1, "menü tuşu")
	await nap(1.5)
	await _press_btn("OYUNDAN")
	await wait(func() -> bool: return main.game == null and main.cur == "menu", 2, "menüye dönüş")
	done()

# ---------- gerçek OpenXR oturumu (ör. Monado sanal başlığı) ----------
func _eyes(n: String) -> void:
	await RenderingServer.frame_post_draw
	var t := RenderingServer.viewport_get_texture(get_viewport().get_viewport_rid())
	for i in 2:
		var im := RenderingServer.texture_2d_layer_get(t, i)
		if im == null: print("   göz görüntüsü okunamadı")
		else: im.save_png("%s/%s_goz%d.png" % [_arg("out"), n, i])
func _xr() -> void:
	R = main.rig
	if R == null or Cfg.vrsim or not get_viewport().use_xr:
		fail("OpenXR oturumu yok")
		return
	await wait(func() -> bool: return R.centered >= 0.6, 25, "baş izleniyor ve ortalandı")
	print("   baş-yer farkı %.2f m" % R.cam.global_position.distance_to(R.home.origin))
	if R.cam.global_position.distance_to(R.home.origin) > 0.6: fail("ortalama bozuk")
	await _eyes("menu")
	Net.start_solo()
	main.hud.intro = 0
	await nap(3)
	if R.cam.global_position.distance_to(R.home.origin) > 0.6: fail("odada konum bozuk")
	await _eyes("oda")
	main.hud.open("test") if main.game.phase() == Game.DESK else main.hud.open("cam")
	await nap(2)
	await _eyes("panel")
	done()
