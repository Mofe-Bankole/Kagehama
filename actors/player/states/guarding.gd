extends State
## Holding guard. A fresh press opens the deflect window (see Guard).


func enter() -> void:
	var player := actor as Player
	player.guard.start_guarding(player.take_guard_press_age())


func physics_update(delta: float) -> void:
	var player := actor as Player
	if not Input.is_action_pressed(&"guard"):
		finished.emit(&"Idle")
		return
	if player.consume(&"dodge"):
		finished.emit(&"Dodge")
		return
	if player.consume(&"heal") and player.can_heal(true):
		finished.emit(&"Heal")
		return
	if player.consume(&"attack"):
		finished.emit(&"Attack")
		return
	if player.queue_heavy():
		finished.emit(&"Attack")
		return
	var direction := player.get_move_direction()
	player.move(direction, player.guard_walk_speed, delta)
	var target := player.find_target()
	if target:
		player.face_toward(target.global_position, delta)
	elif direction != Vector3.ZERO:
		player.face(direction, delta)


func exit() -> void:
	(actor as Player).guard.stop_guarding()
