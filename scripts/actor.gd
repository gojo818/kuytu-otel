class_name Actor extends Sprite3D
## 3B sahnede duran piksel karakter
var ch := 0
var anom := 0
var kind := "guest"  # guest | staff | beast
var moving := false
var t := randf() * 5
var base_y := 0.0

func setup(k: String, c := 0, a := 0, col := Color.WHITE) -> Actor:
	kind = k
	ch = c
	anom = a
	pixel_size = 0.0186
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = true
	texture = Pix.staff(col) if k == "staff" else (Pix.beast() if k == "beast" else Pix.tex(c, a))
	offset = Vector2(0, texture.get_height() / 2.0 - 1)
	return self

func _process(d: float) -> void:
	t += d
	var f := 0
	if moving: f = [0, 1, 0, 2][int(t * 7) % 4]
	if kind == "guest": texture = Pix.tex(ch, anom, f)
	elif kind == "beast":
		texture = Pix.beast(int(t * (6 if moving else 1.2)) % 2)
		offset.x = 1.0 if fmod(t, 2.3) < 0.2 and int(t * 30) % 2 == 0 else 0.0
	position.y = base_y + (0.02 if moving and f != 0 else 0.0)
