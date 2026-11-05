class_name Projectile
extends Area3D
## A travelling attack (arrow, toll wave). Hits hurtboxes through the same
## Guard.resolve() as any swing; stops on walls (unless pass_through_world).

@export var speed: float = 24.0
@export var lifetime: float = 2.5
@export var pass_through_world: bool = false
## Grows the collision and visual while flying (toll wave).
@export var grow_per_second: float = 0.0

var attack: AttackData
var attacker: Node3D
var source_guard: Guard

var _age: float = 0.0
var _done: bool = false


func launch(p_attack: AttackData, p_attacker: Node3D, p_guard: Guard, from: Vector3, toward: Vector3) -> void:
	attack = p_attack
	attacker = p_attacker
	source_guard = p_guard
	speed = p_attack.projectile_speed
	global_position = from
	look_at(toward, Vector3.UP)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	global_position += -global_basis.z * speed * delta
	if grow_per_second > 0.0:
		scale += Vector3.ONE * grow_per_second * delta
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.fighter == attacker:
			continue
		var outcome := hurtbox.guard.resolve(Hit.new(attacker, source_guard, attack))
		_finish(outcome == Guard.Outcome.DEFLECT)
		return
	if not pass_through_world and not get_overlapping_bodies().is_empty():
		_finish(false)


func _finish(deflected: bool) -> void:
	_done = true
	if deflected:
		CombatFx.spark(get_tree().current_scene, global_position, Color(1.0, 0.95, 0.75), 1.6)
	queue_free()
