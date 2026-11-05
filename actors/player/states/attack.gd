extends State
## Light attack chain (3 hits) and the finisher on a posture-broken enemy.
## Timing comes from AttackData through the AttackRunner.


func enter() -> void:
	var player := actor as Player
	if player.pending_attack:
		_start_special(player)
		return
	var index := 0
	if player.chain_index >= 0 and player.chain_index < player.light_chain.size() - 1 \
			and player.clock - player.last_attack_end <= Player.CHAIN_GRACE:
		index = player.chain_index + 1
	_start(player, index)


func physics_update(delta: float) -> void:
	var player := actor as Player
	var runner := player.runner
	runner.update(delta)
	var lunge := player.forward() * runner.lunge_speed()
	player.velocity.x = lunge.x
	player.velocity.z = lunge.z
	if not runner.is_running():
		finished.emit(&"Idle")
		return
	var can_continue := player.chain_index >= 0 \
			and player.chain_index < player.light_chain.size() - 1
	if can_continue and runner.can_chain() and player.consume(&"attack"):
		_start(player, player.chain_index + 1)
		return
	# Any light hit can be finished into a heavy technique.
	if player.chain_index >= 0 and runner.can_chain() and player.queue_heavy():
		_start_special(player)
		return
	if runner.can_cancel():
		if player.consume(&"dodge"):
			finished.emit(&"Dodge")
		elif player.has_buffered(&"guard"):
			finished.emit(&"Guarding")


func exit() -> void:
	var player := actor as Player
	player.runner.cancel()
	player.last_attack_end = player.clock


func _start_special(player: Player) -> void:
	var attack := player.pending_attack
	player.pending_attack = null
	var target := player.find_target()
	if target:
		player.face_point(target.global_position)
	player.chain_index = -1
	player.runner.start(attack)
	CombatFx.play(player, &"swing", 0.0)


func _start(player: Player, index: int) -> void:
	var target := player.find_target()
	if target:
		player.face_point(target.global_position)
		if target.call(&"is_finishable") \
				and player.global_position.distance_to(target.global_position) <= Player.FINISHER_RANGE:
			player.chain_index = -1
			player.runner.start(player.finisher_attack)
			CombatFx.play(player, &"swing", 2.0)
			return
	player.chain_index = index
	player.runner.start(player.light_chain[index])
	CombatFx.play(player, &"swing", -4.0)
