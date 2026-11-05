## Headless test for Akitsune's techniques. Run:
## godot --headless --path . -s res://tests/techniques_test.gd
extends SceneTree

var p: Player
var e: TrainingEnemy
var fails := 0
var enemy_outcomes: Array = []


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await physics_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


func tap(action: StringName) -> void:
	Input.action_press(action)
	await f(2)
	Input.action_release(action)


func reset(dist: float = 2.0, enemy_attacks: bool = false) -> void:
	for a in [&"guard", &"attack", &"heavy_attack", &"dodge", &"move_forward", &"move_back"]:
		Input.action_release(a)
	await f(3)
	p.respawn()
	p.state_machine.transition_to(&"Idle")
	p.blade_slot.silenced = false
	p.global_position = Vector3(0, 0, 2.0 + dist)
	p.rotation.y = 0.0
	e.call("_respawn")
	e.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 2.0))
	e.guard.ai_deflect_chance = 0.0
	e.grab_every = 99
	e.attack_interval = 2.0 if enemy_attacks else 9999.0
	e._cooldown = 0.4 if enemy_attacks else 9999.0
	p.lock_on._set_target(e)
	await f(10)
	enemy_outcomes.clear()


func ring() -> void:
	var y := p.blade_slot.ability
	y.set(&"time_left", 1.2)
	y.set(&"stored", 22.0)


func wait_runner_done() -> void:
	for i in 120:
		if not p.runner.is_running():
			return
		await f(1)


func _run() -> void:
	var scene: Node = load("res://tests/m1_combat.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	e = scene.get_node("TrainingEnemy")
	e.guard.attack_resolved.connect(func(_h, o): enemy_outcomes.append(o))
	await f(20)

	# Bell Strike: heavy posture damage, restores the player's own posture.
	await reset()
	p.posture.value = 40.0
	var ep := e.posture.value
	await tap(&"heavy_attack")
	var used := p.runner.attack
	await wait_runner_done()
	check("heavy without resonance is the Bell Strike", used == p.bell_strike, used.display_name if used else "none")
	check("Bell Strike deals heavy posture damage", e.posture.value - ep >= 14.0, "+%.1f" % (e.posture.value - ep))
	check("landing it restores the player's own posture", p.posture.value <= 16.0, "player posture %.1f (was 40)" % p.posture.value)

	# Light into heavy.
	await reset()
	await tap(&"attack")
	for i in 30:
		if p.runner.can_chain():
			break
		await f(1)
	await tap(&"heavy_attack")
	await f(1)
	check("a light hit chains into the Bell Strike", p.runner.attack == p.bell_strike, p.runner.attack.display_name if p.runner.attack else "none")
	await wait_runner_done()

	# Shadow Step: attack out of a dodge closes distance and hits.
	await reset(6.5)
	var hp0 := e.health.hp
	var z0 := p.global_position.z
	Input.action_press(&"move_forward")
	await tap(&"dodge")
	await f(6)
	await tap(&"attack")
	Input.action_release(&"move_forward")
	var used2 := p.runner.attack
	await wait_runner_done()
	check("attack out of a dodge is the Shadow Step", used2 == p.shadow_step, used2.display_name if used2 else "none")
	check("Shadow Step closes the gap and lands", z0 - p.global_position.z > 3.5 and e.health.hp < hp0, "moved %.1f m, enemy hp %d -> %d" % [z0 - p.global_position.z, hp0, e.health.hp])

	# Answering Cut: heavy while ringing; long reach; double bonus; releases ring.
	await reset(3.2)
	var ended: Array = []
	var cb := func(r): ended.append(r)
	p.blade_slot.resonance_ended.connect(cb)
	ring()
	var ep2 := e.posture.value
	await tap(&"heavy_attack")
	var used3 := p.runner.attack
	await wait_runner_done()
	p.blade_slot.resonance_ended.disconnect(cb)
	check("heavy while Yoin rings is the Answering Cut", used3 == p.answering_cut, used3.display_name if used3 else "none")
	check("Answering Cut reaches 3.2 m and carries double resonance", e.posture.is_broken or e.posture.value - ep2 >= 40.0, "posture +%.1f broken=%s" % [e.posture.value - ep2, e.posture.is_broken])
	check("Answering Cut releases the ring", ended == [&"released"], str(ended))

	# A normal light strike still carries exactly the x1 bonus.
	await reset()
	ring()
	var ep3 := e.posture.value
	await tap(&"attack")
	await wait_runner_done()
	check("ordinary strikes keep the x1 Yoin bonus", is_equal_approx(e.posture.value - ep3, 5.0 + 22.0), "+%.1f (expect 27)" % (e.posture.value - ep3))

	# Step-In: dodge toward a thrust.
	var thrust: AttackData = e.slash.duplicate()
	thrust.is_thrust = true
	thrust.display_name = "Test Thrust"
	var normal_slash := e.slash
	e.slash = thrust
	await reset(2.3, true)  # inside the enemy's 2.4 m attack range
	var started: Array = []
	var scb := func(s): started.append(s)
	p.blade_slot.resonance_started.connect(scb)
	for i in 300:
		if e.runner.is_running() and e.runner.phase == AttackRunner.Phase.STARTUP and e.runner.attack.startup - e.runner.time <= 0.08:
			break
		await f(1)
	Input.action_press(&"move_forward")
	await tap(&"dodge")
	for i in 40:
		if not enemy_outcomes.is_empty():
			break
		await f(1)
	Input.action_release(&"move_forward")
	await f(2)
	p.blade_slot.resonance_started.disconnect(scb)
	check("dodging into a thrust is a Step-In counter", enemy_outcomes == [Guard.Outcome.COUNTER], str(enemy_outcomes))
	check("the counter staggers the attacker (recoil or posture break) and rings Yoin", e.state in [TrainingEnemy.Mode.RECOIL, TrainingEnemy.Mode.BROKEN] and not started.is_empty(), "%s ring=%s" % [TrainingEnemy.Mode.keys()[e.state], started])

	# Dodging away from a thrust is only an evade.
	await reset(2.3, true)
	for i in 300:
		if e.runner.is_running() and e.runner.phase == AttackRunner.Phase.STARTUP and e.runner.attack.startup - e.runner.time <= 0.08:
			break
		await f(1)
	Input.action_press(&"move_back")
	await tap(&"dodge")
	await f(30)
	Input.action_release(&"move_back")
	check("dodging away from a thrust is not a counter", not enemy_outcomes.has(Guard.Outcome.COUNTER), str(enemy_outcomes))
	e.slash = normal_slash

	# Wasurene's ringing strike silences the blade through a block.
	var ringing: AttackData = e.slash.duplicate()
	ringing.silences = true
	e.slash = ringing
	await reset(2.0, true)
	Input.action_press(&"guard")
	for i in 200:
		if not enemy_outcomes.is_empty():
			break
		await f(1)
	Input.action_release(&"guard")
	check("a blocked ringing strike silences Yoin", enemy_outcomes == [Guard.Outcome.BLOCK] and p.blade_slot.silenced, "%s silenced=%s" % [enemy_outcomes, p.blade_slot.silenced])
	e.slash = normal_slash

	print("FAILS: ", fails)
	quit()
