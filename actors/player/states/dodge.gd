extends State
## Quick step with invulnerability at the start. The only answer to grabs.

var _time: float = 0.0
var _direction: Vector3


func enter() -> void:
	var player := actor as Player
	_time = 0.0
	_direction = player.get_move_direction().normalized()
	if _direction == Vector3.ZERO:
		_direction = -player.forward()
	player.guard.invulnerable = true
	# Dodging toward an enemy is a Step-In: thrusts become counters.
	var target := player.find_target()
	if target and player.global_position.distance_to(target.global_position) <= Player.STEP_IN_RANGE:
		var to_target := target.global_position - player.global_position
		to_target.y = 0.0
		player.guard.step_in = _direction.dot(to_target.normalized()) >= Player.STEP_IN_DOT
	CombatFx.play(player, &"swing", -8.0)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_time += delta
	if _time >= player.dodge_iframes:
		player.guard.invulnerable = false
		player.guard.step_in = false
	# Attack out of the dodge: Shadow Step.
	if _time >= 0.1 and player.consume(&"attack"):
		player.pending_attack = player.shadow_step
		finished.emit(&"Attack")
		return
	var speed := player.dodge_speed * (1.0 - _time / player.dodge_duration)
	player.velocity.x = _direction.x * speed
	player.velocity.z = _direction.z * speed
	if _time >= player.dodge_duration:
		finished.emit(&"Idle")


func exit() -> void:
	var player := actor as Player
	player.guard.invulnerable = false
	player.guard.step_in = false
	player.last_dodge_end = player.clock
