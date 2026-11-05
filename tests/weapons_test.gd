## Headless test: drawing, sheathing and weapon switching travel smoothly
## (no per-frame teleports), survive interruption, and never lose a weapon.
## Run: godot --headless --path . -s res://tests/weapons_test.gd
extends SceneTree

## A teleport is a discontinuity: one render-frame step much larger than
## both its neighbours (and over 12 cm). Smooth motion, even sampled unevenly
## on a loaded machine, never looks like that; a snap always does.
const SPIKE_MIN := 0.12
const SPIKE_RATIO := 3.0

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await physics_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


## Returns the worst spike found while watching the weapons (0 = smooth),
## measured as step / max(neighbouring steps).
func track(weapons: Array, n: int) -> float:
	var steps: Array = []
	for w in weapons:
		steps.append([])
	var last := []
	for w: Node3D in weapons:
		last.append(w.global_position)
	var end_frame := Engine.get_physics_frames() + n
	while Engine.get_physics_frames() < end_frame:
		await process_frame
		for k in weapons.size():
			var p: Vector3 = weapons[k].global_position
			steps[k].append(p.distance_to(last[k]))
			last[k] = p
	var worst := 0.0
	for k in weapons.size():
		var st: Array = steps[k]
		for i in range(1, st.size() - 1):
			if st[i] > SPIKE_MIN:
				worst = maxf(worst, st[i] / maxf(maxf(st[i - 1], st[i + 1]), 0.01))
	return worst


func _run() -> void:
	var scene: Node = load("res://world/estate/warden_arena.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var p: Player = scene.get_node("Player")
	var w: BellWarden = scene.get_node("BellWarden")
	w.process_mode = Node.PROCESS_MODE_DISABLED
	var carrier: Node = p.get_node("Visual/Akitsune/SwordCarrier")
	var intro_node := root.get_tree().get_first_node_in_group(&"warden_intro")
	if intro_node:
		await physics_frame
		await physics_frame
		intro_node.skip()

	var sword: Node3D = carrier.sword
	p.get_node("CharacterAnimator").process_mode = Node.PROCESS_MODE_DISABLED  # drive the carrier by hand
	await f(20)
	carrier.set_drawn(false, false)  # the skipped intro leaves Yoin drawn
	await f(2)

	check("starts sheathed", sword.get_parent() == carrier.saya_mount and carrier.phase == 0)
	carrier.set_drawn(true)
	var jump := await track([sword], 40)
	check("draw: the sword travels out of the saya into the hand", sword.get_parent() == carrier.hand_mount and carrier.phase == 2 and jump < SPIKE_RATIO, "worst spike ratio %.1f" % jump)
	check("draw settles exactly in the grip", sword.transform.is_equal_approx(Transform3D.IDENTITY))
	carrier.set_drawn(false)
	jump = await track([sword], 50)
	check("sheathe: the sword travels home to the saya", sword.get_parent() == carrier.saya_mount and carrier.phase == 0 and jump < SPIKE_RATIO, "worst spike ratio %.1f" % jump)

	# Interruptions.
	carrier.set_drawn(true)
	await f(5)
	carrier.set_drawn(false)
	await f(3)
	carrier.ensure_in_hand()
	await f(2)
	check("attack mid-sheathe puts the sword in hand at once", sword.get_parent() == carrier.hand_mount and carrier.phase == 2)
	for i in 24:
		carrier.set_drawn(i % 2 == 0)
		await f(randi_range(1, 6))
	await f(60)
	var katanas := scene.find_children("Katana", "MeshInstance3D", true, false).size()
	var home := sword.get_parent() in [carrier.hand_mount, carrier.saya_mount]
	check("rapid toggling never loses or duplicates the sword", home and katanas == 1 and sword.transform.is_equal_approx(Transform3D.IDENTITY), "parent %s, %d katana meshes" % [sword.get_parent().name, katanas])

	# Warden: every switch travels; interruptions settle.
	var arms: Node = w.get_node("Visual/WardenVisual/Arms")
	w.process_mode = Node.PROCESS_MODE_INHERIT
	w.state = EnemyBase.Mode.FINALE  # hold his AI still; arms still process
	var weapons := [arms.wasurene, arms.tanto, arms.yumi]
	for spec in [[&"bow", [arms.katana_sheath, arms.tanto_sheath, arms.bow_grip]], [&"katana_dagger", [arms.right_grip, arms.left_grip, arms.bow_back]], [&"katana", [arms.right_grip, arms.tanto_sheath, arms.bow_back]]]:
		arms.set_weapons(spec[0])
		jump = await track(weapons, 40)
		var placed := true
		for k in 3:
			placed = placed and weapons[k].get_parent() == spec[1][k]
		check("Warden switches to %s smoothly" % spec[0], placed and jump < SPIKE_RATIO, "worst spike ratio %.1f" % jump)
	# Control: a deliberate instant snap must be caught by the detector.
	arms.set_weapons(&"bow", true)
	await f(50)
	create_timer(0.1).timeout.connect(func() -> void: arms.set_weapons(&"katana", false))
	var snap := await track(weapons, 30)
	check("control: the detector catches a deliberate snap", snap >= SPIKE_RATIO, "spike ratio %.1f" % snap)
	arms.set_weapons(&"bow")
	await f(4)
	arms.set_weapons(&"katana_dagger")
	await f(40)
	check("an interrupted switch settles every weapon", arms.wasurene.get_parent() == arms.right_grip and arms.tanto.get_parent() == arms.left_grip and arms.yumi.get_parent() == arms.bow_back)
	arms.drop_katana()
	await f(40)
	arms.recover_katana()
	arms.set_weapons(&"katana", false)
	await f(2)
	check("dropped Wasurene is recovered on reset", arms.wasurene.get_parent() == arms.right_grip)
	print("FAILS: ", fails)
	quit()
