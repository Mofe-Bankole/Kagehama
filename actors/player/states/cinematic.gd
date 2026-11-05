extends State
## Scripted sequence: no input, no damage, the body comes to rest.


func enter() -> void:
	var player := actor as Player
	player.guard.invulnerable = true
	player.guard.stop_guarding()
	player.runner.cancel()
	player.lock_on.release()


func physics_update(delta: float) -> void:
	(actor as Player).move(Vector3.ZERO, 0.0, delta)


func exit() -> void:
	(actor as Player).guard.invulnerable = false
