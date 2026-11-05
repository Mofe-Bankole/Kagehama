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
	CombatFx.play(player, &"swing", -8.0)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_time += delta
	if _time >= player.dodge_iframes:
		player.guard.invulnerable = false
	var speed := player.dodge_speed * (1.0 - _time / player.dodge_duration)
	player.velocity.x = _direction.x * speed
	player.velocity.z = _direction.z * speed
	if _time >= player.dodge_duration:
		finished.emit(&"Idle")


func exit() -> void:
	(actor as Player).guard.invulnerable = false
