class_name Avatar extends Node3D
## Başka bir oyuncu: piksel gövde + ayrı baş + eklemli 3B kollar. Baş ve eller ağdan gelen duruşu izler.
## Duruş (18 sayı, odaya göre): baş konum/açı, sol el konum/açı, sağ el konum/açı
const PS := 0.0146
const EYE := 1.56  # ayaktan göze
const SHOULDER := 1.25
const BONE := 0.27
var col := Color.WHITE
var body := Sprite3D.new()
var head := Sprite3D.new()
var hands: Array[Node3D] = []
var arms: Array = []  # [üst, alt] x 2
var tag := Label3D.new()
var want := PackedFloat32Array()
var cur := PackedFloat32Array()
var fresh := 0.0  # son duruş paketinden beri geçen süre tersine sayar
var look_from := Vector3.ZERO  # hangi kameradan görülüyor
var byaw := 0.0
var t := randf() * 9

func setup(c: Color, n: String) -> Avatar:
	col = c
	for s in [body, head]:
		s.pixel_size = PS
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = true
		add_child(s)
	body.texture = Pix.staff(0, col)
	head.texture = Pix.staff(6, col)
	body.offset.y = Pix.H / 2.0 - 2
	head.offset.y = -30  # dönme noktası boyun
	var m := Sculpt.mat("cloth", c.darkened(0.12))
	for i in 2:
		var h := Node3D.new()
		add_child(h)
		VRRig.glove(h, i == 0)
		hands.append(h)
		var pr := []
		for k in 2: pr.append(Sculpt.loft(self, m, [[0.0, 0.05 - k * 0.008, 0.05 - k * 0.008], [0.5, 0.047 - k * 0.006, 0.047 - k * 0.006], [1.0, 0.042 - k * 0.006, 0.042 - k * 0.006]], Vector3.ZERO, 8))
		arms.append(pr)
	tag.text = n
	tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tag.font = load("res://fonts/VT323.ttf")
	tag.font_size = 44
	tag.pixel_size = 0.0028
	tag.modulate = c.lightened(0.4)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)
	return self

## Klavye/dokunmatik oyuncunun elleri: yanda durur, cihaz kullanırken öne uzanır, el sallar
static func flat_pose(p: Vector3, yaw: float, pitch: float, busy: bool, wave: float) -> PackedFloat32Array:
	var b := Basis(Vector3.UP, yaw)
	var o := PackedFloat32Array([p.x, p.y, p.z, pitch, yaw, 0.0])
	for s in [-1, 1]:
		var h := Vector3(0.24 * s, -0.86, -0.05)
		var e := Vector3(-1.2, 0, 0)
		if busy:
			h = Vector3(0.16 * s, -0.42, -0.42)
			e = Vector3(-0.25, 0, 0)
		if s == 1 and wave > 0:
			h = Vector3(0.36 + 0.1 * sin(wave * 11), 0.12, -0.2)
			e = Vector3(1.35, 0, -0.5 * sin(wave * 11))
		h = p + b * h
		var q := (b * Basis.from_euler(e)).get_euler()
		o.append_array([h.x, h.y, h.z, q.x, q.y, q.z])
	return o

static func valid(p: PackedFloat32Array) -> bool:
	if p.size() != 18: return false
	for i in 18: if not is_finite(p[i]) or absf(p[i]) > 7.0: return false
	return true

func pose(p: PackedFloat32Array) -> void:
	want = p
	if cur.size() != 18: snap()

func snap() -> void:
	cur = want.duplicate()
	if cur.size() == 18: byaw = cur[4]

func hand_pos(i: int) -> Vector3: return hands[i].global_position

func _bone(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := b - a
	var l := maxf(y.length(), 0.01)
	y /= l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	m.transform = Transform3D(Basis(x, y * l, x.cross(y)), a)

func _process(d: float) -> void:
	t += d
	fresh -= d
	if want.size() != 18 or not visible: return
	var k := 1 - exp(-14 * d)
	for i in 18: cur[i] = lerp_angle(cur[i], want[i], k) if i % 6 > 2 else lerpf(cur[i], want[i], k)
	byaw = lerp_angle(byaw, cur[4], 1 - exp(-5 * d))
	var hp := Vector3(cur[0], cur[1], cur[2])
	var to := look_from - (global_position + hp)
	to.y = 0
	if to.length() < 0.05: to = Vector3.BACK
	to = to.normalized()
	var face := Basis(Vector3.UP, atan2(to.x, to.z))
	var front := (Basis(Vector3.UP, byaw) * Vector3.FORWARD).dot(to) > -0.1
	var hfront := (Basis(Vector3.UP, cur[4]) * Vector3.FORWARD).dot(to) > -0.1
	var feet := Vector3(hp.x, hp.y - EYE + sin(t * 1.7) * 0.004, hp.z)
	body.texture = Pix.staff(0 if front else 3, col)
	head.texture = Pix.staff(6 if hfront else 7, col)
	body.transform = Transform3D(face, feet)
	# baş: yana yatma ve öne eğilme ekranda görünür
	var tilt: float = cur[5] * (-1 if hfront else 1)
	head.transform = Transform3D(face * Basis(Vector3.BACK, clampf(tilt, -0.8, 0.8)), hp + Vector3(0, -11 * PS + clampf(cur[3], -0.9, 0.6) * 0.05, 0) + to * (0.03 + maxf(0, -cur[3]) * 0.06))
	tag.position = hp + Vector3.UP * 0.42
	var right := Basis(Vector3.UP, byaw) * Vector3.RIGHT
	var side := clampf(right.dot(face.x) * 3, -1, 1)
	for i in 2:
		var o := 6 + i * 6
		var h := hands[i]
		h.transform = Transform3D(Basis.from_euler(Vector3(cur[o + 3], cur[o + 4], cur[o + 5])), Vector3(cur[o], cur[o + 1], cur[o + 2]))
		var sg := (-1.0 if i == 0 else 1.0)
		var sh := feet + Vector3(0, SHOULDER, 0) + face.x * 0.168 * side * sg + to * 0.02
		var wr := h.transform * Vector3(0, -0.02, 0.1)
		var v := wr - sh
		var bend := sqrt(maxf(0, BONE * BONE - v.length_squared() / 4))
		var od := (Vector3.DOWN + right * 0.35 * sg - Basis(Vector3.UP, byaw) * Vector3.FORWARD * 0.4)
		od = (od - v.normalized() * od.dot(v.normalized())).normalized()
		var el := sh + v / 2 + od * bend
		_bone(arms[i][0], sh, el)
		_bone(arms[i][1], el, wr)
