class_name Hitbox
extends Area3D
## Fixed strike volume in front of the fighter. Live only during an attack's
## active time. Each hurtbox is hit at most once per swing.

## Toggled by the F3 overlay: show hitboxes while they are live.
static var debug_draw: bool = false

@export var fighter: Node3D
@export var guard: Guard
@export var debug_mesh: MeshInstance3D

var active: bool = false

var _attack: AttackData
var _struck: Array[Area3D] = []
var _box: BoxShape3D
var _base_size: Vector3
var _base_pos: Vector3


func _ready() -> void:
	var shape := get_child(0) as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		_box = shape.shape.duplicate() as BoxShape3D
		shape.shape = _box
		_base_size = _box.size
	_base_pos = position


func begin_swing(attack: AttackData) -> void:
	_attack = attack
	_struck.clear()
	active = false
	if _box:
		_box.size = Vector3(_base_size.x, _base_size.y, _base_size.z * attack.reach)
		position = _base_pos * Vector3(1, 1, attack.reach)


func struck_count() -> int:
	return _struck.size()


func end_swing() -> void:
	active = false
	_attack = null


func _physics_process(_delta: float) -> void:
	if debug_mesh:
		debug_mesh.visible = active and debug_draw
	if not active or _attack == null:
		return
	for area in get_overlapping_areas():
		if _attack == null:
			break  # A resolve (e.g. being deflected) cancelled this swing.
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.fighter == fighter or _struck.has(hurtbox):
			continue
		_struck.append(hurtbox)
		hurtbox.guard.resolve(Hit.new(fighter, guard, _attack))
