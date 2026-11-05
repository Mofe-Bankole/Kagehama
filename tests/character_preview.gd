extends Node3D
## Character preview: loads a model scene next to a 1.8 m reference capsule
## (the current player), prints an evaluation report, fits a placeholder
## katana to the right-hand bone, and spins on a turntable.
## Run: godot --path . res://tests/character_preview.tscn
## Headless report: godot --headless --path . res://tests/character_preview.tscn --quit-after 5

@export_file("*.fbx", "*.glb", "*.gltf", "*.tscn") var model_path: String = ""
@export var turntable_speed: float = 0.4
## Godot units are metres; the player capsule is 1.8 m tall.
@export var reference_height: float = 1.8

@onready var _turntable: Node3D = $Turntable


func _ready() -> void:
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		print("[preview] No model at '%s'. Set model_path on the root node." % model_path)
		return
	var model := (load(model_path) as PackedScene).instantiate() as Node3D
	_turntable.add_child(model)
	print(_report(model))
	_attach_katana(model)


func _process(delta: float) -> void:
	_turntable.rotate_y(turntable_speed * delta)


func _report(model: Node3D) -> String:
	var lines: PackedStringArray = ["[preview] %s" % model_path]
	var tris := 0
	var surfaces := 0
	var aabb := AABB()
	var first := true
	var textures: Dictionary = {}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			surfaces += 1
			var arrays := mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture:
				var tex := (mat as BaseMaterial3D).albedo_texture
				textures[tex.resource_path if tex.resource_path else str(tex)] = "%dx%d" % [tex.get_width(), tex.get_height()]
		var box := mi.global_transform * mi.get_aabb()
		aabb = box if first else aabb.merge(box)
		first = false
	lines.append("  meshes: %d surfaces, %d triangles" % [surfaces, tris])
	lines.append("  bounds: %.2f m tall, %.2f m wide (reference %.1f m) -> scale x%.2f to match" % [
			aabb.size.y, maxf(aabb.size.x, aabb.size.z), reference_height, reference_height / maxf(aabb.size.y, 0.001)])
	lines.append("  albedo textures: %s" % (str(textures) if not textures.is_empty() else "none (vertex/flat colours?)"))
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	for sk: Skeleton3D in skeletons:
		var names: PackedStringArray = []
		for b in sk.get_bone_count():
			names.append(sk.get_bone_name(b))
		lines.append("  skeleton '%s': %d bones: %s" % [sk.name, sk.get_bone_count(), ", ".join(names)])
	if skeletons.is_empty():
		lines.append("  skeleton: NONE (unrigged)")
	var players := model.find_children("*", "AnimationPlayer", true, false)
	for ap: AnimationPlayer in players:
		lines.append("  animations: %s" % ", ".join(ap.get_animation_list()))
	return "\n".join(lines)


## Fits a 1 m box blade to the first bone that looks like a right hand.
func _attach_katana(model: Node3D) -> void:
	for sk: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		for b in sk.get_bone_count():
			var n := sk.get_bone_name(b).to_lower()
			if "hand" in n and ("right" in n or n.ends_with("_r") or n.ends_with(".r") or "hand_r" in n or "righthand" in n):
				var attach := BoneAttachment3D.new()
				attach.bone_name = sk.get_bone_name(b)
				sk.add_child(attach)
				var blade := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.03, 0.03, 1.0)
				blade.mesh = box
				blade.position = Vector3(0, 0, -0.5)
				attach.add_child(blade)
				print("  katana placeholder attached to bone '%s'" % attach.bone_name)
				return
	print("  no right-hand bone found for katana")
