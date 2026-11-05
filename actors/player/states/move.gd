extends State
## Walking and sprinting relative to the camera.


func physics_update(delta: float) -> void:
	var player := actor as Player
	var next := player.pick_action_state()
	if next != &"":
		finished.emit(next)
		return
	var direction := player.get_move_direction()
	if direction == Vector3.ZERO:
		finished.emit(&"Idle")
		return
	if Input.is_action_just_pressed(&"sprint_toggle"):
		player.sprint_latched = true
	var sprinting := player.sprint_latched or Input.is_action_pressed(&"sprint")
	var speed := player.sprint_speed if sprinting else player.walk_speed
	player.move(direction, speed, delta)
	if player.is_strafing():
		player.face_toward(player.lock_on.target.global_position, delta)
	else:
		player.face(direction, delta)
