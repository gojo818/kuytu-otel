class_name Game extends Node3D
## Bir gece: kurucu mantığı, ağ eşitlemesi, sahne. Oyuncular odalarında oturur.
signal finished_result(r: int)
const NIGHT := 360.0
const TESTS := ["KAYIT", "NABIZ", "GÖZ", "SES", "ISI", "RÖNTGEN"]
enum {NO, ARRIVE, DESK, BOARD, RIDE, LEAVE}  # misafir evreleri
const BOARD_T := 4.2
const RIDE_T := 8.0
const DOORWAY := [2.3, 3.6]  # kapı ezme aralığı
var hud: Hud
var hotel := Hotel.new()
var phone := Phone.new()
var cam := Camera3D.new()
var feed := SubViewport.new()
var feed_cam := Camera3D.new()
var rig: VRRig  # yalnızca VR
var feed_i := 0
var my_room := 0
# --- eşitlenen durum ---
var order: Array = []  # oda sırası -> oyuncu
var pl := {}  # id -> [yaşıyor, kapı kapalı, enerji]
var time := 0.0
var stars := 5
var guests := 0
var kills := 0
var v: Array = []  # [tohum, anomali mi, bit maskesi, evre, süre, sabır, karakter, kayıt farkı]
var marks: Array = [-1, -1, -1, -1, -1, -1]
var assign: Array = [0, 0, 0, 0, 0, 0]
var op := 0
var mons: Array = []  # [id, adım, hedef, süre, engellenme]
var flash_cd := 0.0
var edoor_t := 0.0
var result := 0
# --- kurucu ---
var speed := 1.0  # testler hızlandırabilir
var next_t := 7.0
var streak := 0
var in_use := {}
var native_t := [50.0, 200.0]
var mon_id := 1
var _t_world := 0.0
var ok_guests := 0
# --- yerel ---
var yaw := 0.0
var pitch := -0.08
var tyaw := 0.0
var tpitch := -0.08
var paused_ui := false
var guest: Actor
var guest_seed := -1
var beasts := {}
var ready_ok := false
var dread := 0.0
var scare_t := 0.0
var scare: Actor
var shake := 0.0
var amb_t := 8.0
var heart_t := 0.0
var spin := 0.0
var _flash_e := 0.0
var _use_sent := false
var _ek := 0.0

func start(sd: int, h: Hud) -> void:
	hud = h
	seed(sd)
	order = Net.players.keys()
	order.sort()
	for id in order: pl[id] = [1, 0, 100.0]
	my_room = order.find(Net.my_id)
	var cols := []
	for id in order: cols.append(Cfg.COLORS[Net.players[id][1]])
	add_child(hotel)
	hotel.build(order.size(), cols)
	for i in order.size():
		hotel.set_door(i, false, true)
		if i != my_room:
			var a := Actor.new().setup("staff", 0, 0, cols[i])
			a.base_y = -0.5
			a.position = hotel.room_pos(i) + Vector3(0, -0.5, 0.75)
			add_child(a)
			hotel.rooms[i]["actor"] = a
	var eye := hotel.room_pos(my_room) + Vector3(0, 1.34, 1.15)
	if rig:
		cam.free()
		cam = rig.cam
		rig.place(eye)
	else:
		add_child(cam)
		cam.position = eye
		cam.fov = 72
		cam.far = 40
		cam.near = 0.04
		cam.current = true
	feed.size = Vector2i(400, 250)
	feed.world_3d = get_viewport().find_world_3d()
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(feed)
	feed.add_child(feed_cam)
	feed_cam.far = 30
	feed_cam.current = true
	set_feed(0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.albedo_texture = feed.get_texture()
	sm.albedo_color = Color(0.75, 1.0, 0.85)
	hotel.rooms[my_room]["screen"].material_override = sm
	phone.g = self
	add_child(phone)
	randomize()
	if Net.is_host:
		_first_assign()
		_send_world()
	Net.packet.connect(_packet)
	Sfx.stop_tracks()
	Sfx.track("ambience", 0.4)
	ready_ok = true

func set_feed(i: int) -> void:
	feed_i = i
	feed_cam.global_transform = hotel.cams[i]
	feed_cam.fov = hotel.fovs[i]

# ---------- yardımcı ----------
func alive(id: int) -> bool: return pl.has(id) and pl[id][0] == 1
func alive_ids() -> Array: return order.filter(func(i: int) -> bool: return alive(i))
func me_alive() -> bool: return alive(Net.my_id)
func power() -> float: return pl[Net.my_id][2] if pl.has(Net.my_id) else 0.0
func hour() -> int: return int(time / (NIGHT / 6.0))
func my_tests() -> Array:
	var o := []
	for i in 6: if assign[i] == Net.my_id: o.append(i)
	return o
func is_op() -> bool: return op == Net.my_id
func pname(id: int) -> String: return Net.players[id][0] if Net.players.has(id) else "?"
func room_of(id: int) -> int: return order.find(id) + 1
func phase() -> int: return NO if v.is_empty() else v[3]
func revealed() -> bool: return phase() == RIDE and v[1] == 1 and v[4] > 2.0 + (v[0] % 5) * 0.6

# ---------- kurucu ----------
## 6 test dağıtılır. 3+ kişide biri 0 test alır ve asansörü yönetir.
func _first_assign() -> void:
	var ids := order.duplicate()
	ids.shuffle()
	op = ids[0]
	var workers: Array = ids if ids.size() < 3 else ids.slice(1)
	var ts := range(6)
	ts.shuffle()
	if ids.size() == 2:
		for i in 6: assign[ts[i]] = ids[0] if i < 2 else ids[1]
	else: for i in 6: assign[ts[i]] = workers[i % workers.size()]

func _reassign(dead: int) -> void:
	var al := alive_ids()
	if al.is_empty(): return
	var load_of := func(id: int) -> int: return assign.count(id) + (3 if id == op else 0)
	if op == dead or not op in al:
		al.sort_custom(func(a: int, b: int) -> bool: return assign.count(a) < assign.count(b))
		op = al[0]
	for i in 6:
		if not assign[i] in al:
			var best: int = al[0]
			for id in al: if load_of.call(id) < load_of.call(best): best = id
			assign[i] = best

func _new_guest() -> void:
	var sd := randi_range(1, 0x3fffffff)
	var bad := randf() < 0.5
	if streak >= 2: bad = true
	elif streak <= -2: bad = false
	streak = (streak + 1 if streak > 0 else 1) if not bad else (streak - 1 if streak < 0 else -1)
	var mask := 0
	if bad:
		var n := randi_range(2, 3) if hour() < 2 else randi_range(1, 2)
		var b := range(6)
		b.shuffle()
		for i in n: mask |= 1 << b[i]
	var pat: float = [80.0, 60.0, 50.0, 45.0, 42.0, 40.0][clampi(alive_ids().size() - 1, 0, 5)]
	v = [sd, int(bad), mask, ARRIVE, 0.0, pat, randi() % 12, randi_range(1, 8) if mask & 1 else 0]
	marks = [-1, -1, -1, -1, -1, -1]
	_event("arrive", 0)
	_send_world()

func _set_phase(p: int) -> void:
	v[3] = p
	v[4] = 0.0
	_send_world()

func _end_guest() -> void:
	v = []
	next_t = randf_range(4.0, 7.0)
	_send_world()

func _star(n: int) -> void:
	stars = clampi(stars + n, 0, 5)
	if stars == 0: _finish(3)

func _finish(r: int) -> void:
	if result == 0:
		result = r
		_send_world()

func _spawn(step: int) -> void:
	if mons.size() >= 4 or alive_ids().is_empty(): return
	mons.append([mon_id, step, alive_ids().pick_random(), _wait(step), 0])
	mon_id += 1

func _wait(step: int) -> float:
	if step == 4: return maxf(4.5, 7.5 - hour() * 0.5)
	return randf_range(6, 11) * (1.0 - 0.07 * hour()) * (1.25 if alive_ids().size() == 1 else 1.0)

func _host_tick(d: float) -> void:
	time += d
	flash_cd = maxf(0, flash_cd - d)
	edoor_t = maxf(0, edoor_t - d)
	for id in order:
		if pl[id][0] == 1 and not Net.players.has(id):
			pl[id][0] = 0
			_reassign(id)
			_send_world()
		if pl[id][0] == 1 and pl[id][2] > 0:
			pl[id][2] = maxf(0, pl[id][2] - d * (0.045 + (0.42 if pl[id][1] else 0.0) + (0.1 if in_use.get(id, false) else 0.0)))
			if pl[id][2] <= 0:
				pl[id][1] = 0
				_event("dark", id)
				_send_world()
	if alive_ids().is_empty():
		_finish(2)
		return
	if time >= NIGHT:
		_finish(1)
		return
	_guest_tick(d)
	for i in native_t.size():
		if native_t[i] > 0:
			native_t[i] -= d
			if native_t[i] <= 0:
				_spawn(0)
				_send_world()
	for m in mons.duplicate():
		m[3] -= d
		if m[3] > 0: continue
		if not alive(m[2]): m[2] = alive_ids().pick_random()
		if m[1] < 4:
			m[1] += 1
			if m[1] == 4 and mons.any(func(o: Array) -> bool: return o != m and o[1] == 4 and o[2] == m[2]): m[1] = 3
			m[3] = _wait(m[1])
			if m[1] == 4: _event("at_door", m[2])
		elif pl[m[2]][1] == 1:
			_event("bang", m[2])
			pl[m[2]][2] = maxf(0, pl[m[2]][2] - 3.0)
			m[4] += 1
			if m[4] >= 3:
				mons.erase(m)
				if native_t[0] <= 0: native_t[0] = 35.0
			else:
				m[1] = 1
				m[2] = alive_ids().pick_random()
				m[3] = _wait(1)
		else:
			var id: int = m[2]
			pl[id][0] = 0
			pl[id][1] = 0
			_event("dead", id)
			m[1] = 0
			m[3] = 14.0
			_reassign(id)
		_send_world()

func _guest_tick(d: float) -> void:
	if v.is_empty():
		next_t -= d
		if next_t <= 0: _new_guest()
		return
	v[4] += d
	match v[3]:
		ARRIVE: if v[4] > 4.0: _set_phase(DESK)
		DESK:
			if v[4] > v[5]:
				if v[1]:
					_event("sneak", 0)
					_spawn(2)
					_end_guest()
				else:
					_event("tired", 0)
					_star(-1)
					_set_phase(LEAVE)
		BOARD: if v[4] > BOARD_T: _set_phase(RIDE)
		RIDE:
			if v[4] > RIDE_T:
				if v[1]:
					_event("escaped", 0)
					_spawn(2)
				else:
					guests += 1
					ok_guests += 1
					if ok_guests % 3 == 0: _star(1)
					_event("checked", 0)
				_end_guest()
		LEAVE: if v[4] > 4.0: _end_guest()

func _destroy(how: String) -> void:
	if v[1]:
		kills += 1
		_event("kill_" + how, 0)
	else:
		_event("murder_" + how, 0)
		_star(-2 if how == "door" else -1)
	_end_guest()

func _request(from: int, kind: String, a: int, b: int) -> void:
	if not alive(from) or result != 0: return
	match kind:
		"door":
			if pl[from][2] <= 0: return
			pl[from][1] = int(a == 1)
		"use":
			in_use[from] = a == 1
			return
		"mark":
			if a < 0 or a > 5 or b < 0 or b > 1 or assign[a] != from or phase() != DESK: return
			marks[a] = b
			_event("mark", a)
		"board":
			if from != op or phase() != DESK or marks.has(-1): return
			_event("board", 0)
			_set_phase(BOARD)
		"reject":
			if from != op or phase() != DESK: return
			if v[1]: _event("kov_ok", 0)
			else:
				_event("kov_bad", 0)
				_star(-1)
			_set_phase(LEAVE)
		"flash":
			if from != op or flash_cd > 0: return
			flash_cd = 10.0
			_event("flash", 0)
			if phase() == RIDE or (phase() == BOARD and v[4] > DOORWAY[1]): _destroy("flash")
		"edoor":
			if from != op or edoor_t > 0: return
			edoor_t = 2.5
			_event("edoor", 0)
			if phase() == BOARD:
				if v[4] >= DOORWAY[0] and v[4] <= DOORWAY[1]: _destroy("door")
				elif v[4] < DOORWAY[0]: _set_phase(BOARD)
		_: return
	_send_world()

func ask(kind: String, a := 0, b := 0) -> void:
	if Net.is_host: _request(Net.my_id, kind, a, b)
	else: Net.send("req", [kind, a, b])

func _send_world() -> void:
	_t_world = 0.5
	var w := [order, pl, time, stars, guests, kills, v, marks, assign, op, mons, flash_cd, edoor_t, result]
	Net.send("world", w)
	_applied()

func _event(kind: String, id: int) -> void:
	Net.send("ev", [kind, id])
	_on_event(kind, id)

# ---------- ağ ----------
static func ok(x: Variant, types: Array) -> bool:
	if typeof(x) != TYPE_ARRAY or x.size() != types.size(): return false
	for i in types.size(): if typeof(x[i]) != types[i]: return false
	return true

func _packet(from: int, type: String, data: Variant) -> void:
	match type:
		"req": if Net.is_host and ok(data, [TYPE_STRING, TYPE_INT, TYPE_INT]): _request(from, data[0], data[1], data[2])
		"ev": if ok(data, [TYPE_STRING, TYPE_INT]): _on_event(data[0], data[1])
		"ph": if ok(data, [TYPE_STRING, TYPE_INT, TYPE_INT]): phone.signal_in(from, data[0], data[1], data[2])
		"vo": if ok(data, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_PACKED_BYTE_ARRAY]) and data[3].size() <= 800: phone.voice_in(from, data)
		"world": _world_in(data)

func _world_in(w: Variant) -> void:
	const A := TYPE_ARRAY
	const I := TYPE_INT
	const F := TYPE_FLOAT
	if not ok(w, [A, TYPE_DICTIONARY, F, I, I, I, A, A, A, I, A, F, F, I]): return
	if w[0] != order or not (w[6].is_empty() or ok(w[6], [I, I, I, I, F, F, I, I])) or w[7].size() != 6 or w[8].size() != 6: return
	for i in 6: if typeof(w[7][i]) != I or typeof(w[8][i]) != I: return
	for id in order: if not ok(w[1].get(id), [I, I, F]): return
	for m in w[10]: if not ok(m, [I, I, I, F, I]) or m[1] < 0 or m[1] > 4 or not m[2] in order: return
	pl = w[1]
	time = w[2]
	stars = w[3]
	guests = w[4]
	kills = w[5]
	v = w[6]
	marks = w[7]
	assign = w[8]
	op = w[9]
	mons = w[10]
	flash_cd = w[11]
	edoor_t = w[12]
	result = w[13]
	_applied()

func _applied() -> void:
	for i in order.size():
		hotel.set_door(i, pl[order[i]][1] == 1)
		if hotel.rooms[i]["actor"]: hotel.rooms[i]["actor"].visible = pl[order[i]][0] == 1
		var on: bool = pl[order[i]][2] > 0
		hotel.rooms[i]["lamp"].visible = on
		hotel.rooms[i]["ceil"].visible = on
		hotel.rooms[i]["screen"].visible = on
	if result != 0 and not hud.ended:
		Sfx.stop_tracks()
		Sfx.play("win" if result == 1 else "lose")
		phone.hang()
		finished_result.emit(result)

func _on_event(kind: String, id: int) -> void:
	var mine := id == Net.my_id
	var watch := hud.panel != "" or not me_alive()
	match kind:
		"arrive":
			Sfx.play("ding", 0.6)
			hud.toast("Lobiye bir misafir geldi")
		"mark": Sfx.play("stamp", 0.5)
		"board":
			Sfx.play("ding", 0.4, 1.3)
			hud.toast("Asansöre biniyor...")
		"kov_ok": hud.toast("Kovulan misafir ANOMALİYDİ. İyi iş!", 4, Color("80ff9a"))
		"kov_bad": hud.toast("Temiz bir misafiri kovdunuz.  -1 yıldız", 4, Color("ff8060"))
		"tired": hud.toast("Misafir beklemekten sıkılıp gitti.  -1 yıldız", 4, Color("ff8060"))
		"sneak":
			Sfx.play("growl", 0.8)
			hud.toast("Bekletilen şey içeri sızdı!", 5, Color("ff5040"))
		"escaped":
			Sfx.play("scream", 0.7)
			hud.toast("ANOMALİ OTELDE! Kapılara dikkat!", 5, Color("ff5040"))
		"checked":
			Sfx.play("ding", 0.6, 1.5)
			hud.toast("Misafir odasına yerleşti", 3, Color("80ff9a"))
		"flash":
			_flash_e = 1.0
			Sfx.play("flash", 0.9 if watch or is_op() else 0.2)
		"edoor": Sfx.play("doorslam", 0.8 if watch or is_op() else 0.2, 0.8)
		"kill_flash", "kill_door":
			Sfx.play("scream" if kind == "kill_flash" else "hit", 0.9)
			hud.toast("ANOMALİ YOK EDİLDİ!", 4, Color("80ff9a"))
		"murder_flash":
			hud.toast("Flaş temiz bir misafiri kaçırdı.  -1 yıldız", 4, Color("ff8060"))
		"murder_door":
			Sfx.play("hit", 1)
			hud.toast("Kapı MASUM bir misafiri ezdi.  -2 yıldız", 4, Color("ff8060"))
		"at_door":
			if mine:
				var p := hotel.room_pos(my_room) + Vector3(-3, 1.4, -0.3)
				Sfx.at(self, "knock", p, 1.2, 15)
				Sfx.at(self, "whisper", p, 0.9, 15)
		"bang":
			if mine:
				shake = 1
				Sfx.at(self, "bang", hotel.room_pos(my_room) + Vector3(-2.6, 1.2, -0.3), 1.5, 18)
		"dark":
			if mine:
				Sfx.play("powerdown", 1)
				hud.close()
				hud.toast("ODANIN ELEKTRİĞİ BİTTİ", 5, Color("ff5040"))
		"dead":
			if mine: _die()
			else:
				Sfx.play("scream", 0.35, 0.8)
				hud.toast("%s (ODA %d) ÖLDÜ. Görevleri dağıtıldı." % [pname(id), room_of(id)], 6, Color("ff5040"))

func _die() -> void:
	hud.close()
	phone.hang()
	scare_t = 1.7
	shake = 1.6
	Sfx.play("jumpscare")
	Input.vibrate_handheld(600)
	tyaw = 0
	yaw = 0
	pitch = 0
	tpitch = 0
	if rig: rig.buzz(1.0, 0.9)
	scare = Actor.new().setup("beast")
	scare.moving = true
	scare.shaded = false
	add_child(scare)

func toggle_door() -> void:
	if not me_alive() or result != 0: return
	if power() <= 0:
		Sfx.play("click")
		return
	ask("door", 1 - pl[Net.my_id][1])

func look(rel: Vector2) -> void:
	tyaw = clampf(tyaw - rel.x * 0.0032 * Cfg.sens, -1.5, 1.95)
	tpitch = clampf(tpitch - rel.y * 0.0026 * Cfg.sens, -0.6, 0.45)

const TARGETS := {"cam": Vector3(0, 1.18, -0.75), "phone": Vector3(0.82, 0.9, -0.68), "test": Vector3(-0.92, 0.98, -0.65), "door": Vector3(-2.4, 1.3, -1.0)}
func target_pos(k: String) -> Vector3: return hotel.room_pos(my_room) + TARGETS[k]

## VR: ışına açıca en yakın nesne
func pick_ray(from: Vector3, dir: Vector3) -> String:
	if not me_alive() or result != 0: return ""
	var best := ""
	var bd := 1.0
	for k in TARGETS:
		var a := dir.angle_to(target_pos(k) - from) / (0.3 if k == "door" else 0.17)
		if a < bd:
			bd = a
			best = k
	return best

## Odadaki nesnelere dokunma: ekrandaki en yakın hedef
func pick(uv: Vector2) -> String:
	if not me_alive() or result != 0: return ""
	var o := hotel.room_pos(my_room)
	var vs := Vector2(get_viewport().get_visible_rect().size)
	var best := ""
	var bd := 0.16
	for k in TARGETS:
		var p: Vector3 = o + TARGETS[k]
		if cam.is_position_behind(p): continue
		var s := cam.unproject_position(p) / vs
		var dv := (s - uv) * Vector2(vs.x / vs.y, 1)
		if dv.length() < bd:
			bd = dv.length()
			best = k
	return best

# ---------- döngü ----------
func _process(d: float) -> void:
	if not ready_ok: return
	if Net.is_host:
		if result == 0: _host_tick(d * speed)
		_t_world -= d
		if _t_world <= 0: _send_world()
	else:
		if not v.is_empty(): v[4] += d
		time += d
		flash_cd = maxf(0, flash_cd - d)
		edoor_t = maxf(0, edoor_t - d)
	var use := hud.panel in ["cam", "test", "elev"] and me_alive()
	if use != _use_sent:
		_use_sent = use
		ask("use", int(use))
	_visual_guest(d)
	_visual_beasts()
	_mood(d)
	hud.refresh()

func _path(a: Vector3, b: Vector3, k: float) -> Vector3: return a.lerp(b, clampf(k, 0, 1))

func _visual_guest(d: float) -> void:
	var ph := phase()
	var g_open := 0.0
	var want := 0.0
	if ph == NO:
		if guest:
			guest.queue_free()
			guest = null
			guest_seed = -1
	else:
		if guest_seed != v[0]:
			if guest: guest.queue_free()
			guest = Actor.new().setup("guest", clampi(v[6], 0, 11), v[7])
			add_child(guest)
			guest_seed = v[0]
		var t: float = v[4]
		var door := Vector3(-1.2, 0, -5.6)
		var desk := Vector3(-1.2, 0, 1.0)
		var ed := Vector3(4.2, 0, 0.5)
		var p := desk
		guest.moving = ph != DESK
		match ph:
			ARRIVE:
				p = _path(door, desk, t / 4.0)
				g_open = clampf(sin(clampf(t / 2.6, 0, 1) * PI) * 1.6, 0, 1)
			BOARD:
				want = 1.0
				p = _path(desk, ed, t / 3.0) if t < 3.0 else _path(ed, Vector3(5.4, 0, 0.7), (t - 3.0) / 1.2)
			RIDE:
				p = Vector3(5.4, 0, 0.7)
				guest.moving = false
			LEAVE:
				p = _path(desk, door, t / 4.0)
				g_open = clampf(sin(clampf((t - 1.4) / 2.6, 0, 1) * PI) * 1.6, 0, 1)
		if edoor_t > 1.6: want = 0.0
		guest.position.x = p.x
		guest.position.z = p.z
		var rv := revealed()
		if rv != (guest.kind == "beast"):
			if rv:
				guest.setup("beast")
				guest.pixel_size = 0.0172
				if feed_i == 1 and hud.panel != "": Sfx.play("growl", 0.9)
			else: guest.setup("guest", clampi(v[6], 0, 11), v[7])
	_ek = move_toward(_ek, want, d * (6.0 if want == 0 else 1.6))
	hotel.open_elevator(_ek)
	hotel.open_gate(g_open)
	_flash_e = maxf(0, _flash_e - d * 2.2)
	hotel.flash.light_energy = _flash_e * _flash_e * 14
	var tt := Time.get_ticks_msec() / 1000.0
	hotel.elamp.light_energy = (0.5 + 1.8 * float(randf() > 0.4)) if revealed() else 2.0 + 0.15 * sin(tt * 9)

const SPOTS := [[Vector3(39.0, 0.95, -51.6)], [Vector3(40.9, 0, -91.4)], [Vector3(-0.2, 0, -54.5), Vector3(-0.2, 0, -94.5)], [Vector3(-0.5, 0, -48.0), Vector3(-0.5, 0, -88.0)]]
func _visual_beasts() -> void:
	var seen := {}
	for m in mons:
		seen[m[0]] = true
		if not beasts.has(m[0]):
			beasts[m[0]] = [Actor.new().setup("beast"), -1]
			add_child(beasts[m[0]][0])
		var b: Actor = beasts[m[0]][0]
		var r := order.find(m[2])
		var p: Vector3
		if m[1] == 4: p = hotel.room_pos(r) + Vector3(-2.85, 0, -0.36)
		else:
			var s: Array = SPOTS[m[1]]
			p = s[mini(int(r >= 3), s.size() - 1)] + Vector3((m[0] % 3) * 0.3 - 0.3, 0, 0)
		if beasts[m[0]][1] != m[1] * 10 + r:
			beasts[m[0]][1] = m[1] * 10 + r
			if hud.panel == "cam": hud.static_t = 0.35
			if hud.panel == "cam": Sfx.play("static", 0.6)
		b.base_y = p.y
		b.position = Vector3(p.x, p.y, p.z)
		b.visible = scare_t <= 0 or m[2] != Net.my_id
	for k in beasts.keys():
		if not seen.has(k):
			beasts[k][0].queue_free()
			beasts.erase(k)

func danger() -> bool: return mons.any(func(m: Array) -> bool: return m[1] == 4 and m[2] == Net.my_id)

func _mood(d: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	shake = maxf(0, shake - d * 1.5)
	yaw = lerpf(yaw, tyaw, 1 - exp(-9 * d))
	pitch = lerpf(pitch, tpitch, 1 - exp(-9 * d))
	var s := shake * shake * 0.06
	if not rig: cam.rotation = Vector3(pitch + sin(t * 0.9) * 0.004 + randf_range(-s, s), yaw + randf_range(-s, s), randf_range(-s, s))
	if scare_t > 0:
		scare_t -= d
		var k := 1.0 - scare_t / 1.7
		var fw := -cam.global_basis.z
		var q := cam.global_position + Vector3(fw.x, 0, fw.z).normalized() * lerpf(1.6, 0.8 if rig else 0.55, minf(1, k * 3)) + Vector3(randf_range(-0.03, 0.03), 0, 0)
		scare.base_y = -0.62
		scare.position = Vector3(q.x, -0.62 + 0.0, q.z)
		if scare_t <= 0:
			scare.queue_free()
			hud.toast("ÖLDÜN. Kameralardan izleyebilirsin.", 6, Color("ff5040"))
			hud.open("cam")
	var dg := danger() and me_alive() and result == 0
	dread = lerpf(dread, 0.5 if dg else (0.35 if revealed() and hud.panel == "elev" else 0.0), 1 - exp(-3 * d))
	if result == 0: Sfx.track("chase", 0.4 if dg or (revealed() and is_op()) else 0.0)
	if dg:
		heart_t -= d
		if heart_t <= 0:
			heart_t = 0.55
			Sfx.play("heart", 0.9)
			if rig: rig.buzz(0.25, 0.08)
	var fl: OmniLight3D = hotel.rooms[my_room]["ceil"]
	fl.light_energy = 0.9 * (randf_range(0.1, 1.0) if dg else (0.6 if sin(t * 13) + sin(t * 3.7) > 1.85 else 1.0))
	hotel.rooms[my_room]["corr"].light_color = Color("ff6048") if dg else Color("a8c0a8")
	for i in hotel.flick.size(): hotel.flick[i].visible = sin(t * (5 + i % 4) + i * 2.0) + sin(t * 17.0 + i) > -1.75
	hotel.rooms[my_room]["hs"].visible = phone.state == Phone.IDLE or phone.state == Phone.RINGING
	if phone.state == Phone.RINGING: hotel.rooms[my_room]["hs"].rotation.x = sin(t * 60) * 0.12
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hud.panel in ["cam", "elev", "test"] or Engine.get_process_frames() % 12 == 0 else SubViewport.UPDATE_DISABLED
	if not feed_i in range(6) and hud.panel == "": set_feed(0)
	amb_t -= d
	if amb_t <= 0:
		amb_t = randf_range(7, 18)
		Sfx.at(self, ["creak", "drip", "whisper", "step2", "mstep1"].pick_random(), cam.global_position + Vector3(randf_range(-6, 6), 1, randf_range(-6, 6)), 0.5, 20, randf_range(0.7, 1.1))
