extends Node
## Night over the estate courtyard: reuses the greybox courtyard but replaces
## its test lighting with the encounter's mood. Two lanterns by the bell are
## the only warm light (canon).

@export var courtyard: Node3D


func _ready() -> void:
	var we := courtyard.get_node(^"WorldEnvironment") as WorldEnvironment
	var env := we.environment.duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.33, 0.42)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.1, 0.13)
	env.fog_density = 0.045
	env.fog_height = -1.0
	env.fog_height_density = 0.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.1
	we.environment = env
	var sun := courtyard.get_node(^"Sun") as DirectionalLight3D
	sun.light_color = Color(0.7, 0.78, 1.0)
	sun.light_energy = 0.45
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	for mi: MeshInstance3D in courtyard.find_children("Mesh", "MeshInstance3D", true, false):
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if mat:
			var dark := mat.duplicate() as StandardMaterial3D
			dark.albedo_color = mat.albedo_color * Color(0.45, 0.45, 0.48)
			mi.material_override = dark
