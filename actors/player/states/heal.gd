extends State
## Drinking from the omiki gourd. Reach to the hip, raise it, drink: the
## health returns at the drink (gourd_drink_at). A clean hit before that
## interrupts it and the charge is kept; after it, the charge is spent.
## Movement slows to a careful step.

const HEAL_MOVE_SPEED := 0.8

var _time: float = 0.0
var _drunk: bool = false


func enter() -> void:
	var player := actor as Player
	_time = 0.0
	_drunk = false
	player.set_meta(&"heal_progress", 0.0)


func physics_update(delta: float) -> void:
	var player := actor as Player
	_time += delta
	player.set_meta(&"heal_progress", _time / player.gourd_duration)
	var dir := player.get_move_direction()
	player.move(dir.normalized() if dir != Vector3.ZERO else Vector3.ZERO, HEAL_MOVE_SPEED, delta)
	if not _drunk and _time >= player.gourd_drink_at:
		_drunk = true
		player.gourd_charges -= 1
		player.health.heal(player.gourd_heal)
		CombatFx.play(player, &"heal", -2.0)
		CombatFx.motes(player.get_tree().current_scene, player.global_position)
		get_node(^"/root/Events").player_healed.emit()
	if _time >= player.gourd_duration:
		finished.emit(&"Idle")


func exit() -> void:
	(actor as Player).set_meta(&"heal_progress", 0.0)
