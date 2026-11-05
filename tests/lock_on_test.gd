## Headless lock-on test. Run:
## godot --headless --path . -s res://tests/lock_on_test.gd
extends SceneTree

var p: Player
var a: TrainingEnemy
var b: TrainingEnemy
var c: TrainingEnemy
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


func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func pad_button(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventJoypadButton
	up.pressed = false
	Input.parse_input_event(up)


func wheel(button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	Input.parse_input_event(ev)


func tname(n: Node) -> String:
	return n.name if n else "none"


func _run() -> void:
	var scene: Node = load("res://tests/m1_combat.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	a = scene.get_node("TrainingEnemy")
	var packed: PackedScene = load("res://actors/enemies/training_enemy.tscn")
	b = packed.instantiate(); b.name = "EnemyRight"; scene.add_child(b)
	c = packed.instantiate(); c.name = "EnemyLeft"; scene.add_child(c)
	await f(2)
	var spots := {a: Vector3(0, 0, 1), b: Vector3(4, 0, 1), c: Vector3(-4, 0, 1)}
	for e: TrainingEnemy in spots:
		e.global_position = spots[e]
		e._spawn = e.global_transform
		e.attack_interval = 9999.0
		e._cooldown = 9999.0
	p.global_position = Vector3(0, 0, 7)
	await f(30)
	var lock := p.lock_on

	key(KEY_Q)
	await f(2)
	check("Q acquires the target nearest screen centre", lock.target == a, tname(lock.target))
	await f(60)
	var cam := lock.camera_rig.get_camera()
	var to_a := (LockOn.aim_point(a) - cam.global_position).normalized()
	var cam_angle := rad_to_deg((-cam.global_basis.z).angle_to(to_a))
	check("camera frames the locked target", cam_angle < 15.0, "%.1f deg off" % cam_angle)

	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await f(20)
	check("wheel down switches right", lock.target == b, tname(lock.target))
	pad_button(JOY_BUTTON_DPAD_LEFT)
	await f(20)
	check("d-pad left switches back left", lock.target == a, tname(lock.target))

	Input.action_press(&"look_left", 1.0)
	await f(3)
	Input.action_release(&"look_left")
	await f(20)
	check("right-stick flick left switches", lock.target == c, tname(lock.target))
	Input.action_press(&"look_left", 1.0)
	await f(20)
	check("holding the stick does not keep switching", lock.target == c, tname(lock.target))
	Input.action_release(&"look_left")
	await f(20)

	pad_button(JOY_BUTTON_RIGHT_STICK)
	await f(2)
	check("R3 toggles lock off", lock.target == null, tname(lock.target))
	pad_button(JOY_BUTTON_RIGHT_STICK)
	await f(2)
	check("R3 locks on again", lock.target != null, tname(lock.target))
	lock._set_target(a)
	await f(60)

	# Strafe: hold right for 1 s; the player should circle, facing the target.
	var start_dist := p.global_position.distance_to(a.global_position)
	Input.action_press(&"move_right")
	await f(60)
	Input.action_release(&"move_right")
	await f(10)
	var end_dist := p.global_position.distance_to(a.global_position)
	var to_target := a.global_position - p.global_position
	to_target.y = 0.0
	var face_err := rad_to_deg(p.forward().angle_to(to_target.normalized()))
	check("strafing keeps distance", absf(end_dist - start_dist) < 1.0, "%.2f -> %.2f m" % [start_dist, end_dist])
	check("player faces the target while strafing", face_err < 12.0, "%.1f deg" % face_err)
	check("strafing actually moved sideways", p.global_position.distance_to(Vector3(0, 0, 7)) > 1.5, str(p.global_position))

	# Attack while locked faces the target.
	p.rotation.y = PI * 0.5
	Input.action_press(&"attack")
	await f(2)
	Input.action_release(&"attack")
	to_target = a.global_position - p.global_position
	to_target.y = 0.0
	check("attack snaps to face the locked target", rad_to_deg(p.forward().angle_to(to_target.normalized())) < 5.0)
	await f(40)

	# Death of the locked target hops to another.
	lock._set_target(a)
	a.health.damage(999)
	await f(3)
	check("target death switches to another enemy", lock.target == b or lock.target == c, tname(lock.target))
	b.health.damage(999)
	c.health.damage(999)
	await f(5)
	check("no targets left releases lock", lock.target == null, tname(lock.target))
	check("marker hidden when unlocked", not lock.marker.visible)
	await f(200)  # enemies respawn after 3 s

	# Out of range releases.
	lock._set_target(a)
	await f(2)
	p.global_position = Vector3(13, 0, 13)
	a.global_position = Vector3(-13, 0, -13)
	await f(5)
	check("lock releases beyond 20 m", lock.target == null, tname(lock.target))

	# Line of sight blocked by a pillar releases after ~1 s, not instantly.
	a.global_position = Vector3(-7, 0, -6.5)
	p.global_position = Vector3(-7, 0, -1.5)
	await f(5)
	lock._set_target(a)
	await f(30)
	var still_locked := lock.target == a
	await f(50)
	check("lost line of sight keeps lock briefly, then releases", still_locked and lock.target == null, "at 0.5 s %s, at 1.3 s %s" % [still_locked, tname(lock.target)])

	# Nothing in view: lock-on press recentres the camera without crashing.
	for e: TrainingEnemy in [a, b, c]:
		e.global_position = Vector3(12, 0, -12)
	p.global_position = Vector3(-12, 0, 12)
	await f(5)
	key(KEY_Q)
	await f(5)
	check("no target in range: no lock, no crash", lock.target == null)

	print("FAILS: ", fails)
	quit()
