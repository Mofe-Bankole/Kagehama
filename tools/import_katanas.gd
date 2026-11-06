## Bakes the supplied katana models (assets/weapons/source/*.fbx) into the
## game's weapon meshes, replacing the generated ones under the same names
## so every scene picks them up. Conventions (as tools/build_weapons.gd):
## metres; a sword's origin is the tsuba, the blade runs +Y and curves to
## -Z, the grip runs -Y; a scabbard's origin is its mouth, running +Y.
## Each model is measured, not hand-placed: the guard is the widest cross-
## section, the blade is the longer side, the curve sets -Z.
## Run: godot --headless --path . -s res://tools/import_katanas.gd
extends SceneTree

const OUT := "res://assets/weapons/"
const SRC := "res://assets/weapons/source/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Akitsune: katana_003 (separate blade, fittings and saya).
	var k3 := _parts(SRC + "katana_003.fbx")
	var sword3 := k3.filter(func(p): return p.name != "Saya")
	var saya3 := k3.filter(func(p): return p.name == "Saya")
	var frame3 := _sword_frame(sword3, 0.92)
	# The source tsuba is about twice a real one's size: shrink it in place.
	_save("katana", _bake(sword3, frame3, func(part: String, _s: int, _st: Dictionary) -> Material: return _akitsune_mat(part), {"Tsuba": 0.5}))
	_save("katana_saya", _bake(saya3, _saya_frame(saya3, frame3.scale), func(_p: String, _s: int, _st: Dictionary) -> Material: return _lacquer(Color(0.2, 0.05, 0.05))))
	# The Corrupted Retainer: katana_001 (one textured mesh).
	var k1 := _parts(SRC + "katana_001.fbx")
	var tex := _textured("katana_001", Color(0.82, 0.8, 0.78))
	_save("retainer_katana", _bake(k1, _sword_frame(k1, 0.9), func(_p: String, _s: int, _st: Dictionary) -> Material: return tex))
	# The Bell Warden's Wasurene: katana_002, its steel recast in bronze.
	var k2 := _parts(SRC + "katana_002.fbx")
	var sword2 := k2.filter(func(p): return p.name == "Cube_001")
	var saya2 := k2.filter(func(p): return p.name == "Cube_002")
	var frame2 := _sword_frame(sword2, 0.98)
	_save("wasurene", _bake(sword2, frame2, _wasurene_mat))
	_save("wasurene_saya", _bake(saya2, _saya_frame(saya2, frame2.scale), func(_p: String, _s: int, _st: Dictionary) -> Material: return _lacquer(Color(0.1, 0.08, 0.06), Color(0.45, 0.33, 0.18))))
	quit()


# --- Measuring ------------------------------------------------------------------

## [{name, mesh, xform}] for every MeshInstance3D in the model.
func _parts(path: String) -> Array:
	var scene: Node3D = load(path).instantiate()
	root.add_child(scene)
	var out := []
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out.append({"name": String(mi.name), "mesh": mi.mesh, "xform": mi.global_transform})
	return out


func _points(parts: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for p in parts:
		for s in (p.mesh as Mesh).get_surface_count():
			for v: Vector3 in (p.mesh as Mesh).surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				pts.append(p.xform * v)
	return pts


## Origin at the guard, +Y along the blade, -Z the way the tip curves.
func _sword_frame(parts: Array, nagasa: float) -> Dictionary:
	var pts := _points(parts)
	var a := _long_axis(pts)
	var lo := INF
	var hi := -INF
	for v in pts:
		lo = minf(lo, v.dot(a))
		hi = maxf(hi, v.dot(a))
	# The guard: the widest slice.
	var bins := 160
	var spread := []
	for i in bins:
		spread.append([INF, -INF, INF, -INF])
	var p1 := a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized()
	var p2 := a.cross(p1)
	for v in pts:
		var i := clampi(int((v.dot(a) - lo) / (hi - lo) * bins), 0, bins - 1)
		var s: Array = spread[i]
		s[0] = minf(s[0], v.dot(p1)); s[1] = maxf(s[1], v.dot(p1))
		s[2] = minf(s[2], v.dot(p2)); s[3] = maxf(s[3], v.dot(p2))
	var best := 0
	var best_w := -1.0
	for i in bins:
		var s: Array = spread[i]
		var w := maxf(s[1] - s[0], s[3] - s[2])
		if w > best_w:
			best_w = w
			best = i
	var s: Array = spread[best]
	var t_guard := lo + (best + 0.5) / bins * (hi - lo)
	var guard: Vector3 = a * t_guard + p1 * (float(s[0]) + float(s[1])) * 0.5 + p2 * (float(s[2]) + float(s[3])) * 0.5
	var up := a if hi - t_guard > t_guard - lo else -a
	var length := maxf(hi - t_guard, t_guard - lo)
	# Refine +Y on the blade's base, then the curve from the tip.
	var base := _centroid(pts, func(v: Vector3) -> bool:
		var d: float = (v - guard).dot(up)
		return d > length * 0.05 and d < length * 0.25)
	# A low-poly blade may have no vertices mid-way: fall back to the long axis.
	var y: Vector3 = (base - guard).normalized() if base != Vector3.INF else up
	var tip := _centroid(pts, func(v: Vector3) -> bool: return (v - guard).dot(up) > length * 0.9)
	var off: Vector3 = (tip - guard) - y * (tip - guard).dot(y)
	var z: Vector3 = -off.normalized() if off.length() > length * 0.004 else p1
	z = (z - y * z.dot(y)).normalized()
	var x: Vector3 = y.cross(z)
	print("  sword: source length %.3f, curve %.3f, guard %s, up %s, base %s, tip %s" % [length, off.length(), guard.snapped(Vector3.ONE * 0.001), up, base.snapped(Vector3.ONE * 0.01), tip.snapped(Vector3.ONE * 0.01)])
	return {"basis": Basis(x, y, z), "origin": guard, "scale": nagasa / length}


## Origin at the mouth (the wider end), +Y into it, -Z with the curve.
func _saya_frame(parts: Array, scale: float) -> Dictionary:
	var pts := _points(parts)
	var a := _long_axis(pts)
	var lo := INF
	var hi := -INF
	for v in pts:
		lo = minf(lo, v.dot(a))
		hi = maxf(hi, v.dot(a))
	var len := hi - lo
	var w_lo := _width(pts, a, lo, lo + len * 0.04)
	var w_hi := _width(pts, a, hi - len * 0.04, hi)
	var at_lo := w_lo >= w_hi
	var mouth := _centroid(pts, func(v: Vector3) -> bool: return (v.dot(a) < lo + len * 0.02) if at_lo else (v.dot(a) > hi - len * 0.02))
	var up := a if at_lo else -a
	var base := _centroid(pts, func(v: Vector3) -> bool:
		var d: float = (v - mouth).dot(up)
		return d > len * 0.05 and d < len * 0.25)
	var y: Vector3 = (base - mouth).normalized() if base != Vector3.INF else up
	var tip := _centroid(pts, func(v: Vector3) -> bool: return (v - mouth).dot(up) > len * 0.92)
	var off := (tip - mouth) - y * (tip - mouth).dot(y)
	var z := -off.normalized() if off.length() > len * 0.004 else y.cross(Vector3.RIGHT).normalized()
	z = (z - y * z.dot(y)).normalized()
	print("  saya: source length %.3f -> %.3f m, curve %.3f" % [len, len * scale, off.length()])
	return {"basis": Basis(y.cross(z), y, z), "origin": mouth, "scale": scale}


func _long_axis(pts: PackedVector3Array) -> Vector3:
	var box := AABB(pts[0], Vector3.ZERO)
	for v in pts:
		box = box.expand(v)
	var i := box.get_longest_axis_index()
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][i]


func _width(pts: PackedVector3Array, a: Vector3, from: float, to: float) -> float:
	var box := AABB()
	var first := true
	for v in pts:
		var t := v.dot(a)
		if t >= from and t <= to:
			var q := v - a * t
			box = AABB(q, Vector3.ZERO) if first else box.expand(q)
			first = false
	return box.size.length()


func _centroid(pts: PackedVector3Array, keep: Callable) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for v in pts:
		if keep.call(v):
			sum += v
			n += 1
	return sum / n if n > 0 else Vector3.INF


# --- Baking -----------------------------------------------------------------------

func _bake(parts: Array, frame: Dictionary, material: Callable, part_scale := {}) -> ArrayMesh:
	var inv: Basis = (frame.basis as Basis).transposed()
	var origin: Vector3 = frame.origin
	var k: float = frame.scale
	var out := ArrayMesh.new()
	for p in parts:
		var mesh := p.mesh as Mesh
		var xf: Transform3D = p.xform
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var stats := {"ymin": INF, "ymax": -INF, "r": 0.0}
			for i in verts.size():
				var v: Vector3 = inv * (xf * verts[i] - origin) * k
				verts[i] = v
				stats.ymin = minf(stats.ymin, v.y)
				stats.ymax = maxf(stats.ymax, v.y)
				stats.r = maxf(stats.r, Vector2(v.x, v.z).length())
			if part_scale.has(p.name):
				# Shrink across the blade axis about the part's own centre.
				var c := Vector3.ZERO
				for v in verts:
					c += v
				c /= maxi(verts.size(), 1)
				var f: float = part_scale[p.name]
				for i in verts.size():
					var d := verts[i] - c
					verts[i] = c + Vector3(d.x * f, d.y, d.z * f)
			arrays[Mesh.ARRAY_VERTEX] = verts
			var rot := inv * xf.basis.orthonormalized()
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for i in normals.size():
					normals[i] = (rot * normals[i]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
			if arrays[Mesh.ARRAY_TANGENT] != null:
				var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for i in range(0, t.size(), 4):
					var tv := (rot * Vector3(t[i], t[i + 1], t[i + 2])).normalized()
					t[i] = tv.x; t[i + 1] = tv.y; t[i + 2] = tv.z
				arrays[Mesh.ARRAY_TANGENT] = t
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count() - 1, material.call(p.name, s, stats))
	return out


func _save(n: String, mesh: ArrayMesh) -> void:
	var tris := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
	var a := mesh.get_aabb()
	print("%-16s %d surfaces, %d tris, y %.2f..%.2f -> %s" % [n, mesh.get_surface_count(), tris, a.position.y, a.end.y, error_string(ResourceSaver.save(mesh, OUT + n + ".tres"))])


# --- Materials --------------------------------------------------------------------

func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _akitsune_mat(part: String) -> Material:
	match part:
		"Blade":
			return _mat(Color(0.8, 0.82, 0.85), 0.85, 0.28)
		"Habaki":
			return _mat(Color(0.72, 0.52, 0.28), 0.9, 0.35)
		"Tsuba":
			return _mat(Color(0.16, 0.15, 0.15), 0.7, 0.55)
		"Wrap":
			return _mat(Color(0.07, 0.06, 0.07), 0.0, 0.9)
		"Menuki":
			return _mat(Color(0.78, 0.6, 0.3), 0.9, 0.35)
		_:
			return _mat(Color(0.1, 0.08, 0.08), 0.1, 0.6)  # lacquered core under the wrap


func _lacquer(color: Color, trim := Color(0, 0, 0, 0)) -> Material:
	var m := _mat(color, 0.1, 0.25)
	if trim.a > 0.0:
		m.rim_enabled = true
		m.rim = 0.25
		m.rim_tint = 0.6
	return m


## Wasurene: bronze where the source has a blade (long, above the guard),
## patinated fittings at the guard, dark brown cord on the grip.
func _wasurene_mat(_part: String, _s: int, st: Dictionary) -> Material:
	if st.ymin > -0.02 and st.ymax > 0.4:
		return _mat(Color(0.5, 0.37, 0.21), 0.85, 0.38)
	if st.ymax < 0.03 and st.ymin < -0.15:
		return _mat(Color(0.16, 0.1, 0.07), 0.0, 0.9)
	return _mat(Color(0.24, 0.27, 0.2), 0.75, 0.5)


func _textured(prefix: String, tint: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load(SRC + prefix + "_diffuse.png")
	m.normal_enabled = true
	m.normal_texture = load(SRC + prefix + "_normal.png")
	m.metallic = 1.0
	m.metallic_texture = load(SRC + prefix + "_metalness.png")
	m.roughness_texture = load(SRC + prefix + "_roughness.png")
	return m
