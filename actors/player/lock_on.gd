class_name LockOn
extends Node
## Target lock-on: acquire, switch, release. The CameraRig frames the
## target and the player strafes around it. Targets are nodes in the
## "enemy" group with is_targetable().

signal target_changed(target: Node3D)

const ACQUIRE_RANGE := 15.0
const RELEASE_RANGE := 20.0
## Targets inside this cone around the camera's view are preferred; anything
## else on screen is the fallback.
const ACQUIRE_CONE_DEG := 30.0
## Seconds without line of sight before the lock drops.
const LOS_GRACE := 1.0
const AIM_HEIGHT := 1.2
const STICK_FLICK := 0.7
const STICK_RESET := 0.3
const MOUSE_FLICK_PX := 150.0
const SWITCH_COOLDOWN := 0.25

@export var player: Player
@export var camera_rig: CameraRig
@export var marker: Node3D

var target: Node3D

var _los_lost: float = 0.0
var _stick_armed: bool = true
var _mouse_accum: float = 0.0
var _switch_cooldown: float = 0.0


static func aim_point(node: Node3D) -> Vector3:
	return node.global_position + Vector3.UP * AIM_HEIGHT


func _ready() -> void:
	marker.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"lock_on"):
		toggle()
	elif target == null:
		return
	elif event.is_action_pressed(&"target_next"):
		switch_target(1)
	elif event.is_action_pressed(&"target_prev"):
		switch_target(-1)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_accum += (event as InputEventMouseMotion).relative.x
		if absf(_mouse_accum) >= MOUSE_FLICK_PX:
			switch_target(int(signf(_mouse_accum)))
			_mouse_accum = 0.0


func _physics_process(delta: float) -> void:
	_switch_cooldown -= delta
	_mouse_accum = move_toward(_mouse_accum, 0.0, 600.0 * delta)
	if target == null:
		return
	if not _is_valid(target):
		_retarget()
		return
	if player.global_position.distance_to(target.global_position) > RELEASE_RANGE:
		release()
		return
	_los_lost = 0.0 if _has_line_of_sight(target) else _los_lost + delta
	if _los_lost >= LOS_GRACE:
		release()
		return
	var stick := Input.get_axis(&"look_left", &"look_right")
	if _stick_armed and absf(stick) >= STICK_FLICK:
		_stick_armed = false
		switch_target(int(signf(stick)))
	elif absf(stick) <= STICK_RESET:
		_stick_armed = true
	marker.global_position = aim_point(target)


func toggle() -> void:
	if target:
		release()
		return
	var best := _best_in_view()
	if best:
		_set_target(best)
	else:
		camera_rig.recenter(player.rotation.y)


func release() -> void:
	_set_target(null)


## dir: 1 = next target to the right on screen, -1 = to the left.
func switch_target(dir: int) -> void:
	if target == null or dir == 0 or _switch_cooldown > 0.0:
		return
	var camera := camera_rig.get_camera()
	var current_x := camera.unproject_position(aim_point(target)).x
	var best: Node3D = null
	var best_dx := INF
	for candidate in _candidates():
		if candidate == target or camera.is_position_behind(aim_point(candidate)):
			continue
		var dx := (camera.unproject_position(aim_point(candidate)).x - current_x) * dir
		if dx > 1.0 and dx < best_dx:
			best = candidate
			best_dx = dx
	if best:
		_set_target(best)
		_switch_cooldown = SWITCH_COOLDOWN


func _set_target(new_target: Node3D) -> void:
	if new_target == target:
		return
	target = new_target
	_los_lost = 0.0
	marker.visible = target != null
	camera_rig.lock_target = target
	target_changed.emit(target)


## Current target died or became invalid: hop to the nearest other one.
func _retarget() -> void:
	var nearest: Node3D = null
	var nearest_dist := ACQUIRE_RANGE
	for candidate in _candidates():
		if candidate == target:
			continue
		var dist := player.global_position.distance_to(candidate.global_position)
		if dist < nearest_dist:
			nearest = candidate
			nearest_dist = dist
	if nearest:
		_set_target(nearest)
	else:
		release()


func _best_in_view() -> Node3D:
	var camera := camera_rig.get_camera()
	var forward := -camera.global_basis.z
	var best: Node3D = null
	var best_score := INF
	for candidate in _candidates():
		var point := aim_point(candidate)
		var angle := rad_to_deg(forward.angle_to((point - camera.global_position).normalized()))
		if angle > ACQUIRE_CONE_DEG and not camera.is_position_in_frustum(point):
			continue
		# Inside the cone: closest to screen centre wins. Outside: penalised.
		var score := angle + (0.0 if angle <= ACQUIRE_CONE_DEG else 90.0)
		if score < best_score:
			best = candidate
			best_score = score
	return best


func _candidates() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy and _is_valid(enemy) \
				and player.global_position.distance_to(enemy.global_position) <= ACQUIRE_RANGE:
			result.append(enemy)
	return result


func _is_valid(node: Node3D) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.call(&"is_targetable")


func _has_line_of_sight(node: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			player.global_position + Vector3.UP * 1.5, aim_point(node), 1)
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
