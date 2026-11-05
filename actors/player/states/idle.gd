extends State
## Standing still. Brakes to zero; moves on any stick/key input.


func physics_update(delta: float) -> void:
	var player := actor as Player
	player.sprint_latched = false
	var next := player.pick_action_state()
	if next != &"":
		finished.emit(next)
		return
	player.move(Vector3.ZERO, 0.0, delta)
	if player.get_move_direction() != Vector3.ZERO:
		finished.emit(&"Move")
