class_name Player
extends CharacterBody3D
## The player fighter. States decide intent; this script owns movement.
## (Movement moves into a shared Motor component when enemies arrive in M3.)

@export var walk_speed: float = 4.5
@export var sprint_speed: float = 7.5
## m/s^2. High values make starts and stops crisp (7.5 m/s stops in 0.09 s).
@export var acceleration: float = 60.0
@export var deceleration: float = 80.0
## Exponential turn rate; higher is snappier.
@export var turn_speed: float = 14.0

## Set by the gamepad sprint toggle (L3); cleared when the player stops.
var sprint_latched: bool = false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var state_machine: StateMachine = $StateMachine
@onready var camera_rig: CameraRig = $CameraRig


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	state_machine.physics_update(delta)
	move_and_slide()


## Camera-relative movement direction from the Input Map, length 0..1.
func get_move_direction() -> Vector3:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input == Vector2.ZERO:
		return Vector3.ZERO
	return camera_rig.get_yaw_basis() * Vector3(input.x, 0.0, input.y)


func move(direction: Vector3, speed: float, delta: float) -> void:
	var target := direction * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if target.length() >= horizontal.length() else deceleration
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func face(direction: Vector3, delta: float) -> void:
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func get_state_name() -> StringName:
	return state_machine.current.name if state_machine.current else &""
