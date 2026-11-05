extends State
## Posture broken: helpless until Posture recovers.


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.move(Vector3.ZERO, 0.0, delta)
	if not player.posture.is_broken:
		finished.emit(&"Idle")
