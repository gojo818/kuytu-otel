class_name Actor extends Sprite3D
## 3B sahnede duran piksel karakter
var ch := 0
var anom := 0
var mut := 0  # 1 şişen kafa, 2 açılmış kafa
var kind := "guest"  # guest | beast | face
var moving := false
var t := randf() * 5
var base_y := 0.0

func setup(k: String, c := 0, a := 0) -> Actor:
	kind = k
	ch = c
	anom = a
	mut = 0
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = k != "face"
	pixel_size = {"guest": 0.0146, "beast": 0.0128, "face": 0.0062}[k]
	texture = _tex(0)
	offset = Vector2(0, texture.get_height() / 2.0 - 2) if k != "face" else Vector2.ZERO
	return self

func _tex(f: int) -> Texture2D:
	match kind:
		"beast": return Pix.beast((2 if moving else 0) + int(t * (6 if moving else 1.2)) % 2)
		"face": return Pix.face(int(t * 14) % 2)
	if mut == 1: return Pix.tex(ch, 0, 0, 1)
	if mut == 2: return Pix.tex(ch, 0, 0, 2 + int(t * 9) % 2)
	return Pix.tex(ch, anom, f)

func _process(d: float) -> void:
	t += d
	var f := 0
	if moving: f = [0, 1, 0, 2][int(t * 7) % 4]
	texture = _tex(f)
	if kind == "beast" or mut > 0: offset.x = 1.0 if (mut > 0 or fmod(t, 2.3) < 0.2) and int(t * 30) % 2 == 0 else 0.0
	position.y = base_y + (0.02 if moving and f != 0 and kind != "face" else 0.0)
