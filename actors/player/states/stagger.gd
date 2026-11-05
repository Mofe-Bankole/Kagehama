extends State
## Hit reaction or recoil from being deflected. No input until it ends.


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.move(Vector3.ZERO, 0.0, delta)
	player.stagger_remaining -= delta
	if player.stagger_remaining <= 0.0:
		finished.emit(&"Idle")


func exit() -> void:
	(actor as Player).stagger_remaining = 0.0
