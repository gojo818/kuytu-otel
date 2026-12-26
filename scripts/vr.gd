class_name VRRig extends XROrigin3D
## VR gövdesi: baş, iki eldiven, lazer işaretçi, havada duran arayüz ekranı ve klavye
const PX := Vector2(1280, 720)
const W := 1.8  # arayüz ekranının genişliği (m)
var cam := XRCamera3D.new()
var uivp := SubViewport.new()
var quad := MeshInstance3D.new()
var hands: Array[XRController3D] = []
var rays: Array[MeshInstance3D] = []
var dots: Array[MeshInstance3D] = []
var act := 1  # lazeri etkin el
var main: Node
var held := false
var last := Vector2(-1, -1)
var over_ui := false
var target := ""
var home := Transform3D.IDENTITY
var centered := -1.0
var snap := false
var keys: PanelContainer
var key_btns: Array[Button] = []
var edit: LineEdit
var lower := false
var hands_moved := false  # deneme kipinde elleri test oynatır
var _hov: Control
var fade: MeshInstance3D

func setup(m: Node) -> void:
	main = m
	add_child(cam)
	cam.near = 0.04
	cam.far = 45
	cam.current = true
	fade = MeshInstance3D.new()
	var fm := QuadMesh.new()
	fm.size = Vector2(3, 3)
	fade.mesh = fm
	fade.material_override = _flat(Color.BLACK, 100)
	fade.position.z = -0.3
	fade.visible = false
	cam.add_child(fade)
	uivp.size = Vector2i(PX)
	uivp.transparent_bg = true
	uivp.disable_3d = true
	uivp.gui_embed_subwindows = true
	uivp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	m.add_child(uivp)
	uivp.notification(NOTIFICATION_VP_MOUSE_ENTER)
	var qm := QuadMesh.new()
	qm.size = Vector2(W, W * PX.y / PX.x)
	quad.mesh = qm
	quad.material_override = _flat(Color.WHITE, 10)
	quad.material_override.albedo_texture = uivp.get_texture()
	quad.material_override.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.add_child(quad)
	for i in 2:
		var c := XRController3D.new()
		c.tracker = ["left_hand", "right_hand"][i]
		c.pose = "aim"
		add_child(c)
		hands.append(c)
		glove(c, i == 0)
		c.button_pressed.connect(func(n: String) -> void: press(i, n))
		c.button_released.connect(func(n: String) -> void: if n == "trigger_click": release(i))
		var ray := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.003, 0.003, 1)
		ray.mesh = bm
		ray.material_override = _flat(Color(1, 0.35, 0.25, 0.55), 11)
		c.add_child(ray)
		rays.append(ray)
		var dot := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3.ONE * 0.014
		dot.mesh = sm
		dot.material_override = _flat(Color("ffe0a0"), 12)
		c.add_child(dot)
		dots.append(dot)

func _flat(c: Color, pr: int) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.no_depth_test = true
	s.render_priority = pr
	s.albedo_color = c
	return s

## Belboy eldiveni: avuç, dört parmak (işaret parmağı uzanmış), başparmak, kırmızı kol ağzı
static func glove(p: Node3D, left: bool) -> void:
	var n := Sculpt.pivot(p, Vector3(0, -0.02, 0.05))
	var k := 1.0 if left else -1.0
	var w := Sculpt.mat("cloth", Color("e6e0d0"))
	Sculpt.ball(n, w, Vector3.ZERO, Vector3(0.042, 0.022, 0.05), 8)
	for i in 4:
		var x := (0.027 - i * 0.018) * k
		if i == 0: Sculpt.ball(n, w, Vector3(x, 0.002, -0.068), Vector3(0.0095, 0.0095, 0.042), 6)
		else:
			Sculpt.ball(n, w, Vector3(x, 0.0, -0.05), Vector3(0.0095, 0.011, 0.02), 6)
			Sculpt.ball(n, w, Vector3(x, -0.018, -0.05), Vector3(0.0095, 0.018, 0.011), 6)
	var th := Sculpt.ball(n, w, Vector3(0.046 * k, 0.0, -0.022), Vector3(0.011, 0.011, 0.032), 6)
	th.rotation.y = -0.5 * k
	var cuff := Sculpt.loft(n, Sculpt.mat("cloth", Color("8c2420")), [[0.0, 0.034, 0.026], [0.07, 0.044, 0.034], [0.075, 0.036, 0.028]], Vector3(0, 0, 0.035), 10)
	cuff.rotation.x = PI / 2
	Sculpt.ball(n, Sculpt.mat("brass"), Vector3(0, 0.03, 0.08), Vector3.ONE * 0.007, 5)

## Oturma yerini ve ekranı belirler
func place(p: Vector3, yaw := 0.0, dist := 1.5) -> void:
	home = Transform3D(Basis(Vector3.UP, yaw), p)
	global_transform = home
	quad.global_transform = home * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, -dist))

func recenter() -> void:
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, false)
	global_transform = home

func buzz(amp: float, sec: float, i := -1) -> void:
	for k in 2: if i < 0 or i == k: hands[k].trigger_haptic_pulse("haptic", 0, amp, sec, 0)

# ---------- işaretçi ----------
## Işının arayüzde değdiği piksel; değmiyorsa (-1,-1)
func ui_hit(o: Vector3, dir: Vector3) -> Vector2:
	var inv := quad.global_transform.affine_inverse()
	var a := inv * o
	var b := inv.basis * dir
	if a.z <= 0 or b.z >= -0.001: return Vector2(-1, -1)
	var h := a + b * (a.z / -b.z)
	var uv := Vector2(h.x / W + 0.5, 0.5 - h.y / (W * PX.y / PX.x))
	return uv * PX if Rect2(0, 0, 1, 1).has_point(uv) else Vector2(-1, -1)

func _move(p: Vector2) -> void:
	if p.x < 0 and not held:
		if last.x >= 0: p = Vector2(-50, -50)  # düğmedeki vurgu sönsün
		else: return
	elif p.x < 0: return
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = p - last if last.x >= 0 else Vector2.ZERO
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	uivp.push_input(e, true)
	last = p if p.x >= 0 else Vector2(-1, -1)

func _click(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = last
	e.global_position = last
	uivp.push_input(e, true)

func press(i: int, n: String) -> void:
	var g: Game = main.game
	var play: bool = g != null and not g.paused_ui and g.result == 0
	match n:
		"trigger_click":
			act = i
			aim()
			buzz(0.3, 0.03, i)
			if over_ui:
				held = true
				_click(true)
			elif target != "" and play: main.hud.action(target)
		"ax_button": if play: main.hud.action("door")
		"by_button": main._back()
		"menu_button": if g: main._pause()
		"grip_click":
			if play and (main.hud.panel == "elev" or g.is_pilot()):
				g.ask("flash")
				buzz(0.8, 0.12, i)
		"primary_click": recenter()

func release(i: int) -> void:
	if held and i == act:
		held = false
		_click(false)

func aim() -> void:
	var h := hands[act]
	var o := h.global_position
	var dir := -h.global_basis.z.normalized()
	var p := ui_hit(o, dir)
	_move(p)
	var hv: Control = uivp.gui_get_hovered_control() if p.x >= 0 else null
	over_ui = held or hv != null
	if hv != _hov:
		_hov = hv
		if hv is Button: buzz(0.12, 0.015, act)
	target = ""
	var g: Game = main.game
	if not over_ui and g and main.hud.panel == "" and not g.paused_ui: target = g.pick_ray(o, dir)
	var d := 2.4
	if p.x >= 0 and over_ui: d = o.distance_to(quad.global_transform * Vector3((p.x / PX.x - 0.5) * W, (0.5 - p.y / PX.y) * W * PX.y / PX.x, 0))
	elif target != "": d = o.distance_to(g.target_pos(target))
	for i in 2:
		var on: bool = i == act and (h.get_is_active() or Cfg.vrsim)
		rays[i].visible = on
		dots[i].visible = on
	rays[act].scale.z = d
	rays[act].position.z = -d / 2
	dots[act].position.z = -d
	dots[act].scale = Vector3.ONE * (2.4 if target != "" else 1.0)
	dots[act].material_override.albedo_color = Color("ffd040") if target != "" or over_ui else Color("c0a090")

func _process(d: float) -> void:
	if centered < 0.6 and not Cfg.vrsim:
		# başlık takılıp izleme başlayınca bir kez ortala
		var tr := XRServer.get_tracker("head") as XRPositionalTracker
		var ps := tr.get_pose("default") if tr else null
		if ps and ps.has_tracking_data:
			centered = maxf(centered, 0) + d
			if centered >= 0.6: recenter()
	quad.visible = main.game == null or main.game.scare_t <= 0  # korkutma anında arayüz görünmesin
	aim()
	var st := hands[1].get_vector2("primary").x + hands[0].get_vector2("primary").x
	if absf(st) > 0.7 and not snap:
		# 30 derece kademeli dönüş, başın çevresinde
		snap = true
		var c := cam.global_position
		var b := Basis(Vector3.UP, -signf(st) * PI / 6)
		global_transform = Transform3D(b * global_basis, c + b * (global_position - c))
	elif absf(st) < 0.3: snap = false
	var fo := uivp.gui_get_focus_owner() as LineEdit
	if fo != edit:
		edit = fo
		if edit: _keys()
		elif keys:
			keys.queue_free()
			keys = null

# ---------- klavye ----------
func _keys() -> void:
	if keys: keys.queue_free()
	key_btns.clear()
	keys = PanelContainer.new()
	keys.z_index = 50
	main.root.add_child(keys)
	keys.position = Vector2(672, 180)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	keys.add_child(v)
	for r in ["1234567890", "QWERTYUIOP", "ASDFGHJKL.", "ZXCVBNM:/-", "ÇĞİÖŞÜ_"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		v.add_child(h)
		for k in r: _key(h, k, 48)
		if r[0] == "Ç":
			_key(h, "aA", 48)
			_key(h, "SİL", 102)
	_key(v, "TAMAM", 534)

func _key(p: Node, t: String, w: int) -> void:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 52)
	b.pressed.connect(type_key.bind(t))
	p.add_child(b)
	key_btns.append(b)

func type_key(k: String) -> void:
	if not is_instance_valid(edit): return
	Sfx.play("ui")
	match k:
		"aA":
			lower = not lower
			return
		"SİL": edit.text = edit.text.left(-1)
		"TAMAM":
			var e := edit
			e.release_focus()
			e.text_submitted.emit(e.text)
			return
		_:
			if edit.max_length > 0 and edit.text.length() >= edit.max_length: return
			edit.text += ("i" if k == "İ" else k.to_lower()) if lower else k
	edit.caret_column = edit.text.length()
	edit.text_changed.emit(edit.text)
