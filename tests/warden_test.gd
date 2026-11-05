## Headless Bell Warden test. Run:
## godot --headless --path . -s res://tests/warden_test.gd
extends SceneTree

var scene: Node
var p: Player
var w: BellWarden
var arms: Node
var fails := 0
var outcomes: Array = []      # [attack name, outcome] of the Warden's attacks
var events_seen: Array = []


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await physics_frame


func secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await physics_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


func tap(action: StringName) -> void:
	Input.action_press(action)
	await f(2)
	Input.action_release(action)


func load_arena() -> void:
	if scene:
		scene.free()
		await f(2)
	scene = load("res://world/estate/warden_arena.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	w = scene.get_node("BellWarden")
	arms = w.get_node("Visual/WardenVisual/Arms")
	w.guard.attack_resolved.connect(func(h: Hit, o): outcomes.append([h.attack.display_name, o]))
	await f(4)
	get_first_node_in_group(&"warden_intro").skip()
	await f(16)


## Puts the Warden into a specific pattern at a given distance from the player.
func force(pattern_name: String, dist: float) -> void:
	w.global_position = p.global_position + Vector3(0, 0, -dist)
	w.look_at(p.global_position, Vector3.UP)
	w.rotation.x = 0.0
	await f(2)
	for pat in w.data.patterns:
		if pat.display_name == pattern_name:
			w._pattern = pat
			w._start_pattern()
			return
	push_error("no pattern " + pattern_name)


func wait_pattern_end(max_s: float = 6.0) -> void:
	var t0 := Time.get_ticks_msec()
	while w.state == EnemyBase.Mode.ATTACK and Time.get_ticks_msec() - t0 < max_s * 1000.0:
		await physics_frame


func calm() -> void:
	w._cooldown = 999.0
	w.guard.ai_deflect_chance = 0.0
	w.guard.ai_block_chance = 0.0


func _run() -> void:
	var events := root.get_node("Events")
	events.subtitle.connect(func(_s, t, _d): events_seen.append("sub:" + t))
	events.boss_phase_changed.connect(func(ph, _t, _st): events_seen.append("phase:%d" % ph))
	events.cinematic_started.connect(func(): events_seen.append("cine_start"))
	events.cinematic_ended.connect(func(): events_seen.append("cine_end"))
	await load_arena()

	# (Arrival is the introduction cinematic: see intro_test.)
	check("after the introduction the fight is on", w._engaged and w.state != EnemyBase.Mode.INTRO, EnemyBase.Mode.keys()[w.state])
	p.global_position = Vector3(0, 0, 3.5)
	await f(10)
	calm()

	# Weapon switching: the hidden needle draws the tanto into the left hand.
	await force("Hidden Needle", 2.2)
	var saw_dual := false
	var tanto_in_hand := false
	for i in 200:
		if arms.current_set == &"katana_dagger":
			saw_dual = true
			tanto_in_hand = arms.tanto.get_parent() == arms.left_grip
		if w.state != EnemyBase.Mode.ATTACK:
			break
		await f(1)
	check("the needle draws the tanto into the left hand", saw_dual and tanto_in_hand)
	check("then returns it to the obi", arms.current_set == &"katana" and arms.tanto.get_parent() == arms.tanto_sheath, str(arms.current_set))
	await f(10)

	# Bow: takes it from his back, the arrow flies and lands.
	p.health.reset()
	var hp0 := p.health.hp
	await force("The Bow", 12.0)
	var saw_bow := false
	var sheathed := false
	var arrow_seen := false
	for i in 300:
		if arms.current_set == &"bow":
			saw_bow = arms.yumi.get_parent() == arms.bow_grip
			sheathed = arms.wasurene.get_parent() == arms.katana_sheath
		for n in scene.get_children():
			if n is Projectile:
				arrow_seen = true
		if w.state != EnemyBase.Mode.ATTACK:
			break
		await f(1)
	await f(40)
	check("bow drawn from the back, Wasurene sheathed", saw_bow and sheathed)
	check("an arrow travels and strikes", arrow_seen and p.health.hp < hp0, "arrow %s hp %d -> %d" % [arrow_seen, hp0, p.health.hp])
	check("Wasurene is drawn again afterwards", arms.wasurene.get_parent() == arms.right_grip)

	# Holding guard blocks an arrow.
	outcomes.clear()
	await force("The Bow", 10.0)
	Input.action_press(&"guard")
	await wait_pattern_end()
	await f(30)
	Input.action_release(&"guard")
	check("a held guard blocks the arrow", outcomes.any(func(x): return x[0] == "Aimed Shot" and x[1] == Guard.Outcome.BLOCK), str(outcomes))

	# Step-In against the pillar thrust.
	outcomes.clear()
	p.health.reset()
	p.posture.reset()
	await force("Pillar Thrust", 3.2)
	for i in 200:
		if w.runner.is_running() and w.runner.phase == AttackRunner.Phase.STARTUP and w.runner.attack.startup - w.runner.time <= 0.1:
			break
		await f(1)
	p.lock_on._set_target(w)
	Input.action_press(&"move_forward")
	await tap(&"dodge")
	await f(30)
	Input.action_release(&"move_forward")
	check("stepping into the pillar thrust counters it", outcomes.any(func(x): return x[1] == Guard.Outcome.COUNTER), str(outcomes))
	await f(60)

	# Phase transition.
	w.health.damage(999)
	await f(2)
	check("first bar falls: transition begins", w.state == EnemyBase.Mode.TRANSITION and w.bars_left == 1)
	var mid := w.guard.resolve(Hit.new(p, p.guard, p.light_chain[0]))
	check("invulnerable during the transition", mid == Guard.Outcome.EVADE, str(mid))
	await secs(5.0)
	check("phase two: The Broken Pact", w.phase == 2 and w.data == w.phase_two_data and not w.health.is_dead and events_seen.has("phase:2"), "phase %d events %s" % [w.phase, events_seen])
	check("the tanto stays drawn and the bell glows", arms.current_set == &"katana_dagger" and arms._glow_target == 1.0)
	calm()

	# The Final Toll: only a perfect deflect answers it.
	outcomes.clear()
	p.health.reset()
	p.global_position = Vector3(0, 0, 3.5)
	await force("The Final Toll", 6.0)
	Input.action_press(&"guard")  # held early: not perfect
	await secs(3.0)
	Input.action_release(&"guard")
	check("a held guard does not stop the Final Toll", outcomes.any(func(x): return x[0] == "The Final Toll" and x[1] == Guard.Outcome.HIT), str(outcomes))
	await f(30)
	outcomes.clear()
	var rang: Array = []
	var rcb := func(s): rang.append(s)
	p.blade_slot.resonance_started.connect(rcb)
	p.blade_slot.silenced = false
	await force("The Final Toll", 6.0)
	# Press guard just before the wave arrives.
	for i in 400:
		var wave: Projectile = null
		for n in scene.get_children():
			if n is Projectile:
				wave = n
		if wave:
			var gap := wave.global_position.distance_to(p.global_position + Vector3.UP * 1.1)
			if gap <= 0.3 + wave.speed * 0.08:
				break
		await f(1)
	Input.action_press(&"guard")
	await f(25)
	Input.action_release(&"guard")
	p.blade_slot.resonance_started.disconnect(rcb)
	check("a perfect deflect answers the Final Toll and Yoin rings", outcomes.any(func(x): return x[0] == "The Final Toll" and x[1] == Guard.Outcome.DEFLECT) and rang.has(90.0), "%s ring %s" % [outcomes, rang])
	await f(60)

	# The final rite.
	events_seen.clear()
	w.health.damage(999)
	await f(3)
	check("second bar falls: the rite begins once", w.state == EnemyBase.Mode.FINALE and w.defeated and events_seen.count("cine_start") == 1, str(events_seen))
	check("the player is locked and protected", p.get_state_name() == &"Cinematic" and p.guard.invulnerable)
	var again := w.guard.resolve(Hit.new(p, p.guard, p.light_chain[0]))
	check("the Warden takes no further damage", again == Guard.Outcome.EVADE, str(again))
	Input.action_press(&"attack")
	await f(5)
	Input.action_release(&"attack")
	check("player input can't interrupt it", p.get_state_name() == &"Cinematic" and not p.runner.is_running())
	await secs(1.6)
	check("Wasurene falls from his hand", arms.wasurene.get_parent() == scene, str(arms.wasurene.get_parent().name))
	await secs(3.0)
	check("he kneels and takes up the tanto", w.pose_modifier.kneel > 0.9 and arms.current_set == &"ritual")
	await secs(9.0)
	check("the rite ends: control returns", events_seen.has("cine_end") and p.get_state_name() == &"Idle" and not p.guard.invulnerable, str(events_seen))
	check("the Warden rests in a terminal state", w.state == EnemyBase.Mode.DEAD and w.pose_modifier.bow_forward == 1.0)
	w._on_died()
	await f(3)
	check("the rite never repeats", events_seen.count("cine_start") == 1)
	check("defeat survives a player respawn", (func() -> bool: w.reset(); return w.state == EnemyBase.Mode.DEAD).call())

	# Player death mid-fight resets the Warden to phase one.
	await load_arena()
	p.global_position = Vector3(0, 0, 3.5)
	await f(10)
	w.health.damage(999)
	await secs(5.0)
	var reached_two := w.phase == 2
	p.health.damage(999)
	for i in 300:
		if not p.health.is_dead:
			break
		await f(1)
	await f(5)
	get_first_node_in_group(&"warden_intro").skip()
	await f(4)
	check("player death resets the Warden to The Guardian", reached_two and w.phase == 1 and w.bars_left == 2 and arms.current_set == &"katana" and w.health.hp == w.health.max_hp, "phase %d bars %d set %s" % [w.phase, w.bars_left, arms.current_set])

	print("FAILS: ", fails)
	quit()
