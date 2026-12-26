class_name Hotel extends Node3D
## Otelin tüm mekânları ve sabit kameraları
const CAMS := ["LOBİ", "ASANSÖR", "SOL KORİDOR", "SAĞ KORİDOR", "MERDİVEN", "ÇAMAŞIRHANE"]
const GREEN := Color("7f917f")
var cams: Array[Transform3D] = []
var fovs: Array[float] = []
var rooms: Array = []  # {root, door, lamp, screen, actor, ready}
var edoor: Node3D
var elamp: OmniLight3D
var flash: OmniLight3D
var gate: Node3D
var flick: Array[OmniLight3D] = []

func _cam(p: Vector3, to: Vector3, fov := 70.0) -> void:
	cams.append(Transform3D(Basis.looking_at(to - p), p))
	fovs.append(fov)

## Duvar: a->b çizgisi, içi sağ-el yönüne bakar; op = [baştan uzaklık, genişlik, yükseklik]
func wall(par: Node3D, a: Vector3, b: Vector3, h: float, tex: String, col: Color, op := [], dado := true) -> void:
	var l := a.distance_to(b)
	var n := Sculpt.pivot(par, a)
	n.rotation.y = atan2(-(b - a).z, (b - a).x)
	var segs := [[0.0, l, 0.0, h]]
	if not op.is_empty(): segs = [[0.0, op[0], 0.0, h], [op[0] + op[1], l, 0.0, h], [op[0], op[0] + op[1], op[2], h]]
	for s in segs:
		var w: float = s[1] - s[0]
		if w < 0.02: continue
		var c := Vector3((s[0] + s[1]) / 2, (s[2] + s[3]) / 2, 0)
		Sculpt.box(n, Sculpt.mat(tex, col), Vector3(w, s[3] - s[2], 0.12), c, 0.7)
		if s[2] == 0.0:
			if dado:
				Sculpt.box(n, Sculpt.mat("wood", Color("9a8a7c")), Vector3(w, 0.85, 0.16), Vector3(c.x, 0.42, 0), 0.8)
				Sculpt.box(n, Sculpt.mat("wood", Color("5a4a40")), Vector3(w, 0.07, 0.21), Vector3(c.x, 0.88, 0), 1)
			Sculpt.box(n, Sculpt.mat("wood", Color("4a3c34")), Vector3(w, 0.14, 0.2), Vector3(c.x, 0.07, 0), 1)
		if s[3] == h: Sculpt.box(n, Sculpt.mat("wood", Color("5a4a40")), Vector3(w, 0.1, 0.22), Vector3(c.x, h - 0.05, 0), 1)
	if not op.is_empty():
		for x in [op[0], op[0] + op[1]]: Sculpt.box(n, Sculpt.mat("wood", Color("5a3c30")), Vector3(0.11, op[2], 0.24), Vector3(x, op[2] / 2, 0), 1)
		Sculpt.box(n, Sculpt.mat("wood", Color("5a3c30")), Vector3(op[1] + 0.24, 0.13, 0.26), Vector3(op[0] + op[1] / 2, op[2] + 0.04, 0), 1)

func floors(par: Node3D, x0: float, z0: float, x1: float, z1: float, h: float, tex: String, col := Color.WHITE, ceil_tex := "plaster") -> void:
	var c := Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2)
	Sculpt.box(par, Sculpt.mat(tex, col), Vector3(x1 - x0, 0.1, z1 - z0), c - Vector3.UP * 0.05, 0.7)
	Sculpt.box(par, Sculpt.mat(ceil_tex, Color("8a8a80")), Vector3(x1 - x0, 0.1, z1 - z0), c + Vector3.UP * (h + 0.05), 0.5)

func door_leaf(par: Node3D, p: Vector3, w: float, h: float, num := "") -> Node3D:
	var hinge := Sculpt.pivot(par, p)
	Sculpt.box(hinge, Sculpt.mat("panel", Color("b48a78")), Vector3(w, h, 0.07), Vector3(w / 2, h / 2, 0))
	Sculpt.ball(hinge, Sculpt.mat("brass"), Vector3(w - 0.1, h * 0.46, 0.07), Vector3.ONE * 0.035, 6)
	Sculpt.ball(hinge, Sculpt.mat("brass"), Vector3(w - 0.1, h * 0.46, -0.07), Vector3.ONE * 0.035, 6)
	if num != "": text(hinge, num, Vector3(w / 2, h * 0.78, 0.045), 60, Color("e8c060"))
	return hinge

func text(par: Node3D, s: String, p: Vector3, fs: int, c: Color, ry := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = load("res://fonts/VT323.ttf")
	l.font_size = fs
	l.outline_size = 0
	l.pixel_size = 0.005
	l.modulate = c
	l.position = p
	l.rotation.y = ry
	par.add_child(l)
	return l

func lamp(par: Node3D, p: Vector3, c := Color("ffdca0"), r := 7.0, e := 2.0) -> OmniLight3D:
	Sculpt.loft(par, Sculpt.mat("", Color("ffe6b0"), 0.9), [[-0.16, 0.03, 0.03], [-0.13, 0.13, 0.13], [-0.04, 0.17, 0.17], [0, 0.1, 0.1]], p, 8)
	Sculpt.loft(par, Sculpt.mat("brass"), [[0, 0.11, 0.11], [0.04, 0.05, 0.05], [0.16, 0.02, 0.02]], p, 8)
	return Sculpt.omni(par, p - Vector3.UP * 0.35, c, r, e)

func plant(par: Node3D, p: Vector3) -> void:
	Sculpt.loft(par, Sculpt.mat("brass", Color("b08a70")), [[0, 0.15, 0.15], [0.12, 0.2, 0.2], [0.36, 0.18, 0.18], [0.4, 0.22, 0.22]], p, 8)
	for i in 9:
		var a := i * 0.7
		var lf := Sculpt.loft(par, Sculpt.mat("cloth", Color("41583c") if i % 2 else Color("55703f")), [[0, 0.015, 0.015], [0.4, 0.07, 0.01], [0.75, 0.05, 0.01, 0, 0.14], [0.95, 0.003, 0.003, 0, 0.34]], p + Vector3.UP * 0.38, 4)
		lf.rotation = Vector3(0.3 + 0.1 * (i % 3), a, 0)

func picture(par: Node3D, p: Vector3, ry: float, who: int, w := 0.55) -> void:
	var n := Sculpt.pivot(par, p)
	n.rotation.y = ry
	Sculpt.box(n, Sculpt.mat("brass", Color("a08a78")), Vector3(w, w * 1.3, 0.05), Vector3.ZERO, 0, 0.02)
	Sculpt.box(n, Sculpt.mat("", Color("3a463c")), Vector3(w * 0.84, w * 1.14, 0.06), Vector3.ZERO)
	var s := Sprite3D.new()
	var at := AtlasTexture.new()
	at.atlas = Pix.tex(who)
	at.region = Rect2(16, 8, 32, 43)
	s.texture = at
	s.pixel_size = w * 1.14 / 43
	s.position.z = 0.036
	s.shaded = true
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	n.add_child(s)

var env := Environment.new()
func build(n_rooms: int, cols: Array) -> void:
	var we := WorldEnvironment.new()
	var e := env
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("06080a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8aa894")
	e.ambient_light_energy = 0.42
	we.environment = e
	add_child(we)
	_lobby()
	_corridor(Vector3(0, 0, -50), [1, 2, 3])
	_corridor(Vector3(0, 0, -90), [4, 5, 6])
	_stairs(Vector3(40, 0, -50))
	_laundry(Vector3(40, 0, -90))
	for i in n_rooms: _room(i, cols[i])
	if n_rooms > 0: _cab_desk()

func _lobby() -> void:
	var h := 3.4
	var r := Sculpt.pivot(self, Vector3.ZERO)
	floors(r, -4.2, -4.6, 4.2, 4.6, h, "marble")
	wall(r, Vector3(-4.2, 0, -4.6), Vector3(4.2, 0, -4.6), h, "wallpaper", GREEN, [2.1, 1.8, 2.5])
	wall(r, Vector3(4.2, 0, -4.6), Vector3(4.2, 0, 4.6), h, "wallpaper", GREEN, [4.2, 1.8, 2.3])
	wall(r, Vector3(-4.2, 0, 4.6), Vector3(-4.2, 0, -4.6), h, "wallpaper", GREEN)
	wall(r, Vector3(4.2, 0, 4.6), Vector3(-4.2, 0, 4.6), h, "wallpaper", GREEN)
	Sculpt.box(r, Sculpt.mat("carpet"), Vector3(1.8, 0.02, 6.2), Vector3(-1.2, 0.01, -1.4), 0.8)
	Sculpt.box(r, Sculpt.mat("carpet"), Vector3(5, 0.021, 1.5), Vector3(1.7, 0.01, 0.5), 0.8)
	# giriş: çift kanat, dışarısı sis
	Sculpt.box(r, Sculpt.mat("", Color("26343a"), 0.5), Vector3(4, 4, 0.1), Vector3(-1.2, 1.5, -6.6))
	gate = Sculpt.pivot(r, Vector3(-1.2, 0, -4.6))
	door_leaf(gate, Vector3(-0.9, 0, 0), 0.9, 2.5)
	door_leaf(gate, Vector3(0.9, 0, 0), 0.9, 2.5).rotation.y = PI
	text(r, "GRAND HOTEL", Vector3(-1.2, 2.95, -4.5), 110, Color("e8b850"))
	# resepsiyon
	Sculpt.box(r, Sculpt.mat("panel", Color("a88070")), Vector3(2.6, 1.05, 0.6), Vector3(-1.2, 0.52, 2.2), 0.8, 0.04)
	Sculpt.box(r, Sculpt.mat("marble", Color("9a9088")), Vector3(2.8, 0.08, 0.8), Vector3(-1.2, 1.08, 2.2), 0.6, 0.02)
	Sculpt.loft(r, Sculpt.mat("brass"), [[0, 0.09, 0.09], [0.02, 0.09, 0.09], [0.05, 0.075, 0.075], [0.1, 0.03, 0.03], [0.12, 0.01, 0.01]], Vector3(-0.5, 1.12, 2.1), 8)
	Sculpt.box(r, Sculpt.mat("cloth", Color("d8cfae")), Vector3(0.5, 0.05, 0.36), Vector3(-1.5, 1.14, 2.1))
	# anahtar dolabı
	Sculpt.box(r, Sculpt.mat("wood"), Vector3(2.4, 1.3, 0.12), Vector3(-1.2, 1.9, 4.5), 1)
	for i in 18: Sculpt.box(r, Sculpt.mat("brass"), Vector3(0.05, 0.16, 0.03), Vector3(-2.2 + (i % 6) * 0.4, 2.35 - (i / 6) * 0.42, 4.42))
	for z in [-2.6, 2.9]:
		for x in [-3.7, 3.7]:
			Sculpt.loft(r, Sculpt.mat("marble", Color("b0a898")), [[0, 0.3, 0.3], [0.2, 0.3, 0.3], [0.26, 0.2, 0.2], [3.05, 0.17, 0.17], [3.15, 0.28, 0.28], [3.4, 0.28, 0.28]], Vector3(x, 0, z), 10, 2.0, Vector2(1, 2))
	plant(r, Vector3(1.0, 0, -4.1))
	plant(r, Vector3(-3.5, 0, -4))
	for i in 3: picture(r, Vector3(-4.1, 1.95, -1.4 + i * 1.5), PI / 2, i * 4 + 1)
	picture(r, Vector3(2.6, 1.95, -4.5), 0, 9)
	# koltuk
	Sculpt.box(r, Sculpt.mat("cloth", Color("6a2028")), Vector3(1.7, 0.42, 0.75), Vector3(2.7, 0.28, -4), 0, 0.08)
	Sculpt.box(r, Sculpt.mat("cloth", Color("6a2028")), Vector3(1.7, 0.6, 0.22), Vector3(2.7, 0.7, -4.3), 0, 0.08)
	# avize
	for i in 6:
		var a := i * TAU / 6
		Sculpt.loft(r, Sculpt.mat("", Color("ffe0a0"), 0.9), [[0, 0.02, 0.02], [0.1, 0.05, 0.05], [0.17, 0.004, 0.004]], Vector3(-1 + cos(a) * 0.5, 2.62, -0.8 + sin(a) * 0.5), 6)
	Sculpt.ring(r, Sculpt.mat("brass"), Vector3(-1, 2.6, -0.8), 0.5, 0.025)
	Sculpt.loft(r, Sculpt.mat("brass"), [[2.55, 0.02, 0.02], [2.65, 0.08, 0.08], [2.8, 0.03, 0.03], [3.4, 0.02, 0.02]], Vector3(-1, 0, -0.8), 6)
	flick.append(Sculpt.omni(r, Vector3(-1, 2.3, -0.8), Color("ffdca8"), 8.5, 2.6))
	Sculpt.omni(r, Vector3(-1.2, 1.8, 2.9), Color("ffcf90"), 4.5, 1.2)
	# asansör kabini
	var c := Sculpt.pivot(self, Vector3(4.3, 0, 0.5))
	Sculpt.box(c, Sculpt.mat("carpet", Color(0.7, 0.7, 0.7)), Vector3(2.4, 0.1, 2.2), Vector3(1.2, -0.05, 0), 0.8)
	Sculpt.box(c, Sculpt.mat("metal"), Vector3(2.4, 0.1, 2.2), Vector3(1.2, 2.65, 0), 0.8)
	for q in [[Vector3(2.4, 2.6, 0.1), Vector3(1.2, 1.3, -1.1)], [Vector3(2.4, 2.6, 0.1), Vector3(1.2, 1.3, 1.1)], [Vector3(0.1, 2.6, 2.2), Vector3(2.4, 1.3, 0)]]:
		Sculpt.box(c, Sculpt.mat("panel", Color("b09080")), q[0], q[1], 0.9)
		Sculpt.box(c, Sculpt.mat("brass"), q[0] * Vector3(0.96, 0.02, 0.96) + Vector3(0.05, 0, 0.05), q[1] + Vector3(0, -0.35, 0))
	edoor = Sculpt.pivot(self, Vector3(4.2, 0, 0.5))
	for s in [-1, 1]:
		var lf := Sculpt.pivot(edoor, Vector3(0, 0, 0.45 * s))
		Sculpt.box(lf, Sculpt.mat("brass", Color("b0a088")), Vector3(0.05, 2.3, 0.9), Vector3(0, 1.15, 0), 1.2)
		Sculpt.box(lf, Sculpt.mat("metal"), Vector3(0.07, 1.6, 0.5), Vector3(0, 1.2, 0), 1)
	elamp = lamp(self, Vector3(5.5, 2.6, 0.5), Color("ffe0b0"), 4.5, 2.0)
	flash = Sculpt.omni(self, Vector3(6.2, 2.2, 0.5), Color("f0f6ff"), 9, 0)
	text(r, "ASANSÖR", Vector3(4.1, 2.62, 0.5), 60, Color("e8b850"), -PI / 2)
	_cam(Vector3(-2.7, 2.75, 3.9), Vector3(0.1, 0.75, -0.6), 64)
	_cam(Vector3(6.45, 2.25, -0.35), Vector3(5.52, 1.74, 0.17), 62)

func _corridor(o: Vector3, nums: Array) -> void:
	var r := Sculpt.pivot(self, o)
	var h := 2.8
	floors(r, -1.5, -8, 1.5, 6, h, "carpet")
	wall(r, Vector3(-1.5, 0, 6), Vector3(-1.5, 0, -8), h, "wallpaper", GREEN)
	wall(r, Vector3(1.5, 0, -8), Vector3(1.5, 0, 6), h, "wallpaper", GREEN)
	wall(r, Vector3(-1.5, 0, -8), Vector3(1.5, 0, -8), h, "wallpaper", Color("5a685a"), [0.9, 1.2, 2.2])
	wall(r, Vector3(1.5, 0, 6), Vector3(-1.5, 0, 6), h, "wallpaper", GREEN)
	Sculpt.box(r, Sculpt.mat("", Color("020203")), Vector3(3, 3, 0.1), Vector3(0, 1.4, -8.8))
	for i in 3:
		var dn := Sculpt.pivot(r, Vector3(-1.42, 0, 3.0 - i * 3.6))
		dn.rotation.y = PI / 2
		door_leaf(dn, Vector3(-0.5, 0, 0), 1.0, 2.1, tr("ODA %d") % nums[i])
		picture(r, Vector3(1.42, 1.7, 2.0 - i * 3.6), -PI / 2, (nums[i] * 3) % 12, 0.45)
		flick.append(lamp(r, Vector3(0, 2.7, 3.2 - i * 4.4), Color("ffcf8c"), 5.0, 1.5 if i < 2 else 0.7))
	Sculpt.box(r, Sculpt.mat("wood"), Vector3(0.4, 0.75, 1.0), Vector3(1.22, 0.37, -3.4), 0, 0.03)
	plant(r, Vector3(1.15, 0, 5.3))
	_cam(o + Vector3(1.1, 2.45, 5.6), o + Vector3(-0.25, 0.75, -1.2), 66)

func _stairs(o: Vector3) -> void:
	var r := Sculpt.pivot(self, o)
	floors(r, -2.4, -4, 2.4, 3, 4.6, "marble", Color("8a9088"))
	wall(r, Vector3(-2.4, 0, -4), Vector3(2.4, 0, -4), 4.6, "plaster", Color("7c8a7c"))
	wall(r, Vector3(-2.4, 0, 3), Vector3(-2.4, 0, -4), 4.6, "plaster", Color("7c8a7c"))
	wall(r, Vector3(2.4, 0, -4), Vector3(2.4, 0, 3), 4.6, "plaster", Color("7c8a7c"))
	for i in 11:
		Sculpt.box(r, Sculpt.mat("wood", Color("a09088")), Vector3(1.9, 0.2, 0.34), Vector3(-1.3, 0.1 + i * 0.2, -0.2 - i * 0.32), 0.8, 0.02)
		Sculpt.box(r, Sculpt.mat("carpet"), Vector3(0.9, 0.02, 0.36), Vector3(-1.3, 0.21 + i * 0.2, -0.2 - i * 0.32), 0.8)
		Sculpt.loft(r, Sculpt.mat("brass", Color("a09080")), [[0, 0.02, 0.02], [0.4, 0.03, 0.03], [0.8, 0.02, 0.02]], Vector3(-0.32, 0.2 + i * 0.2, -0.2 - i * 0.32), 5)
	var rail := Sculpt.box(r, Sculpt.mat("wood"), Vector3(0.08, 0.08, 4.2), Vector3(-0.32, 2.05, -1.8))
	rail.rotation.x = atan(0.2 / 0.32)
	text(r, "KAT 3", Vector3(1.2, 2.2, -3.9), 90, Color("c03028"))
	flick.append(lamp(r, Vector3(0.9, 3.4, -1.5), Color("d8f0c0"), 7, 1.5))
	_cam(o + Vector3(2.0, 2.7, 2.7), o + Vector3(-0.4, 0.95, -1.5), 72)

func _laundry(o: Vector3) -> void:
	var r := Sculpt.pivot(self, o)
	floors(r, -3, -4, 3, 3, 2.8, "tile", Color("8a948c"))
	wall(r, Vector3(-3, 0, -4), Vector3(3, 0, -4), 2.8, "tile", Color("b0bcb0"), [], false)
	wall(r, Vector3(-3, 0, 3), Vector3(-3, 0, -4), 2.8, "tile", Color("b0bcb0"), [], false)
	wall(r, Vector3(3, 0, -4), Vector3(3, 0, 3), 2.8, "tile", Color("b0bcb0"), [], false)
	for i in 4:
		var x := -2.2 + i * 1.1
		Sculpt.box(r, Sculpt.mat("plaster", Color("d0d4cc")), Vector3(0.95, 1.05, 0.8), Vector3(x, 0.52, -3.5), 0, 0.04)
		for q in [[0.3, "metal", 0.0], [0.24, "", 0.03]]:
			var dr := Sculpt.loft(r, Sculpt.mat(q[1], Color.WHITE if q[1] != "" else Color("10181c")), [[0, q[0], q[0]], [0.05, q[0], q[0]]], Vector3(x, 0.52, -3.13 + q[2]), 12)
			dr.rotation.x = PI / 2
		Sculpt.box(r, Sculpt.mat("", Color("c03028") if i == 2 else Color("60a050"), 0.8), Vector3(0.05, 0.05, 0.02), Vector3(x + 0.3, 0.95, -3.09))
	line_sheet(r, Vector3(-1.9, 0, -0.9))
	line_sheet(r, Vector3(1.5, 0, -1.6))
	Sculpt.loft(r, Sculpt.mat("wood", Color("c0a080")), [[0, 0.28, 0.2], [0.45, 0.36, 0.28], [0.47, 0.3, 0.22], [0.2, 0.26, 0.2]], Vector3(2.2, 0, 0.7), 10)
	flick.append(lamp(r, Vector3(0, 2.7, -1.8), Color("c8f0e0"), 7, 1.7))
	_cam(o + Vector3(-2.5, 2.45, 2.7), o + Vector3(0.4, 0.75, -1.7), 72)

func line_sheet(r: Node3D, p: Vector3) -> void:
	Sculpt.box(r, Sculpt.mat("", Color("30302c")), Vector3(6, 0.015, 0.015), Vector3(0, 2.3, p.z))
	Sculpt.loft(r, Sculpt.mat("cloth", Color("d4d6c8")), [[0.75, 0.62, 0.07], [1.2, 0.58, 0.03], [1.8, 0.57, 0.05], [2.3, 0.55, 0.012]], Vector3(p.x, 0, p.z), 12)

const ROOM_X := 90.0
var cab := -1  # asansör kabininin "oda" sırası
func room_pos(i: int) -> Vector3: return CAB if i == cab else Vector3(ROOM_X + i * 16, 0, 0)

const CAB := Vector3(4.3, 0, 0.5)
## Kabindeki oyuncu pilotun masası: ekran, test kutusu, telefon, düğme paneli
func _cab_desk() -> void:
	cab = rooms.size()
	var r := Sculpt.pivot(self, CAB)
	Sculpt.box(r, Sculpt.mat("wood", Color("a08878")), Vector3(1.5, 0.05, 0.26), Vector3(0.85, 0.98, 0.92), 0.8, 0.01)
	var m := Sculpt.pivot(r, Vector3(1.0, 1.2, 0.93))
	m.rotation.y = PI - 0.6
	Sculpt.box(m, Sculpt.mat("plaster", Color("a8a490")), Vector3(0.42, 0.34, 0.12), Vector3(0, 0, -0.03), 0, 0.03)
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.35, 0.24)
	scr.mesh = qm
	scr.position.z = 0.036
	scr.material_override = Sculpt.mat("", Color("3a5a4a"), 0.7)
	m.add_child(scr)
	var tc := Sculpt.pivot(r, Vector3(0.58, 1.1, 0.93))
	tc.rotation.y = PI - 0.6
	Sculpt.box(tc, Sculpt.mat("metal", Color("8a9c90")), Vector3(0.26, 0.2, 0.14), Vector3.ZERO, 0, 0.02)
	for k in 6: Sculpt.ball(tc, Sculpt.mat("", Color("e0a840") if k % 2 else Color("60c070"), 0.7), Vector3(-0.07 + (k % 3) * 0.07, 0.04 - (k / 3) * 0.07, 0.075), Vector3.ONE * 0.017, 6)
	var bk := Sculpt.mat("plaster", Color("2c2628"))
	Sculpt.loft(r, bk, [[0, 0.1, 0.09], [0.06, 0.07, 0.06], [0.09, 0.05, 0.04]], Vector3(1.4, 1.0, 0.9), 10)
	var hs := Sculpt.pivot(r, Vector3(1.4, 1.12, 0.9))
	Sculpt.box(hs, bk, Vector3(0.24, 0.035, 0.05), Vector3.ZERO, 0, 0.01)
	for s in [-1, 1]: Sculpt.box(hs, bk, Vector3(0.06, 0.06, 0.06), Vector3(0.1 * s, -0.02, 0), 0, 0.01)
	Sculpt.box(r, Sculpt.mat("brass"), Vector3(0.2, 0.42, 0.03), Vector3(0.22, 1.36, 1.03), 0, 0.01)
	for k in 6: Sculpt.ball(r, Sculpt.mat("", Color("ffd070") if k != 3 else Color("e04030"), 0.8), Vector3(0.17 + (k % 2) * 0.1, 1.5 - (k / 2) * 0.13, 1.0), Vector3.ONE * 0.026, 7)
	rooms.append({"root": r, "lamp": Sculpt.omni(r, Vector3(0.9, 1.6, 0.6), Color("ffd8a0"), 1.6, 0.6), "ceil": Sculpt.omni(r, Vector3(1.4, 2.3, 0), Color("ffe0b0"), 3.0, 0.9), "corr": Sculpt.omni(self, Vector3(3.2, 2.3, 0.5), Color("a8c0a8"), 3.4, 0.7), "screen": scr, "hs": hs})

## Pilotun elindeki flaşlı fotoğraf makinesi
static func photo_cam(p: Node3D, at: Vector3) -> Node3D:
	var n := Sculpt.pivot(p, at)
	Sculpt.box(n, Sculpt.mat("plaster", Color("2a2628")), Vector3(0.15, 0.1, 0.06), Vector3.ZERO, 0, 0.01)
	Sculpt.box(n, Sculpt.mat("brass"), Vector3(0.152, 0.018, 0.062), Vector3(0, 0.03, 0))
	Sculpt.box(n, Sculpt.mat("", Color("e8f0ff"), 0.8), Vector3(0.07, 0.045, 0.04), Vector3(0.03, 0.075, -0.005), 0, 0.008)
	Sculpt.loft(n, Sculpt.mat("metal"), [[0, 0.035, 0.035], [0.05, 0.032, 0.032]], Vector3(-0.02, -0.005, -0.03), 10).rotation.x = -PI / 2
	return n

func _room(i: int, col: Color) -> void:
	var r := Sculpt.pivot(self, room_pos(i))
	var h := 2.8
	var wc: Color = GREEN.lerp(col, 0.22)
	floors(r, -2.5, -2.4, 2.5, 2.6, h, "wood", Color("b0a090"))
	wall(r, Vector3(-2.5, 0, -2.4), Vector3(2.5, 0, -2.4), h, "wallpaper", wc)
	wall(r, Vector3(2.5, 0, -2.4), Vector3(2.5, 0, 2.6), h, "wallpaper", wc)
	wall(r, Vector3(-2.5, 0, 2.6), Vector3(-2.5, 0, -2.4), h, "wallpaper", wc, [2.45, 1.05, 2.15])
	wall(r, Vector3(2.5, 0, 2.6), Vector3(-2.5, 0, 2.6), h, "wallpaper", wc)
	Sculpt.box(r, Sculpt.mat("carpet"), Vector3(3.2, 0.02, 2.4), Vector3(0.1, 0.01, 0.6), 0.8)
	# kapı önü koridoru
	floors(r, -4.4, -3, -2.5, 3, h, "carpet", Color("8a8a8a"))
	wall(r, Vector3(-4.3, 0, 3), Vector3(-4.3, 0, -3), h, "wallpaper", Color("5c6a5e"))
	var cl := Sculpt.omni(r, Vector3(-3.6, 2.2, 0.6), Color("a8c0a8"), 3.6, 1.1)
	var door := door_leaf(r, Vector3(-2.5, 0, 0.13), 1.0, 2.13, tr("ODA %d") % (i + 1))
	# masa
	for x in [-1.35, 1.35]:
		for z in [-1.15, -0.5]: Sculpt.loft(r, Sculpt.mat("wood"), [[0, 0.03, 0.03], [0.1, 0.045, 0.045], [0.4, 0.035, 0.035], [0.72, 0.05, 0.05]], Vector3(x, 0, z), 6)
	Sculpt.box(r, Sculpt.mat("wood", Color("c0a898")), Vector3(3.0, 0.07, 0.95), Vector3(0, 0.75, -0.82), 0.7, 0.02)
	Sculpt.box(r, Sculpt.mat("panel", Color("b09888")), Vector3(2.7, 0.16, 0.8), Vector3(0, 0.64, -0.82), 0.7)
	# tüplü monitör
	var m := Sculpt.pivot(r, Vector3(0, 0.79, -0.95))
	var grey := Sculpt.mat("plaster", Color("a8a490"))
	Sculpt.box(m, grey, Vector3(0.4, 0.06, 0.34), Vector3(0, 0.03, 0), 0, 0.02)
	Sculpt.box(m, grey, Vector3(0.78, 0.6, 0.3), Vector3(0, 0.38, 0.06), 0, 0.045)
	Sculpt.loft(m, grey, [[0, 0.36, 0.28], [0.2, 0.3, 0.23], [0.36, 0.17, 0.15]], Vector3(0, 0.38, -0.06), 12, 5).rotation.x = -PI / 2
	Sculpt.box(m, Sculpt.mat("", Color("16181a")), Vector3(0.64, 0.46, 0.02), Vector3(0, 0.4, 0.212))
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.58, 0.4)
	scr.mesh = qm
	scr.position = Vector3(0, 0.4, 0.225)
	m.add_child(scr)
	scr.material_override = Sculpt.mat("", Color("3a5a4a"), 0.7)
	Sculpt.omni(m, Vector3(0, 0.42, 0.6), Color("a0ffc8"), 1.6, 0.35)
	for k in 3: Sculpt.ball(m, Sculpt.mat("", [Color("d04030"), Color("d0a030"), Color("50a050")][k], 0.7), Vector3(0.2 + k * 0.05, 0.115, 0.215), Vector3.ONE * 0.012, 5)
	# çevirmeli telefon
	var ph := Sculpt.pivot(r, Vector3(0.82, 0.79, -0.68))
	ph.rotation.y = -0.35
	var bk := Sculpt.mat("plaster", Color("2c2628"))
	Sculpt.loft(ph, bk, [[0, 0.16, 0.14], [0.02, 0.16, 0.14], [0.09, 0.1, 0.09, 0, -0.02], [0.13, 0.07, 0.05, 0, -0.045]], Vector3.ZERO, 12, 3.2)
	var dl := Sculpt.pivot(ph, Vector3(0, 0.075, 0.045))
	dl.rotation.x = 0.75
	Sculpt.loft(dl, Sculpt.mat("brass"), [[0, 0.085, 0.085], [0.012, 0.085, 0.085]], Vector3.ZERO, 14)
	Sculpt.loft(dl, Sculpt.mat("cloth", Color("e8e0cc")), [[0.012, 0.035, 0.035], [0.017, 0.035, 0.035]], Vector3.ZERO, 10)
	for k in 10: Sculpt.loft(dl, bk, [[0.011, 0.012, 0.012], [0.015, 0.012, 0.012]], Vector3(cos(k * 0.52 + 1.2) * 0.06, 0, sin(k * 0.52 + 1.2) * 0.06), 6)
	var hs := Sculpt.pivot(ph, Vector3(0, 0.165, -0.045))
	hs.name = "hs"
	var tube := Sculpt.loft(hs, bk, [[-0.15, 0.03, 0.03], [-0.1, 0.018, 0.022], [0.1, 0.018, 0.022], [0.15, 0.03, 0.03]], Vector3.ZERO, 7)
	tube.rotation.z = PI / 2
	for s in [-1, 1]: Sculpt.loft(hs, bk, [[-0.05, 0.04, 0.04], [-0.03, 0.038, 0.038], [0.015, 0.022, 0.022]], Vector3(0.14 * s, 0, 0), 8)
	# test cihazı
	var tc := Sculpt.pivot(r, Vector3(-0.92, 0.79, -0.8))
	tc.rotation.y = 0.3
	Sculpt.box(tc, Sculpt.mat("metal", Color("8a9c90")), Vector3(0.62, 0.34, 0.36), Vector3(0, 0.17, 0), 0, 0.03)
	Sculpt.box(tc, Sculpt.mat("", Color("204838"), 0.8), Vector3(0.24, 0.17, 0.02), Vector3(-0.14, 0.2, 0.18))
	for k in 6: Sculpt.ball(tc, Sculpt.mat("", Color("e0a840") if k % 2 else Color("60c070"), 0.7), Vector3(0.07 + (k % 3) * 0.08, 0.25 - (k / 3) * 0.08, 0.182), Vector3.ONE * 0.02, 6)
	Sculpt.loft(tc, Sculpt.mat("metal"), [[0, 0.01, 0.01], [0.3, 0.008, 0.008], [0.31, 0.03, 0.03], [0.35, 0.02, 0.02]], Vector3(0.24, 0.34, -0.08), 6)
	# masa lambası
	Sculpt.loft(r, Sculpt.mat("brass"), [[0, 0.09, 0.09], [0.03, 0.08, 0.08], [0.05, 0.02, 0.02], [0.32, 0.015, 0.015]], Vector3(1.3, 0.79, -1.05), 8)
	Sculpt.loft(r, Sculpt.mat("", Color("7aa86a"), 0.75), [[0.26, 0.17, 0.17], [0.42, 0.08, 0.08], [0.44, 0.02, 0.02]], Vector3(1.3, 0.79, -1.05), 10)
	var lp := Sculpt.omni(r, Vector3(1.15, 1.15, -0.7), Color("ffd8a0"), 4.6, 1.5)
	var ce := lamp(r, Vector3(0, 2.72, 0.5), Color("ffe0b0"), 5.5, 0.9)
	# kapı düğmesi
	Sculpt.box(r, Sculpt.mat("metal"), Vector3(0.05, 0.3, 0.2), Vector3(-2.4, 1.35, -1.35), 0, 0.01)
	var btn := Sculpt.ball(r, Sculpt.mat("", Color("d03828"), 0.9), Vector3(-2.36, 1.38, -1.35), Vector3(0.03, 0.055, 0.055), 8)
	# oda eşyaları
	picture(r, Vector3(-1.5, 1.9, -2.32), 0, (i * 5 + 2) % 12, 0.6)
	picture(r, Vector3(1.55, 1.95, -2.32), 0, (i * 5 + 7) % 12, 0.5)
	Sculpt.box(r, Sculpt.mat("wood"), Vector3(1.1, 0.12, 0.08), Vector3(0, 2.32, -2.3), 1)
	Sculpt.box(r, Sculpt.mat("", Color("142030"), 0.8), Vector3(0.9, 0.95, 0.05), Vector3(0, 1.8, -2.33))
	for q in [Vector3(0.05, 0.95, 0.07), Vector3(0.9, 0.05, 0.07)]: Sculpt.box(r, Sculpt.mat("wood", Color("d0c8b8")), q, Vector3(0, 1.8, -2.31))
	for s in [-1, 1]: Sculpt.loft(r, Sculpt.mat("cloth", col.darkened(0.45)), [[0.95, 0.2, 0.05], [1.5, 0.12, 0.04], [2.3, 0.22, 0.05]], Vector3(0.58 * s, 0, -2.24), 8)
	Sculpt.box(r, Sculpt.mat("wood", Color("a89080")), Vector3(1.15, 0.35, 2.0), Vector3(1.8, 0.2, 1.4), 0.8, 0.03)
	Sculpt.box(r, Sculpt.mat("cloth", col.darkened(0.3)), Vector3(1.2, 0.22, 1.9), Vector3(1.8, 0.46, 1.4), 0, 0.08)
	Sculpt.box(r, Sculpt.mat("cloth", Color("d8d4c4")), Vector3(0.7, 0.14, 0.4), Vector3(1.8, 0.62, 2.15), 0, 0.06)
	Sculpt.box(r, Sculpt.mat("panel", Color("a08878")), Vector3(0.6, 2.0, 1.1), Vector3(2.15, 1.0, -1.2), 0, 0.03)
	# asansör kolu paneli
	rooms.append({"root": r, "door": door, "lamp": lp, "ceil": ce, "corr": cl, "screen": scr, "btn": btn, "hs": hs, "closed": false, "calls": ph})
	_cam(room_pos(i) + Vector3(2.2, 2.55, 2.3), room_pos(i) + Vector3(-0.9, 0.85, -0.7), 78)

func set_door(i: int, closed: bool, instant := false) -> void:
	var r: Dictionary = rooms[i]
	if r["closed"] == closed and not instant: return
	r["closed"] = closed
	# kapalı: +90° (duvar boyunca), açık: koridora doğru
	var a := PI / 2 if closed else PI * 0.96
	if instant: r["door"].rotation.y = a
	else:
		create_tween().tween_property(r["door"], "rotation:y", a, 0.18)
		Sfx.at(r["root"], "doorslam", r["root"].position + Vector3(-2.5, 1.2, -0.3), 1.0, 14)
	r["btn"].material_override = Sculpt.mat("", Color("40c858") if closed else Color("d03828"), 0.9)

func open_elevator(k: float) -> void:
	for i in 2: edoor.get_child(i).position.z = (0.45 + 0.88 * k) * (-1 if i == 0 else 1)
func open_gate(k: float) -> void:
	gate.get_child(0).rotation.y = k * 1.5
	gate.get_child(1).rotation.y = PI - k * 1.5
