class_name Pix extends RefCounted
## Karakter görselleri: chars/*.png (tools/gen_chars.py üretir, 64 piksel genişlik)
const W := 64
const H := 136
const NAMES := ["İŞ ADAMI", "TURİST", "TEYZE", "AŞÇI", "PALYAÇO", "ÖĞRENCİ", "DOKTOR", "RAHİBE", "VEBA DOKTORU", "GELİN", "TAMİRCİ", "FENERCİ", "ASANSÖRCÜ"]
const OPERATOR := 12
const WOMEN := [2, 7, 9]
## Kayıt testinde görülebilen farklar
enum {NONE, EYES, ARM, NOITEM, MIRROR, COLOR, NECK, SMILE, LEGS}
static var _cache := {}
static var _sheets := {}

static func _sheet(n: String) -> Image:
	if not _sheets.has(n):
		var im: Image = load("res://chars/%s.png" % n).get_image()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_sheets[n] = im
	return _sheets[n]

static func _cell(n: String, r: Rect2i) -> ImageTexture:
	var k := "%s%s" % [n, r.position]
	if not _cache.has(k): _cache[k] = ImageTexture.create_from_image(_sheet(n).get_region(r))
	return _cache[k]

## fr: 0 durur, 1-2 yürür. mut: 0 insan, 1 kafa şişer, 2-3 kafa açılır
static func tex(ch: int, anom := 0, fr := 0, mut := 0) -> ImageTexture:
	return _cell("g%d" % ch, Rect2i((mut - 1 if mut > 0 else fr) * W, (9 if mut > 0 else anom) * H, W, H))

static func beast(fr := 0) -> ImageTexture: return _cell("beast", Rect2i(fr * 120, 0, 120, 168))
static func face(fr := 0) -> ImageTexture: return _cell("face", Rect2i(fr * 160, 0, 160, 160))

## Oyuncu gövdesi/başı; kırmızı üniforma oyuncunun rengine boyanır
static func staff(i: int, c: Color) -> ImageTexture:
	var k := "s%d%s" % [i, c.to_html()]
	if not _cache.has(k):
		var im := _sheet("staff").get_region(Rect2i(i * W, 0, W, H))
		for y in H:
			for x in W:
				var p := im.get_pixel(x, y)
				if p.a > 0 and p.r > p.g * 2.4 and p.r > p.b * 1.7: im.set_pixel(x, y, Color(c.r * p.r * 1.5, c.g * p.r * 1.5, c.b * p.r * 1.5).clamp())
		_cache[k] = ImageTexture.create_from_image(im)
	return _cache[k]
