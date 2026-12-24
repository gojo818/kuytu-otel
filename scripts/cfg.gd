extends Node
## Kalıcı ayarlar (user://kuytu.cfg)
const PATH := "user://kuytu.cfg"
const LANGS := {"tr": "Türkçe", "en": "English", "de": "Deutsch", "es": "Español"}
const RES := ["644 px", "788x644", "360 px", "240 px"]  # çevre görüntüsü: 644 satır tam ekran, tam 788x644, düşük
const COLORS: Array[Color] = [Color("c8553d"), Color("3d8bc8"), Color("5aa84a"), Color("d6a72c"), Color("9a5bc4"), Color("d9d4c5"), Color("3bb3a0"), Color("d470a2")]
var vr := false     # VR başlığında çalışıyor
var vrsim := false  # başlıksız VR denemesi (--vrsim)
var player_name := ""
var color := 0
var sens := 1.0
var volume := 0.8
var res := 0
var lang := ""
var lines := {}
var bright := 1.0
var broker := ""

## Görsel saat: kare süresiyle ilerler, video çekiminde de doğru akar
var clock := 0.0
func ms() -> int: return int(clock * 1000)
func _process(d: float) -> void: clock += d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in ["player_name", "color", "sens", "volume", "res", "lang", "bright", "broker"]:
			var v: Variant = c.get_value("s", k, get(k))
			if typeof(v) == typeof(get(k)): set(k, v)
	if player_name == "":
		player_name = "Bellboy%d" % randi_range(10, 99)
		color = randi() % COLORS.size()
	color = clampi(color, 0, COLORS.size() - 1)
	res = clampi(res, 0, RES.size() - 1)
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--lang="): lang = s.trim_prefix("--lang=")
		if s.begins_with("--res="): res = clampi(int(s), 0, RES.size() - 1)
	if not LANGS.has(lang):
		lang = OS.get_locale_language()
		if not LANGS.has(lang): lang = "en"
	_load_lang()
	apply()

func _load_lang() -> void:
	var ui: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://lang/ui.json"))
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://lang/lines.json"))
	var i := -1
	for l in ["tr", "en", "de", "es"]:
		var t := Translation.new()
		t.locale = l
		for k in ui: t.add_message(k, k if i < 0 else ui[k][i])
		TranslationServer.add_translation(t)
		i += 1

## Konuşma metni, seçili dilde
func line(k: String) -> String: return lines[k][["tr", "en", "de", "es"].find(lang)]

func apply() -> void:
	TranslationServer.set_locale(lang)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

func save() -> void:
	var c := ConfigFile.new()
	for k in ["player_name", "color", "sens", "volume", "res", "lang", "bright", "broker"]: c.set_value("s", k, get(k))
	c.save(PATH)
	apply()

func is_touch() -> bool:
	return vr or OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
