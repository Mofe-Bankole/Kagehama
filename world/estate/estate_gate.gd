extends Node3D
## The Fallen Estate: the front (south) gate and the corridor of collapsed
## wall where the Corrupted Retainers fight first (WORLD_AND_LEVEL_DESIGN
## sections 2-3). The inner gate leads on to the bell courtyard; the bell
## is visible through it from the start of the corridor. Night, height fog,
## falling ash, the sea beyond the wall. Built from EstateKit at load.

const FRONT_Z := 26.0
const INNER_Z := -16.0
const HALF_W := 4.0


func _ready() -> void:
	_environment()
	var kit := EstateKit.new(1131)
	_ground(kit)
	_front(kit)
	_corridor(kit)
	_inner(kit)
	kit.commit(self)
	_bell_beyond()
	_pines()
	EstateKit.ash(self, Vector3(0, 6, 4), Vector3(9, 4, 24), 320)
	EstateKit.sea(self)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.33, 0.42)
	env.ambient_light_energy = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.1, 0.13)
	env.fog_density = 0.04
	env.fog_height = -1.0
	env.fog_height_density = 0.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.7, 0.78, 1.0)
	moon.light_energy = 0.95
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 30.0
	moon.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(30.0), 0)
	add_child(moon)


func _ground(kit: EstateKit) -> void:
	# Packed earth outside, cracked flagstones inside the walls.
	kit.box(Vector3(0, -0.5, 4), Vector3(40, 1.0, 76), Color(0.2, 0.2, 0.21), Vector3.ZERO, true)
	for z in range(FRONT_Z - 1, INNER_Z - 1, -2):
		for x in [-3.0, -1.0, 1.0, 3.0]:
			if kit.rng.randf() < 0.12:
				continue
			kit.box(Vector3(x, 0.02, z), Vector3(2.0, 0.04, 2.0), kit.STONE.lerp(kit.STONE_DARK, kit.rng.randf()), Vector3(0, kit.rng.randf_range(-0.03, 0.03), 0))
	# The headland path up to the gate.
	for i in 8:
		kit.box(Vector3(kit.rng.randf_range(-0.4, 0.4), 0.02, FRONT_Z + 1.5 + i * 1.3), Vector3(1.2, 0.05, 0.8), kit.STONE_DARK, Vector3(0, kit.rng.randf_range(-0.3, 0.3), 0))


func _front(kit: EstateKit) -> void:
	kit.wall_x(-16, -2.9, FRONT_Z, 3.4)
	kit.wall_x(2.9, 16, FRONT_Z, 3.4)
	kit.blocker(Vector3(-9.5, 2, FRONT_Z), Vector3(13, 4, 1))
	kit.blocker(Vector3(9.5, 2, FRONT_Z), Vector3(13, 4, 1))
	kit.gate(Vector3(0, 0, FRONT_Z), 4.6, 4.4, true)
	# The checkpoint lantern outside the gate, still lit by someone.
	kit.lantern(Vector3(2.4, 0, FRONT_Z + 2.0), true)
	kit.lantern(Vector3(-2.4, 0, FRONT_Z + 2.0), false, true)


func _corridor(kit: EstateKit) -> void:
	# West side: [z0, z1, how much is left standing].
	for seg in [[24, 16, 1.0], [16, 9, 0.45], [9, 2, 1.0], [2, -4, 0.25], [-4, INNER_Z, 1.0]]:
		kit.wall_z(seg[0], seg[1], -HALF_W, 3.4, seg[2], 1.0)
	for seg in [[24, 12, 1.0], [12, 5, 0.5], [5, -6, 1.0], [-6, -11, 0.3], [-11, INNER_Z, 1.0]]:
		kit.wall_z(seg[0], seg[1], HALF_W, 3.4, seg[2], -1.0)
	# Nobody climbs out over the broken stretches.
	for sx in [-1.0, 1.0]:
		kit.blocker(Vector3(sx * (HALF_W + 0.2), 2.0, (FRONT_Z + INNER_Z) * 0.5), Vector3(0.8, 4.0, FRONT_Z - INNER_Z))
	# Fallen roof tiles and a beam along the edges; the centre stays clear.
	for sx in [-1.0, 1.0]:
		kit.tiles(Vector3(sx * (HALF_W - 0.9), 0, 4), Vector2(0.5, 18), 40)
	kit.box(Vector3(-2.6, 0.18, 17.5), Vector3(0.28, 0.28, 3.6), kit.WOOD_DARK, Vector3(0, 0.5, 0.05))
	kit.lantern(Vector3(3.0, 0, 0.5), false, true)
	kit.lantern(Vector3(-3.1, 0, -9.0), false)
	kit.rubble(Vector3(2.9, 0, -13.5), 0.8, 10)


func _inner(kit: EstateKit) -> void:
	kit.wall_x(-16, -2.6, INNER_Z, 3.4)
	kit.wall_x(2.6, 16, INNER_Z, 3.4)
	kit.gate(Vector3(0, 0, INNER_Z), 4.2, 4.1, false)
	kit.blocker(Vector3(-9.3, 2, INNER_Z), Vector3(13.4, 4, 1))
	kit.blocker(Vector3(9.3, 2, INNER_Z), Vector3(13.4, 4, 1))
	# Beyond: the courtyard, the bell on its platform, two lanterns lit.
	kit.box(Vector3(0, 0.25, -30), Vector3(8, 0.5, 5), kit.STONE)
	for sx in [-1.0, 1.0]:
		kit.box(Vector3(sx * 2.4, 3.2, -30), Vector3(0.36, 5.6, 0.36), kit.WOOD_DARK)
		kit.lantern(Vector3(sx * 4.2, 0.5, -28.5), true)
	kit.box(Vector3(0, 6.1, -30), Vector3(6.2, 0.4, 0.5), kit.WOOD)
	kit.wall_x(-16, 16, -34, 3.4)


func _bell_beyond() -> void:
	var bell := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 1.05
	cyl.height = 2.3
	cyl.radial_segments = 20
	bell.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.22, 0.13)
	m.metallic = 0.6
	m.roughness = 0.5
	bell.material_override = m
	bell.position = Vector3(0, 4.55, -30)
	add_child(bell)


## Dark pines beyond the walls (one MultiMesh, one draw call).
func _pines() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.6
	cone.height = 6.5
	cone.radial_segments = 7
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.13, 0.13)
	m.roughness = 1.0
	cone.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var xf: Array[Transform3D] = []
	for i in 90:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(side * rng.randf_range(7.5, 19.0), 0, rng.randf_range(-40, 40))
		if absf(p.z - FRONT_Z) < 4.0 and absf(p.x) < 10.0:
			continue
		var s := rng.randf_range(0.7, 1.5)
		xf.append(Transform3D(Basis().scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s)), p + Vector3.UP * 3.2 * s))
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
