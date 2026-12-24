class_name Pix extends RefCounted
## Bütün karakterler burada piksel piksel çizilir (48x100). Anomaliler çizime işlenir.
const W := 48
const H := 100
const NAMES := ["TERZİ", "DUL", "BOĞULAN", "AŞÇI", "PALYAÇO", "MADENCİ", "KORKULUK", "RAHİBE", "VEBA DOKTORU", "GELİN", "KUKLA", "FENERCİ"]
## Kayıt testinde görülebilen farklar
enum {NONE, EYES, ARM, NOITEM, MIRROR, COLOR, NECK, SMILE, LEGS}
static var _cache := {}
var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
var eyes: Array[Vector2i] = []
var mouth := Vector2i(24, 20)
var frame := 0
var an := 0
var up := 0  # baş kayması (uzun boyun)

static func tex(ch: int, anom := 0, fr := 0) -> ImageTexture:
	var k := "%d|%d|%d" % [ch, anom, fr]
	if not _cache.has(k):
		var p := Pix.new()
		p.an = anom
		p.frame = fr
		p.paint(ch)
		_cache[k] = ImageTexture.create_from_image(p.im)
	return _cache[k]

static func staff(c: Color) -> ImageTexture:
	var k := "s" + c.to_html()
	if not _cache.has(k):
		var p := Pix.new()
		p._staff(c)
		_cache[k] = ImageTexture.create_from_image(p.im)
	return _cache[k]

static func beast(fr := 0) -> ImageTexture:
	var k := "b%d" % fr
	if not _cache.has(k):
		var p := Pix.new()
		p.im = Image.create(72, 124, false, Image.FORMAT_RGBA8)
		p.frame = fr
		p._beast()
		_cache[k] = ImageTexture.create_from_image(p.im)
	return _cache[k]

# ---------- fırçalar ----------
func px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height(): im.set_pixel(x, y, c)
func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h: for i in w: px(x + i, y + j, c)
func line(x0: int, y0: int, x1: int, y1: int, c: Color, w := 1) -> void:
	var n := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var t := float(i) / maxi(n, 1)
		rect(roundi(lerpf(x0, x1, t)), roundi(lerpf(y0, y1, t)), w, 1, c)
## Satır satır gövde: anahtarlar [y, sol, sağ]; ışık soldan, gölge sağda, arası dither
func form(keys: Array, c: Color, rough := 0.0) -> void:
	var li := c.lightened(0.18)
	var dk := Color(c.r * 0.62, c.g * 0.6, c.b * 0.7)
	for k in keys.size() - 1:
		var a: Array = keys[k]
		var b: Array = keys[k + 1]
		for y in range(a[0], b[0] + (1 if k == keys.size() - 2 else 0)):
			var t := float(y - a[0]) / maxf(b[0] - a[0], 1)
			var l := roundi(lerpf(a[1], b[1], t))
			var r := roundi(lerpf(a[2], b[2], t))
			if rough > 0:
				l += int(_n(y, 3) < rough)
				r -= int(_n(y, 7) < rough)
			for x in range(l, r + 1):
				var u := float(x - l + 0.5) / (r - l + 1)
				var q := c
				if u < 0.16: q = li
				elif u > 0.74 or (u > 0.6 and (x + y) % 2 == 0): q = dk
				if _n(x * 5 + y * 31, 11) < 0.05: q = q.darkened(0.14)
				px(x, y, q)
func _n(a: int, b: int) -> float: return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)
func eye(x: int, y: int, c := Color("141014")) -> void:
	eyes.append(Vector2i(x, y))
	px(x, y, c)
func legs(c: Color, y0: int, x1 := 20, x2 := 27, shoe := Color("15101a"), w := 2) -> void:
	var s: int = [0, 1, -1][frame]
	for e in [[x1, s], [x2, -s]]:
		var foot: int = e[0] + e[1] * 4
		var lift := 1 if e[1] < 0 else 0
		line(e[0], y0, foot, 96 - lift, c, w)
		for y in range(y0, 97 - lift, 1): if (y % 9) == 0: px(roundi(lerpf(e[0], foot, float(y - y0) / (96 - y0))) + w - 1, y, c.darkened(0.4))
		rect(foot - 2, 97 - lift, w + 2, 2, shoe)
	if an == LEGS:
		line(24, y0, 24, 96, c.darkened(0.15), w)
		rect(22, 97, w + 2, 2, shoe)
func arm(x0: int, y0: int, x1: int, y1: int, x2: int, y2: int, c: Color, hand: Color, w := 3) -> void:
	line(x0, y0, x1, y1, c, w)
	line(x1, y1, x2, y2, c.darkened(0.12), w)
	rect(x2, y2 + 1, w, 3, hand)
	px(x2 - 1, y2 + 3, hand)
func head(w: int, h: int, y: int, c: Color) -> void:
	y -= up
	var x := 24 - w / 2
	form([[y, x + 2, x + w - 3], [y + 1, x + 1, x + w - 2], [y + 2, x, x + w - 1], [y + h - 3, x, x + w - 1], [y + h - 1, x + 2, x + w - 3]], c)
func neck(y: int, c: Color, w := 3) -> void: rect(24 - w / 2, y - 3 - up, w, 5 + up, c.darkened(0.25))
func tint(c: Color, alt: Color) -> Color: return alt if an == COLOR else c
func blood(x: int, y: int, n: int, sd: int) -> void:
	for i in n:
		var a := x + int(_n(i, sd) * 9) - 4
		var b := y + int(_n(i, sd + 5) * 11) - 5
		if a >= 0 and b >= 0 and a < W and b < H and im.get_pixel(a, b).a > 0:
			px(a, b, Color("8a1016"))
			if _n(i, sd + 9) < 0.4: px(a, b + 1, Color("5c0a10"))

# ---------- misafirler ----------
func paint(ch: int) -> void:
	up = 7 if an == NECK else 0
	var it := an != NOITEM
	match ch:
		0:  # TERZİ: gri-yeşil palto, mezura, dev iğne
			var s := Color("b9a68e")
			var c := tint(Color("56685a"), Color("70506a"))
			legs(Color("2c2c34"), 60)
			arm(14, 32, 11, 44, 12, 54, c, s)
			form([[29, 19, 29], [32, 15, 33], [46, 17, 31], [62, 15, 33], [66, 15, 33]], c)
			line(24, 32, 24, 65, c.darkened(0.45))
			for y in [38, 45, 52]: px(22, y, Color("d8c070"))
			line(18, 30, 19, 48, Color("e6c84c"), 2)
			line(29, 30, 28, 44, Color("e6c84c"), 2)
			for y in range(31, 48, 3): px(18, y, Color("5a4a20"))
			arm(32, 32, 35, 43, 33, 50, c, s)
			if it:
				line(38, 26, 32, 66, Color("dfe6ea"))
				rect(37, 24, 3, 4, Color("aab4bc"))
				px(38, 25, Color(0, 0, 0, 0))
				line(38, 27, 42, 40, Color("c02830"))
				line(42, 40, 36, 48, Color("c02830"))
			neck(29, s)
			head(10, 13, 15, s)
			rect(20, 14 - up, 9, 2, Color("8c8c90"))
			px(19, 16 - up, Color("8c8c90"))
			for x in [21, 26]:
				rect(x - 1, 20 - up, 3, 3, Color("d8d4b0"))
				eye(x, 21 - up)
			mouth = Vector2i(24, 25 - up)
			line(22, 25 - up, 26, 25 - up, Color("5a3a34"))
			for x in [22, 24, 26]: px(x, 26 - up, Color("5a3a34"))
		1:  # DUL: siyah elbise, tül, zambak
			var s := Color("d8d6cc")
			var c := tint(Color("2b2733"), Color("33502f"))
			legs(Color("1a171f"), 84, 21, 26)
			arm(16, 34, 13, 45, 18, 53, c.lightened(0.08), s)
			form([[29, 20, 28], [32, 17, 31], [46, 20, 28], [50, 19, 29], [78, 15, 33], [88, 12, 36], [91, 11, 37]], c, 0.25)
			for y in range(54, 90, 6): line(19 - (y - 54) / 8, y, 29 + (y - 54) / 8, y + 1, c.lightened(0.12))
			arm(29, 34, 33, 45, 27, 52, c.lightened(0.08), s)
			if it:
				line(24, 55, 22, 40, Color("4e7a48"))
				rect(20, 37, 5, 4, Color("f2efe2"))
				px(22, 36, Color("f2efe2"))
				px(22, 39, Color("e0b040"))
				line(26, 55, 27, 43, Color("4e7a48"))
				rect(26, 40, 3, 3, Color("f2efe2"))
			neck(29, s)
			head(9, 12, 16, s)
			for x in [22, 26]:
				rect(x, 21 - up, 1, 5, Color("6a6672"))
				eye(x, 21 - up)
			mouth = Vector2i(24, 25 - up)
			rect(23, 25 - up, 3, 1, Color("7a1420"))
			form([[12 - up, 21, 27], [14 - up, 18, 30], [18 - up, 17, 31]], c)
			for y in range(18, 36):
				for x in range(17, 32): if (x + y) % 3 == 0 and (x < 20 or x > 28 or y % 2 == 0): px(x, y - up, Color("17141c"))
			rect(27, 13 - up, 3, 3, Color("8a1c2c"))
		2:  # BOĞULAN: ıslak elbise, yüzü örten yosunlu saç, su damlaları
			var s := Color("9ab8b4")
			var c := tint(Color("5b98a4"), Color("a48a5b"))
			legs(s.darkened(0.2), 84, 21, 26, s.darkened(0.3))
			arm(15, 36, 12, 50, 13, 62, s, s)
			arm(31, 36, 34, 50, 33, 62, s, s)
			form([[32, 19, 29], [35, 16, 32], [50, 18, 30], [70, 15, 33], [86, 12, 36], [90, 13, 35]], c, 0.5)
			for i in 34:
				var a := 13 + int(_n(i, 2) * 23)
				var b := 60 + int(_n(i, 4) * 36)
				px(a, b, c.lightened(0.4) if i % 2 else Color("2c5c68"))
			neck(32, s)
			head(10, 13, 19, s)
			var hr := Color("16282a")
			form([[16 - up, 20, 28], [19 - up, 17, 31], [30 - up, 17, 31], [44, 18, 30], [50, 20, 27]], hr, 0.5)
			rect(25, 24 - up, 4, 7, s)
			eye(27, 26 - up, Color("e8f4ee"))
			px(26, 26 - up, Color("0c1416"))
			mouth = Vector2i(26, 30 - up)
			for k in 5: line(18 + k * 2, 34, 17 + k * 2, 44 + (k * 3) % 7, Color("28484a"))
			if it:
				line(29, 20 - up, 32, 27 - up, Color("4a8a50"))
				rect(29, 18 - up, 4, 3, Color("e08a50"))
				px(30, 19 - up, Color("f8d090"))
		3:  # AŞÇI: iri, kanlı önlük, satır
			var s := Color("d09a80")
			var c := tint(Color("d8d4c4"), Color("8ea6c0"))
			legs(Color("34343e"), 68, 18, 29, Color("15101a"), 3)
			arm(9, 36, 7, 48, 9, 57, c, s, 4)
			form([[31, 18, 30], [34, 12, 36], [44, 9, 39], [60, 9, 39], [68, 13, 35]], c)
			form([[40, 16, 32], [46, 13, 35], [66, 13, 35], [74, 15, 33]], Color("f0ece0"))
			line(17, 34, 16, 41, Color("f0ece0"), 2)
			line(30, 34, 31, 41, Color("f0ece0"), 2)
			blood(24, 54, 34, 3)
			blood(20, 64, 20, 8)
			arm(36, 36, 39, 48, 36, 55, c, s, 4)
			if it:
				rect(34, 58, 7, 2, Color("5a3420"))
				rect(28, 57, 7, 9, Color("aab2ba"))
				rect(28, 65, 7, 1, Color("e4ecf0"))
				px(29, 58, Color(0, 0, 0, 0))
				blood(31, 62, 9, 1)
			neck(31, s, 7)
			head(14, 14, 18, s)
			rect(18, 27 - up, 12, 3, s.darkened(0.18))
			for x in [21, 27]:
				eye(x, 22 - up)
				rect(x - 1, 20 - up, 3, 1, Color("3a2018"))
			rect(23, 23 - up, 3, 2, Color("c06a58"))
			mouth = Vector2i(24, 27 - up)
			rect(20, 25 - up, 9, 1, Color("3a2018"))
			form([[6 - up, 18, 30], [9 - up, 16, 32], [13 - up, 17, 31], [18 - up, 18, 30]], Color("f0ece0"))
			for x in [20, 24, 28]: line(x, 9 - up, x, 16 - up, Color("b8b4a8"))
		4:  # PALYAÇO: soytarı elması desen, sivri şapka, siyah balon
			var s := Color("ece8e0")
			var c := tint(Color("2f8a84"), Color("b06a2a"))
			legs(Color("e2dccb"), 62, 20, 27, Color("b02a30"))
			if it:
				line(8, 50, 9, 22, Color("9a9a9a"))
				form([[6, 7, 11], [8, 4, 14], [16, 4, 14], [20, 7, 11]], Color("26202c"))
				rect(6, 9, 2, 3, Color("6a6076"))
			arm(15, 35, 11, 43, 7, 48, c, s)
			arm(31, 35, 35, 46, 34, 56, Color("e2dccb"), s)
			form([[32, 19, 29], [35, 15, 33], [50, 16, 32], [62, 13, 35], [66, 16, 32]], c)
			for y in range(34, 66):
				for x in range(13, 36):
					if im.get_pixel(x, y).a > 0 and x >= 24 and y < 65: px(x, y, Color("e2dccb") if (x + y) % 9 < 7 else Color("b8b09c"))
					if im.get_pixel(x, y).a > 0 and absi((x - 15) % 9 - 4) + absi((y - 34) % 11 - 5) < 3: px(x, y, Color("b02a30") if x < 24 else c)
			for x in range(14, 35, 4): form([[30, x, x + 3], [33, x - 1, x + 3]], Color("f4f0e8"))
			neck(31, s)
			head(11, 13, 17, s)
			for x in [21, 27]:
				line(x, 19 - up, x, 25 - up, Color("2f8a84"))
				eye(x, 22 - up)
			rect(23, 23 - up, 3, 3, Color("d02a34"))
			mouth = Vector2i(24, 27 - up)
			line(21, 27 - up, 27, 27 - up, Color("a01c28"))
			px(20, 26 - up, Color("a01c28"))
			px(28, 26 - up, Color("a01c28"))
			for sd in [-1, 1]: form([[18 - up, 24 + sd * 8 - 2, 24 + sd * 8 + 2], [24 - up, 24 + sd * 8 - 2, 24 + sd * 8 + 2]], Color("d8702a"), 0.4)
			form([[4 - up, 24, 25], [17 - up, 19, 29]], c)
			rect(23, 2 - up, 4, 3, Color("b02a30"))
		5:  # MADENCİ: gaz maskesi, baret feneri, kazma
			var c := tint(Color("6a5438"), Color("44607a"))
			legs(Color("3a3028"), 62, 19, 27, Color("15101a"), 3)
			if it:
				line(39, 34, 35, 90, Color("7a5230"), 2)
				line(31, 36, 37, 32, Color("98a0a4"), 2)
				line(38, 32, 45, 37, Color("98a0a4"), 2)
			arm(13, 34, 10, 46, 12, 57, c, Color("2c2620"), 4)
			form([[30, 18, 30], [33, 13, 35], [48, 15, 33], [64, 14, 34]], c)
			rect(15, 49, 19, 3, Color("2c2018"))
			rect(23, 49, 3, 3, Color("d8b050"))
			line(17, 32, 29, 48, Color("2c2018"), 2)
			arm(33, 34, 37, 46, 35, 54, c, Color("2c2620"), 4)
			neck(30, Color("3a342e"), 5)
			head(12, 13, 17, Color("4a4a48"))
			for x in [21, 27]:
				rect(x - 2, 20 - up, 4, 4, Color("1a1a1c"))
				rect(x - 1, 21 - up, 2, 2, Color("8ab0a0"))
				eye(x, 21 - up, Color("d8f0e0"))
			mouth = Vector2i(24, 28 - up)
			form([[25 - up, 22, 26], [31 - up, 21, 27]], Color("6a6a66"))
			for y in [27, 29]: line(22, y - up, 26, y - up, Color("202022"))
			line(27, 30 - up, 31, 44, Color("38383a"), 2)
			form([[12 - up, 20, 28], [14 - up, 17, 31], [18 - up, 16, 32]], Color("d8a02c"))
			rect(22, 13 - up, 4, 4, Color("fff4c0"))
		6:  # KORKULUK: dikişli çuval kafa, saman, yamalı ceket
			var c := tint(Color("7a4a30"), Color("4a4a80"))
			var st := Color("d8b45c")
			legs(Color("6a5434"), 62, 21, 26, Color("4a3820"), 1)
			for e in [[13, 1], [34, -1]]:
				line(e[0] + e[1] * 4, 36, e[0] - e[1] * 6, 40, c, 1)
				for k in 5: line(e[0] + e[1] * 3, 34 + k, e[0] - e[1] * 6, 37 + k, c.darkened(0.06 * k))
				for k in 5: line(e[0] - e[1] * 6, 38 + k, e[0] - e[1] * (9 + k % 3), 37 + k * 2, st)
			form([[31, 19, 29], [34, 15, 33], [50, 17, 31], [64, 14, 34]], c, 0.5)
			rect(18, 42, 5, 5, Color("4e6a4a"))
			rect(27, 53, 5, 5, Color("a08040"))
			for x in range(15, 34, 2): line(x, 64, x + (x % 3) - 1, 68 + x % 4, st)
			for x in range(19, 30, 2): line(x, 30, x + (x % 3) - 1, 34, st)
			neck(30, st)
			head(13, 14, 16, Color("c0a070"))
			for x in [21, 27]:
				line(x - 1, 20 - up, x + 1, 22 - up, Color("2a1c14"))
				line(x + 1, 20 - up, x - 1, 22 - up, Color("2a1c14"))
				eye(x, 21 - up)
			mouth = Vector2i(24, 26 - up)
			line(19, 25 - up, 29, 26 - up, Color("2a1c14"))
			for x in range(20, 30, 2): line(x, 24 - up, x, 27 - up, Color("2a1c14"))
			form([[7 - up, 21, 26], [15 - up, 18, 30], [16 - up, 11, 37], [17 - up, 12, 36]], Color("4a3626"), 0.3)
			if it:
				form([[8 - up, 32, 35], [12 - up, 31, 36]], Color("1c1a22"))
				px(37, 10 - up, Color("e0a030"))
				px(35, 9 - up, Color("f0f0e0"))
				line(33, 13 - up, 33, 15 - up, Color("e0a030"))
		7:  # RAHİBE: siyah cübbe, beyaz başlık, akan mum
			var s := Color("cfd2cc")
			var c := tint(Color("24232c"), Color("5a2430"))
			legs(Color("16151b"), 88, 21, 26)
			form([[29, 18, 30], [34, 14, 34], [60, 14, 34], [88, 11, 37], [92, 11, 37]], c)
			for x in [18, 23, 29]: line(x, 56, x - 2 + (3 if x > 24 else 0), 91, c.darkened(0.4))
			form([[30, 17, 31], [37, 18, 30], [40, 21, 27]], Color("e8e6dc"))
			line(24, 41, 24, 58, Color("8a7040"))
			rect(23, 58, 3, 8, Color("d8b050"))
			rect(21, 60, 7, 2, Color("d8b050"))
			arm(14, 36, 12, 47, 18, 50, c.lightened(0.07), s)
			arm(31, 36, 34, 47, 29, 48, c.lightened(0.07), s)
			if it:
				rect(31, 38, 3, 12, Color("e8dcb4"))
				px(30, 42, Color("e8dcb4"))
				rect(32, 34, 1, 4, Color("ffb030"))
				px(32, 33, Color("fff0a0"))
			neck(29, s)
			form([[11 - up, 20, 28], [15 - up, 17, 31], [32, 16, 32]], c)
			form([[15 - up, 20, 28], [28 - up, 19, 29]], Color("e8e6dc"))
			head(8, 11, 17, s)
			for x in [22, 26]:
				rect(x - 1, 20 - up, 2, 3, Color("4a4650"))
				eye(x, 21 - up, Color("f0f0f0"))
			mouth = Vector2i(24, 25 - up)
			rect(23, 25 - up, 3, 1, Color("3a2430"))
		8:  # VEBA DOKTORU: gaga maske, geniş şapka, fenerli asa
			var c := tint(Color("2e2a38"), Color("4a5a34"))
			legs(Color("1c1a22"), 80, 21, 26)
			arm(14, 34, 11, 46, 13, 58, c.lightened(0.06), Color("6a4a30"))
			form([[29, 18, 30], [33, 13, 35], [50, 15, 33], [84, 11, 37], [87, 12, 36]], c, 0.3)
			line(24, 34, 23, 86, c.darkened(0.5))
			form([[30, 16, 32], [35, 14, 34], [38, 18, 30]], c.lightened(0.12))
			for x in [18, 21]: rect(x, 56, 2, 5, Color("7ac070") if x == 18 else Color("c05a50"))
			rect(16, 54, 9, 2, Color("6a4a30"))
			arm(32, 34, 36, 44, 36, 48, c.lightened(0.06), Color("6a4a30"))
			if it:
				line(38, 24, 38, 96, Color("5a3c24"))
				rect(36, 18, 5, 7, Color("3a3a3a"))
				rect(37, 19, 3, 5, Color("a0e878"))
			neck(29, c, 5)
			head(11, 12, 17, Color("b8a888"))
			for k in 13: rect(21 - k, 22 + k / 2 - up, 3, maxi(1, 5 - k / 3), Color("d0c09c") if k % 4 else Color("9a8a68"))
			rect(22, 19 - up, 5, 5, Color("5a4428"))
			rect(23, 20 - up, 3, 3, Color("30201c"))
			eye(24, 21 - up, Color("e06040"))
			mouth = Vector2i(21, 27 - up)
			form([[8 - up, 19, 29], [15 - up, 18, 30], [16 - up, 10, 38], [17 - up, 11, 37]], Color("1c1922"))
			line(18, 14 - up, 30, 14 - up, Color("7a2430"))
		9:  # GELİN: eski gelinlik, uzun duvak, kurumuş buket
			var s := Color("c8c4b4")
			var c := tint(Color("dcd6c6"), Color("c89aa8"))
			form([[14 - up, 18, 30], [40, 13, 36], [92, 7, 41]], Color("8e96944d"), 0.4)
			for y in range(14, 93): for x in W: if (x + y) % 2 == 0 and im.get_pixel(x, y).a > 0: px(x, y, Color(0, 0, 0, 0))
			legs(s, 86, 21, 26, Color("b8b0a0"))
			arm(16, 34, 13, 45, 18, 52, s, s)
			form([[30, 20, 28], [33, 17, 31], [46, 20, 28], [52, 17, 31], [84, 11, 37], [92, 9, 39]], c, 0.4)
			for y in range(58, 92, 7): for x in range(11, 38, 3): if im.get_pixel(x, y).a > 0: rect(x, y + (x % 2), 2, 1, c.darkened(0.25))
			blood(24, 40, 14, 4)
			blood(18, 86, 22, 6)
			arm(29, 34, 33, 45, 27, 51, s, s)
			if it:
				form([[45, 20, 28], [48, 18, 30], [53, 21, 27]], Color("4a4432"))
				for e in [[20, 46], [24, 45], [27, 47], [22, 49], [26, 50]]: rect(e[0], e[1], 2, 2, Color("8a2230"))
				line(24, 54, 23, 60, Color("5a5436"), 2)
			neck(30, s)
			var hr := Color("3a2a22")
			form([[14 - up, 20, 28], [17 - up, 17, 31], [36, 17, 31]], hr, 0.5)
			head(9, 12, 17, s)
			for x in [22, 26]:
				rect(x - 1, 20 - up, 3, 3, Color("4a3a3c"))
				eye(x, 21 - up, Color("f4f0e0"))
				line(x, 23 - up, x, 26 - up, Color("2c2024"))
			mouth = Vector2i(24, 27 - up)
			rect(23, 27 - up, 2, 1, Color("8a2030"))
			for x in range(19, 30, 2): rect(x, 14 - up - (x % 4) / 2, 2, 2, Color("e8e2d0"))
		10:  # KUKLA: ahşap eklemler, ipler, çizgili kazak
			var s := Color("c08a54")
			var c := tint(Color("a8303a"), Color("30508a"))
			if it:
				for e in [[11, 52], [36, 40], [20, 14 - up], [28, 14 - up]]: line(e[0], 0, e[0], e[1], Color("d8d8d0"))
				rect(8, 0, 32, 2, Color("6a4428"))
			legs(s, 60, 20, 27, Color("26304a"), 2)
			for x in [20, 27]: rect(x - 1, 76, 4, 3, s.darkened(0.35))
			arm(14, 34, 11, 44, 10, 53, s, s)
			form([[31, 19, 29], [34, 16, 32], [52, 17, 31]], c)
			for y in range(35, 52, 5): for x in range(14, 35): if im.get_pixel(x, y).a > 0: rect(x, y, 1, 2, Color("e8dcc0"))
			form([[52, 16, 32], [62, 16, 32]], Color("26304a"))
			rect(23, 58, 2, 5, Color("151a2c"))
			for x in [18, 29]:
				line(x, 33, x, 52, Color("26304a"), 2)
				px(x, 50, Color("e0c050"))
			arm(32, 34, 36, 40, 35, 36, s, s)
			for e in [[11, 43], [36, 39]]: rect(e[0], e[1], 3, 3, s.darkened(0.35))
			neck(31, s)
			head(13, 14, 16, s)
			form([[12 - up, 20, 28], [15 - up, 17, 31], [18 - up, 17, 31]], Color("2a1a14"), 0.4)
			for x in [21, 27]:
				rect(x - 1, 20 - up, 3, 3, Color("f4f0e0"))
				eye(x, 21 - up)
			rect(24, 22 - up, 1, 2, s.darkened(0.4))
			for x in [19, 29]: px(x, 24 - up, Color("d05a48"))
			mouth = Vector2i(24, 26 - up)
			rect(21, 26 - up, 7, 1, Color("4a2418"))
			line(21, 26 - up, 21, 29 - up, Color("4a2418"))
			line(27, 26 - up, 27, 29 - up, Color("4a2418"))
		11:  # FENERCİ: sarı yağmurluk, kanca, sakal, fener
			var s := Color("a88870")
			var c := tint(Color("d8a828"), Color("5a8a5a"))
			legs(Color("2a3440"), 70, 19, 27, Color("1a2028"), 3)
			arm(12, 34, 10, 46, 11, 56, c, s, 4)
			form([[30, 17, 31], [33, 12, 36], [50, 14, 34], [72, 10, 38]], c)
			line(24, 34, 24, 71, c.darkened(0.45))
			for y in [38, 46, 54, 62]: rect(21, y, 2, 2, Color("3a3a40"))
			arm(33, 34, 37, 46, 36, 54, c, Color("8a9298"), 4)
			line(37, 58, 37, 62, Color("a8b0b8"))
			line(37, 62, 40, 62, Color("a8b0b8"))
			line(41, 58, 41, 61, Color("a8b0b8"))
			if it:
				line(12, 58, 12, 62, Color("50565c"))
				rect(9, 62, 7, 10, Color("50565c"))
				rect(10, 64, 5, 6, Color("ffd870"))
				rect(12, 65, 1, 4, Color("fff8d8"))
			neck(30, s, 5)
			head(11, 13, 17, s)
			for x in [21, 27]: eye(x, 21 - up)
			rect(20, 19 - up, 3, 1, Color("d0ccc0"))
			rect(26, 19 - up, 3, 1, Color("d0ccc0"))
			form([[24 - up, 18, 30], [30 - up, 18, 30], [38, 21, 27]], Color("c0bcb0"), 0.4)
			mouth = Vector2i(24, 26 - up)
			rect(22, 26 - up, 5, 1, Color("4a3028"))
			form([[10 - up, 20, 28], [15 - up, 18, 30], [16 - up, 14, 34], [18 - up, 13, 35]], c)
	if an == EYES:
		for e in eyes:
			px(e.x, e.y, Color("ff2010"))
			px(e.x, e.y + 1, Color("b01008"))
			px(e.x, e.y - 1, Color("ff7030"))
	elif an == SMILE:
		rect(mouth.x - 5, mouth.y - 1, 11, 4, Color("1c0408"))
		for x in range(-5, 6):
			px(mouth.x + x, mouth.y - 1 if x % 2 else mouth.y + 2, Color("f4ecd0"))
		px(mouth.x - 6, mouth.y - 2, Color("1c0408"))
		px(mouth.x + 6, mouth.y - 2, Color("1c0408"))
	elif an == ARM:
		var s := Color("4c3c44")
		line(15, 40, 7, 46, s, 2)
		line(7, 46, 3, 36, s, 2)
		for k in 3: line(3 + k, 36, 1 + k * 2, 31, s.lightened(0.15))
	elif an == MIRROR: im.flip_x()

func _staff(c: Color) -> void:
	var s := Color("d8b090")
	var d := c.darkened(0.15)
	legs(Color("22202a"), 62)
	arm(14, 34, 12, 46, 13, 56, d, Color("f0ece0"))
	arm(32, 34, 34, 46, 33, 56, d, Color("f0ece0"))
	form([[30, 19, 29], [33, 15, 33], [50, 17, 31], [63, 16, 32]], d)
	for y in range(36, 60, 5): for x in [21, 27]: px(x, y, Color("f0c850"))
	line(16, 32, 20, 32, Color("f0c850"))
	line(28, 32, 32, 32, Color("f0c850"))
	neck(30, s)
	head(10, 12, 18, s)
	eye(22, 23)
	eye(26, 23)
	rect(23, 27, 3, 1, Color("7a4038"))
	form([[11, 20, 28], [18, 19, 29]], d)
	line(19, 18, 29, 18, Color("f0c850"))

## KUYTU'nun gerçek hâli
func _beast() -> void:
	var p := Color("b8ae9c")
	var d := Color("6a605c")
	var k := Color("0c070a")
	var red := Color("5c1620")
	var s := 2 if frame == 1 else 0
	line(30, 70, 26 + s, 96, d, 3)
	line(26 + s, 96, 29 + s, 121, d, 2)
	line(40, 70, 44 - s, 97, d, 3)
	line(44 - s, 97, 41 - s, 121, d, 2)
	for x in [24 + s, 37 - s]: rect(x, 121, 8, 2, d.darkened(0.3))
	form([[38, 28, 43], [42, 23, 48], [54, 25, 46], [62, 31, 40], [70, 30, 41], [73, 28, 43]], p, 0.2)
	for y in range(44, 58, 3):
		line(26, y, 33, y + 1, d.darkened(0.3))
		line(38, y + 1, 45, y, d.darkened(0.3))
	line(35, 42, 35, 70, d.darkened(0.2))
	form([[39, 22, 28], [46, 23, 29], [54, 24, 27]], red, 0.6)
	form([[39, 43, 49], [48, 43, 48], [60, 45, 46]], red, 0.6)
	form([[68, 28, 43], [80, 29, 43], [88, 32, 38]], red, 0.7)
	for e in [[22, -1], [48, 1]]:
		line(e[0], 42, e[0] + e[1] * 7, 66 - s, p, 3)
		line(e[0] + e[1] * 7, 66 - s, e[0] + e[1] * 5, 94 - s, p.darkened(0.15), 2)
		for f in 4: line(e[0] + e[1] * 5 + f - 1, 94 - s, e[0] + e[1] * (3 + f * 2), 108 - s + (f % 2) * 3, d)
	line(33, 30, 34, 39, d, 4)
	form([[8, 30, 40], [11, 27, 43], [22, 27, 43], [27, 29, 41], [34, 31, 39]], p, 0.1)
	for x in [29, 37]:
		rect(x, 14, 5, 6, k)
		rect(x + 2, 16, 1, 2, Color("ff3018"))
		line(x + 1, 20, x + 1, 24 + x % 3, Color("3a1016"))
	form([[23, 28, 42], [30, 29, 41], [33, 32, 38]], k)
	for x in range(28, 43, 2):
		line(x, 23, x, 24 + (x / 2) % 2, Color("f0e6c4"))
		if x > 29 and x < 41: line(x, 31 - (x / 2) % 2, x, 31, Color("f0e6c4"))
	form([[1, 32, 42], [6, 31, 42], [8, 30, 42]], red)
	line(30, 8, 42, 8, Color("d8a840"))
