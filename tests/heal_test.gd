## Headless omiki-gourd healing test. Run:
## godot --headless --path . -s res://tests/heal_test.gd
extends SceneTree

var p: Player
var fails := 0
var refused: Array = []
var subs: Array = []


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


func press_heal() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	ev.pressed = true
	Input.parse_input_event(ev)
	await f(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func _run() -> void:
	var events := root.get_node("Events")
	events.heal_refused.connect(func(r): refused.append(r))
	events.subtitle.connect(func(_s, t, _d): subs.append(t))
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	scene.get_node("Retainer").process_mode = Node.PROCESS_MODE_DISABLED
	await f(20)

	check("starts with three charges", p.gourd_charges == 3)
	refused.clear()
	await press_heal()
	await f(5)
	check("refused at full health (and the HUD is told why)", p.get_state_name() != &"Heal" and refused == ["whole"], str(refused))

	p.health.damage(70)
	await press_heal()
	await f(3)
	check("drinking starts", p.get_state_name() == &"Heal")
	await secs(0.4)
	check("no health before the drink", is_equal_approx(p.health.hp, 30.0) and p.gourd_charges == 3, "hp %.0f charges %d" % [p.health.hp, p.gourd_charges])
	await secs(0.5)
	check("health returns at the drink, one charge spent", is_equal_approx(p.health.hp, 70.0) and p.gourd_charges == 2, "hp %.0f charges %d" % [p.health.hp, p.gourd_charges])
	await secs(0.6)
	check("back to idle after the drink", p.get_state_name() == &"Idle")
	var gourd: Node3D = p.get_node("Visual/Akitsune/Hips/GourdHip/Gourd")
	check("the gourd is back at the hip", gourd.get_parent().name == "GourdHip")

	# Cannot exceed max.
	p.health.damage(10)
	await press_heal()
	await secs(1.3)
	check("healing caps at maximum", is_equal_approx(p.health.hp, 100.0) and p.gourd_charges == 1, "hp %.0f charges %d" % [p.health.hp, p.gourd_charges])

	# Interrupted by a hit before the drink: no heal, charge kept.
	p.health.damage(50)
	await press_heal()
	await secs(0.25)
	var retainer: EnemyBase = scene.get_node("Retainer")
	p.guard.resolve(Hit.new(retainer, retainer.guard, retainer.data.patterns[0].attacks[0]))
	await secs(1.0)
	check("a hit before the drink interrupts it and keeps the charge", p.gourd_charges == 1 and p.health.hp < 50.0 and p.get_state_name() != &"Heal", "hp %.0f charges %d state %s" % [p.health.hp, p.gourd_charges, p.get_state_name()])

	# Spend the last charge, then the gourd is empty.
	await secs(0.5)
	await press_heal()
	await secs(1.3)
	refused.clear()
	p.health.damage(10)
	await press_heal()
	await f(5)
	check("empty gourd refuses (HUD told)", p.gourd_charges == 0 and refused == ["empty"] and p.get_state_name() != &"Heal", "%d %s" % [p.gourd_charges, refused])

	# Not while posture-broken, dead, or in a cinematic.
	refused.clear()
	p.gourd_charges = 3
	p.posture.add(999)
	await f(2)
	await press_heal()
	await f(4)
	check("no drinking while posture-broken", p.get_state_name() == &"Broken")
	await secs(1.4)
	events.cinematic_started.emit()
	await f(2)
	await press_heal()
	await f(4)
	check("no drinking during a cinematic", p.get_state_name() == &"Cinematic")
	events.cinematic_ended.emit()
	await f(4)
	p.health.damage(999)
	await f(2)
	check("can't heal while dead", not p.can_heal() and p.health.heal(50) == 0.0)
	for i in 300:
		if not p.health.is_dead:
			break
		await f(1)
	check("respawn refills the gourd", p.gourd_charges == 3)

	# Shrine refill.
	p.gourd_charges = 1
	p.global_position = Vector3(4.0, 0.1, 31.6)
	await f(20)
	check("the street shrine refills the gourd", p.gourd_charges == 3)

	# The Warden answers a heal.
	scene.free()
	await f(2)
	var arena: Node = load("res://world/estate/warden_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	p = arena.get_node("Player")
	var w: BellWarden = arena.get_node("BellWarden")
	var intro_node := root.get_tree().get_first_node_in_group(&"warden_intro")
	if intro_node:
		await physics_frame
		await physics_frame
		intro_node.skip()

	w._engaged = true
	w._cooldown = 999.0
	await f(10)
	subs.clear()
	p.health.damage(40)
	await press_heal()
	await secs(1.3)
	check("the Warden answers the drink", subs.has("Mending what should end."), str(subs))
	print("FAILS: ", fails)
	quit()
