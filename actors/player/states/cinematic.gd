extends State
## Scripted sequence: no input, no damage, the body comes to rest.


func enter() -> void:
	var player := actor as Player
	player.guard.invulnerable = true
	player.guard.stop_guarding()
	player.runner.cancel()
	player.lock_on.release()


func physics_update(delta: float) -> void:
	var player := actor as Player
	if player.cinematic_target is Vector3:
		var to: Vector3 = player.cinematic_target - player.global_position
		to.y = 0.0
		if to.length() > 0.15:
			player.move(to.normalized(), player.slow_walk_speed, delta)
			player.face(to.normalized(), delta)
			return
		player.cinematic_target = null
	player.move(Vector3.ZERO, 0.0, delta)


func exit() -> void:
	var player := actor as Player
	player.guard.invulnerable = false
	player.cinematic_target = null
