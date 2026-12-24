class_name Sculpt extends RefCounted
## Koddan yumuşak hatlı düşük poligon modelleme araçları
static var _mats := {}

static func mat(tex: String, tint := Color.WHITE, glow := 0.0) -> StandardMaterial3D:
	var k := "%s|%s|%s" % [tex, tint, glow]
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if tex != "": m.albedo_texture = load("res://textures/%s.png" % tex)
	m.albedo_color = tint
	m.roughness = 0.9
	m.metallic_specular = 0.25
	if glow > 0:
		m.emission_enabled = true
		m.emission = tint
		m.albedo_color = tint * 0.3
		m.emission_energy_multiplier = glow
	_mats[k] = m
	return m

static func _add(st: SurfaceTool, m: Material, p: Vector3, parent: Node3D) -> MeshInstance3D:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = p
	if parent: parent.add_child(mi)
	return mi

## Halkalardan gövde: her halka [y, rx, rz, cx?, cz?]. pw>2 köşeli, 2 yuvarlak.
static func loft(parent: Node3D, m: Material, rings: Array, p := Vector3.ZERO, segs := 10, pw := 2.0, uvs := Vector2(1, 1)) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if pw < 4 else -1)
	var n := rings.size()
	var rows := []
	for i in n:
		var r: Array = rings[i]
		var row := []
		for j in segs + 1:
			var a := TAU * (j % segs) / segs + (PI / segs if pw >= 4 else 0.0)
			var c := cos(a)
			var s := sin(a)
			var x := signf(c) * pow(absf(c), 2.0 / pw)
			var z := signf(s) * pow(absf(s), 2.0 / pw)
			row.append(Vector3((r[3] if r.size() > 3 else 0.0) + x * r[1], r[0], (r[4] if r.size() > 4 else 0.0) + z * r[2]))
		rows.append(row)
	var up: bool = rings[n - 1][0] >= rings[0][0]
	for i in n - 1:
		for j in segs:
			var q := [[rows[i][j], j, i], [rows[i][j + 1], j + 1, i], [rows[i + 1][j + 1], j + 1, i + 1], [rows[i + 1][j], j, i + 1]]
			for k in ([0, 1, 2, 0, 2, 3] if up else [0, 2, 1, 0, 3, 2]):
				st.set_uv(Vector2(float(q[k][1]) / segs * uvs.x, -float(q[k][2]) / (n - 1) * uvs.y))
				st.add_vertex(q[k][0])
	for e in [0, n - 1]:
		if rings[e][1] < 0.002: continue
		var c := Vector3(rings[e][3] if rings[e].size() > 3 else 0.0, rings[e][0], rings[e][4] if rings[e].size() > 4 else 0.0)
		st.set_smooth_group(-1)
		for j in segs:
			var tri := [c, rows[e][j + 1], rows[e][j]]
			if (e == 0) != up: tri = [c, rows[e][j], rows[e][j + 1]]
			for v in tri:
				st.set_uv(Vector2(0.5 + (v.x - c.x), 0.5 + (v.z - c.z)))
				st.add_vertex(v)
	return _add(st, m, p, parent)

static func ball(parent: Node3D, m: Material, p: Vector3, r: Vector3, segs := 8) -> MeshInstance3D:
	var rings := []
	for i in 6:
		var a := -PI / 2 + PI * i / 5
		rings.append([sin(a) * r.y, maxf(cos(a) * r.x, 0.0001), maxf(cos(a) * r.z, 0.0001)])
	return loft(parent, m, rings, p, segs)

## Pahlı kutu; doku metre başına 'tile' kez döner
static func box(parent: Node3D, m: Material, size: Vector3, p := Vector3.ZERO, tile := 0.0, bevel := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h := size / 2
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
	for ax in 3:
		for s in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[ax] = s
			var u := Vector3.UP.cross(nrm) if ax != 1 else Vector3.RIGHT
			var v := nrm.cross(u)
			var hu := absf(u.dot(h)) - b
			var hv := absf(v.dot(h)) - b
			var c := nrm * h[ax]
			var us := hu * 2 * tile if tile > 0 else 1.0
			var vs := hv * 2 * tile if tile > 0 else 1.0
			var q := [[c - u * hu - v * hv, Vector2(0, vs)], [c + u * hu - v * hv, Vector2(us, vs)], [c + u * hu + v * hv, Vector2(us, 0)], [c - u * hu + v * hv, Vector2(0, 0)]]
			_tri(st, q, nrm)
	if b > 0:
		for ax in 3:
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			for s1 in [-1.0, 1.0]:
				for s2 in [-1.0, 1.0]:
					var q := []
					for e in [[-1.0, 0], [1.0, 0], [1.0, 1], [-1.0, 1]]:
						var v := Vector3.ZERO
						v[ax] = e[0] * (h[ax] - b)
						v[a1] = s1 * (h[a1] - (b if e[1] == 0 else 0.0))
						v[a2] = s2 * (h[a2] - (0.0 if e[1] == 0 else b))
						q.append([v, Vector2(e[0] * 0.5 + 0.5, e[1] * 0.05)])
					var nn := Vector3.ZERO
					nn[a1] = s1
					nn[a2] = s2
					_tri(st, q, nn)
	return _add(st, m, p, parent)

static func _tri(st: SurfaceTool, q: Array, n: Vector3) -> void:
	var f: Vector3 = (q[1][0] - q[0][0]).cross(q[2][0] - q[0][0])
	for i in ([0, 2, 1, 0, 3, 2] if f.dot(n) > 0 else [0, 1, 2, 0, 2, 3]):
		st.set_uv(q[i][1])
		st.add_vertex(q[i][0])

static func ring(parent: Node3D, m: Material, p: Vector3, r: float, th: float) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - th
	t.outer_radius = r + th
	t.rings = 14
	t.ring_segments = 5
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = m
	mi.position = p
	parent.add_child(mi)
	return mi

static func pivot(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n

static func omni(parent: Node3D, p: Vector3, c: Color, r: float, e: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = c
	o.omni_range = r
	o.light_energy = e
	parent.add_child(o)
	return o
