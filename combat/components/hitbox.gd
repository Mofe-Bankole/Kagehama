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


func begin_swing(attack: AttackData) -> void:
	_attack = attack
	_struck.clear()
	active = false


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
