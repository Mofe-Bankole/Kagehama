extends SceneTree
## Builds res://world/nanashi/nanashi_village.tscn. Run headless:
##   godot --headless --path . -s res://tools/build_nanashi.gd
## The output is a normal scene; hand edits are lost on rebuild, so tune
## layout here. Primitive geometry (houses, fences, debris, forest) is merged
## into a few flat-shaded vertex-colour meshes to keep draw calls low.
##
## Layout (metres, player walks north = -Z):
##   entrance  z +56..+42   collapsed gate, blank name board
##   stream    z  +38       only crossing is the drum bridge
##   street    z +34..+8    three minka, fences, lanterns, hokora
##   square    z  +6..-12   open fight space
##   shrine    stairs z -14..-20, terrace z -20..-32 (y 2.56)
##   bell      z -110       Fallen Estate bell tower on the headland (backdrop)

const OUT := "res://world/nanashi/nanashi_village.tscn"
const ENV := "res://assets/environment/"
const SHRINE := ENV + "japanese_shrine/GLTF/"
const WAFU_P := ENV + "sceneforge_props/GLB/"
const WAFU_N := ENV + "sceneforge_nature/GLB/"

const TERRACE_Y := 2.56
const BOUND_X := 17.0
const BOUND_SOUTH := 58.0
const BOUND_NORTH := -34.0

# Palette (sRGB), muted to sit with the Kagehama-graded packs.
const WOOD_DARK := Color(0.22, 0.17, 0.13)
const WOOD := Color(0.33, 0.26, 0.2)
const WOOD_GREY := Color(0.38, 0.35, 0.31)
const PLASTER := Color(0.55, 0.52, 0.46)
const PAPER := Color(0.62, 0.6, 0.53)
const THATCH := Color(0.3, 0.27, 0.21)
const THATCH_DARK := Color(0.2, 0.18, 0.15)
const STONE := Color(0.42, 0.42, 0.4)
const STONE_DARK := Color(0.27, 0.28, 0.28)
const CHAR := Color(0.09, 0.08, 0.08)
const MUD := Color(0.2, 0.17, 0.13)
const EARTH := Color(0.29, 0.26, 0.2)
const PINE := Color(0.12, 0.17, 0.15)
const PINE_LIGHT := Color(0.17, 0.22, 0.19)
const ROCK := Color(0.2, 0.21, 0.22)

var vroot: Node3D
var rng := RandomNumberGenerator.new()
var vmat: StandardMaterial3D

# Merged-geometry builders, one per group.
var geo: Dictionary = {}

# The main walking route (XZ), used for the path mesh and to keep grass off it.
var route := PackedVector2Array([
	Vector2(0, 58), Vector2(0.5, 50), Vector2(-0.4, 44), Vector2(0, 41.6),
	Vector2(0, 34.4), Vector2(0.8, 28), Vector2(-0.6, 20), Vector2(0.4, 12), Vector2(0, 6),
])


func _initialize() -> void:
	rng.seed = 20261105
	vroot = Node3D.new()
	vroot.name = "NanashiVillage"
	vroot.set_script(load("res://world/nanashi/nanashi_village.gd"))
	vmat = StandardMaterial3D.new()
	vmat.vertex_color_use_as_albedo = true
	vmat.vertex_color_is_srgb = true
	vmat.roughness = 0.95
	vmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_environment()
	_ground()
	_boundaries()
	_entrance()
	_stream_and_bridge()
	_street()
	_square()
	_shrine()
	_forest()
	_distant_bell()
	_grass()
	_commit_geometry()

	_own(vroot)
	var packed := PackedScene.new()
	var err := packed.pack(vroot)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("build_nanashi: ", error_string(err), " -> ", OUT)
	vroot.free()
	quit()


# --- Sections -------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.07, 0.08, 0.11)
	sky_mat.sky_horizon_color = Color(0.27, 0.29, 0.33)
	sky_mat.ground_horizon_color = Color(0.3, 0.31, 0.33)
	sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.09)
	sky_mat.sun_angle_max = 8.0
	sky_mat.sun_curve = 0.3
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Flat ambient and no sky reflections: cheaper on the iGPU, and stops
	# low-poly foliage glinting white.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.39, 0.46)
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.24, 0.26, 0.3)
	env.fog_density = 0.022
	env.fog_sky_affect = 0.7
	env.fog_height = -2.0
	env.fog_height_density = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.9
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(vroot, we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Low, late light from the south-west, cool and weak.
	sun.rotation_degrees = Vector3(-24, -140, 0)
	sun.light_color = Color(0.82, 0.86, 1.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 30.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_add(vroot, sun)


func _ground() -> void:
	var g := _group("Ground")
	# Ground slab: collision + a low-variance earth/grass colour field.
	var size := Vector2(BOUND_X * 2 + 60, BOUND_SOUTH - BOUND_NORTH + 80)
	var center := Vector3(0, 0, (BOUND_SOUTH + BOUND_NORTH) * 0.5)
	var cells := 48
	for ix in cells:
		for iz in cells:
			var x0 := center.x - size.x * 0.5 + size.x * ix / cells
			var z0 := center.z - size.y * 0.5 + size.y * iz / cells
			var c := EARTH.lerp(Color(0.22, 0.25, 0.18), rng.randf_range(0.2, 0.8)).darkened(rng.randf() * 0.12)
			_quad(g, [Vector3(x0, 0, z0), Vector3(x0 + size.x / cells, 0, z0), Vector3(x0 + size.x / cells, 0, z0 + size.y / cells), Vector3(x0, 0, z0 + size.y / cells)], Vector3.UP, c)
	_collider(vroot, "GroundCollision", Transform3D(Basis(), center + Vector3(0, -0.5, 0)), Vector3(size.x, 1, size.y))

	# Muddy worn path: a jagged ribbon along the route, slightly above ground.
	var p := _group("Path")
	_ribbon(p, route, 1.9, 0.6, 0.02, MUD)
	# Trampled earth of the square.
	_blob(p, Vector3(0, 0.025, -3), 9.5, 0.9, MUD.lerp(EARTH, 0.4))
	# Shrine approach in front of the stairs.
	_ribbon(p, PackedVector2Array([Vector2(0, -6), Vector2(0, -14)]), 1.6, 0.4, 0.03, STONE_DARK.lerp(MUD, 0.5))


func _boundaries() -> void:
	var walls := Node3D.new()
	walls.name = "Bounds"
	_add(vroot, walls)
	var h := 6.0
	var len_z := BOUND_SOUTH - BOUND_NORTH
	var mid_z := (BOUND_SOUTH + BOUND_NORTH) * 0.5
	_collider(walls, "West", Transform3D(Basis(), Vector3(-BOUND_X - 0.5, h * 0.5, mid_z)), Vector3(1, h, len_z))
	_collider(walls, "East", Transform3D(Basis(), Vector3(BOUND_X + 0.5, h * 0.5, mid_z)), Vector3(1, h, len_z))
	_collider(walls, "South", Transform3D(Basis(), Vector3(0, h * 0.5, BOUND_SOUTH + 0.5)), Vector3(BOUND_X * 2, h, 1))
	_collider(walls, "North", Transform3D(Basis(), Vector3(0, TERRACE_Y + h * 0.5, BOUND_NORTH - 0.5)), Vector3(BOUND_X * 2, h + TERRACE_Y, 1))
	# Rough fences visually marking the edges along the street.
	var f := _group("Fences")
	for side: float in [-1.0, 1.0]:
		_fence(f, Vector3(side * 15.5, 0, 55), Vector3(side * 15.5, 0, 42), 0.25)
		_fence(f, Vector3(side * 15.5, 0, 33), Vector3(side * 15.5, 0, 8), 0.35)


func _entrance() -> void:
	var g := _group("Village")
	var z := 46.0
	# Collapsed village gate: one post stands, the other snapped, the beam slid.
	_box(g, Transform3D(Basis(), Vector3(-2.8, 1.8, z)), Vector3(0.34, 3.6, 0.34), WOOD_DARK)
	_box(g, Transform3D(Basis(), Vector3(-2.8, 0.15, z)), Vector3(0.6, 0.3, 0.6), STONE_DARK)
	_box(g, Transform3D(Basis(), Vector3(2.8, 0.75, z)), Vector3(0.34, 1.5, 0.34), WOOD_DARK)
	_box(g, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(-12)), Vector3(2.75, 1.65, z + 0.05)), Vector3(0.28, 0.5, 0.3), CHAR)
	_box(g, Transform3D(Basis(), Vector3(2.8, 0.15, z)), Vector3(0.6, 0.3, 0.6), STONE_DARK)
	# Fallen upper half of the post lying in the grass.
	_box(g, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(84)).rotated(Vector3.UP, deg_to_rad(30)), Vector3(4.6, 0.2, z + 1.4)), Vector3(0.32, 2.0, 0.32), WOOD_GREY)
	# Main beam slid down: high on the standing post, resting on the stump.
	var beam := Basis(Vector3.BACK, deg_to_rad(-20))
	_box(g, Transform3D(beam, Vector3(0.0, 2.55, z)), Vector3(6.4, 0.32, 0.32), WOOD_DARK)
	_box(g, Transform3D(beam, Vector3(-0.2, 2.82, z)), Vector3(6.9, 0.14, 0.7), THATCH_DARK)
	# The village name board hangs from one nail. It is blank.
	_box(g, Transform3D(Basis(Vector3.BACK, deg_to_rad(28)), Vector3(-1.75, 1.6, z + 0.22)), Vector3(0.45, 1.1, 0.05), WOOD_GREY.lightened(0.08))
	_box(g, Transform3D(Basis(), Vector3(-1.9, 2.25, z + 0.22)), Vector3(0.02, 0.35, 0.02), CHAR)
	_collider(vroot, "GatePostWest", Transform3D(Basis(), Vector3(-2.8, 1.8, z)), Vector3(0.6, 3.6, 0.6))
	_collider(vroot, "GatePostEast", Transform3D(Basis(), Vector3(2.8, 0.75, z)), Vector3(0.6, 1.5, 0.6))
	# Gate-line fences out to the edges.
	var f := _group("Fences")
	_fence(f, Vector3(-3.4, 0, z), Vector3(-15.5, 0, z), 0.3)
	_fence(f, Vector3(3.4, 0, z), Vector3(15.5, 0, z), 0.45)
	_collider(vroot, "GateFenceWest", Transform3D(Basis(), Vector3(-9.45, 0.7, z)), Vector3(12.1, 1.4, 0.3))
	_collider(vroot, "GateFenceEast", Transform3D(Basis(), Vector3(9.45, 0.7, z)), Vector3(12.1, 1.4, 0.3))
	# Debris: a toppled lantern, a dropped red chochin, scattered planks.
	_place(SHRINE + "ShrineRuin/SC_Shrine_Ruin_Lantern_Toppled.gltf", Vector3(4.6, 0, 49.5), 25, 1.0, Vector3(2.9, 0.7, 1.5))
	_place(WAFU_P + "SM_Wafu_ChochinRed_01.glb", Vector3(-1.4, 0.55, 44.6), 0, 1.0, Vector3.ZERO, Vector3(78, 0, 20))
	_place(WAFU_P + "SM_Wafu_StoneLantern_01.glb", Vector3(-4.2, 0, 50), -10)
	_planks(g, Vector3(1.8, 0, 43.5), 5)
	_planks(g, Vector3(-5.5, 0, 48.5), 3)
	_place(WAFU_N + "SM_Wafu_MossRock_M_01.glb", Vector3(6.5, 0, 52), 40, 1.3)
	_place(WAFU_N + "SM_Wafu_MossRock_M_01.glb", Vector3(-8, 0, 54), 200, 1.7)
	_place(SHRINE + "ShrinePlants/SC_Shrine_Plant_Maple_M.gltf", Vector3(-9.5, 0, 50.5), 70, 0.9, Vector3.ZERO, Vector3.ZERO, 0.35)


func _stream_and_bridge() -> void:
	var zc := 38.0
	var streams := Node3D.new()
	streams.name = "Stream"
	_add(vroot, streams)
	var x := -BOUND_X - 2.0
	while x < BOUND_X + 2.0:
		var n := _place(WAFU_N + "SM_Wafu_Mod_Stream_Straight_01.glb", Vector3(x, 0, zc), 0, 1.0, Vector3.ZERO, Vector3.ZERO, 0.0, streams)
		_no_shadows(n)
		if x >= -3.0 and x <= 1.0:
			n.add_to_group(&"stream_under_bridge", true)
		x += 2.0
	# Drum bridge rotated to run north over the stream (+X -> -Z).
	_place(SHRINE + "ShrineGrounds/SC_Shrine_Gnd_Bridge_Arched_Vermilion_6m.gltf", Vector3(0, 0, zc + 3.0), 90)
	# Walkable deck: two ramps to the crown at 1.1 m, plus side rails.
	for side: float in [1.0, -1.0]:
		var ang := atan2(1.1, 3.0) * side
		var center := Vector3(0, 0.55 - 0.1, zc + 1.5 * side)
		_collider(vroot, "BridgeRamp%s" % ("S" if side > 0 else "N"), Transform3D(Basis(Vector3.RIGHT, ang), center), Vector3(1.8, 0.2, 3.25))
	for sx: float in [-1.0, 1.0]:
		_collider(vroot, "BridgeRail", Transform3D(Basis(), Vector3(sx * 1.05, 1.4, zc)), Vector3(0.12, 1.6, 6.0))


func _street() -> void:
	var g := _group("Village")
	# West: an intact-looking house that is simply empty, then a half-collapsed one.
	_minka(g, Vector3(-9.5, 0, 27), 90, 6.5, 5.0, "intact")
	_minka(g, Vector3(-9.8, 0, 14.5), 90, 6.0, 4.6, "collapsed")
	# East: burned shell.
	_minka(g, Vector3(9.6, 0, 21), -90, 7.0, 5.2, "burned")
	# Street furniture.
	_place(WAFU_P + "SM_Wafu_StoneLantern_01.glb", Vector3(-3.4, 0, 31.5), 15)
	_place(WAFU_P + "SM_Wafu_StoneLantern_01.glb", Vector3(3.6, 0, 11), -20)
	for b in [[Vector3(-6.0, 0, 21.2), 0.0], [Vector3(-6.5, 0, 20.4), 30.0], [Vector3(5.8, 0, 26.8), 0.0]]:
		_place(WAFU_P + "SM_Wafu_BarrelWood_01.glb", b[0], b[1])
	# One barrel tipped over, its contents long gone.
	_place(WAFU_P + "SM_Wafu_BarrelWood_01.glb", Vector3(6.4, 0.25, 25.6), 0, 1.0, Vector3.ZERO, Vector3(90, 40, 0))
	# Red chochin hanging askew from the eaves of the intact house.
	_place(WAFU_P + "SM_Wafu_ChochinRed_01.glb", Vector3(-6.2, 2.6, 29.4), 0, 1.0, Vector3.ZERO, Vector3(0, 0, 14))
	# Roadside hokora with forgotten offerings.
	_place(SHRINE + "ShrineHalls/SC_Shrine_Hall_Hokora_Inari_Red.gltf", Vector3(4.6, 0, 33.2), -100, 1.0, Vector3(2.0, 2.0, 1.6))
	for i in 3:
		_box(g, Transform3D(Basis(), Vector3(3.55, 0.06, 32.6 + i * 0.35)), Vector3(0.16, 0.08, 0.16), STONE_DARK.lightened(0.2))
	# Household things dropped in the street.
	_household(g, Vector3(-4.2, 0, 24.5))
	_household(g, Vector3(4.4, 0, 16.0))
	_planks(g, Vector3(6.5, 0, 18.0), 6)
	_place(SHRINE + "ShrinePlants/SC_Shrine_Plant_Maple_M.gltf", Vector3(12.8, 0, 30.5), 10, 0.85, Vector3.ZERO, Vector3.ZERO, 0.35)
	_place(WAFU_N + "SM_Wafu_MossRock_M_01.glb", Vector3(-13, 0, 20), 120, 1.4)


func _square() -> void:
	var g := _group("Village")
	# The festival stopped mid-procession: the mikoshi was set down and left.
	_place(SHRINE + "ShrineProps/SC_Shrine_Prop_Mikoshi.gltf", Vector3(-8.6, 0, -2.5), 18, 1.0, Vector3(2.1, 2.8, 3.8))
	_place(SHRINE + "ShrineProps/SC_Shrine_Prop_Saisen_Box.gltf", Vector3(7.8, 0, -9.0), -15, 1.0, Vector3(1.2, 0.7, 0.6))
	_place(SHRINE + "ShrineHalls/SC_Shrine_Hall_Temizuya_Vermilion.gltf", Vector3(9.6, 0, 1.5), -75, 1.0, Vector3(3.8, 3.8, 3.1))
	# One old cherry tree, long past flowering.
	_place(SHRINE + "ShrinePlants/SC_Shrine_Plant_Sakura_L.gltf", Vector3(-12.5, 0, -10.5), 40, 0.85, Vector3.ZERO, Vector3.ZERO, 0.45)
	_place(WAFU_P + "SM_Wafu_StoneLantern_01.glb", Vector3(-6.5, 0, 5.5), 0)
	_place(WAFU_P + "SM_Wafu_StoneLantern_01.glb", Vector3(6.5, 0, 5.5), 0)
	_place(WAFU_N + "SM_Wafu_MossRock_M_01.glb", Vector3(12.5, 0, -6), 300, 1.6)
	_household(g, Vector3(-6.0, 0, -8.5))
	_planks(g, Vector3(10.5, 0, -2.5), 4)
	# Low stone kerb on the east and west edges frames the fight space.
	for sx: float in [-1.0, 1.0]:
		for i in 7:
			var zz := 4.5 - i * 2.4
			if rng.randf() < 0.2:
				continue
			_box(g, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), Vector3(sx * 13.8, 0.2, zz)), Vector3(0.5, 0.4, 2.0), STONE_DARK.lightened(rng.randf() * 0.1))


func _shrine() -> void:
	var g := _group("Village")
	var foot := -14.0
	# Two stone flights up to the terrace (+X climb rotated to -Z).
	_place(SHRINE + "ShrineGrounds/SC_Shrine_Gnd_Stair_Stone_3m.gltf", Vector3(1.5, 0, foot), 90)
	_place(SHRINE + "ShrineGrounds/SC_Shrine_Gnd_Stair_Stone_3m.gltf", Vector3(1.5, 1.28, foot - 3.0), 90)
	var ang := atan2(TERRACE_Y, 6.0)
	_collider(vroot, "StairRamp", Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0, TERRACE_Y * 0.5 - 0.08, foot - 3.0)), Vector3(3.0, 0.2, 6.6))
	# Retaining wall and terrace.
	var depth := BOUND_NORTH - (foot - 6.0)
	var tz := (foot - 6.0 + BOUND_NORTH) * 0.5
	for side: float in [-1.0, 1.0]:
		var w := BOUND_X - 1.5
		_box(g, Transform3D(Basis(), Vector3(side * (1.5 + w * 0.5), TERRACE_Y * 0.5, foot - 6.0 - 0.0 + 0.4)), Vector3(w, TERRACE_Y, 0.8), STONE)
		_collider(vroot, "TerraceWall", Transform3D(Basis(), Vector3(side * (1.5 + w * 0.5), TERRACE_Y * 0.5, foot - 6.0 + 0.4)), Vector3(w, TERRACE_Y, 0.8))
	_box(g, Transform3D(Basis(), Vector3(0, TERRACE_Y - 0.05, tz)), Vector3(BOUND_X * 2, 0.1, absf(depth)), EARTH.darkened(0.15))
	# Front edge meets the top of the stair ramp exactly (no gap to fall into).
	_collider(vroot, "Terrace", Transform3D(Basis(), Vector3(0, TERRACE_Y * 0.5, tz)), Vector3(BOUND_X * 2, TERRACE_Y, absf(depth)))
	# Broken torii at the foot of the approach, off to the west side.
	_place(SHRINE + "ShrineRuin/SC_Shrine_Ruin_Torii_Broken_5m.gltf", Vector3(-4.6, 0, foot + 1.2), 8, 1.0, Vector3(5.0, 5.2, 3.0), Vector3.ZERO, 0.0, null, Vector3(-0.6, 0, 0))
	# Two lanterns: one toppled, one still burning. No one is here to tend it.
	_place(SHRINE + "ShrineGrounds/SC_Shrine_Gnd_Lantern_Kasuga_2m.gltf", Vector3(2.6, 0, foot + 0.6), -90, 1.0, Vector3(0.8, 2.0, 0.7))
	var light := OmniLight3D.new()
	light.name = "LanternGlow"
	light.position = Vector3(2.6, 1.45, foot + 0.6)
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 0.9
	light.omni_range = 5.0
	light.shadow_enabled = false
	_add(vroot, light)
	_place(SHRINE + "ShrineRuin/SC_Shrine_Ruin_Lantern_Toppled.gltf", Vector3(-2.2, 0, foot + 2.6), 160, 1.0, Vector3(2.9, 0.7, 1.5))
	# Memorial stones beside the stairs. Every face is blank.
	for i in 9:
		var p := Vector3(4.2 + (i % 3) * 0.9 + rng.randf_range(-0.15, 0.15), 0, foot - 0.2 - int(i / 3) * 0.9)
		var tilt := Basis()
		if i in [2, 4, 7]:
			tilt = Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(10, 25)))
		if i == 5:
			tilt = Basis(Vector3.RIGHT, deg_to_rad(86))
			p.y = -0.4
		var hgt := rng.randf_range(0.9, 1.3)
		_box(g, Transform3D(tilt.rotated(Vector3.UP, rng.randf_range(-0.15, 0.15)), p + Vector3(0, hgt * 0.5, 0)), Vector3(0.36, hgt, 0.12), STONE.lightened(rng.randf() * 0.1))
		_box(g, Transform3D(Basis(), p + Vector3(0, 0.05, 0)), Vector3(0.5, 0.1, 0.3), STONE_DARK)
	_collider(vroot, "Memorials", Transform3D(Basis(), Vector3(5.1, 0.6, foot - 1.1)), Vector3(3.0, 1.2, 2.6))
	# On the terrace: the village shrine, its ema rack, the water pavilion.
	var ty := TERRACE_Y
	_place(SHRINE + "ShrineHalls/SC_Shrine_Hall_Hokora_Inari_Red.gltf", Vector3(0, ty, -28.5), 0, 1.3, Vector3(2.1, 2.7, 2.6))
	_place(SHRINE + "ShrineHalls/SC_Shrine_Hall_Ema_Stand.gltf", Vector3(-6.0, ty, -25.5), 30, 1.0, Vector3(3.3, 2.8, 1.3))
	_place(SHRINE + "ShrineProps/SC_Shrine_Prop_Saisen_Box.gltf", Vector3(0, ty, -26.2), 0, 1.0, Vector3(1.2, 0.7, 0.6))
	# A shrine bell frame: posts, beam, and the suzu hanging from it.
	_box(g, Transform3D(Basis(), Vector3(-1.4, ty + 1.6, -25.0)), Vector3(0.18, 3.2, 0.18), WOOD_DARK)
	_box(g, Transform3D(Basis(), Vector3(1.4, ty + 1.6, -25.0)), Vector3(0.18, 3.2, 0.18), WOOD_DARK)
	_box(g, Transform3D(Basis(), Vector3(0, ty + 3.25, -25.0)), Vector3(3.4, 0.22, 0.24), WOOD_DARK)
	_place(SHRINE + "ShrineProps/SC_Shrine_Prop_Suzu_Bell_Rope.gltf", Vector3(0, ty + 3.15, -25.0), 0)
	# Sacred cedars frame the shrine and the view north to the estate.
	_place(SHRINE + "ShrinePlants/SC_Shrine_Plant_Cedar_Sacred_XL.gltf", Vector3(-11.0, ty, -27.0), 20, 0.75, Vector3.ZERO, Vector3.ZERO, 1.5)
	_place(SHRINE + "ShrinePlants/SC_Shrine_Plant_Cedar_Sacred_XL.gltf", Vector3(11.5, ty, -29.0), 200, 0.8, Vector3.ZERO, Vector3.ZERO, 1.6)


func _forest() -> void:
	# Dark low-poly conifers outside the bounds hide the horizon.
	var f := _group("Forest")
	var placed := 0
	while placed < 110:
		var x := rng.randf_range(-48, 48)
		var z := rng.randf_range(BOUND_NORTH - 30, BOUND_SOUTH + 25)
		if absf(x) < BOUND_X + 1.5 and z > BOUND_NORTH - 4 and z < BOUND_SOUTH + 3:
			continue
		# Keep the north view corridor open so the bell tower reads.
		if absf(x) < 9 and z < BOUND_NORTH - 4:
			continue
		_conifer(f, Vector3(x, 0, z), rng.randf_range(7, 14))
		placed += 1


func _distant_bell() -> void:
	# The Fallen Estate on its headland, seen through fog: cliff, wall, and
	# the bell tower with the great bell. Backdrop only, unreachable.
	var g := _group("Distant")
	var base := Vector3(4, 0, -112)
	var cliff_h := 22.0
	for i in 6:
		var off := Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-6, 6))
		var s := Vector3(rng.randf_range(10, 18), cliff_h * rng.randf_range(0.7, 1.0), rng.randf_range(10, 16))
		_box(g, Transform3D(Basis(Vector3.UP, rng.randf() * PI).rotated(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)), base + off + Vector3(0, s.y * 0.5, 0)), s, ROCK.darkened(rng.randf() * 0.2))
	var top := base + Vector3(0, cliff_h, 0)
	# Estate wall along the cliff edge.
	_box(g, Transform3D(Basis(), top + Vector3(-6, 1.2, 6)), Vector3(20, 2.4, 0.8), PLASTER.darkened(0.35))
	_box(g, Transform3D(Basis(), top + Vector3(-6, 2.55, 6)), Vector3(21, 0.3, 1.4), THATCH_DARK.darkened(0.3))
	# Bell tower (shoro): stone base, four posts, hipped roof, the bell.
	var t := top + Vector3(4, 0, 0)
	_box(g, Transform3D(Basis(), t + Vector3(0, 0.6, 0)), Vector3(6, 1.2, 6), STONE_DARK)
	for px: float in [-2.2, 2.2]:
		for pz: float in [-2.2, 2.2]:
			_box(g, Transform3D(Basis(), t + Vector3(px, 4.2, pz)), Vector3(0.45, 6.0, 0.45), WOOD_DARK)
	_prism(g, Transform3D(Basis(), t + Vector3(0, 7.2, 0)), Vector3(8.0, 3.0, 8.0), THATCH_DARK.darkened(0.2))
	_box(g, Transform3D(Basis(), t + Vector3(0, 7.1, 0)), Vector3(5.2, 0.5, 0.5), WOOD_DARK)
	_cylinder(g, Transform3D(Basis(), t + Vector3(0, 5.3, 0)), 1.3, 3.0, 12, Color(0.18, 0.16, 0.12))
	_cylinder(g, Transform3D(Basis(), t + Vector3(0, 6.95, 0)), 0.9, 0.4, 12, Color(0.18, 0.16, 0.12))


func _grass() -> void:
	var grass := MultiMeshInstance3D.new()
	grass.name = "Grass"
	grass.set_script(load("res://world/nanashi/grass_field.gd"))
	grass.set(&"area", Rect2(-BOUND_X, -13, BOUND_X * 2, BOUND_SOUTH + 13))
	grass.set(&"count", 3000)
	var paths: Array[PackedVector2Array] = [route, PackedVector2Array([Vector2(0, 6), Vector2(0, -14)])]
	grass.set(&"paths", paths)
	var clear: Array[Rect2] = [
		Rect2(-8.5, -11, 17, 15),      # the fight space stays clear
		Rect2(-13.5, 23.5, 7.2, 7.0),  # house footprints
		Rect2(-13.5, 11.5, 6.8, 6.4),
		Rect2(6.0, 17, 7.6, 8.0),
		Rect2(-BOUND_X, 34.5, BOUND_X * 2, 7.0),  # stream banks
	]
	grass.set(&"clear_rects", clear)
	_add(vroot, grass)
	var tgrass := MultiMeshInstance3D.new()
	tgrass.name = "TerraceGrass"
	tgrass.set_script(load("res://world/nanashi/grass_field.gd"))
	tgrass.set(&"area", Rect2(-BOUND_X, BOUND_NORTH, BOUND_X * 2, 13))
	tgrass.set(&"height", TERRACE_Y)
	tgrass.set(&"count", 900)
	tgrass.set(&"seed_value", 11)
	var tclear: Array[Rect2] = [Rect2(-2.5, -30.5, 5, 10)]
	tgrass.set(&"clear_rects", tclear)
	_add(vroot, tgrass)


# --- Builders for specific things -----------------------------------------------

func _minka(st: SurfaceTool, pos: Vector3, rot_deg: float, w: float, d: float, state: String) -> void:
	# Local frame: front faces +Z (the street after rotation).
	var b := Basis(Vector3.UP, deg_to_rad(rot_deg))
	var x := Transform3D(b, pos)
	var floor_y := 0.5
	var wall_h := 2.3
	_box(st, x * Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(w + 0.3, 0.4, d + 0.3), STONE_DARK)
	_box(st, x * Transform3D(Basis(), Vector3(0, floor_y, 0)), Vector3(w, 0.14, d), WOOD_DARK)
	var burned := state == "burned"
	var post_col := CHAR if burned else WOOD_DARK
	# Posts.
	var cols := int(w / 1.6) + 1
	for i in cols:
		var px := -w * 0.5 + w * i / (cols - 1)
		for pz: float in [-d * 0.5, d * 0.5]:
			var hgt := wall_h
			if burned and rng.randf() < 0.5:
				hgt = rng.randf_range(0.6, 1.8)
			_box(st, x * Transform3D(Basis(), Vector3(px, floor_y + hgt * 0.5, pz)), Vector3(0.18, hgt, 0.18), post_col)
	# Back and side walls (plaster over boards), front sliding doors.
	if not burned:
		_box(st, x * Transform3D(Basis(), Vector3(0, floor_y + wall_h * 0.5, -d * 0.5 + 0.05)), Vector3(w - 0.1, wall_h, 0.08), PLASTER.darkened(rng.randf() * 0.1))
		for sx: float in [-1.0, 1.0]:
			_box(st, x * Transform3D(Basis(), Vector3(sx * (w * 0.5 - 0.05), floor_y + wall_h * 0.5, 0)), Vector3(0.08, wall_h, d - 0.1), PLASTER.darkened(0.05 + rng.randf() * 0.1))
			_box(st, x * Transform3D(Basis(), Vector3(sx * (w * 0.5 - 0.02), floor_y + 0.45, 0)), Vector3(0.06, 0.9, d - 0.1), WOOD)
		# Dark interior so open doorways read as empty rooms.
		_box(st, x * Transform3D(Basis(), Vector3(0, floor_y + wall_h * 0.5, -0.2)), Vector3(w - 0.4, wall_h - 0.1, d - 0.8), CHAR)
		var panels := int(w / 0.9)
		for i in panels:
			var px := -w * 0.5 + 0.45 + i * (w - 0.9) / maxf(panels - 1, 1)
			var r := rng.randf()
			if r < 0.25:
				continue  # missing door: the dark room shows
			var tilt := Basis()
			var lift := 0.0
			if r > 0.85:
				tilt = Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(8, 18)))
			var c := PAPER.darkened(rng.randf() * 0.25)
			_box(st, x * Transform3D(tilt, Vector3(px, floor_y + wall_h * 0.5 + lift, d * 0.5 - 0.02)), Vector3(0.86, wall_h - 0.1, 0.04), c)
		# A door that fell out into the street.
		_box(st, x * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(88)), Vector3(rng.randf_range(-w * 0.3, w * 0.3), 0.05, d * 0.5 + 1.6)), Vector3(0.86, wall_h - 0.1, 0.04), PAPER.darkened(0.3))
	else:
		# Charred stubs of walls and a scorched floor.
		_box(st, x * Transform3D(Basis(), Vector3(0, floor_y + 0.08, 0)), Vector3(w - 0.2, 0.04, d - 0.2), CHAR)
		_box(st, x * Transform3D(Basis(), Vector3(-w * 0.2, floor_y + 0.5, -d * 0.5 + 0.05)), Vector3(w * 0.5, 1.0, 0.08), CHAR.lightened(0.05))
	# Veranda along the front, a few boards missing.
	for i in int(w / 0.5):
		if rng.randf() < 0.12:
			continue
		var px := -w * 0.5 + 0.25 + i * 0.5
		_box(st, x * Transform3D(Basis(), Vector3(px, floor_y - 0.02, d * 0.5 + 0.45)), Vector3(0.46, 0.06, 0.9), WOOD_GREY.darkened(rng.randf() * 0.2))
	# Thatched roof.
	var roof := Transform3D(Basis(), Vector3(0, floor_y + wall_h, 0))
	var rs := Vector3(w + 1.6, 2.0, d + 2.0)
	match state:
		"intact":
			_prism(st, x * roof, rs, THATCH)
			_box(st, x * roof * Transform3D(Basis(), Vector3(0, 2.0, 0)), Vector3(w + 1.7, 0.2, 0.5), THATCH_DARK)
		"collapsed":
			# One slope stands; the other has fallen in.
			_prism_half(st, x * roof, rs, THATCH, 1)
			_box(st, x * roof * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-52)), Vector3(0.6, -0.9, 0.9)), Vector3(w + 1.2, 0.25, 2.6), THATCH_DARK)
			_box(st, x * Transform3D(Basis(Vector3.FORWARD, deg_to_rad(30)), Vector3(w * 0.15, floor_y + 1.3, d * 0.1)), Vector3(4.0, 0.22, 0.22), WOOD_DARK)
		"burned":
			# Only the ridge beam and a few rafters remain.
			_box(st, x * roof * Transform3D(Basis(Vector3.FORWARD, deg_to_rad(6)), Vector3(0, 1.2, 0)), Vector3(w * 0.8, 0.22, 0.22), CHAR)
			for i in 4:
				var px := -w * 0.35 + i * w * 0.23
				_box(st, x * roof * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(38)), Vector3(px, 0.55, d * 0.22)), Vector3(0.14, 0.14, d * 0.6), CHAR)
	_collider(vroot, "House", Transform3D(b, pos + b * Vector3(0, 1.6, 0.35)), Vector3(w + 0.3, 3.2, d + 1.0))


func _household(st: SurfaceTool, p: Vector3) -> void:
	# A dropped bucket, a straw hat, a basket: left where they fell.
	_cylinder(st, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90)), p + Vector3(0, 0.18, 0)), 0.2, 0.36, 8, WOOD)
	_cylinder(st, Transform3D(Basis(), p + Vector3(0.7, 0.05, 0.4)), 0.32, 0.1, 10, THATCH.lightened(0.15), 0.05)
	_cylinder(st, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20)), p + Vector3(-0.6, 0.15, -0.3)), 0.25, 0.3, 8, THATCH.lightened(0.05))


func _planks(st: SurfaceTool, center: Vector3, n: int) -> void:
	for i in n:
		var p := center + Vector3(rng.randf_range(-1.5, 1.5), 0.04 + i * 0.03, rng.randf_range(-1.0, 1.0))
		_box(st, Transform3D(Basis(Vector3.UP, rng.randf() * PI).rotated(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)), p), Vector3(rng.randf_range(1.2, 2.4), 0.05, 0.22), WOOD_GREY.darkened(rng.randf() * 0.3))


func _fence(st: SurfaceTool, a: Vector3, b: Vector3, broken: float) -> void:
	var length := a.distance_to(b)
	var dir := (b - a).normalized()
	var yaw := atan2(dir.x, dir.z)
	var n := int(length / 1.5) + 1
	for i in n:
		var p := a + dir * (length * i / maxf(n - 1, 1))
		var tilt := Basis()
		if rng.randf() < broken:
			tilt = Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
		_box(st, Transform3D(tilt.rotated(Vector3.UP, yaw), p + Vector3(0, 0.6, 0)), Vector3(0.12, 1.2, 0.12), WOOD_DARK.lightened(rng.randf() * 0.1))
	for i in n - 1:
		if rng.randf() < broken * 0.6:
			continue
		var p := a + dir * (length * (i + 0.5) / maxf(n - 1, 1))
		for hgt in [0.45, 0.95]:
			_box(st, Transform3D(Basis(Vector3.UP, yaw).rotated(dir, rng.randf_range(-0.05, 0.05)), p + Vector3(0, hgt, 0)), Vector3(0.06, 0.08, length / maxf(n - 1, 1) + 0.1), WOOD_GREY.darkened(rng.randf() * 0.2))


func _conifer(st: SurfaceTool, p: Vector3, h: float) -> void:
	_cylinder(st, Transform3D(Basis(), p + Vector3(0, h * 0.15, 0)), h * 0.035, h * 0.3, 6, WOOD_DARK.darkened(0.3))
	for i in 3:
		var y := h * (0.25 + i * 0.22)
		var r := h * (0.28 - i * 0.07)
		_cylinder(st, Transform3D(Basis(Vector3.UP, rng.randf() * PI), p + Vector3(0, y + h * 0.17, 0)), r, h * 0.34, 7, PINE.lerp(PINE_LIGHT, rng.randf()), 0.0)


# --- Instancing and collision ---------------------------------------------------

## Instances a model. collider_size > 0 adds a box StaticBody (for models
## without their own collision); trunk_radius > 0 adds a trunk cylinder.
func _place(path: String, pos: Vector3, yaw_deg: float, scale: float = 1.0, collider_size: Vector3 = Vector3.ZERO,
		euler_deg: Vector3 = Vector3.ZERO, trunk_radius: float = 0.0, parent: Node = null, collider_offset: Vector3 = Vector3.ZERO) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	n.name = path.get_file().get_basename()
	n.position = pos
	if euler_deg != Vector3.ZERO:
		n.rotation_degrees = euler_deg
	n.rotation.y += deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * scale
	_add(parent if parent else vroot, n)
	if "Plant_Maple" in path or "Plant_Sakura" in path:
		n.add_to_group(&"foliage_dim", true)
	var b := Basis(Vector3.UP, n.rotation.y)
	if collider_size != Vector3.ZERO:
		var s := collider_size * scale
		_collider(vroot, n.name + "Col", Transform3D(b, pos + b * (collider_offset * scale) + Vector3(0, s.y * 0.5, 0)), s)
	if trunk_radius > 0.0:
		var body := StaticBody3D.new()
		body.name = n.name + "Trunk"
		body.position = pos + Vector3(0, 2.0, 0)
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = trunk_radius * scale
		cyl.height = 4.0
		shape.shape = cyl
		body.add_child(shape)
		_add(vroot, body)
	return n


func _collider(parent: Node, n: String, xform: Transform3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = n
	body.transform = xform
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_add(parent, body)


# --- Merged flat-shaded geometry --------------------------------------------------

func _group(n: String) -> SurfaceTool:
	if not geo.has(n):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		geo[n] = st
	return geo[n]


func _commit_geometry() -> void:
	for n: String in geo:
		var mesh := (geo[n] as SurfaceTool).commit()
		mesh.surface_set_material(0, vmat)
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = mesh
		if n in ["Path", "Ground", "Distant", "Forest"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(vroot, mi)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.dot(outward) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	# Godot treats clockwise as front-facing: emit a, c, b.
	for v in [a, c, b]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


func _quad(st: SurfaceTool, pts: Array, outward: Vector3, col: Color) -> void:
	_tri(st, pts[0], pts[1], pts[2], outward, col)
	_tri(st, pts[0], pts[2], pts[3], outward, col)


func _box(st: SurfaceTool, xform: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var c := xform.origin
	var corners := []
	for sx: float in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				corners.append(xform * Vector3(sx * h.x, sy * h.y, sz * h.z))
	# Index = (sx>0)*4 + (sy>0)*2 + (sz>0)
	var faces := [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]
	for f in faces:
		var pts := [corners[f[0]], corners[f[1]], corners[f[2]], corners[f[3]]]
		var centroid: Vector3 = (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
		var shade := col.darkened(0.04 * rng.randf())
		_quad(st, pts, centroid - c, shade)


## Gable roof: ridge along local Z at height size.y, eaves at y = 0.
func _prism(st: SurfaceTool, xform: Transform3D, size: Vector3, col: Color) -> void:
	var w := size.x * 0.5
	var l := size.z * 0.5
	var hgt := size.y
	var c := xform * Vector3(0, hgt * 0.35, 0)
	var a0 := xform * Vector3(-w, 0, -l)
	var b0 := xform * Vector3(w, 0, -l)
	var r0 := xform * Vector3(0, hgt, -l)
	var a1 := xform * Vector3(-w, 0, l)
	var b1 := xform * Vector3(w, 0, l)
	var r1 := xform * Vector3(0, hgt, l)
	_quad(st, [a0, r0, r1, a1], (a0 + r1) * 0.5 - c, col.darkened(0.05))
	_quad(st, [b0, r0, r1, b1], (b0 + r1) * 0.5 - c, col)
	_tri(st, a0, b0, r0, (a0 + b0 + r0) / 3.0 - c, col.darkened(0.1))
	_tri(st, a1, b1, r1, (a1 + b1 + r1) / 3.0 - c, col.darkened(0.1))
	_quad(st, [a0, b0, b1, a1], Vector3.DOWN, col.darkened(0.3))


## One slope of a gable roof (side = 1 for +X, -1 for -X).
func _prism_half(st: SurfaceTool, xform: Transform3D, size: Vector3, col: Color, side: int) -> void:
	var w := size.x * 0.5 * side
	var l := size.z * 0.5
	var hgt := size.y
	var e0 := xform * Vector3(w, 0, -l)
	var r0 := xform * Vector3(0, hgt, -l)
	var r1 := xform * Vector3(0, hgt, l)
	var e1 := xform * Vector3(w, 0, l)
	var out := xform.basis * Vector3(side, 1, 0)
	_quad(st, [e0, r0, r1, e1], out, col)
	_quad(st, [e0, r0, r1, e1], -out, col.darkened(0.35))


func _cylinder(st: SurfaceTool, xform: Transform3D, radius: float, height: float, sides: int, col: Color, top_scale: float = 1.0) -> void:
	var c := xform.origin
	var hb := -height * 0.5
	var ht := height * 0.5
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := xform * Vector3(cos(a0) * radius, hb, sin(a0) * radius)
		var p1 := xform * Vector3(cos(a1) * radius, hb, sin(a1) * radius)
		var q0 := xform * Vector3(cos(a0) * radius * top_scale, ht, sin(a0) * radius * top_scale)
		var q1 := xform * Vector3(cos(a1) * radius * top_scale, ht, sin(a1) * radius * top_scale)
		var mid: Vector3 = (p0 + p1 + q0 + q1) * 0.25
		var shade := col.darkened(0.08 * absf(sin(a0)))
		if top_scale > 0.001:
			_quad(st, [p0, p1, q1, q0], mid - c, shade)
			_tri(st, xform * Vector3(0, ht, 0), q0, q1, xform.basis * Vector3.UP, col.lightened(0.04))
		else:
			_tri(st, p0, p1, q0, mid - c, shade)
		_tri(st, xform * Vector3(0, hb, 0), p0, p1, xform.basis * Vector3.DOWN, col.darkened(0.2))


## Jagged ribbon along an XZ polyline (the muddy path).
func _ribbon(st: SurfaceTool, line: PackedVector2Array, half_width: float, jitter: float, y: float, col: Color) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	var steps := 0
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var n := int(a.distance_to(b) / 1.2) + 1
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var dir := (b - a).normalized()
			var side := Vector2(-dir.y, dir.x)
			left.append(Vector3(p.x + side.x * (half_width + rng.randf_range(-jitter, jitter)), y, p.y + side.y * (half_width + rng.randf_range(-jitter, jitter))))
			right.append(Vector3(p.x - side.x * (half_width + rng.randf_range(-jitter, jitter)), y, p.y - side.y * (half_width + rng.randf_range(-jitter, jitter))))
			steps += 1
	for i in steps - 1:
		var c := col.darkened(rng.randf() * 0.15)
		_quad(st, [left[i], left[i + 1], right[i + 1], right[i]], Vector3.UP, c)


## Irregular flat disc.
func _blob(st: SurfaceTool, center: Vector3, radius: float, jitter: float, col: Color) -> void:
	var n := 18
	var pts: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var r := radius + rng.randf_range(-jitter, jitter)
		pts.append(center + Vector3(cos(a) * r, 0, sin(a) * r * 0.95))
	for i in n:
		_tri(st, center, pts[i], pts[(i + 1) % n], Vector3.UP, col.darkened(rng.randf() * 0.1))


func _no_shadows(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Instanced children aren't saved; set it on the instance root via a group
	# the village script applies at runtime.
	n.add_to_group(&"no_shadow", true)


# --- Scene ownership ------------------------------------------------------------

func _add(parent: Node, n: Node) -> void:
	parent.add_child(n)


## Sets owners for packing: our nodes get the vroot; instanced scenes keep
## their own children (only the instance vroot is owned).
func _own(n: Node) -> void:
	for child in n.get_children():
		child.owner = vroot
		if child.scene_file_path.is_empty():
			_own(child)
