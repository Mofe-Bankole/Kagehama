class_name CameraRig
extends Node3D
## Third-person camera: yaw node -> pitch node -> SpringArm3D -> Camera3D.
## top_level, so the player's rotation never drags it; follows the player smoothly.

@export var mouse_sensitivity: float = 0.0025
## Radians per second at full stick deflection.
@export var stick_speed: float = 3.0
@export var min_pitch_deg: float = -65.0
@export var max_pitch_deg: float = 35.0
## Height of the pivot above the player's origin.
@export var pivot_height: float = 1.5
## Exponential follow rate; higher hugs the player tighter.
@export var follow_speed: float = 18.0
## How fast the camera turns to frame a locked target.
@export var lock_turn_speed: float = 10.0
## Extra downward tilt while locked, so the player stays in frame.
@export var lock_pitch_offset_deg: float = -12.0

## Set by LockOn. While set, the camera frames this target and ignores look input.
var lock_target: Node3D

@onready var _yaw: Node3D = $Yaw
@onready var _pitch: Node3D = $Yaw/Pitch
@onready var _camera: Camera3D = $Yaw/Pitch/SpringArm3D/Camera3D

var _target: Node3D
var _shake: float = 0.0
var _recenter_yaw: float = NAN


func _ready() -> void:
	_target = get_parent() as Node3D
	top_level = true
	global_position = _target.global_position + Vector3.UP * pivot_height
	_pitch.rotation.x = deg_to_rad(-15.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# Temporary mouse release until the pause menu exists (M7).
	if event.is_action_pressed(&"pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and lock_target == null:
		var motion := event as InputEventMouseMotion
		_rotate(-motion.relative.x * mouse_sensitivity, -motion.relative.y * mouse_sensitivity)


func _physics_process(delta: float) -> void:
	if lock_target and is_instance_valid(lock_target):
		_track(lock_target, delta)
	else:
		var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if stick != Vector2.ZERO:
			_recenter_yaw = NAN
			_rotate(-stick.x * stick_speed * delta, -stick.y * stick_speed * delta)
		elif not is_nan(_recenter_yaw):
			_yaw.rotation.y = lerp_angle(_yaw.rotation.y, _recenter_yaw, 1.0 - exp(-lock_turn_speed * delta))
			if absf(angle_difference(_yaw.rotation.y, _recenter_yaw)) < 0.01:
				_recenter_yaw = NAN
	var goal := _target.global_position + Vector3.UP * pivot_height
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))


func _process(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(_shake - delta * 0.8, 0.0)
	_camera.h_offset = randf_range(-_shake, _shake)
	_camera.v_offset = randf_range(-_shake, _shake)


## Small camera shake for combat feedback (metres of offset).
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _rotate(yaw_delta: float, pitch_delta: float) -> void:
	_yaw.rotation.y = wrapf(_yaw.rotation.y + yaw_delta, -PI, PI)
	_pitch.rotation.x = clampf(_pitch.rotation.x + pitch_delta,
			deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


## Turns yaw and pitch to look from the pivot at the target, slightly downward.
func _track(target: Node3D, delta: float) -> void:
	var dir := LockOn.aim_point(target) - global_position
	var flat := Vector2(dir.x, dir.z).length()
	if flat < 0.3:
		return
	var t := 1.0 - exp(-lock_turn_speed * delta)
	_yaw.rotation.y = lerp_angle(_yaw.rotation.y, atan2(-dir.x, -dir.z), t)
	var pitch := clampf(atan2(dir.y, flat) + deg_to_rad(lock_pitch_offset_deg),
			deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_pitch.rotation.x = lerpf(_pitch.rotation.x, pitch, t)


## Swings the camera behind the given yaw (lock-on pressed with no target).
func recenter(yaw: float) -> void:
	_recenter_yaw = yaw


func get_camera() -> Camera3D:
	return _camera


## Horizontal camera basis, used for camera-relative movement.
func get_yaw_basis() -> Basis:
	return _yaw.global_basis
