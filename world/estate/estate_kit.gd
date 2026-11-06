class_name EstateKit
extends RefCounted
## Builds the Fallen Estate's architecture from boxes: every static piece is
## merged into one vertex-coloured mesh (one draw call) plus one emissive
## mesh for lantern fire; colliders are plain boxes. Deterministic (seeded).

const STONE := Color(0.36, 0.36, 0.37)
const STONE_DARK := Color(0.24, 0.24, 0.25)
const PLASTER := Color(0.68, 0.66, 0.61)
const PLASTER_STAIN := Color(0.5, 0.48, 0.44)
const TILE := Color(0.12, 0.13, 0.15)
const WOOD := Color(0.22, 0.15, 0.1)
const WOOD_DARK := Color(0.13, 0.09, 0.07)
const WOOD_PALE := Color(0.5, 0.44, 0.35)
const IRON := Color(0.16, 0.16, 0.17)
const FIRE := Color(1.0, 0.62, 0.28)

var rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()
var _glow := SurfaceTool.new()
var _glow_used := false
var _colliders: Array = []  # [Transform3D, Vector3 size]

const _FACES := [
	[Vector3(1, 0, 0), [Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(1, -1, 1)]],
	[Vector3(-1, 0, 0), [Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)]],
	[Vector3(0, 1, 0), [Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1)]],
	[Vector3(0, -1, 0), [Vector3(-1, -1, 1), Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1)]],
	[Vector3(0, 0, 1), [Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(-1, -1, 1)]],
	[Vector3(0, 0, -1), [Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, -1, -1)]],
]


func _init(seed_value: int = 7) -> void:
	rng.seed = seed_value
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glow.begin(Mesh.PRIMITIVE_TRIANGLES)


## A box. `rot` is Euler radians. Small per-box colour jitter keeps
## repeated pieces from looking printed.
func box(center: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, collide := false, glow := false) -> void:
	var b := Basis.from_euler(rot)
	var h := size * 0.5
	var st := _glow if glow else _st
	if glow:
		_glow_used = true
	var c := color if glow else color.darkened(rng.randf_range(-0.06, 0.08))
	for face in _FACES:
		var n: Vector3 = b * (face[0] as Vector3)
		var q: Array = []
		for k in face[1]:
			q.append(center + b * ((k as Vector3) * h))
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(n)
			st.add_vertex(q[idx])
	if collide:
		_colliders.append([Transform3D(b, center), size])


## An invisible wall.
func blocker(center: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	_colliders.append([Transform3D(Basis.from_euler(rot), center), size])


## Estate wall (tsuiji-bei) along X from x0 to x1 at z: stone footing,
## plaster body, tiled cap. `top` < 1 breaks it down (collapsed), with
## rubble spilled on the `spill` side (+1/-1 in z).
func wall_x(x0: float, x1: float, z: float, height: float, top: float = 1.0, spill: float = 0.0) -> void:
	var len := absf(x1 - x0)
	var cx := (x0 + x1) * 0.5
	var h := maxf(height * top, 0.6)
	box(Vector3(cx, 0.3, z), Vector3(len, 0.6, 0.9), STONE_DARK)
	box(Vector3(cx, 0.6 + (h - 0.6) * 0.5, z), Vector3(len, h - 0.6, 0.62), PLASTER if top >= 1.0 else PLASTER_STAIN)
	if top >= 1.0:
		box(Vector3(cx, h + 0.12, z), Vector3(len + 0.1, 0.24, 1.15), TILE)
		box(Vector3(cx, h + 0.32, z), Vector3(len + 0.1, 0.16, 0.5), TILE)
		# Timber posts set into the plaster, and the long rail below the cap.
		var n := int(len / 2.6)
		for i in n + 1:
			var x := minf(x0, x1) + len * float(i) / maxf(n, 1)
			box(Vector3(x, h * 0.5 + 0.3, z), Vector3(0.2, h - 0.6, 0.7), WOOD_DARK)
		box(Vector3(cx, h - 0.25, z), Vector3(len, 0.14, 0.7), WOOD_DARK)
	elif spill != 0.0:
		rubble(Vector3(cx, 0.0, z + spill * 1.1), len * 0.45, int(len * 3.0))
		tiles(Vector3(cx, 0.0, z + spill * 1.6), Vector2(len * 0.5, 1.0), int(len * 2.0))


## The same along Z (x fixed).
func wall_z(z0: float, z1: float, x: float, height: float, top: float = 1.0, spill: float = 0.0) -> void:
	var len := absf(z1 - z0)
	var cz := (z0 + z1) * 0.5
	var h := maxf(height * top, 0.6)
	box(Vector3(x, 0.3, cz), Vector3(0.9, 0.6, len), STONE_DARK)
	box(Vector3(x, 0.6 + (h - 0.6) * 0.5, cz), Vector3(0.62, h - 0.6, len), PLASTER if top >= 1.0 else PLASTER_STAIN)
	if top >= 1.0:
		box(Vector3(x, h + 0.12, cz), Vector3(1.15, 0.24, len + 0.1), TILE)
		box(Vector3(x, h + 0.32, cz), Vector3(0.5, 0.16, len + 0.1), TILE)
		var n := int(len / 2.6)
		for i in n + 1:
			var z := minf(z0, z1) + len * float(i) / maxf(n, 1)
			box(Vector3(x, h * 0.5 + 0.3, z), Vector3(0.7, h - 0.6, 0.2), WOOD_DARK)
		box(Vector3(x, h - 0.25, cz), Vector3(0.7, 0.14, len), WOOD_DARK)
	elif spill != 0.0:
		rubble(Vector3(x + spill * 1.1, 0.0, cz), len * 0.45, int(len * 3.0))
		tiles(Vector3(x + spill * 1.6, 0.0, cz), Vector2(1.0, len * 0.5), int(len * 2.0))


## Broken stone and plaster heaped around `c`.
func rubble(c: Vector3, radius: float, count: int) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var s := Vector3(rng.randf_range(0.15, 0.5), rng.randf_range(0.1, 0.35), rng.randf_range(0.15, 0.45))
		var p := c + Vector3(cos(a) * r, s.y * 0.4, sin(a) * r * 0.6)
		box(p, s, PLASTER_STAIN if rng.randf() < 0.4 else STONE, Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))


## Fallen roof tiles scattered over an area (half-extents `area`).
func tiles(c: Vector3, area: Vector2, count: int) -> void:
	for i in count:
		var p := c + Vector3(rng.randf_range(-area.x, area.x), 0.03, rng.randf_range(-area.y, area.y))
		box(p, Vector3(0.32, 0.04, 0.26), TILE, Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25)))


## A gate (yakuimon style): two posts, tie beams, a tiled roof. Faces Z.
## `ruined` drops one door leaf in front and hangs the other open.
func gate(c: Vector3, width: float, height: float, ruined: bool) -> void:
	var hw := width * 0.5
	for sx in [-1.0, 1.0]:
		box(c + Vector3(sx * hw, height * 0.5, 0), Vector3(0.42, height, 0.42), WOOD_DARK, Vector3.ZERO, true)
		box(c + Vector3(sx * hw, height * 0.42, -1.0), Vector3(0.24, height * 0.84, 0.24), WOOD_DARK)
		box(c + Vector3(sx * hw, 0.25, 0), Vector3(0.7, 0.5, 0.7), STONE_DARK)
	box(c + Vector3(0, height - 0.4, 0), Vector3(width + 0.9, 0.32, 0.34), WOOD)
	box(c + Vector3(0, height * 0.82, 0), Vector3(width + 0.4, 0.22, 0.26), WOOD)
	for sz in [-1.0, 1.0]:
		box(c + Vector3(0, height + 0.25, sz * 0.75), Vector3(width + 2.0, 0.14, 1.9), TILE, Vector3(sz * 0.38, 0, 0))
	box(c + Vector3(0, height + 0.62, 0), Vector3(width + 2.1, 0.22, 0.3), TILE)
	# A plaque, its name worn away.
	box(c + Vector3(0, height * 0.82 + 0.45, 0.2), Vector3(0.9, 0.55, 0.06), WOOD_PALE)
	if ruined:
		box(c + Vector3(-hw * 0.5, 0.08, 1.6), Vector3(hw * 0.95, 0.12, height * 0.7), WOOD, Vector3(0, 0.25, 0))
		box(c + Vector3(hw + 0.1, height * 0.38, 0.9), Vector3(0.12, height * 0.72, hw * 0.95), WOOD, Vector3(0, -0.5, 0))


## A stone lantern (toro) with a lit firebox (emissive; no light).
func lantern(c: Vector3, lit: bool, toppled := false) -> void:
	if toppled:
		box(c + Vector3(0, 0.2, 0), Vector3(0.36, 0.36, 1.3), STONE, Vector3(0, 0.6, 0.15))
		box(c + Vector3(0.6, 0.25, 0.5), Vector3(0.7, 0.3, 0.7), STONE_DARK, Vector3(0.3, 0.4, 0.2))
		return
	box(c + Vector3(0, 0.12, 0), Vector3(0.7, 0.24, 0.7), STONE_DARK)
	box(c + Vector3(0, 0.75, 0), Vector3(0.22, 1.0, 0.22), STONE)
	box(c + Vector3(0, 1.3, 0), Vector3(0.6, 0.12, 0.6), STONE)
	box(c + Vector3(0, 1.55, 0), Vector3(0.42, 0.4, 0.42), STONE_DARK)
	if lit:
		box(c + Vector3(0, 1.55, 0), Vector3(0.3, 0.26, 0.44), FIRE, Vector3.ZERO, false, true)
		box(c + Vector3(0, 1.55, 0), Vector3(0.44, 0.26, 0.3), FIRE, Vector3.ZERO, false, true)
	box(c + Vector3(0, 1.86, 0), Vector3(0.85, 0.2, 0.85), STONE, Vector3(0, PI * 0.25, 0))
	box(c + Vector3(0, 2.02, 0), Vector3(0.16, 0.16, 0.16), STONE)


## A row of memorial tablets, every face blank.
func tablets(c: Vector3, count: int, spacing: float, along: Vector3) -> void:
	for i in count:
		var p := c + along * (i - (count - 1) * 0.5) * spacing
		var lean := rng.randf_range(-0.06, 0.06)
		box(p + Vector3(0, 0.08, 0), Vector3(0.34, 0.16, 0.22), WOOD_DARK)
		box(p + Vector3(0, 0.55, 0), Vector3(0.24, 0.8, 0.05), WOOD_PALE, Vector3(lean, atan2(along.x, along.z) + PI * 0.5, 0))
		box(p + Vector3(0, 0.98, 0), Vector3(0.3, 0.07, 0.09), WOOD_DARK, Vector3(0, atan2(along.x, along.z) + PI * 0.5, 0))


## A sword rack against a wall, facing +X or -X (`facing`): most of its
## slots empty, the shape of each confiscated blade still pale on the board.
func sword_rack(c: Vector3, facing: float, slots: int, filled: Array) -> void:
	var along := Vector3(0, 0, 1)
	var len := slots * 0.42 + 0.4
	box(c + Vector3(0, 1.05, 0), Vector3(0.08, 1.7, len), WOOD_DARK)
	for sz in [-1.0, 1.0]:
		box(c + Vector3(facing * 0.15, 0.85, sz * len * 0.5), Vector3(0.3, 1.7, 0.12), WOOD)
	for row in [0.75, 1.45]:
		box(c + Vector3(facing * 0.16, row, 0), Vector3(0.12, 0.08, len), WOOD)
	for i in slots:
		var z := (i - (slots - 1) * 0.5) * 0.42
		if i in filled:
			box(c + Vector3(facing * 0.22, 1.12, z), Vector3(0.05, 0.95, 0.04), IRON)
		else:
			# The paler shadow where a blade hung for years.
			box(c + Vector3(facing * 0.045, 1.12, z), Vector3(0.01, 0.95, 0.06), WOOD_PALE)
	_colliders.append([Transform3D(Basis(), c + Vector3(facing * 0.1, 0.9, 0)), Vector3(0.5, 1.8, len)])


## Adds the merged meshes and colliders under `parent`.
func commit(parent: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Architecture"
	mi.mesh = _st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	if _glow_used:
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.emission_enabled = true
		gm.emission = FIRE
		gm.emission_energy_multiplier = 1.6
		var gi := MeshInstance3D.new()
		gi.name = "LanternFire"
		gi.mesh = _glow.commit()
		gi.material_override = gm
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(gi)
	if _colliders.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Colliders"
	parent.add_child(body)
	for c in _colliders:
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = c[1]
		shape.shape = bs
		shape.transform = c[0]
		body.add_child(shape)


## Falling ash over a box of half-extents `extents` centred at `c`.
static func ash(parent: Node3D, c: Vector3, extents: Vector3, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Ash"
	p.amount = amount
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.3, -1, 0.1)
	p.spread = 25.0
	p.gravity = Vector3(0.05, -0.18, 0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.35
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.62, 0.6, 0.58)
	q.material = m
	p.mesh = q
	p.position = c
	parent.add_child(p)
	return p


## The sea beyond the wall: a slow, low surf.
static func sea(parent: Node) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.name = "Sea"
	a.stream = CombatFx.wind_loop()
	a.pitch_scale = 0.42
	a.volume_db = -9.0
	a.bus = &"Ambient"
	a.autoplay = true
	parent.add_child(a)
	return a
