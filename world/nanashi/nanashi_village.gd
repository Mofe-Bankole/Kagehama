extends Node3D
## Nanashi Village runtime setup. Stream modules under the bridge keep their
## look but drop their bank collision, so the bridge ramps carry the player.
## Foliage whose graded palette cells read as snow is darkened to dead leaves.

const FOLIAGE_TINT := Color(0.5, 0.46, 0.4)


func _ready() -> void:
	for node in get_tree().get_nodes_in_group(&"stream_under_bridge"):
		for shape: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
			shape.disabled = true
	for node in get_tree().get_nodes_in_group(&"foliage_dim"):
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s) as BaseMaterial3D
				if mat:
					var dim := mat.duplicate() as BaseMaterial3D
					dim.albedo_color = mat.albedo_color * FOLIAGE_TINT
					mi.set_surface_override_material(s, dim)
	for node in get_tree().get_nodes_in_group(&"no_shadow"):
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
