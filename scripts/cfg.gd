extends Node
## Kalıcı ayarlar (user://kuytu.cfg)
const PATH := "user://kuytu.cfg"
const COLORS: Array[Color] = [Color("c8553d"), Color("3d8bc8"), Color("5aa84a"), Color("d6a72c"), Color("9a5bc4"), Color("d9d4c5"), Color("3bb3a0"), Color("d470a2")]
var vr := false     # VR başlığında çalışıyor
var vrsim := false  # başlıksız VR denemesi (--vrsim)
var player_name := ""
var color := 0
var sens := 1.0
var volume := 0.8
var shrink := 2
var bright := 1.0
var broker := ""

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in ["player_name", "color", "sens", "volume", "shrink", "bright", "broker"]:
			var v: Variant = c.get_value("s", k, get(k))
			if typeof(v) == typeof(get(k)): set(k, v)
	if player_name == "":
		player_name = "Bellboy%d" % randi_range(10, 99)
		color = randi() % COLORS.size()
	color = clampi(color, 0, COLORS.size() - 1)
	shrink = clampi(shrink, 2, 4)
	apply()

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

func save() -> void:
	var c := ConfigFile.new()
	for k in ["player_name", "color", "sens", "volume", "shrink", "bright", "broker"]: c.set_value("s", k, get(k))
	c.save(PATH)
	apply()

func is_touch() -> bool:
	return vr or OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
