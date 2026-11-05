## Headless Corrupted Retainer test with scripted players. Run:
## godot --headless --path . -s res://tests/retainer_test.gd
extends SceneTree

var p: Player
var e: EnemyBase
var fails := 0
var enemy_outcomes: Array = []   # [outcome, attack] for the retainer's attacks
var player_outcomes: Array = []  # outcomes of the player's attacks


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await physics_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


func release_all() -> void:
	for a in [&"guard", &"attack", &"dodge", &"move_forward", &"move_back", &"lock_on"]:
		Input.action_release(a)


func reset() -> void:
	release_all()
	await f(2)
	p.respawn()
	p.state_machine.transition_to(&"Idle")
	await f(5)
	enemy_outcomes.clear()
	player_outcomes.clear()


func tap(action: StringName) -> void:
	Input.action_press(action)
	await f(2)
	Input.action_release(action)


## Plays well: deflects every deflectable hit, dodges grabs, punishes
## recoil/recover, finishes a broken enemy. Returns seconds taken or -1.
func skilled_bot(max_seconds: float) -> float:
	var frames := 0
	var handled_attack: AttackData = null
	var handled_time := 99.0
	var guarding := false
	p.lock_on._set_target(e)
	while frames < int(max_seconds * 60.0):
		frames += 1
		if e.health.is_dead:
			release_all()
			return frames / 60.0
		if p.health.is_dead:
			release_all()
			return -1.0
		var r := e.runner
		# A new swing started?
		if r.is_running() and (r.attack != handled_attack or r.time < handled_time):
			if handled_attack != null and r.time < handled_time:
				handled_attack = null
		if e.state == EnemyBase.Mode.ATTACK and r.phase == AttackRunner.Phase.STARTUP \
				and handled_attack == null and r.attack.startup - r.time <= 0.1:
			handled_attack = r.attack
			if r.attack.is_grab:
				Input.action_release(&"guard")
				guarding = false
				Input.action_press(&"dodge")
			else:
				Input.action_release(&"guard")
				await f(1)
				Input.action_press(&"guard")
				guarding = true
		if r.is_running():
			handled_time = r.time
		if handled_attack and (not r.is_running() or r.phase == AttackRunner.Phase.RECOVERY):
			if r.phase == AttackRunner.Phase.RECOVERY or not r.is_running():
				handled_attack = null if not r.is_running() or r.attack != handled_attack else handled_attack
		if Input.is_action_pressed(&"dodge") and frames % 3 == 0:
			Input.action_release(&"dodge")
		var dist := p.global_position.distance_to(e.global_position)
		if e.state == EnemyBase.Mode.BROKEN:
			Input.action_release(&"guard")
			guarding = false
			if dist > 1.5:
				Input.action_press(&"move_forward")
			else:
				Input.action_release(&"move_forward")
				await tap(&"attack")
		elif e.state in [EnemyBase.Mode.RECOIL, EnemyBase.Mode.RECOVER] and dist < 2.6:
			Input.action_release(&"move_forward")
			Input.action_release(&"guard")
			guarding = false
			if p.get_state_name() != &"Attack":
				await tap(&"attack")
		else:
			Input.action_release(&"move_forward")
			if guarding and not e.runner.is_running():
				Input.action_release(&"guard")
				guarding = false
		await f(1)
	release_all()
	return -1.0


func _run() -> void:
	var scene: Node = load("res://world/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	e = scene.get_node("Retainer")
	e.respawn_delay = -1.0
	e.guard.attack_resolved.connect(func(h: Hit, o): enemy_outcomes.append([o, h.attack]))
	p.guard.attack_resolved.connect(func(_h, o): player_outcomes.append(o))
	await f(10)

	# 1. Notices the player and closes in.
	p.global_position = Vector3(0, 0, 6)
	await f(240)
	var d := p.global_position.distance_to(e.global_position)
	check("retainer engages the player", e.state != EnemyBase.Mode.IDLE and d < 4.5, "%s at %.1f m" % [EnemyBase.Mode.keys()[e.state], d])

	# 2. Passive play is punished: standing still takes damage.
	await reset()
	await f(60 * 8)
	check("standing still takes damage within 8 s", p.health.hp < 100.0 or p.health.is_dead, "hp %d" % p.health.hp)

	# 3. Turtling is punished: holding guard draws the grab.
	await reset()
	Input.action_press(&"guard")
	var grabbed := false
	for i in 60 * 25:
		await f(1)
		for entry in enemy_outcomes:
			if entry[1].is_grab and entry[0] == Guard.Outcome.HIT:
				grabbed = true
		if grabbed or p.health.is_dead:
			break
	Input.action_release(&"guard")
	check("holding guard gets grabbed", grabbed, "%d enemy attacks: %s" % [enemy_outcomes.size(), enemy_outcomes.map(func(x): return x[1].display_name + ":" + str(x[0]))])

	# 4. The drilled form continues through deflects; deflecting the last cut opens a punish window.
	await reset()
	await f(30)
	e.reset()
	e.global_position = p.global_position + Vector3(0, 0, -2.2)
	e._pattern = e.data.patterns[1]
	e._start_pattern()
	var steps_seen: Array = []
	var recoiled := false
	var pressed_for: AttackData = null
	for i in 60 * 6:
		var r := e.runner
		if e.state == EnemyBase.Mode.ATTACK and r.phase == AttackRunner.Phase.STARTUP \
				and r.attack != pressed_for and r.attack.startup - r.time <= 0.1:
			pressed_for = r.attack
			Input.action_release(&"guard")
			await f(1)
			Input.action_press(&"guard")
			if not steps_seen.has(e._step):
				steps_seen.append(e._step)
		if e.state == EnemyBase.Mode.RECOIL:
			recoiled = true
			break
		await f(1)
	Input.action_release(&"guard")
	var defl := enemy_outcomes.filter(func(x): return x[0] == Guard.Outcome.DEFLECT).size()
	check("form continues through deflects (3 cuts)", steps_seen == [0, 1, 2], str(steps_seen))
	check("deflecting all 3 cuts makes it recoil", recoiled and defl == 3, "deflects %d, recoiled %s" % [defl, recoiled])

	# 5. A skilled player (deflect, dodge grabs, punish) wins.
	await reset()
	e.reset()
	await f(10)
	var hp_before := p.health.hp
	var t := await skilled_bot(150.0)
	var defl_total := enemy_outcomes.filter(func(x): return x[0] == Guard.Outcome.DEFLECT).size()
	check("skilled play defeats the retainer", t > 0.0, "%.0f s, player hp %d/%d, %d deflects, %d enemy attacks" % [t, p.health.hp, hp_before, defl_total, enemy_outcomes.size()])

	# 6. Mashing attack without guarding loses.
	await reset()
	e.reset()
	p.lock_on._set_target(e)
	var mash_frames := 0
	while mash_frames < 60 * 60 and not p.health.is_dead and not e.health.is_dead:
		if p.global_position.distance_to(e.global_position) > 2.0:
			Input.action_press(&"move_forward")
		else:
			Input.action_release(&"move_forward")
		if mash_frames % 8 == 0:
			Input.action_press(&"attack")
		elif mash_frames % 8 == 2:
			Input.action_release(&"attack")
		mash_frames += 1
		await f(1)
	release_all()
	var enemy_deflects := player_outcomes.count(Guard.Outcome.DEFLECT)
	check("mashing without guard loses", p.health.is_dead and not e.health.is_dead,
			"after %.0f s: player dead %s, retainer hp %d, retainer deflected %d of %d swings" % [
			mash_frames / 60.0, p.health.is_dead, e.health.hp, enemy_deflects, player_outcomes.size()])

	# 7. Player death resets the retainer.
	await reset()
	e.health.damage(50)
	e.global_position = Vector3(5, 0, 5)
	p.health.damage(999)
	await f(5)
	while p.health.is_dead:
		await f(1)
	await f(2)
	check("player respawn resets the retainer", e.health.hp == e.health.max_hp and e.global_position.distance_to(Vector3(0, 0, -2)) < 0.5,
			"hp %d at %s" % [e.health.hp, e.global_position])

	print("FAILS: ", fails)
	quit()
