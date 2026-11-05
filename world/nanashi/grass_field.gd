extends MultiMeshInstance3D
## Scatters grass tufts over a rectangle at runtime, kept off paths and
## clear zones, clumped by noise. One draw call for the whole field.

@export var area: Rect2 = Rect2(-16, -10, 32, 20)
@export var height: float = 0.0
@export var count: int = 3000
@export var seed_value: int = 7
## Path centre-lines as XZ points; tufts stay off them.
@export var paths: Array[PackedVector2Array] = []
@export var path_half_width: float = 2.2
## Rectangles (XZ) kept clear: building footprints, the fight space.
@export var clear_rects: Array[Rect2] = []
@export var base_color: Color = Color(0.16, 0.19, 0.12)
@export var tip_color: Color = Color(0.46, 0.44, 0.3)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.08
	var xforms: Array[Transform3D] = []
	var tints: Array[Color] = []
	var tries := 0
	while xforms.size() < count and tries < count * 8:
		tries += 1
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if noise.get_noise_2d(p.x, p.y) < -0.15 and rng.randf() < 0.85:
			continue
		if _blocked(p):
			continue
		var s := rng.randf_range(0.45, 1.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.3), s))
		xforms.append(Transform3D(basis, Vector3(p.x, height, p.y)))
		var v := rng.randf_range(0.75, 1.15)
		tints.append(Color(v, v * rng.randf_range(0.92, 1.05), v * rng.randf_range(0.85, 1.0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _blocked(p: Vector2) -> bool:
	for r in clear_rects:
		if r.has_point(p):
			return true
	for line in paths:
		for i in line.size() - 1:
			if _seg_dist(p, line[i], line[i + 1]) < path_half_width:
				return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Five tapered blades in a loose tuft.
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 5:
		var ang := TAU * i / 5.0 + rng.randf() * 0.5
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := dir.cross(Vector3.UP) * 0.035
		var root := dir * rng.randf_range(0.0, 0.08)
		var h := rng.randf_range(0.35, 0.7)
		var tip := root + dir * rng.randf_range(0.08, 0.2) + Vector3.UP * h
		for v in [[root - side, base_color], [root + side, base_color], [tip, tip_color]]:
			st.set_color(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://world/nanashi/grass.gdshader")
	mesh.surface_set_material(0, mat)
	return mesh
