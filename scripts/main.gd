extends Node
## Menü, oda ekranı, ayarlar ve maç geçişleri
var view := TextureRect.new()
var back := ColorRect.new()
var vp := SubViewport.new()
var ui := CanvasLayer.new()
var root := Control.new()
var screen: Control
var hud: Hud
var game: Game
var bg: Node3D
var bg_cam: Camera3D
var bg_mon: Actor
var bg_lamp: OmniLight3D
var end_box: VBoxContainer
var pause_box: Control
var pause_btn: Button
var post := ShaderMaterial.new()
var status_l: Label
var lobby_box: VBoxContainer
var lan_list: VBoxContainer
var start_btn: Button
var cur := ""
var drag := -1.0
var rig: VRRig
var world: Node  # 3B sahnenin ekleneceği yer

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	post.shader = load("res://shaders/pixel.gdshader")
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.material = post
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.audio_listener_enable_3d = true
	vp.positional_shadow_atlas_size = 1024
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world = vp
	_init_vr()
	if rig: rig.uivp.add_child(root)
	else:
		add_child(vp)
		view.texture = vp.get_texture()
		var bl := CanvasLayer.new()
		bl.layer = 0
		add_child(bl)
		back.color = Color.BLACK
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bl.add_child(back)
		bl.add_child(view)
		root.resized.connect(_apply_view)
		add_child(ui)
		ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	Net.joined.connect(func() -> void: if not Net.in_game: _lobby())
	Net.lobby_changed.connect(_fill_lobby)
	Net.status.connect(func(t: String) -> void: if status_l: status_l.text = t)
	Net.closed.connect(func(w: String) -> void:
		_end_game()
		_menu(w))
	Net.match_started.connect(_begin)
	Net.match_ended.connect(func() -> void:
		_end_game()
		_lobby())
	Net.lan_found.connect(_lan_found)
	_apply_view()
	_menu()
	if "--autotest" in OS.get_cmdline_user_args(): add_child(load("res://tests/autotest.gd").new())

func _init_vr() -> void:
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	Cfg.vrsim = "--vrsim" in OS.get_cmdline_user_args()
	Cfg.vr = Cfg.vrsim or (xr != null and xr.is_initialized())
	if not Cfg.vr: return
	world = Node3D.new()
	add_child(world)
	rig = VRRig.new()
	world.add_child(rig)
	rig.setup(self)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().positional_shadow_atlas_size = 1024
	if Cfg.vrsim: return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().use_xr = true
	xr.pose_recentered.connect(rig.recenter)
	# başlık çıkarılınca / sistem menüsünde tek kişilik oyun dursun
	xr.session_visible.connect(func() -> void: if Net.mode == "solo" and game and not game.paused_ui: _pause())
	xr.session_loss_pending.connect(func() -> void: get_tree().quit())

func _apply_view() -> void:
	if rig:
		var e: Environment = game.hotel.env if game else (bg.get_child(0).env if bg else null)
		if e:
			# düz sürümdeki filtrenin karartması VR'da yok, ışığı kıs
			e.ambient_light_energy = 0.24
			e.tonemap_exposure = 0.3 + 0.5 * Cfg.bright
		return
	# çevre 644 satırla çizilir; "788x644" seçilirse yanlarda siyah şerit kalır
	var s := root.size
	if s.x < 1 or s.y < 1: return
	var h: int = [644, 644, 360, 240][Cfg.res]
	var w := 788 if Cfg.res == 1 else int(h * s.x / s.y)
	vp.size = Vector2i(w, h)
	var k := minf(s.x / w, s.y / h)
	view.size = Vector2(w, h) * k if Cfg.res == 1 else s
	view.position = (s - view.size) / 2
	post.set_shader_parameter("bright", Cfg.bright)

# ---------- arayüz yardımcıları ----------
func _sb(c: Color, b: Color, w := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = b
	s.set_border_width_all(w)
	s.set_content_margin_all(10)
	s.anti_aliasing = false
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://fonts/VT323.ttf")
	t.default_font_size = 32
	var dark := Color(0.04, 0.035, 0.05, 0.86)
	for k in ["Button", "OptionButton"]:
		t.set_stylebox("normal", k, _sb(dark, Color("5b4a44")))
		t.set_stylebox("hover", k, _sb(Color(0.22, 0.06, 0.05, 0.92), Color("d8503a")))
		t.set_stylebox("pressed", k, _sb(Color(0.45, 0.09, 0.06), Color("ffb090")))
		t.set_stylebox("disabled", k, _sb(Color(0.05, 0.05, 0.05, 0.6), Color("332c2a")))
		t.set_stylebox("focus", k, _sb(Color(0, 0, 0, 0), Color("d8503a"), 2))
	t.set_stylebox("normal", "LineEdit", _sb(Color(0, 0, 0, 0.85), Color("7a675c")))
	t.set_stylebox("focus", "LineEdit", _sb(Color(0, 0, 0, 0), Color("ffb060")))
	t.set_stylebox("panel", "PanelContainer", _sb(Color(0.02, 0.02, 0.03, 0.82), Color("3a302c")))
	return t

func _btn(p: Node, t: String, f: Callable, w := 380) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, 54)
	b.pressed.connect(func() -> void:
		Sfx.play("ui")
		f.call())
	p.add_child(b)
	return b

func _lbl(p: Node, t: String, fs := 26, c := Color("e8dcc8")) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", int(fs * 1.22))
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.modulate = c
	p.add_child(l)
	return l

func _edit(p: Node, t: String, ph: String, n: int, w := 380) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.placeholder_text = ph
	e.max_length = n
	e.virtual_keyboard_enabled = not Cfg.vr
	e.custom_minimum_size = Vector2(w, 56)
	p.add_child(e)
	return e

func _open(n: String) -> VBoxContainer:
	if screen: screen.queue_free()
	if n != "lan": Net.scan_lan(false)
	cur = n
	status_l = null
	lobby_box = null
	lan_list = null
	screen = MarginContainer.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]: screen.add_theme_constant_override("margin_" + s, 70)
	for s in ["top", "bottom"]: screen.add_theme_constant_override("margin_" + s, 28)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(screen)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(v)
	return v

func _row(p: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	return h

# ---------- ekranlar ----------
func _menu(err := "") -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Net.leave()
	_make_bg()
	Sfx.stop_tracks()
	Sfx.track("menu", 0.6)
	var v := _open("menu")
	_lbl(v, "DON'T LET THEM UP", 84, Color("ff4a34"))
	_lbl(v, "Her misafir göründüğü kişi değildir.", 24, Color("a89a88"))
	var r := _row(v)
	var nm := _edit(r, Cfg.player_name, "Adın", 14, 270)
	nm.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			Cfg.player_name = t.strip_edges()
			Cfg.save())
	var cb := Button.new()
	cb.custom_minimum_size = Vector2(100, 56)
	var paint := func() -> void:
		for s in ["normal", "hover", "pressed"]: cb.add_theme_stylebox_override(s, _sb(Cfg.COLORS[Cfg.color], Color.WHITE))
	paint.call()
	cb.pressed.connect(func() -> void:
		Cfg.color = (Cfg.color + 1) % Cfg.COLORS.size()
		Cfg.save()
		paint.call()
		Sfx.play("ui"))
	r.add_child(cb)
	_btn(v, "ODA KUR (ÇEVRİMİÇİ)", func() -> void:
		_wait()
		Net.host_online())
	_btn(v, "ODAYA KATIL (KOD)", _join)
	_btn(v, "YEREL AĞ (WI-FI)", _lan)
	_btn(v, "TEK BAŞINA", func() -> void: Net.start_solo())
	var r2 := _row(v)
	_btn(r2, "NASIL OYNANIR", _help, 250)
	_btn(r2, "AYAR", _settings, 120)
	var r3 := _row(v)
	for k in Cfg.LANGS:
		var lb := _btn(r3, Cfg.LANGS[k], func() -> void:
			Cfg.lang = k
			Cfg.save()
			_menu.call_deferred(err), 118)
		lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		lb.add_theme_font_size_override("font_size", 26)
		lb.custom_minimum_size.y = 44
		if k == Cfg.lang: lb.modulate = Color("ffd060")
	if err != "":
		var l := _lbl(v, err, 22, Color("ffb060"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 560

func _wait() -> void:
	var v := _open("wait")
	status_l = _lbl(v, "Bağlanılıyor...", 34)
	_btn(v, "VAZGEÇ", _menu)

func _join() -> void:
	var v := _open("join")
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	_lbl(v, "ODA KODU", 40)
	var e := _edit(v, "", "6 haneli kod", 6)
	e.add_theme_font_size_override("font_size", 44)
	var go := func() -> void:
		var c := e.text
		_wait()
		Net.join_online(c)
	e.text_submitted.connect(func(_t: String) -> void: go.call())
	_btn(v, "KATIL", go)
	_btn(v, "GERİ", _menu)
	e.grab_focus()

func _lan() -> void:
	var v := _open("lan")
	_lbl(v, "YEREL AĞ", 40)
	_lbl(v, "Aynı Wi-Fi'daki PC ve telefonlar birlikte oynar.", 20, Color("a89a88"))
	_btn(v, "ODA KUR", func() -> void: Net.host_lan())
	_lbl(v, "Bulunan odalar:", 22)
	lan_list = VBoxContainer.new()
	v.add_child(lan_list)
	var r := _row(v)
	var ip := _edit(r, "", "ya da IP: 192.168.1.20", 45, 300)
	_btn(r, "BAĞLAN", func() -> void:
		var a := ip.text
		if a.strip_edges() == "": return
		_wait()
		Net.join_lan(a), 140)
	_btn(v, "GERİ", _menu)
	Net.scan_lan(true)

func _lan_found(ip: String, info: String) -> void:
	if lan_list == null: return
	for c in lan_list.get_children():
		if c.get_meta("ip") == ip:
			c.text = info
			return
	var b := _btn(lan_list, info, func() -> void:
		_wait()
		Net.join_lan(ip))
	b.set_meta("ip", ip)

func _lobby() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if bg == null: _make_bg()
	Sfx.stop_tracks()
	Sfx.track("menu", 0.45)
	if Net.mode == "solo":
		_menu()
		return
	var v := _open("lobby")
	_lbl(v, "ODA KODU" if Net.mode == "mqtt" else "ODA ADRESİ (IP)", 24, Color("a89a88"))
	var r := _row(v)
	_lbl(r, Net.code, 68, Color("ffd060"))
	if Net.mode == "mqtt": _btn(r, "KOPYALA", func() -> void: DisplayServer.clipboard_set(Net.code), 150)
	var pc := PanelContainer.new()
	v.add_child(pc)
	lobby_box = VBoxContainer.new()
	lobby_box.custom_minimum_size = Vector2(420, 230)
	pc.add_child(lobby_box)
	if Net.is_host: start_btn = _btn(v, "OYUNU BAŞLAT", func() -> void: Net.begin_match())
	else: _lbl(v, "Kurucunun başlatması bekleniyor...", 22)
	_btn(v, "ODADAN ÇIK", _menu)
	_fill_lobby()

func _fill_lobby() -> void:
	if lobby_box == null: return
	for c in lobby_box.get_children(): c.queue_free()
	_lbl(lobby_box, tr("OYUNCULAR  %d/%d") % [Net.players.size(), Net.MAX_PLAYERS], 22, Color("a89a88"))
	for id in Net.players:
		_lbl(lobby_box, "%s%s" % [Net.players[id][0], tr("  (kurucu)") if id == Net.host_id else ""], 26, Cfg.COLORS[Net.players[id][1]].lightened(0.25)).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

func _help() -> void:
	var v := _open("help")
	_lbl(v, "NASIL OYNANIR", 40)
	var t := "5 gece dayanın. Her gece 00:00'dan 06:00'ya sürer ve bir öncekinden zordur.\n\nGÖREVLER: gece başlamadan herkes istediği testi ya da ASANSÖRÜ seçer. Boş kalanlar otomatik dağıtılır.\nLobiye gelen her misafir 6 testten geçer. Tek testte bile anomali çıkarsa misafir sahtedir.\n\nASANSÖR: kimin bineceğini seçer. Odandan kamerayla ya da ASANSÖRÜN İÇİNDE pilot olarak oynanır.\nSahte misafirin kafası açılınca FLAŞ ÇEK ya da eşikteyken KAPIYI KAPAT. İçerideysen ve geç kalırsan ölürsün.\nMasumlara zarar verirsen yıldız gider.\n\nİçeri kaçan anomali kapına gelir. Tıkırtıyı duyunca KAPIYI kapat, ama kapalı kapı elektriğini bitirir.\nTELEFON: oda numarasını çevirip konuş. 0 herkesi arar.   ODALAR: kapısı açık arkadaşının odasına git.\nÖlenler sonraki gece geri döner. Herkes ölürse gece kaybedilir."
	t = tr(t) + "\n\n"
	if Cfg.vr: t += tr("Tetik: işaretlediğini kullan   A/X: kapı   B/Y: geri   Yan tuş: flaş   Çubuk: dön, basınca ortala")
	elif Cfg.is_touch(): t += tr("Sürükle: etrafa bak   Dokun: masadaki cihazlar ya da alttaki düğmeler")
	else: t += tr("Fare kenarda/sürükle: bak   Boşluk: kapı   1-4: cihazlar   5: odalar   6: odana dön   G: el salla   M: mikrofon   F: flaş   C: asansör kapısı")
	var l := _lbl(v, t, 20)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1140
	_btn(v, "GERİ", _menu).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _slider(p: Node, t: String, a: float, b: float, val: float, f: Callable) -> void:
	var r := _row(p)
	_lbl(r, t, 24).custom_minimum_size.x = 210
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = 0.05
	s.value = val
	s.custom_minimum_size = Vector2(300, 44)
	s.value_changed.connect(f)
	r.add_child(s)

func _setting_rows(v: Node) -> void:
	_slider(v, "Ses", 0, 1, Cfg.volume, func(x: float) -> void:
		Cfg.volume = x
		Cfg.save())
	if not Cfg.vr: _slider(v, "Dönüş hızı", 0.2, 3, Cfg.sens, func(x: float) -> void:
		Cfg.sens = x
		Cfg.save())
	_slider(v, "Parlaklık", 0.5, 2, Cfg.bright, func(x: float) -> void:
		Cfg.bright = x
		Cfg.save()
		_apply_view())
	if Cfg.vr: return
	var b := _btn(v, tr("Çevre çözünürlüğü: ") + Cfg.RES[Cfg.res], func() -> void:
		Cfg.res = (Cfg.res + 1) % Cfg.RES.size()
		Cfg.save()
		_apply_view())
	b.pressed.connect(func() -> void: b.text = tr("Çevre çözünürlüğü: ") + Cfg.RES[Cfg.res])

func _settings() -> void:
	var v := _open("settings")
	_lbl(v, "AYARLAR", 40)
	_setting_rows(v)
	if not Cfg.is_touch(): _btn(v, "Tam ekran / pencere", _fullscreen)
	_lbl(v, "Özel MQTT sunucusu (isteğe bağlı, herkeste aynı olmalı):", 18, Color("a89a88"))
	var e := _edit(v, Cfg.broker, "wss://sunucu:port/mqtt", 120, 520)
	e.text_changed.connect(func(t: String) -> void:
		Cfg.broker = t.strip_edges()
		Cfg.save())
	_btn(v, "GERİ", _menu)

func _fullscreen() -> void:
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)

# ---------- menü arka planı ----------
func _make_bg() -> void:
	if bg: return
	bg = Node3D.new()
	world.add_child(bg)
	var h := Hotel.new()
	bg.add_child(h)
	h.build(0, [])
	bg_cam = Camera3D.new()
	bg.add_child(bg_cam)
	bg_cam.position = Vector3(-0.2, 1.5, 3.9)
	bg_cam.rotation = Vector3(-0.04, 0.06, 0)
	bg_cam.fov = 60
	bg_cam.current = rig == null
	if rig: rig.place(bg_cam.position + Vector3(0, 0.05, 0), 0.06, 1.7)
	var x := [0.5, 1.45, 2.4, 3.3]
	var c := range(12)
	c.shuffle()
	for i in 4:
		var a := Actor.new().setup("guest", c[i])
		bg.add_child(a)
		a.position = Vector3(x[i], 0, -1.6 - (i % 2) * 0.7)
	bg_mon = Actor.new().setup("beast")
	bg.add_child(bg_mon)
	bg_mon.position = Vector3(-1.1, 0, -3.6)
	bg_lamp = h.flick[0]
	_apply_view()

func _kill_bg() -> void:
	if bg: bg.free()
	bg = null

# ---------- maç ----------
func _begin(sd: int) -> void:
	_end_game()
	_kill_bg()
	if screen: screen.queue_free()
	screen = null
	lobby_box = null
	cur = "game"
	hud = Hud.new()
	root.add_child(hud)
	game = Game.new()
	game.rig = rig
	world.add_child(game)
	game.start(sd, hud)
	_apply_view()
	hud.setup(game)
	game.finished_result.connect(_finish)
	pause_btn = _btn(root, "II", _pause, 64)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	pause_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause_btn.offset_right = -24

func _end_game() -> void:
	drag = -1
	for n in [game, hud, pause_box, pause_btn]:
		if is_instance_valid(n): n.free()
	game = null
	hud = null
	pause_box = null
	pause_btn = null
	post.set_shader_parameter("dread", 0.0)
	post.set_shader_parameter("hurt", 0.0)

func _finish(r: int) -> void:
	if r == 0:  # aynı gece yeniden
		hud.ended = false
		hud.big.text = ""
		if is_instance_valid(end_box): end_box.queue_free()
		return
	hud.close()
	hud.ended = true
	if is_instance_valid(pause_box): _pause()
	hud.big.text = {1: "5 GECE BİTTİ. HAYATTASINIZ!", 2: "OTEL ARTIK ONLARIN", 3: "OTEL KAPATILDI. KOVULDUNUZ."}[r]
	hud.big.modulate = Color("80ffa0") if r == 1 else Color("ff5040")
	var v := VBoxContainer.new()
	end_box = v
	hud.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 12)
	var l := _lbl(v, tr("GECE %d") % game.night + "   " + tr("Saat 0%d:00   Misafir %d   Yok edilen anomali %d   Hayatta %d/%d") % [6 if r == 1 else game.hour(), game.guests, game.kills, game.alive_ids().size(), game.order.size()], 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if r != 1 and Net.is_host: _btn(v, "BU GECEYİ TEKRAR OYNA", func() -> void: game.retry())
	if Net.mode == "solo":
		_btn(v, "BAŞTAN BAŞLA", func() -> void: Net.start_solo.call_deferred())
		_btn(v, "MENÜ", func() -> void: _quit_match.call_deferred())
	else:
		if Net.is_host: _btn(v, "ODAYA DÖN", func() -> void: Net.end_match.call_deferred())
		else: _lbl(v, "Kurucu odaya dönünce devam edilecek", 20)
		_btn(v, "AYRIL", func() -> void: _quit_match.call_deferred())

func _quit_match() -> void:
	_end_game()
	_menu()

func _pause() -> void:
	if game == null: return
	if is_instance_valid(pause_box):
		pause_box.queue_free()
		pause_box = null
		game.paused_ui = false
		return
	if game.result != 0: return
	game.paused_ui = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_box = PanelContainer.new()
	root.add_child(pause_box)
	pause_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pause_box.add_child(v)
	_lbl(v, "DURAKLATILDI" if Net.mode == "solo" else "MENÜ (oyun sürüyor!)", 32)
	_setting_rows(v)
	_btn(v, "DEVAM", _pause)
	_btn(v, "OYUNDAN ÇIK", func() -> void: _quit_match.call_deferred())
	pause_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST: _back()

func _back() -> void:
	if game and not hud.panel in ["", "plan"] and not is_instance_valid(pause_box): hud.close()
	elif game: _pause()
	elif cur == "menu": get_tree().quit()
	else: _menu()

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and not e.is_echo():
		if game or cur != "menu": _back()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11: _fullscreen()
	if game == null or game.paused_ui or game.result != 0: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_SPACE: hud.action("door")
			KEY_1: hud.action("cam")
			KEY_2: hud.action("test")
			KEY_3: hud.action("elev")
			KEY_4: hud.action("phone")
			KEY_5: hud.action("visit")
			KEY_6: hud.action("home")
			KEY_G: if not game.near_ids().is_empty(): hud.action("wave")
			KEY_M: hud.action("mic")
			KEY_F: if hud.panel == "elev" or game.is_pilot(): game.ask("flash")
			KEY_C: if hud.panel == "elev" or game.is_pilot(): game.ask("edoor")

## Boş alanda sürükleme bakış, kısa dokunuş odadaki nesneyi kullanır
func _unhandled_input(e: InputEvent) -> void:
	if game == null or game.paused_ui or game.result != 0 or hud.panel != "": return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: drag = 0
		elif drag >= 0:
			if drag < 14:
				var t := game.pick((e.position - view.position) / view.size)
				if t != "": hud.action(t)
			drag = -1
	elif e is InputEventMouseMotion and drag >= 0:
		drag += e.relative.length()
		game.look(e.relative)

func _process(d: float) -> void:
	get_tree().paused = Net.mode == "solo" and is_instance_valid(pause_box)
	if game:
		post.set_shader_parameter("dread", game.dread if hud.panel == "" else 0.0)
		post.set_shader_parameter("hurt", clampf(game.scare_t, 0, 1))
		if not Cfg.is_touch() and not game.paused_ui and hud.panel == "" and drag < 0 and game.result == 0 and get_window().has_focus():
			# FNAF usulü: fare ekran kenarındayken dön
			var mx := root.get_local_mouse_position().x / root.size.x
			var my := root.get_local_mouse_position().y / root.size.y
			var k := 0.0
			if my > 0.1 and my < 0.88: k = clampf((0.2 - mx) / 0.2, 0, 1) - clampf((mx - 0.8) / 0.2, 0, 1)
			game.look(Vector2(-k * d * 700, 0))
	elif bg:
		var t := Cfg.ms() / 1000.0
		bg_cam.rotation.y = 0.06 + sin(t * 0.3) * 0.02
		var on := sin(t * 7.0) + sin(t * 17.3) + sin(t * 3.1) > -1.3
		bg_lamp.light_energy = 2.6 if on else 0.2
		bg_mon.visible = not on or sin(t * 0.4) > 0.6
		post.set_shader_parameter("dread", 0.0 if on else 0.5)
