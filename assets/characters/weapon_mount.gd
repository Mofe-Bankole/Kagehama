@tool
extends Node3D
## Places its children (a weapon) relative to a bone, specified in character
## space at the bone's rest pose: forward is +Z, up +Y, the character's left
## +X. Lives under a BoneAttachment3D, so it follows the bone as it animates.
## Rig-independent: bone axes differ between skeletons; character space doesn't.

## Offset from the bone's rest position, in character space (metres).
@export var offset: Vector3 = Vector3.ZERO
## Where the weapon's local +Y (blade/stave direction) should point.
@export var y_axis: Vector3 = Vector3.UP
## Where the weapon's local +Z (cutting edge / bow belly) should point.
@export var z_axis: Vector3 = Vector3.BACK


func _ready() -> void:
	var attach := get_parent() as BoneAttachment3D
	if attach == null:
		return
	var sk: Skeleton3D = attach.get_node_or_null(attach.external_skeleton) if attach.use_external_skeleton else attach.get_parent() as Skeleton3D
	if sk == null:
		return
	var bone := sk.find_bone(attach.bone_name)
	if bone < 0:
		return
	var rest := sk.get_bone_global_rest(bone)
	var y := y_axis.normalized()
	var z := (z_axis - y * z_axis.dot(y)).normalized()
	var x := y.cross(z)
	var desired := Transform3D(Basis(x, y, z), rest.origin + offset)
	transform = rest.affine_inverse() * desired
	# Weapons keep their real-world size under a scaled character.
	var s := sk.global_basis.get_scale().x
	if s > 0.001:
		transform.basis = transform.basis * Basis.from_scale(Vector3.ONE / s)
