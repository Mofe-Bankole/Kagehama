@tool
extends Node3D
## Applies a palette texture (and optional tint) to every mesh in the model.
## The LOWPO FBX references its texture by a path that doesn't survive
## import, and enemy variants swap the palette. Visual only.

@export var model: Node3D
@export var palette: Texture2D
@export var tint: Color = Color.WHITE


func _ready() -> void:
	if model == null or palette == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = palette
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.85
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
