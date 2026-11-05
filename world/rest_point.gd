extends Area3D
## A shrine where the omiki gourd is refilled (checkpoint for healing).

func _ready() -> void:
	body_entered.connect(func(body: Node3D) -> void:
		var player := body as Player
		if player and player.refill_gourd():
			CombatFx.play(player, &"refill", -4.0)
			get_node(^"/root/Events").gourd_refilled.emit())
