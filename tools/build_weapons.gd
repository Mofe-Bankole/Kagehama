extends SceneTree
## Generates the game's weapon meshes into res://assets/weapons/:
##   katana.tres, katana_saya.tres, tanto.tres, tanto_saya.tres,
##   yumi.tres, arrow.tres, wasurene.tres (the Warden's bronze-edged katana)
## Run: godot --headless --path . -s res://tools/build_weapons.gd
##
## Conventions: units are metres. A sword's origin is the tsuba face; the
## blade runs +Y, the grip -Y, the cutting edge faces +Z, the curve (sori)
## bends the tip toward -Z. A saya's origin is its mouth (koiguchi) and it
## follows the same curve, so a sheathed sword shares the saya's origin.

const OUT := "res://assets/weapons/"

## Per-weapon look, read by _sword / _saya / _blade_section (set before each).
var style: Dictionary = {}


func _initialize() -> void:
	style = {}
	# Blades are drawn ~30% over life size: the stylised, broad-shouldered
	# characters made true-length swords read as short in play.
	_save("katana", _sword(0.92, 0.036, 0.008, 0.11, 0.30, true, Color(0.78, 0.8, 0.83), Color(0.95, 0.95, 0.92)))
	# Wasurene: forged from the bell's cracked lip. Bronze blade with a dark
	# edge band, four-lobed (mokko) patinated tsuba, dark brown ito.
	style = {"lobes": 4, "iron": Color(0.2, 0.24, 0.18), "habaki": Color(0.45, 0.33, 0.18),
			"ito": Color(0.16, 0.1, 0.07), "same": Color(0.6, 0.55, 0.45)}
	_save("wasurene", _sword(0.98, 0.038, 0.0085, 0.1, 0.31, true, Color(0.46, 0.35, 0.22), Color(0.24, 0.17, 0.1)))
	# The Corrupted Retainer's sword: his house's blade, neglected for seven
	# years. Dull grey steel with a clouded hamon, a rusted iron tsuba,
	# faded oxblood ito over yellowed same.
	style = {"lobes": 0, "iron": Color(0.3, 0.2, 0.14), "habaki": Color(0.36, 0.3, 0.24),
			"ito": Color(0.28, 0.08, 0.07), "same": Color(0.66, 0.6, 0.48)}
	_save("retainer_katana", _sword(0.9, 0.036, 0.008, 0.12, 0.29, true, Color(0.52, 0.53, 0.52), Color(0.68, 0.68, 0.64)))
	# Tanto: hira-zukuri (flat-ground, no ridge), almost straight, aikuchi
	# mount (no guard), plain black-lacquered grip.
	style = {"hira": true, "plain_grip": true, "ito": Color(0.05, 0.045, 0.045), "iron": Color(0.62, 0.6, 0.56)}
	_save("tanto", _sword(0.3, 0.028, 0.0066, 0.004, 0.13, false, Color(0.8, 0.82, 0.85), Color(0.95, 0.95, 0.92)))
	style = {}
	_save("katana_saya", _saya(0.96, 0.04, 0.028, 0.075))
	style = {"trim": Color(0.45, 0.33, 0.18)}
	_save("wasurene_saya", _saya(1.02, 0.042, 0.029, 0.07))
	style = {"trim": Color(0.62, 0.6, 0.56)}
	_save("tanto_saya", _saya(0.32, 0.034, 0.021, 0.004))
	style = {}
	_save("yumi", _yumi())
	_save("arrow", _arrow())
	quit()


## Made from supplied models by tools/import_katanas.gd: never overwrite.
const IMPORTED := ["katana", "katana_saya", "wasurene", "wasurene_saya", "retainer_katana"]


func _save(n: String, mesh: ArrayMesh) -> void:
	if n in IMPORTED:
		print("%-12s skipped (imported by tools/import_katanas.gd)" % n)
		return
	var tris := 0
	for s in mesh.get_surface_count():
		tris += mesh.surface_get_array_index_len(s) / 3 if mesh.surface_get_array_index_len(s) > 0 else mesh.surface_get_array_len(s) / 3
	print("%-12s %d surfaces, %d tris -> %s" % [n, mesh.get_surface_count(), tris, error_string(ResourceSaver.save(mesh, OUT + n + ".tres"))])


# --- Materials -----------------------------------------------------------------

func _mat(color: Color, metallic: float, roughness: float, vertex_colors: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.5
	if vertex_colors:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
	return m


# --- Geometry helpers -----------------------------------------------------------

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, ca: Color = Color(0, 0, 0, 0), cb: Color = Color(0, 0, 0, 0), cc: Color = Color(0, 0, 0, 0)) -> void:
	var n := (b - a).cross(c - a).normalized()
	# Clockwise front faces in Godot: emit a, c, b.
	for pair in [[a, ca], [c, cc], [b, cb]]:
		st.set_color(col if pair[1].a == 0.0 else pair[1])
		st.set_normal(n)
		st.add_vertex(pair[0])


## Connects two rings of points (same count) into a tube band.
func _band(st: SurfaceTool, r0: Array, r1: Array, col: Color, closed: bool = true, cols0: Array = [], cols1: Array = []) -> void:
	var n := r0.size()
	var count := n if closed else n - 1
	for i in count:
		var j := (i + 1) % n
		var c00: Color = cols0[i] if cols0.size() else col
		var c01: Color = cols0[j] if cols0.size() else col
		var c10: Color = cols1[i] if cols1.size() else col
		var c11: Color = cols1[j] if cols1.size() else col
		_tri(st, r0[i], r1[i], r1[j], col, c00, c10, c11)
		_tri(st, r0[i], r1[j], r0[j], col, c00, c11, c01)


func _cap(st: SurfaceTool, ring: Array, center: Vector3, col: Color, flip: bool) -> void:
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		if flip:
			_tri(st, center, b, a, col)
		else:
			_tri(st, center, a, b, col)


## Oval ring in the XZ plane at height y, offset in z.
func _oval(y: float, rx: float, rz: float, sides: int, z_off: float = 0.0) -> Array:
	var ring := []
	for i in sides:
		var a := TAU * i / sides
		ring.append(Vector3(cos(a) * rx, y, z_off + sin(a) * rz))
	return ring


## Tsuba outline: an oval, optionally pinched into `lobes` (mokko shape).
func _lobed(y: float, rx: float, rz: float, sides: int, lobes: int) -> Array:
	var ring := []
	for i in sides:
		var a := TAU * i / sides
		var k := 1.0 - (0.14 * absf(sin(a * lobes * 0.5)) if lobes > 0 else 0.0)
		ring.append(Vector3(cos(a) * rx * k, y, sin(a) * rz * k))
	return ring


## Curve (sori) of a blade of length l at height y: z offset of the centreline.
func _sori(y: float, l: float, depth: float) -> float:
	var t := clampf(y / l, 0.0, 1.0)
	return -depth * t * t


# --- Swords ---------------------------------------------------------------------

## nagasa, width at base (motohaba), thickness (kasane), sori, grip length.
func _sword(nagasa: float, width: float, thick: float, sori: float, grip: float, with_tsuba: bool, steel: Color, hamon: Color) -> ArrayMesh:
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fittings := SurfaceTool.new()
	fittings.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wrap := SurfaceTool.new()
	wrap.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Blade: hexagonal cross-section [mune ridge, mune L, shinogi L, edge, shinogi R, mune R].
	var habaki_h := 0.03
	var kissaki := nagasa * 0.065
	var segs := 16
	var rings := []
	var cols := []
	var steel_dark := steel.darkened(0.25)
	for i in segs + 1:
		var y := habaki_h + (nagasa - habaki_h - kissaki) * i / segs
		rings.append(_blade_section(y, nagasa, width, thick, sori, 1.0))
		cols.append([steel_dark, steel, steel, hamon, steel, steel])
	# Kissaki: the edge sweeps up to the point (fukura), thickness to zero.
	var kseg := 5
	for k in range(1, kseg + 1):
		var t := float(k) / kseg
		var y := nagasa - kissaki * (1.0 - t)
		# Fukura: the edge sweeps up in a convex curve to meet the straight mune.
		var fukura := sqrt(maxf(1.0 - t * t, 0.0))
		var sec := _kissaki_section(y, nagasa, width, thick, sori, maxf(fukura, 0.03))
		rings.append(sec)
		var yokote := hamon.lerp(steel, 0.3) if k == 1 else hamon
		cols.append([steel_dark, steel, steel, yokote, steel, steel])
	for i in rings.size() - 1:
		_band(blade, rings[i], rings[i + 1], steel, true, cols[i], cols[i + 1])
	var tip := Vector3(0, nagasa + 0.002, _sori(nagasa, nagasa, sori) - width * 0.72 * 0.5)
	_cap(blade, rings[-1], tip, steel, false)
	_cap(blade, rings[0], Vector3(0, habaki_h, 0), steel_dark, true)

	# Habaki: copper collar around the blade base.
	var copper: Color = style.get("habaki", Color(0.62, 0.4, 0.24))
	var h0 := _oval(0.0, thick * 0.9 + 0.003, width * 0.55 + 0.002, 8)
	var h1 := _oval(habaki_h, thick * 0.7 + 0.002, width * 0.52 + 0.001, 8)
	_band(fittings, h0, h1, copper)
	_cap(fittings, h1, Vector3(0, habaki_h, 0), copper, false)

	var iron: Color = style.get("iron", Color(0.1, 0.095, 0.09))
	var lobes: int = style.get("lobes", 0)
	var y_grip_top := 0.0
	if with_tsuba:
		# Seppa (thin washers) and the oval tsuba with a raised rim.
		var s0 := _oval(0.0, 0.017, 0.024, 12)
		var s1 := _oval(-0.002, 0.017, 0.024, 12)
		_band(fittings, s0, s1, copper.darkened(0.3))
		var t0 := _lobed(-0.002, 0.036, 0.04, 24, lobes)
		var t1 := _lobed(-0.009, 0.036, 0.04, 24, lobes)
		_band(fittings, t0, t1, iron)
		_cap(fittings, t0, Vector3(0, -0.002, 0), iron.lightened(0.05), false)
		_cap(fittings, t1, Vector3(0, -0.009, 0), iron, true)
		var r0 := _lobed(-0.0015, 0.0375, 0.0415, 24, lobes)
		var r1 := _lobed(-0.0095, 0.0375, 0.0415, 24, lobes)
		_band(fittings, r0, r1, iron.lightened(0.08))
		y_grip_top = -0.011
	# Fuchi: metal collar at the top of the grip.
	var fu0 := _oval(y_grip_top, 0.0135, 0.0175, 12)
	var fu1 := _oval(y_grip_top - 0.014, 0.0135, 0.0175, 12)
	_band(fittings, fu0, fu1, iron.lightened(0.15))
	_cap(fittings, fu0, Vector3(0, y_grip_top, 0), iron, false)

	# Tsuka: samegawa under raised diamond ito wrap.
	var ito: Color = style.get("ito", Color(0.08, 0.07, 0.11))
	var same: Color = style.get("same", Color(0.82, 0.79, 0.7))
	var plain: bool = style.get("plain_grip", false)
	var sides := 16
	var steps := 44
	var y0 := y_grip_top - 0.014
	var y1 := y0 - grip
	var prev := []
	var prev_c := []
	for s in steps + 1:
		var v := float(s) / steps
		var y := lerpf(y0, y1, v)
		var taper := 1.0 - 0.06 * sin(v * PI)  # slight hourglass waist
		var ring := []
		var ring_c := []
		for i in sides:
			var u := float(i) / sides
			var a := TAU * u
			# Diamond lattice: two helical ribbons crossing.
			var d1 := absf(fposmod(u * 2.0 + v * 9.0, 1.0) - 0.5)
			var d2 := absf(fposmod(u * 2.0 - v * 9.0, 1.0) - 0.5)
			var on_ito := plain or not (d1 > 0.3 and d2 > 0.3) or s == 0 or s == steps
			var r := 1.0 + (0.06 if on_ito and not plain else 0.0)
			ring.append(Vector3(cos(a) * 0.0125 * r * taper, y, sin(a) * 0.016 * r * taper))
			ring_c.append(ito if on_ito else same)
		if prev.size():
			# One colour per face (no blending), decided at the face centre.
			for i in sides:
				var j := (i + 1) % sides
				var uc := (float(i) + 0.5) / sides
				var vc := (float(s) - 0.5) / steps
				# Ito ribbons cross; samegawa shows only in the diamond windows.
				var e1 := absf(fposmod(uc * 2.0 + vc * 9.0, 1.0) - 0.5)
				var e2 := absf(fposmod(uc * 2.0 - vc * 9.0, 1.0) - 0.5)
				var c := same if (e1 > 0.3 and e2 > 0.3) and not plain else ito
				if plain and absf(vc - 0.5) < 0.05:
					c = iron  # menuki band on the plain grip
				_tri(wrap, prev[i], ring[i], ring[j], c)
				_tri(wrap, prev[i], ring[j], prev[j], c)
		prev = ring
		prev_c = ring_c
	# Kashira: rounded pommel cap.
	var k0 := _oval(y1, 0.0138, 0.0178, 12)
	var k1 := _oval(y1 - 0.012, 0.012, 0.0155, 12)
	_band(fittings, k0, k1, iron.lightened(0.15))
	_cap(fittings, k1, Vector3(0, y1 - 0.016, 0), iron.lightened(0.15), true)

	var mesh := blade.commit()
	mesh.surface_set_material(0, _mat(Color.WHITE, 0.85, 0.26, true))
	mesh = fittings.commit(mesh)
	mesh.surface_set_material(1, _mat(Color.WHITE, 0.55, 0.45, true))
	mesh = wrap.commit(mesh)
	mesh.surface_set_material(2, _mat(Color.WHITE, 0.0, 0.85, true))
	return mesh


func _blade_section(y: float, nagasa: float, width: float, thick: float, sori: float, scale: float) -> Array:
	var t := clampf(y / nagasa, 0.0, 1.0)
	var w := width * lerpf(1.0, 0.72, t) * scale  # taper toward the point
	var k := thick * lerpf(1.0, 0.6, t) * scale
	var zc := _sori(y, nagasa, sori)
	var mune := zc - w * 0.5
	var edge := zc + w * 0.5
	# Shinogi-zukuri ridge a third of the way across; hira-zukuri is flat-ground.
	var shinogi := mune + w * (0.06 if style.get("hira", false) else 0.32)
	return [
		Vector3(0, y, mune - 0.0012 * scale),
		Vector3(-k * 0.42, y, mune + 0.0004),
		Vector3(-k * 0.5, y, shinogi),
		Vector3(0, y, edge),
		Vector3(k * 0.5, y, shinogi),
		Vector3(k * 0.42, y, mune + 0.0004),
	]


## Kissaki cross-section: the mune line stays put, width (toward the edge)
## and thickness scale by f.
func _kissaki_section(y: float, nagasa: float, width: float, thick: float, sori: float, f: float) -> Array:
	var base := _blade_section(y, nagasa, width, thick, sori, 1.0)
	var mune: float = base[0].z
	var out := []
	for p: Vector3 in base:
		out.append(Vector3(p.x * f, p.y, mune + (p.z - mune) * f))
	return out


## Scabbard following the blade's curve: mouth at origin, running +Y.
func _saya(length: float, wz: float, wx: float, sori: float) -> ArrayMesh:
	var lacquer := SurfaceTool.new()
	lacquer.begin(Mesh.PRIMITIVE_TRIANGLES)
	var horn := SurfaceTool.new()
	horn.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0.045, 0.04, 0.042)
	var bone: Color = style.get("trim", Color(0.72, 0.68, 0.6))
	var segs := 14
	var prev := []
	for i in segs + 1:
		var y := length * i / segs
		var t := float(i) / segs
		var taper := lerpf(1.0, 0.82, t)
		var ring := _oval(y, wx * 0.5 * taper, wz * 0.5 * taper, 12, _sori(y, length, sori) - 0.002)
		if prev.size():
			_band(lacquer, prev, ring, black)
		prev = ring
	# Kojiri: horn end cap.
	var end_y := length
	var kz := _sori(end_y, length, sori) - 0.002
	var kj := _oval(end_y + 0.018, wx * 0.4, wz * 0.4, 12, kz)
	_band(horn, prev, kj, bone.darkened(0.4))
	_cap(horn, kj, Vector3(0, end_y + 0.022, kz), bone.darkened(0.4), false)
	# Koiguchi: horn mouth ring.
	var m0 := _oval(0.0, wx * 0.5 + 0.001, wz * 0.5 + 0.001, 12, -0.002)
	var m1 := _oval(0.025, wx * 0.5 + 0.001, wz * 0.5 + 0.001, 12, _sori(0.025, length, sori) - 0.002)
	_band(horn, m0, m1, bone)
	_cap(horn, m0, Vector3(0, 0, -0.002), Color(0.02, 0.02, 0.02), true)
	# Kurikata: the knob the cord passes through, on the outer side.
	var ky := length * 0.14
	var kc := Vector3(-wx * 0.5 - 0.004, ky, _sori(ky, length, sori) - 0.002)
	var knob0 := _oval(ky - 0.012, 0.004, 0.006, 6)
	var knob1 := _oval(ky + 0.012, 0.004, 0.006, 6)
	for r in [knob0, knob1]:
		for i in r.size():
			r[i] += Vector3(kc.x, 0, kc.z)
	_band(lacquer, knob0, knob1, black.lightened(0.05))
	var mesh := lacquer.commit()
	var lm := _mat(Color.WHITE, 0.0, 0.22, true)
	lm.clearcoat_enabled = true
	mesh.surface_set_material(0, lm)
	mesh = horn.commit(mesh)
	mesh.surface_set_material(1, _mat(Color.WHITE, 0.0, 0.5, true))
	return mesh


# --- Bow and arrow ----------------------------------------------------------------

## Asymmetric yumi: grip at the origin, a third of the length from the bottom.
## The stave curves toward -Z (away from the archer); string tips are named
## for the bow script: top tip at (0, TOP, z), bottom tip at (0, -BOTTOM, z).
func _yumi() -> ArrayMesh:
	var stave := SurfaceTool.new()
	stave.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := 1.4
	var bottom := 0.72
	var segs := 30
	var black := Color(0.06, 0.05, 0.05)
	var rattan := Color(0.55, 0.42, 0.26)
	var leather := Color(0.32, 0.18, 0.12)
	var prev := []
	var prev_c := []
	for i in segs + 1:
		var t := float(i) / segs
		var y := lerpf(-bottom, top, t)
		var u := (y + bottom) / (top + bottom)
		# Main limb bend plus reflexed tips.
		var z := -0.16 * sin(u * PI) + 0.05 * pow(absf(u - 0.5) * 2.0, 6.0)
		var thick := lerpf(0.018, 0.011, absf(u - 0.33) * 1.5)
		var ring := _oval(y, thick * 0.65, thick, 6, z)
		var c := black
		if absf(y) < 0.06:
			c = leather
		elif fposmod(y * 9.0, 1.0) < 0.12:
			c = rattan
		var ring_c := []
		for k in ring.size():
			ring_c.append(c)
		if prev.size():
			_band(stave, prev, ring, black, true, prev_c, ring_c)
		prev = ring
		prev_c = ring_c
	# Horn nocks (hazu) at both tips.
	var horn := Color(0.62, 0.56, 0.44)
	for tip_y: float in [top, -bottom]:
		var tz := 0.05
		var n0 := _oval(tip_y - signf(tip_y) * 0.04, 0.009, 0.011, 6, tz)
		var n1 := _oval(tip_y + signf(tip_y) * 0.015, 0.006, 0.007, 6, tz)
		_band(stave, n0, n1, horn)
	var mesh := stave.commit()
	mesh.surface_set_material(0, _mat(Color.WHITE, 0.0, 0.4, true))
	return mesh


## Arrow along +Z (head forward), 0.9 m.
func _arrow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := Color(0.5, 0.42, 0.3)
	var s0 := _oval(0.0, 0.0045, 0.0045, 5)
	var s1 := _oval(0.85, 0.0045, 0.0045, 5)
	var r0 := []
	var r1 := []
	for p: Vector3 in s0:
		r0.append(Vector3(p.x, p.z, p.y - 0.05))
	for p: Vector3 in s1:
		r1.append(Vector3(p.x, p.z, p.y - 0.05))
	_band(st, r0, r1, shaft)
	# Head.
	var head := Color(0.25, 0.25, 0.27)
	var tipp := Vector3(0, 0, 0.88)
	var hb := [Vector3(-0.012, 0, 0.8), Vector3(0, 0.003, 0.8), Vector3(0.012, 0, 0.8), Vector3(0, -0.003, 0.8)]
	_cap(st, hb, tipp, head, false)
	_cap(st, hb, Vector3(0, 0, 0.8), head, true)
	# Fletching: three vanes.
	var feather := Color(0.75, 0.73, 0.68)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), sin(a), 0) * 0.022
		_tri(st, Vector3(0, 0, -0.04), Vector3(0, 0, 0.1), d + Vector3(0, 0, -0.02), feather)
		_tri(st, Vector3(0, 0, -0.04), d + Vector3(0, 0, -0.02), Vector3(0, 0, 0.1), feather)
	var mesh := st.commit()
	mesh.surface_set_material(0, _mat(Color.WHITE, 0.0, 0.7, true))
	return mesh
