## Headless combat-rule regression test. Run:
## godot --headless --path . -s res://tests/combat_rules_test.gd
extends SceneTree

var p: Player
var e: TrainingEnemy
var enemy_attack_outcomes: Array = []   # outcomes of enemy attacks on player
var player_attack_outcomes: Array = []  # outcomes of player attacks on enemy
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func f(n: int) -> void:
	for i in n:
		await physics_frame

func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok: fails += 1

func reset(enemy_attacks: bool, deflect_chance: float = 0.0) -> void:
	for a in ["guard", "attack", "dodge", "move_forward"]:
		Input.action_release(a)
	await f(3)
	p.respawn(); p.state_machine.transition_to(&"Idle")
	p.global_position = Vector3(0, 0, 4.0); p.rotation.y = 0.0
	e.call("_respawn")
	e.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 2.0))
	e.guard.ai_deflect_chance = deflect_chance
	e.set("_cooldown", 0.5 if enemy_attacks else 9999.0)
	e.attack_interval = 2.0 if enemy_attacks else 9999.0
	await f(10)
	enemy_attack_outcomes.clear(); player_attack_outcomes.clear()

func wait_enemy_impact_minus(lead: float) -> void:
	# Wait until the enemy's current startup has `lead` seconds left.
	var guard_frames := 0
	while guard_frames < 600:
		guard_frames += 1
		if e.runner.phase == AttackRunner.Phase.STARTUP and e.runner.attack.startup - e.runner.time <= lead:
			return
		await f(1)

func wait_outcome(arr: Array, count: int, max_frames: int = 400) -> void:
	var n := 0
	while arr.size() < count and n < max_frames:
		n += 1
		await f(1)

func _run() -> void:
	var scene: Node = load("res://tests/m1_combat.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player"); e = scene.get_node("TrainingEnemy")
	e.guard.attack_resolved.connect(func(_h, o): enemy_attack_outcomes.append(o))
	p.guard.attack_resolved.connect(func(_h, o): player_attack_outcomes.append(o))
	await f(20)

	# 1. One hit per swing, 3-hit chain via presses in the last 0.15 s.
	await reset(false)
	var hp0 := e.health.hp
	Input.action_press("attack"); await f(2); Input.action_release("attack")
	var chain_seen: Array = [p.chain_index]
	for k in 2:
		# wait until the last 0.15 s of the current swing, then press
		while p.runner.attack == null or p.runner.attack.total() - p.runner.time > 0.12:
			await f(1)
		Input.action_press("attack"); await f(2); Input.action_release("attack")
		chain_seen.append(p.chain_index)
	while p.runner.is_running(): await f(1)
	await f(5)
	check("3-hit chain continues on late presses", chain_seen == [0, 1, 2], str(chain_seen))
	check("each swing hits once", player_attack_outcomes.size() == 3, "%d hits, enemy hp %d -> %d" % [player_attack_outcomes.size(), hp0, e.health.hp])

	# 2. Mashing: 20 presses in 1 s never produces more hits than swings started.
	await reset(false)
	var swings := 0
	var last_runner_time := 99.0
	for i in 60:
		if i % 3 == 0: Input.action_press("attack")
		else: Input.action_release("attack")
		await f(1)
		if p.runner.is_running() and p.runner.time < last_runner_time: swings += 1
		last_runner_time = p.runner.time if p.runner.is_running() else 99.0
	Input.action_release("attack")
	while p.runner.is_running(): await f(1)
	await f(5)
	check("mashing: hits <= swings", player_attack_outcomes.size() <= swings, "%d hits / %d swings" % [player_attack_outcomes.size(), swings])

	# 3. Perfect deflect: press guard 0.1 s before impact.
	await reset(true)
	await wait_enemy_impact_minus(0.1)
	Input.action_press("guard")
	await wait_outcome(enemy_attack_outcomes, 1)
	check("guard pressed 0.1 s before impact deflects", enemy_attack_outcomes == [Guard.Outcome.DEFLECT], str(enemy_attack_outcomes))
	check("deflected enemy recoils", e.state == TrainingEnemy.Mode.RECOIL, TrainingEnemy.Mode.keys()[e.state])
	Input.action_release("guard")

	# 4. Held guard (pressed early) blocks.
	await reset(true)
	e.grab_every = 99
	Input.action_press("guard")
	await wait_outcome(enemy_attack_outcomes, 1)
	check("early held guard blocks", enemy_attack_outcomes == [Guard.Outcome.BLOCK], str(enemy_attack_outcomes))

	# 5. Hold block until player posture breaks.
	var blocks := 1
	while not p.posture.is_broken and blocks < 12:
		await wait_outcome(enemy_attack_outcomes, blocks + 1, 600)
		blocks = enemy_attack_outcomes.size()
		if enemy_attack_outcomes[-1] != Guard.Outcome.BLOCK: break
	check("holding block breaks player posture after ~6 blocks", p.posture.is_broken and blocks >= 5 and blocks <= 7, "broken=%s after %d outcomes %s" % [p.posture.is_broken, blocks, enemy_attack_outcomes])
	Input.action_release("guard")

	# 6. Five consecutive deflects break enemy posture, finisher kills.
	e.grab_every = 6
	await reset(true)
	var deflects := 0
	for i in 8:
		await wait_enemy_impact_minus(0.08)
		if e.runner.attack == null:
			print("  no enemy attack; enemy mode=", e.state, " player=", p.get_state_name()); break
		if e.runner.attack.is_grab:
			Input.action_press("dodge"); await f(2); Input.action_release("dodge")
			await wait_outcome(enemy_attack_outcomes, i + 1)
			continue
		Input.action_press("guard")
		await wait_outcome(enemy_attack_outcomes, i + 1)
		Input.action_release("guard")
		if enemy_attack_outcomes[-1] == Guard.Outcome.DEFLECT: deflects += 1
		await f(2)
		if e.posture.is_broken: break
	check("enemy posture breaks on the 5th deflect", e.posture.is_broken and deflects == 5, "deflects=%d broken=%s posture=%.1f" % [deflects, e.posture.is_broken, e.posture.value])
	check("finisher prompt visible", e.get_node("FinisherPrompt").visible)
	# walk into finisher range
	p.global_position = e.global_position + Vector3(0, 0, 1.3)
	await f(2)
	Input.action_press("attack"); await f(2); Input.action_release("attack")
	await f(30)
	check("finisher kills the broken enemy", e.health.is_dead and e.state == TrainingEnemy.Mode.DEAD, "hp=%d state=%s" % [e.health.hp, TrainingEnemy.Mode.keys()[e.state]])

	# 7. Grab vs guard = HIT; grab vs dodge = EVADE.
	await reset(true)
	e.set("_attack_count", 5)  # next is the 5th = grab
	Input.action_press("guard")
	await wait_outcome(enemy_attack_outcomes, 1)
	check("grab goes through guard", enemy_attack_outcomes == [Guard.Outcome.HIT], str(enemy_attack_outcomes))
	Input.action_release("guard")
	await reset(true)
	e.set("_attack_count", 5)
	await wait_enemy_impact_minus(0.05)
	Input.action_press("dodge"); await f(2); Input.action_release("dodge")
	await wait_outcome(enemy_attack_outcomes, 1, 60)
	check("dodge evades grab", enemy_attack_outcomes.is_empty() or enemy_attack_outcomes == [Guard.Outcome.EVADE], str(enemy_attack_outcomes) + " hp=%d" % p.health.hp)

	# 8. Spamming guard 3x/s yields blocks, not deflects.
	await reset(true)
	var spam_frames := 0
	while enemy_attack_outcomes.size() < 4 and spam_frames < 2000:
		var phase_t := spam_frames % 20   # 3 presses per second at 60 Hz
		if phase_t == 0: Input.action_press("guard")
		elif phase_t == 12: Input.action_release("guard")
		spam_frames += 1
		await f(1)
	Input.action_release("guard")
	var deflected := enemy_attack_outcomes.count(Guard.Outcome.DEFLECT)
	check("guard spam rarely deflects", deflected <= 1, str(enemy_attack_outcomes))

	# 9. Enemy AI deflect chance 0.3 deflects some player attacks; player recoils.
	await reset(false, 1.0)
	Input.action_press("attack"); await f(2); Input.action_release("attack")
	await wait_outcome(player_attack_outcomes, 1)
	await f(1)
	check("AI deflect makes the player recoil", player_attack_outcomes == [Guard.Outcome.DEFLECT] and p.get_state_name() == &"Stagger", "%s state=%s" % [player_attack_outcomes, p.get_state_name()])

	# 10. Player death -> respawn.
	await reset(false)
	p.health.damage(999)
	await f(2)
	var dead_state := p.get_state_name()
	await f(140)
	check("player death then respawn", dead_state == &"Dead" and not p.health.is_dead and p.get_state_name() == &"Idle", "%s -> %s hp %d" % [dead_state, p.get_state_name(), p.health.hp])

	print("Engine.time_scale at end: ", Engine.time_scale)
	print("FAILS: ", fails)
	quit()
