@tool
extends EditorScenePostImport
## Post-import for third-party environment models: swaps each material's
## albedo palette for the Kagehama-graded copy (muted, cool, consistent
## across packs) and turns off back-face culling only where the source did.
## Assigned per file in its .import (import_script/path).

const GRADED := {
	"japanese_shrine_palette": "res://assets/kagehama_grade/shrine_palette_kagehama.png",
	"japanese_shrine_atlas": "res://assets/kagehama_grade/shrine_atlas_kagehama.png",
	"sceneforge_props": "res://assets/kagehama_grade/wafu_props_palette_kagehama.png",
	"sceneforge_nature": "res://assets/kagehama_grade/wafu_nature_palette_kagehama.png",
}


func _post_import(scene: Node) -> Object:
	var path := get_source_file()
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			var key := _key_for(path, mat)
			if key != "":
				mat.albedo_texture = load(GRADED[key])
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return scene


func _key_for(path: String, mat: BaseMaterial3D) -> String:
	if "japanese_shrine" in path:
		var tex := mat.albedo_texture
		if tex and "atlas" in tex.resource_path:
			return "japanese_shrine_atlas"
		if tex and tex.get_width() >= 1024:
			return "japanese_shrine_atlas"
		return "japanese_shrine_palette"
	if "sceneforge_props" in path:
		return "sceneforge_props"
	if "sceneforge_nature" in path:
		return "sceneforge_nature"
	return ""
