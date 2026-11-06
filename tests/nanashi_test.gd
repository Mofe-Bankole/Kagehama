## Headless Nanashi Village traversal + encounter test. Run:
## godot --headless --path . -s res://tests/nanashi_test.gd
extends SceneTree

var p: Player
var e: EnemyBase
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


## Steers the camera toward the target and holds forward until within 0.8 m.
func walk_to(target: Vector3, max_seconds: float) -> bool:
	Input.action_press(&"move_forward")
	var frames := 0
	var best := INF
	var stuck := 0
	while frames < int(max_seconds * 60):
		frames += 1
		var to := target - p.global_position
		to.y = 0.0
		if to.length() < 0.8:
			Input.action_release(&"move_forward")
			return true
		p.camera_rig.get_node(^"Yaw").rotation.y = atan2(-to.x, -to.z)
		if to.length() < best - 0.05:
			best = to.length()
			stuck = 0
		else:
			stuck += 1
			if stuck > 120:
				break
		await f(1)
	Input.action_release(&"move_forward")
	return false


func _run() -> void:
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.get_node("TangMoment").done = true  # covered by tang_test
	p = scene.get_node("Player")
	e = scene.get_node("Retainer")
	await f(30)
	check("player spawns on the ground at the entrance", p.is_on_floor() and p.global_position.z > 50.0, str(p.global_position))
	check("retainer waits in the square", e.state == EnemyBase.Mode.IDLE)

	var route := [
		["through the gate", Vector3(0, 0, 44.0)],
		["onto the bridge", Vector3(0, 0, 38.0)],
		["off the bridge", Vector3(0, 0, 33.5)],
		["down the street", Vector3(0.5, 0, 20.0)],
		["into the square", Vector3(0, 0, 7.0)],
	]
	var max_bridge_y := 0.0
	for leg in route:
		var ok := await walk_to(leg[1], 12.0)
		max_bridge_y = maxf(max_bridge_y, p.global_position.y)
		check("walk " + leg[0], ok, "at %s" % p.global_position.snappedf(0.1))
	await f(60)
	check("retainer engages when the player enters the square", e.state != EnemyBase.Mode.IDLE, EnemyBase.Mode.keys()[e.state])

	# Shrine route: freeze the retainer so the climb is about collision.
	e.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = Vector3(0, 0.1, -9.0)
	await f(10)
	var up := await walk_to(Vector3(0, 0, -23.0), 12.0)
	check("climb the shrine stairs to the terrace", up and p.global_position.y > 2.3, "at %s" % p.global_position.snappedf(0.1))
	check("reach the shrine", await walk_to(Vector3(0, 0, -24.0), 6.0), str(p.global_position.snappedf(0.1)))

	# Boundaries hold.
	p.global_position = Vector3(10, 0.1, 6)
	await f(5)
	p.camera_rig.get_node(^"Yaw").rotation.y = deg_to_rad(-90)  # face +X
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await f(240)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	check("east boundary holds", p.global_position.x < 17.0, str(p.global_position.snappedf(0.1)))
	p.global_position = Vector3(6, 0.1, 30)
	await f(5)
	p.camera_rig.get_node(^"Yaw").rotation.y = 0.0  # face north toward the stream
	p.global_position = Vector3(6, 0.1, 44)
	await f(5)
	Input.action_press(&"move_forward")
	await f(240)
	Input.action_release(&"move_forward")
	check("stream banks block crossing away from the bridge", p.global_position.z > 39.0, str(p.global_position.snappedf(0.1)))
	check("never fell through the world", p.global_position.y > -1.0, str(p.global_position.y))

	print("FAILS: ", fails)
	quit()
