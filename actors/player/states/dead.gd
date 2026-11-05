extends State
## Placeholder death: wait, then respawn in place of the M3 checkpoint loop.

const RESPAWN_DELAY := 2.0

var _time: float = 0.0


func enter() -> void:
	_time = 0.0


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.move(Vector3.ZERO, 0.0, delta)
	_time += delta
	if _time >= RESPAWN_DELAY:
		player.respawn()
		finished.emit(&"Idle")
