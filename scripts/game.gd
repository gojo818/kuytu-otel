class_name Game extends Node3D
## Beş gece: kurucu mantığı, ağ eşitlemesi, sahne. Oyuncular odalarında oturur.
signal finished_result(r: int)
const NIGHT := 300.0
const NIGHTS := 5
const PLAN_T := 90.0  # görev seçme süresi (çok kişilik)
enum {PLAN, PLAY}  # gecenin başında görev seçimi, sonra vardiya
const NATIVE := [[90.0, 0.0], [60.0, 190.0], [50.0, 170.0], [40.0, 130.0], [30.0, 100.0]]  # otelin kendi canavarları
const CAB_SEAT := [Vector3(1.85, 1.56, 0.3), PI / 2]  # kabindeki pilotun yeri
const TESTS := ["KAYIT", "NABIZ", "GÖZ", "SES", "ISI", "RÖNTGEN"]
enum {NO, ARRIVE, DESK, BOARD, RIDE, LEAVE}  # misafir evreleri
const BOARD_T := 4.2
const RIDE_T := 8.0
const RIDER := Vector3(5.0, 0, 0.05)  # misafirin asansördeki yeri
const DOORWAY := [2.3, 3.6]  # kapı ezme aralığı
## Odadaki yerler: 0 sahibin masası, 1-5 ziyaretçiler [göz, bakış]
const SEATS := [[Vector3(0, 1.34, 1.15), 0.0], [Vector3(-1.3, 1.56, 0.95), -1.0], [Vector3(1.0, 1.56, 0.2), 1.35], [Vector3(-1.35, 1.56, -0.1), -1.7], [Vector3(1.0, 1.56, 1.25), 1.2], [Vector3(-0.8, 1.56, 2.1), -0.6]]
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
var pl := {}  # id -> [yaşıyor, kapı kapalı, enerji, yer = oda * 8 + koltuk]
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
var opr: Array = [0, 0.0]  # asansörcü: [0 iyi 1 hasta 2 dönüştü 3 yok, süre]
var night := 1
var stage := PLAN
var stage_t := PLAN_T
var inside := 0  # asansörü alan oyuncu kabinin içinde mi
var ready_ids: Array = []
# --- kurucu ---
var last_plan: Array = []
var speed := 1.0  # testler hızlandırabilir
var next_t := 7.0
var streak := 0
var in_use := {}
var native_t := [90.0, 0.0]
var mon_id := 1
var _t_world := 0.0
var ok_guests := 0
var opr_at := 140.0
var went := {}
# --- yerel ---
var yaw := 0.0
var pitch := -0.08
var tyaw := 0.0
var tpitch := -0.08
var paused_ui := false
var guest: Actor
var guest_seed := -1
var beasts := {}
var oper: Actor
var avs := {}  # id -> Avatar
var spoke := {}
var seat_yaw := 0.0
var seen_loc := -1
var wave_t := 0.0
var pose_t := 0.0
var ready_ok := false
var seen_stage := -1
var kam: Node3D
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
var sm := StandardMaterial3D.new()

func start(sd: int, h: Hud) -> void:
	hud = h
	seed(sd)
	order = Net.players.keys()
	order.sort()
	for i in order.size(): pl[order[i]] = [1, 0, 100.0, i * 8]
	my_room = order.find(Net.my_id)
	var cols := []
	for id in order: cols.append(Cfg.COLORS[Net.players[id][1]])
	add_child(hotel)
	hotel.build(order.size(), cols)
	for i in order.size():
		hotel.set_door(i, false, true)
		if i != my_room:
			var a := Avatar.new().setup(cols[i], pname(order[i]))
			add_child(a)
			avs[order[i]] = a
	oper = Actor.new().setup("guest", Pix.OPERATOR)
	add_child(oper)
	oper.position = Vector3(4.85, 0, 1.2)
	if rig:
		cam.free()
		cam = rig.cam
	else:
		add_child(cam)
		cam.fov = 72
		cam.far = 40
		cam.near = 0.04
		cam.current = true
	feed.size = Vector2i(400, 250) if rig else Vector2i(640, 400)
	feed.world_3d = get_viewport().find_world_3d()
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(feed)
	feed.add_child(feed_cam)
	feed_cam.far = 30
	feed_cam.current = true
	set_feed(0)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.albedo_texture = feed.get_texture()
	sm.albedo_color = Color(0.75, 1.0, 0.85)
	kam = Hotel.photo_cam(rig.hands[0] if rig else cam, Vector3(0, 0.03, -0.1) if rig else Vector3(0.27, -0.235, -0.42))
	if not rig: kam.scale = Vector3.ONE * 0.75
	kam.visible = false
	_sit()
	phone.g = self
	add_child(phone)
	randomize()
	if Net.is_host:
		_plan(1)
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
func room_at(id: int) -> int: return int(pl[id][3]) >> 3 if pl.has(id) else 0
func my_loc() -> int: return room_at(Net.my_id)
func at_home() -> bool: return my_loc() == my_room or is_pilot()
func cabin() -> int: return order.size()
## Asansörün içindeki oyuncu (yoksa 0)
func pilot() -> int: return op if inside == 1 and stage == PLAY else 0
func is_pilot() -> bool: return pilot() == Net.my_id
func owner_of(r: int) -> int: return op if r >= cabin() else order[r]
func seat_of(loc: int) -> Array: return CAB_SEAT if loc >> 3 >= cabin() else SEATS[loc & 7]
## Sesimi doğrudan duyanlar: aynı odadakiler; görev seçerken herkes
func talkers() -> Array: return near_ids() if stage == PLAY else order.filter(func(i: int) -> bool: return i != Net.my_id and Net.players.has(i))
func my_eye() -> Vector3: return seat_of(int(pl[Net.my_id][3]))[0]
## Bulunduğum odanın sahibi: kapı ve elektrik onun odasınındır
func owner_here() -> int: return owner_of(my_loc())
func in_room(r: int) -> Array: return alive_ids().filter(func(i: int) -> bool: return room_at(i) == r)
func near_ids() -> Array: return in_room(my_loc()).filter(func(i: int) -> bool: return i != Net.my_id) if me_alive() else []
func power() -> float: return pl[owner_here()][2] if pl.has(Net.my_id) else 0.0
func mon_at(r: int) -> bool: return mons.any(func(m: Array) -> bool: return m[1] == 4 and room_at(m[2]) == r)
func hour() -> int: return mini(5, int(time / (NIGHT / 6.0)))
func my_tests() -> Array:
	var o := []
	for i in 6: if assign[i] == Net.my_id: o.append(i)
	return o
func is_op() -> bool: return op == Net.my_id
func pname(id: int) -> String: return Net.players[id][0] if Net.players.has(id) else "?"
func room_of(id: int) -> int: return order.find(id) + 1
func phase() -> int: return NO if v.is_empty() else v[3]
func reveal_t() -> float: return 2.0 + (v[0] % 5) * 0.6
func revealed() -> bool: return phase() == RIDE and v[1] == 1 and v[4] > reveal_t()

# ---------- kurucu ----------
## 6 test dağıtılır. 3+ kişide biri 0 test alır ve asansörü yönetir.
func _first_assign() -> void:
	assign = [0, 0, 0, 0, 0, 0]
	op = 0
	_fill(order.duplicate())

## Oyuncuların boş bıraktığı işleri en az işi olana verir
func _fill(ids: Array) -> void:
	if ids.is_empty(): return
	ids.shuffle()
	var least := func(w: int) -> int:
		var best: int = ids[0]
		for id in ids: if assign.count(id) + (w if id == op else 0) < assign.count(best) + (w if best == op else 0): best = id
		return best
	if not op in ids:
		op = 0
		op = least.call(0)
	var ts := range(6)
	ts.shuffle()
	for i in ts: if not assign[i] in ids: assign[i] = least.call([0, 0, 2, 99, 99, 99, 99][ids.size()])

func _reassign(dead: int) -> void:
	var al := alive_ids()
	if al.is_empty(): return
	if op == dead and inside:
		inside = 0
		opr = [3, 0.0]
	var load_of := func(id: int) -> int: return assign.count(id) + (3 if id == op else 0)
	if op == dead or not op in al:
		al.sort_custom(func(a: int, b: int) -> bool: return assign.count(a) < assign.count(b))
		op = al[0]
	for i in 6:
		if not assign[i] in al:
			var best: int = al[0]
			for id in al: if load_of.call(id) < load_of.call(best): best = id
			assign[i] = best

## Görev seçme ekranı: önceki gecenin dağılımı hazır gelir, herkes değiştirebilir
func _plan(n: int) -> void:
	if n > 1: stars = mini(5, stars + 2)
	night = n
	stage = PLAN
	stage_t = PLAN_T
	ready_ids = []
	time = 0
	v = []
	mons = []
	marks = [-1, -1, -1, -1, -1, -1]
	flash_cd = 0
	edoor_t = 0
	opr = [0, 0.0]
	went = {}
	in_use = {}
	for i in order.size(): pl[order[i]] = [int(Net.players.has(order[i])), 0, 100.0, i * 8]
	var al := alive_ids()
	assign = [0, 0, 0, 0, 0, 0]
	op = 0
	inside = 0
	if not last_plan.is_empty():
		for i in 6: if last_plan[0][i] in al: assign[i] = last_plan[0][i]
		if last_plan[1] in al:
			op = last_plan[1]
			inside = last_plan[2]
	if al.size() == 1: _fill(al)
	_send_world()

func _start_night() -> void:
	_fill(alive_ids())
	last_plan = [assign.duplicate(), op, inside]
	stage = PLAY
	next_t = 7.0
	streak = 0
	native_t = NATIVE[night - 1].duplicate()
	opr_at = 9999.0 if night == 1 else randf_range(60, 200)
	if inside:
		pl[op][3] = cabin() * 8
		opr = [3, 0.0]
	_send_world()

func retry() -> void:
	result = 0
	stars = 5
	_plan(night)

func _new_guest() -> void:
	var sd := randi_range(1, 0x3fffffff)
	var bad := randf() < 0.5
	if streak >= 2: bad = true
	elif streak <= -2: bad = false
	streak = (streak + 1 if streak > 0 else 1) if not bad else (streak - 1 if streak < 0 else -1)
	var mask := 0
	if bad:
		var n := randi_range(2, 3) if hour() < 2 or night == 1 else randi_range(1, 2)
		var b := range(6)
		b.shuffle()
		for i in n: mask |= 1 << b[i]
	var pat: float = [80.0, 60.0, 50.0, 45.0, 42.0, 40.0][clampi(alive_ids().size() - 1, 0, 5)]
	v = [sd, int(bad), mask, ARRIVE, 0.0, pat * (1.2 - 0.05 * night), randi() % 12, randi_range(1, 8) if mask & 1 else 0]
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
	if step == 4: return maxf(4.5, 8.9 - hour() * 0.5 - night * 0.4)
	return randf_range(6, 11) * (1.25 - 0.05 * night - 0.07 * hour()) * (1.25 if alive_ids().size() == 1 else 1.0)

func _host_tick(d: float) -> void:
	if stage == PLAN:
		for id in order: if alive(id) and not Net.players.has(id):
			pl[id][0] = 0
			for i in 6: if assign[i] == id: assign[i] = 0
			if op == id:
				op = 0
				inside = 0
			ready_ids.erase(id)
			_send_world()
		if order.size() > 1: stage_t -= d
		if stage_t <= 0 or alive_ids().all(func(i: int) -> bool: return i in ready_ids): _start_night()
		return
	time += d
	flash_cd = maxf(0, flash_cd - d)
	edoor_t = maxf(0, edoor_t - d)
	for id in order:
		if pl[id][0] == 1 and not Net.players.has(id):
			pl[id][0] = 0
			_reassign(id)
			_send_world()
		if (pl[id][0] == 1 or pl[id][1] == 1) and pl[id][2] > 0:
			pl[id][2] = maxf(0, pl[id][2] - d * (0.045 + (0.42 if pl[id][1] else 0.0) + (0.1 if in_use.get(id, false) else 0.0)))
			if pl[id][2] <= 0:
				pl[id][1] = 0
				_event("dark", id)
				_send_world()
	if alive_ids().is_empty():
		_finish(2)
		return
	if time >= NIGHT:
		if night >= NIGHTS: _finish(1)
		else:
			_event("dawn", night)
			_plan(night + 1)
		return
	_guest_tick(d)
	_opr_tick(d)
	for i in native_t.size():
		if native_t[i] > 0:
			native_t[i] -= d
			if native_t[i] <= 0:
				_spawn(0)
				_send_world()
	for m in mons.duplicate():
		m[3] -= d
		if m[3] > 0: continue
		if not alive(m[2]):
			m[2] = alive_ids().pick_random()
			if m[1] == 4:
				m[1] = 1
				m[3] = _wait(1)
				_send_world()
				continue
		var rm := room_at(m[2])
		var own: int = owner_of(rm)
		if rm == cabin() and m[1] >= 3 and phase() in [BOARD, RIDE]:  # kabin yolda
			m[3] = 2.0
			continue
		if m[1] < 4:
			m[1] += 1
			if m[1] == 4 and mons.any(func(o: Array) -> bool: return o != m and o[1] == 4 and room_at(o[2]) == rm): m[1] = 3
			m[3] = _wait(m[1])
			if m[1] == 4: _event("at_door", m[2])
		elif pl[own][1] == 1:
			_event("bang", m[2])
			pl[own][2] = maxf(0, pl[own][2] - 3.0)
			m[4] += 1
			if m[4] >= 3:
				mons.erase(m)
				if native_t[0] <= 0: native_t[0] = 35.0
			else:
				m[1] = 1
				m[2] = alive_ids().pick_random()
				m[3] = _wait(1)
		else:
			for id in in_room(rm): _kill(id)  # odadaki herkes
			m[1] = 0
			m[3] = 14.0
		_send_world()

func _kill(id: int) -> void:
	pl[id][0] = 0
	_event("dead", id)
	_reassign(id)

## Asansörcü gece bir-iki kez hastalanıp dönüşür; flaş çekilmezse otele dağılır
func _opr_tick(d: float) -> void:
	if pilot(): return  # işin başında bir oyuncu var
	opr[1] += d
	var to := -1
	match opr[0]:
		0: if time > opr_at and phase() in [NO, ARRIVE, DESK]: to = 1
		1: if opr[1] > 7.0: to = 2
		2: if opr[1] > (13.0 if order.size() == 1 else 9.0):
			to = 3
			_spawn(2)
		3: if opr[1] > 30.0:
			to = 0
			opr_at = time + randf_range(110, 190)
	if to >= 0: _opr_set(to, ["opr_new", "opr_sick", "opr_burst", "opr_loose"][to])

func _opr_set(s: int, ev: String) -> void:
	opr = [s, 0.0]
	_event(ev, op)
	_send_world()

func _go(id: int, r: int) -> void:
	if r < 0 or r >= order.size() or r == room_at(id) or time - went.get(id, -9.0) < 2.0 or id == pilot(): return
	var home: bool = order[r] == id
	if mon_at(r) or mon_at(room_at(id)):
		_event("go_mon", id)
		return
	if (pl[order[r]][1] == 1 or order[r] == pilot()) and not home:
		_event("go_closed", id)
		return
	var used := alive_ids().filter(func(i: int) -> bool: return i != id and room_at(i) == r).map(func(i: int) -> int: return int(pl[i][3]) & 7)
	var s := 0 if home else 1
	while not home and s in used: s += 1
	if s > 5: return
	went[id] = time
	pl[id][3] = r * 8 + s
	_event("went", id)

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
					if pilot(): _kill(op)  # kabinde baş başaydılar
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
	if stage == PLAN:
		_plan_request(from, kind, a)
		return
	match kind:
		"door":
			var own: int = owner_of(room_at(from))
			if pl[own][2] <= 0: return
			pl[own][1] = int(a == 1)
		"go": _go(from, a)
		"use":
			in_use[from] = a == 1
			return
		"mark":
			if a < 0 or a > 5 or b < 0 or b > 1 or assign[a] != from or phase() != DESK: return
			marks[a] = b
			_event("mark", a)
		"board":
			if from != op or phase() != DESK or marks.has(-1): return
			if opr[0] in [1, 2]:
				_event("opr_wait", from)
				return
			if pilot():
				if mon_at(cabin()):
					_event("board_mon", from)
					return
				pl[op][1] = 0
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
			if opr[0] == 2:
				kills += 1
				_opr_set(3, "opr_kill")
			elif phase() == RIDE or (phase() == BOARD and v[4] > DOORWAY[1]): _destroy("flash")
			elif pilot() and mon_at(cabin()):  # kapıdaki canavar ışıktan kaçar
				for m in mons: if m[1] == 4 and room_at(m[2]) == cabin():
					m[1] = 1
					m[3] = _wait(1)
				pl[op][2] = maxf(1, pl[op][2] - 5.0)
				_event("flash_mon", 0)
		"edoor":
			if from != op or edoor_t > 0: return
			edoor_t = 2.5
			_event("edoor", 0)
			if phase() == BOARD:
				if v[4] >= DOORWAY[0] and v[4] <= DOORWAY[1]: _destroy("door")
				elif v[4] < DOORWAY[0]: _set_phase(BOARD)
		_: return
	_send_world()

func _plan_request(from: int, kind: String, a: int) -> void:
	match kind:
		"take":  # 0-5 test, 6 asansör: boşsa al, benimse bırak
			if a == 6:
				if op == 0: op = from
				elif op == from: op = 0
				inside = 0
			elif a >= 0 and a < 6 and assign[a] in [0, from]: assign[a] = from if assign[a] == 0 else 0
			ready_ids.erase(from)
		"inside":
			if from != op: return
			inside = int(a == 1)
		"fill": if Net.is_host and from == Net.my_id: _fill(alive_ids())
		"ready":
			if from in ready_ids: ready_ids.erase(from)
			else: ready_ids.append(from)
			if alive_ids().all(func(i: int) -> bool: return i in ready_ids):
				_start_night()
				return
		_: return
	_send_world()

func ask(kind: String, a := 0, b := 0) -> void:
	if Net.is_host: _request(Net.my_id, kind, a, b)
	else: Net.send("req", [kind, a, b])

func _send_world() -> void:
	_t_world = 0.5
	var w := [order, pl, time, stars, guests, kills, v, marks, assign, op, mons, flash_cd, edoor_t, result, opr, [night, stage, stage_t, inside], ready_ids]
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
		"po": if ok(data, [TYPE_INT, TYPE_PACKED_FLOAT32_ARRAY]) and avs.has(from) and Avatar.valid(data[1]) and pl[from][3] == data[0]:
			avs[from].pose(data[1])
			avs[from].fresh = 2.5
		"world": _world_in(data)

func _world_in(w: Variant) -> void:
	const A := TYPE_ARRAY
	const I := TYPE_INT
	const F := TYPE_FLOAT
	if not ok(w, [A, TYPE_DICTIONARY, F, I, I, I, A, A, A, I, A, F, F, I, A, A, A]) or not ok(w[14], [I, F]) or not ok(w[15], [I, I, F, I]): return
	if w[15][0] < 1 or w[15][0] > NIGHTS or w[15][1] < 0 or w[15][1] > 1: return
	if w[0] != order or not (w[6].is_empty() or ok(w[6], [I, I, I, I, F, F, I, I])) or w[7].size() != 6 or w[8].size() != 6: return
	for i in 6: if typeof(w[7][i]) != I or typeof(w[8][i]) != I: return
	for id in order: if not ok(w[1].get(id), [I, I, F, I]) or w[1][id][3] < 0 or w[1][id][3] >= order.size() * 8 + 8 or w[1][id][3] & 7 > 5: return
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
	opr = w[14]
	night = w[15][0]
	stage = w[15][1]
	stage_t = w[15][2]
	inside = w[15][3]
	ready_ids = w[16]
	_applied()

func _applied() -> void:
	for i in order.size():
		var away: bool = order[i] == pilot()
		hotel.set_door(i, pl[order[i]][1] == 1 or away)
		var on: bool = pl[order[i]][2] > 0 and not away
		hotel.rooms[i]["lamp"].visible = on
		hotel.rooms[i]["ceil"].visible = on
		hotel.rooms[i]["screen"].visible = on
	var st := night * 2 + stage
	if hud.ended and result == 0: finished_result.emit(0)  # gece yeniden oynanıyor
	if seen_stage != st:
		seen_stage = st
		phone.hang()
		hud.close()
		hud.intro = 7.0 if stage == PLAY else 0.0
		if stage == PLAY: Sfx.play("ding", 0.5, 0.7)
	if hotel.cab >= 0: hotel.rooms[hotel.cab]["lamp"].visible = pilot() != 0 and pl[op][2] > 0
	if seen_loc != pl[Net.my_id][3]: _sit()
	if result != 0 and not hud.ended:
		Sfx.stop_tracks()
		Sfx.play("win" if result == 1 else "lose")
		phone.hang()
		finished_result.emit(result)

func _on_event(kind: String, id: int) -> void:
	var mine := id == Net.my_id
	var here := pl.has(id) and room_at(id) == my_loc() and me_alive()
	var owns := id == owner_here() and me_alive()
	var watch := hud.panel != "" or not me_alive()
	match kind:
		"arrive":
			Sfx.play("ding", 0.6)
			hud.toast("Lobiye bir misafir geldi")
		"mark": Sfx.play("stamp", 0.5)
		"dawn":
			Sfx.play("win", 0.8)
			hud.toast(tr("%d. GECE BİTTİ. Yeni vardiya için görev seçin.") % id, 6, Color("80ff9a"))
		"board_mon": if mine: hud.toast("Asansör kapısında BİR ŞEY var! Flaş çek ya da kapıyı kapat.", 3, Color("ff5040"))
		"flash_mon":
			Sfx.play("scream", 0.8, 0.8)
			if mine or is_op(): hud.toast("Işıktan kaçtı!", 3, Color("80ff9a"))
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
			if hears(1) and opr[0] == 0: hud.say("op_night", "ASANSÖRCÜ")
			hud.toast("Misafir odasına yerleşti", 3, Color("80ff9a"))
		"flash":
			_flash_e = 1.0
			if is_pilot(): hud.white = 1.0
			Sfx.play("flash", 0.9 if watch or is_op() else 0.2)
		"edoor": Sfx.play("doorslam", 0.8 if watch or is_op() else 0.2, 0.8)
		"kill_flash", "kill_door":
			Sfx.hush()
			hud.sub[2] = 0.0
			Sfx.play("scream" if kind == "kill_flash" else "hit", 0.9)
			if hears(1) and kind == "kill_flash" and opr[0] == 0: hud.say("op_thanks", "ASANSÖRCÜ")
			hud.toast("ANOMALİ YOK EDİLDİ!", 4, Color("80ff9a"))
		"murder_flash":
			hud.toast("Flaş temiz bir misafiri kaçırdı.  -1 yıldız", 4, Color("ff8060"))
		"murder_door":
			Sfx.play("hit", 1)
			hud.toast("Kapı MASUM bir misafiri ezdi.  -2 yıldız", 4, Color("ff8060"))
		"at_door":
			if here:
				var p := hotel.room_pos(my_loc()) + Vector3(-0.8 if is_pilot() else -3.0, 1.4, -0.3)
				Sfx.at(self, "knock", p, 1.2, 15)
				Sfx.at(self, "whisper", p, 0.9, 15)
				hud.say("m_%d" % (int(time) % 4), "???")
		"bang":
			if here:
				shake = 1
				Sfx.at(self, "bang", hotel.room_pos(my_loc()) + Vector3(-2.6, 1.2, -0.3), 1.5, 18)
		"dark":
			if owns:
				Sfx.play("powerdown", 1)
				hud.close()
				hud.toast("ODANIN ELEKTRİĞİ BİTTİ", 5, Color("ff5040"))
		"dead":
			if mine: _die()
			else:
				Sfx.play("scream", 0.35, 0.8)
				hud.toast(tr("%s (ODA %d) ÖLDÜ. Görevleri dağıtıldı.") % [pname(id), room_of(id)], 6, Color("ff5040"))
		"went":
			if here and not mine:
				Sfx.play("creak", 0.7, 1.2)
				Sfx.play("step2", 0.8)
				hud.toast(tr("%s odaya geldi") % pname(id), 3, Color("80ff9a"))
		"go_mon": if mine: hud.toast("Koridorda BİR ŞEY var. Şimdi çıkamazsın!", 3, Color("ff5040"))
		"go_closed": if mine: hud.toast("O odanın kapısı kapalı. Açmasını iste.", 3)
		"opr_wait": if mine: hud.toast("Asansörcü iyi değil, şimdi bindiremezsin!", 3, Color("ff8060"))
		"opr_sick":
			if hears(1) or mine: hud.say("op_sick", "ASANSÖRCÜ")
			hud.toast("Asansörcü başını tutuyor...", 4, Color("ffb060"))
		"opr_burst":
			Sfx.play("scream", 0.8 if watch or mine else 0.35, 1.15)
			if hears(1) or mine: hud.say("burst_m", "ASANSÖRCÜ")
			hud.toast("ASANSÖRCÜNÜN KAFASI AÇILDI! FLAŞ ÇEK!", 5, Color("ff5040"))
		"opr_loose":
			Sfx.play("growl", 0.8)
			hud.toast("Asansörcü otele dağıldı! Kapılara dikkat!", 5, Color("ff5040"))
		"opr_kill":
			Sfx.play("scream", 0.9)
			hud.toast("ASANSÖRCÜ YOK EDİLDİ!", 4, Color("80ff9a"))
		"opr_new":
			if hears(1) or mine: hud.say("op_new", "ASANSÖRCÜ")
			hud.toast("Yeni asansörcü işbaşı yaptı", 3)

func _die() -> void:
	hud.close()
	phone.hang()
	scare_t = 1.7
	shake = 1.6
	Sfx.play("jumpscare")
	Input.vibrate_handheld(600)
	Sfx.hush()
	hud.sub[2] = 0.0
	tyaw = 0
	yaw = 0
	pitch = 0
	tpitch = 0
	if rig: rig.buzz(1.0, 0.9)
	scare = Actor.new().setup("face")
	add_child(scare)

func toggle_door() -> void:
	if not me_alive() or result != 0: return
	if power() <= 0 or is_pilot() and phase() == RIDE:
		Sfx.play("click")
		return
	if is_pilot() and phase() == BOARD:  # eşikteki misafiri ezer
		ask("edoor")
		return
	ask("door", 1 - pl[owner_here()][1])

func look(rel: Vector2) -> void:
	tyaw = clampf(tyaw - rel.x * 0.0032 * Cfg.sens, -2.3, 2.3)
	tpitch = clampf(tpitch - rel.y * 0.0026 * Cfg.sens, -0.6, 0.45)

const TARGETS := {"cam": Vector3(0, 1.18, -0.75), "phone": Vector3(0.82, 0.9, -0.68), "test": Vector3(-0.92, 0.98, -0.65), "door": Vector3(-2.4, 1.3, -1.0)}
const CAB_TARGETS := {"cam": Vector3(1.0, 1.2, 0.93), "phone": Vector3(1.4, 1.08, 0.9), "test": Vector3(0.58, 1.1, 0.9), "elev": Vector3(0.22, 1.36, 1.0), "door": Vector3(0, 1.3, -0.1)}
func targets() -> Dictionary: return CAB_TARGETS if my_loc() >= cabin() else TARGETS
func target_pos(k: String) -> Vector3: return hotel.room_pos(my_loc()) + targets()[k]
func usable(k: String) -> bool: return at_home() or k in ["cam", "door"]

## VR: ışına açıca en yakın nesne
func pick_ray(from: Vector3, dir: Vector3) -> String:
	if not me_alive() or result != 0: return ""
	var best := ""
	var bd := 1.0
	for k in targets():
		if not usable(k): continue
		var a := dir.angle_to(target_pos(k) - from) / (0.17 if k != "door" else (0.22 if is_pilot() else 0.3))
		if a < bd:
			bd = a
			best = k
	return best

## Odadaki nesnelere dokunma: ekrandaki en yakın hedef
func pick(uv: Vector2) -> String:
	if not me_alive() or result != 0: return ""
	var vs := Vector2(get_viewport().get_visible_rect().size)
	var best := ""
	var bd := 0.16
	for k in targets():
		var p := target_pos(k)
		if not usable(k) or cam.is_position_behind(p): continue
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
		if stage == PLAY: time += d
		else: stage_t = maxf(0, stage_t - d)
		flash_cd = maxf(0, flash_cd - d)
		edoor_t = maxf(0, edoor_t - d)
		opr[1] += d
	var use := hud.panel in ["cam", "test", "elev"] and me_alive()
	if use != _use_sent:
		_use_sent = use
		ask("use", int(use))
	_visual_guest(d)
	_visual_beasts()
	_visual_people(d)
	_mood(d)
	hud.refresh()

func _path(a: Vector3, b: Vector3, k: float) -> Vector3: return a.lerp(b, clampf(k, 0, 1))

func _visual_guest(d: float) -> void:
	var ph := phase()
	var g_open := 0.0
	var want := 0.0 if not pilot() or pl[op][1] == 1 else 1.0  # pilot kapıyı kendi açar kapar
	if ph == NO:
		if guest:
			guest.queue_free()
			guest = null
			guest_seed = -1
	else:
		if guest_seed != v[0]:
			if guest: guest.queue_free()
			guest = Actor.new().setup("guest", clampi(v[6], 0, 11), v[7])
			spoke = {}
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
				p = _path(desk, ed, t / 3.0) if t < 3.0 else _path(ed, RIDER, (t - 3.0) / 1.2)
			RIDE:
				want = 0.0
				p = RIDER
				guest.moving = false
			LEAVE:
				p = _path(desk, door, t / 4.0)
				g_open = clampf(sin(clampf((t - 1.4) / 2.6, 0, 1) * PI) * 1.6, 0, 1)
		if edoor_t > 1.6: want = 0.0
		guest.position.x = p.x
		guest.position.z = p.z
		var m := 0
		if v[1] == 1:
			if revealed(): m = 2
			elif ph == RIDE and t > reveal_t() - 0.9: m = 1
			elif ph == DESK and t > 5 and fmod(t + v[0] % 11, 14.0) < 0.14: m = 2  # kamerada bir anlık görünür
		if m == 2 and guest.mut != 2 and hears(0 if ph == DESK else 1): Sfx.play("growl" if ph == RIDE else "static", 0.9)
		guest.mut = m
		_talk(ph, t)
	_ek = move_toward(_ek, want, d * (6.0 if want == 0 else 1.6))
	hotel.open_elevator(_ek)
	hotel.open_gate(g_open)
	_flash_e = maxf(0, _flash_e - d * 2.2)
	hotel.flash.light_energy = _flash_e * _flash_e * 14
	oper.visible = opr[0] != 3
	oper.mut = 2 if opr[0] == 2 else (1 if opr[0] == 1 and opr[1] > 3 else 0)
	oper.position.x = 4.85 + (randf_range(-0.03, 0.03) if opr[0] in [1, 2] else 0.0)
	var tt := Cfg.ms() / 1000.0
	hotel.elamp.light_energy = (0.5 + 1.8 * float(randf() > 0.4)) if revealed() or opr[0] == 2 else 2.0 + 0.15 * sin(tt * 9)

## Kameradan/ahizeden duyuluyor mu: 0 lobi, 1 asansör
func hears(place: int) -> bool:
	if is_pilot() and me_alive(): return true
	if hud.panel in ["cam", "elev"] and feed_i == place: return true
	return place == 0 and hud.panel in ["test", "elev"]

func _once(k: String, who: String) -> void:
	if spoke.has(k): return
	spoke[k] = 1
	hud.say(k, who)

func _talk(ph: int, t: float) -> void:
	var c := clampi(v[6], 0, 11)
	if ph == DESK and hears(0) and t > 0.4: _once("c%d_hi" % c, Pix.NAMES[c])
	if not hears(1): return
	if ph == BOARD and t > 1.2 and opr[0] == 0: _once("op_floor", "ASANSÖRCÜ")
	if ph == RIDE:
		if revealed():
			_once("burst_f" if c in Pix.WOMEN else "burst_m", Pix.NAMES[c])
			if t > reveal_t() + 1.9 and opr[0] == 0: _once("op_fear", "ASANSÖRCÜ")
		elif t > 0.3 and opr[0] == 0: _once("op_up", "ASANSÖRCÜ")

# ---------- odalar arası ----------
## Bulunduğum yere otur (yer değişince çağrılır)
func _sit() -> void:
	var first := seen_loc < 0
	if not first and seen_loc >> 3 < hotel.rooms.size():
		var old: Dictionary = hotel.rooms[seen_loc >> 3]
		old["screen"].material_override = Sculpt.mat("", Color("3a5a4a"), 0.7)
		old["corr"].light_color = Color("a8c0a8")
	seen_loc = pl[Net.my_id][3]
	hotel.rooms[my_loc()]["screen"].material_override = sm
	seat_yaw = seat_of(seen_loc)[1]
	kam.visible = is_pilot()
	tyaw = 0.0
	yaw = 0.0
	var eye := hotel.room_pos(my_loc()) + my_eye()
	if rig: rig.place(eye, seat_yaw)
	else: cam.position = eye
	if not first:
		hud.close()
		hud.fade = 1.0
		Sfx.play("creak", 0.7)
		for i in 4: get_tree().create_timer(i * 0.22).timeout.connect(Sfx.play.bind("step%d" % (i + 1), 0.8))
		hud.toast("ASANSÖRDESİN. Misafirin kafası açılırsa hemen FLAŞ ÇEK!" if is_pilot() else "Odana döndün" if at_home() else tr("%s: ODA %d") % [pname(owner_here()), my_loc() + 1], 3)

func my_pose() -> PackedFloat32Array:
	var o := hotel.room_pos(my_loc())
	if rig == null or Cfg.vrsim and not rig.hands_moved: return Avatar.flat_pose(cam.global_position - o, cam.global_rotation.y, cam.global_rotation.x, hud.panel != "", wave_t)
	var r := PackedFloat32Array()
	for n in [cam, rig.hands[0], rig.hands[1]]:
		var p: Vector3 = n.global_position - o
		var e: Vector3 = n.global_basis.orthonormalized().get_euler()
		r.append_array([p.x, p.y, p.z, e.x, e.y, e.z])
	return r

func wave() -> void: wave_t = 2.2

func _visual_people(d: float) -> void:
	wave_t = maxf(0, wave_t - d)
	for id in avs:
		var a: Avatar = avs[id]
		var r := room_at(id)
		a.visible = alive(id)
		a.global_position = hotel.room_pos(r)
		a.look_from = cam.global_position if r == my_loc() else feed_cam.global_position
		if a.get_meta("loc", -1) != pl[id][3]:
			a.set_meta("loc", pl[id][3])
			a.fresh = 0
			a.want = PackedFloat32Array()
			a.cur = PackedFloat32Array()
		if a.fresh <= 0:
			var s := seat_of(int(pl[id][3]))
			a.pose(Avatar.flat_pose(s[0], s[1] + sin(time * 0.4 + id % 7) * 0.25, -0.1, r == order.find(id), 0))
	pose_t -= d
	if pose_t <= 0 and me_alive() and order.size() > 1:
		pose_t = 0.09 if not near_ids().is_empty() else 0.6
		Net.send("po", [pl[Net.my_id][3], my_pose()], false)

const SPOTS := [[Vector3(39.0, 0.95, -51.6)], [Vector3(40.9, 0, -91.4)], [Vector3(-0.2, 0, -54.5), Vector3(-0.2, 0, -94.5)], [Vector3(-0.5, 0, -48.0), Vector3(-0.5, 0, -88.0)]]
func _visual_beasts() -> void:
	var seen := {}
	for m in mons:
		seen[m[0]] = true
		if not beasts.has(m[0]):
			beasts[m[0]] = [Actor.new().setup("beast"), -1]
			add_child(beasts[m[0]][0])
		var b: Actor = beasts[m[0]][0]
		var r := room_at(m[2])
		var p: Vector3
		if m[1] == 4: p = hotel.room_pos(r) + (Vector3(-0.75, 0, -0.1) if r >= cabin() else Vector3(-2.85, 0, -0.36))
		else:
			var s: Array = SPOTS[m[1]]
			p = s[mini(int(r >= 3), s.size() - 1)] + Vector3((m[0] % 3) * 0.3 - 0.3, 0, 0)
		if beasts[m[0]][1] != m[1] * 10 + r:
			beasts[m[0]][1] = m[1] * 10 + r
			if hud.panel == "cam": hud.static_t = 0.35
			if hud.panel == "cam": Sfx.play("static", 0.6)
		b.base_y = p.y
		b.position = Vector3(p.x, p.y, p.z)
		b.visible = scare_t <= 0 or r != my_loc()
	for k in beasts.keys():
		if not seen.has(k):
			beasts[k][0].queue_free()
			beasts.erase(k)

func danger() -> bool: return mon_at(my_loc())

func _mood(d: float) -> void:
	var t := Cfg.ms() / 1000.0
	shake = maxf(0, shake - d * 1.5)
	yaw = lerpf(yaw, tyaw, 1 - exp(-9 * d))
	pitch = lerpf(pitch, tpitch, 1 - exp(-9 * d))
	var s := shake * shake * 0.06
	if not rig: cam.rotation = Vector3(pitch + sin(t * 0.9) * 0.004 + randf_range(-s, s), seat_yaw + yaw + randf_range(-s, s), randf_range(-s, s))
	if scare_t > 0:
		scare_t -= d
		var k := 1.0 - scare_t / 1.7
		var fw := -cam.global_basis.z
		var q := cam.global_position + Vector3(fw.x, 0, fw.z).normalized() * lerpf(1.7, 0.75 if rig else 0.5, minf(1, k * 4)) + Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), 0)
		scare.base_y = q.y
		scare.position = q
		if scare_t <= 0:
			scare.queue_free()
			hud.toast("ÖLDÜN. Kameralardan izleyebilirsin.", 6, Color("ff5040"))
			hud.open("cam")
	var dg := danger() and me_alive() and result == 0
	dread = lerpf(dread, 0.5 if dg else (0.35 if revealed() and (hud.panel == "elev" or is_pilot()) else 0.0), 1 - exp(-3 * d))
	if result == 0: Sfx.track("chase", 0.4 if dg or ((revealed() or opr[0] == 2) and is_op()) else 0.0)
	if dg:
		heart_t -= d
		if heart_t <= 0:
			heart_t = 0.55
			Sfx.play("heart", 0.9)
			if rig: rig.buzz(0.25, 0.08)
	var fl: OmniLight3D = hotel.rooms[my_loc()]["ceil"]
	fl.light_energy = 0.9 * (randf_range(0.1, 1.0) if dg else (0.6 if sin(t * 13) + sin(t * 3.7) > 1.85 else 1.0))
	hotel.rooms[my_loc()]["corr"].light_color = Color("ff6048") if dg else Color("a8c0a8")
	for i in hotel.flick.size(): hotel.flick[i].visible = sin(t * (5 + i % 4) + i * 2.0) + sin(t * 17.0 + i) > -1.75
	var pr: Dictionary = hotel.rooms[cabin() if is_pilot() else my_room]
	pr["hs"].visible = phone.state == Phone.IDLE or phone.state == Phone.RINGING
	if phone.state == Phone.RINGING: pr["hs"].rotation.x = sin(t * 60) * 0.12
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hud.panel in ["cam", "elev", "test"] or Engine.get_process_frames() % 12 == 0 else SubViewport.UPDATE_DISABLED
	if not feed_i in range(6) and hud.panel == "": set_feed(0)
	amb_t -= d
	if amb_t <= 0:
		amb_t = randf_range(7, 18)
		Sfx.at(self, ["creak", "drip", "whisper", "step2", "mstep1"].pick_random(), cam.global_position + Vector3(randf_range(-6, 6), 1, randf_range(-6, 6)), 0.5, 20, randf_range(0.7, 1.1))
