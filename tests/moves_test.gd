## Akitsune's moveset after the attack-sheet restyle. Run:
## godot --headless --path . -s res://tests/moves_test.gd
extends SceneTree

var fails := 0
var p: Player
var scene: Node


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


var seen := {}


## Crescents spawned so far (each counted once).
func arcs() -> int:
	for c in scene.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh and String(c.name).begins_with("@MeshInstance3D"):
			seen[c.get_instance_id()] = true
	return seen.size()


func run_up() -> void:
	p.global_position = Vector3(0, 0.1, 22)
	await f(5)
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	for i in 90:
		await f(1)
		if Vector2(p.velocity.x, p.velocity.z).length() > 3.5:
			break


func stop_running() -> void:
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")


func wait_attack_end() -> void:
	for i in 200:
		if not p.runner.is_running():
			break
		await f(1)
	await f(10)


func _run() -> void:
	scene = load("res://world/estate/estate_gate.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for r in scene.find_children("Retainer*", "CharacterBody3D", false, false):
		r.process_mode = Node.PROCESS_MODE_DISABLED
	p = scene.get_node("Player")
	var visual: Node3D = p.get_node("Visual")
	await f(10)

	# Running + attack: the Running Slash.
	await run_up()
	await tap(&"attack")
	await f(3)
	var a := p.runner.attack
	check("attack while running: Running Slash", a == p.running_slash, a.display_name if a else "none")
	stop_running()
	await wait_attack_end()

	# Running + heavy: the Falling Crescent, with a real leap.
	await run_up()
	await tap(&"heavy_attack")
	await f(3)
	a = p.runner.attack
	check("heavy while running: Falling Crescent", a == p.falling_crescent, a.display_name if a else "none")
	stop_running()
	var peak := 0.0
	var arcs0 := arcs()
	var saw_arc := false
	for i in 120:
		peak = maxf(peak, visual.position.y)
		if arcs() > arcs0:
			saw_arc = true
		if not p.runner.is_running():
			break
		await f(1)
	await f(10)
	check("it leaps (%.2f m) and lands" % peak, peak > 0.5 and absf(visual.position.y) < 0.01)
	check("the slam leaves a crescent", saw_arc)

	# Standing heavy is still the Bell Strike.
	p.velocity = Vector3.ZERO
	await f(20)
	await tap(&"heavy_attack")
	await f(3)
	a = p.runner.attack
	check("heavy standing: still the Bell Strike", a == p.bell_strike, a.display_name if a else "none")
	await wait_attack_end()

	# The chain: high diagonal, low sweep, spinning slash.
	var poses := []
	var min_yaw := 0.0
	var arcs_before := arcs()
	var arc_peak := 0
	for k in 3:
		await tap(&"attack")
		await f(3)
		poses.append(String(p.runner.attack.pose) if p.runner.attack else "none")
		for i in 40:
			min_yaw = minf(min_yaw, visual.rotation.y)
			arc_peak = maxi(arc_peak, arcs() - arcs_before)
			if p.runner.can_chain():
				break
			await f(1)
	await wait_attack_end()
	check("chain shapes: swing, sweep, spin", poses == ["swing", "sweep", "spin"], str(poses))
	check("the spin turns the body a full circle", min_yaw < -5.5, "%.2f rad" % min_yaw)
	check("the model faces forward again after", absf(visual.rotation.y) < 0.01 and absf(visual.position.y) < 0.01)
	check("each stroke leaves a crescent", arc_peak >= 3, "%d crescents" % arc_peak)
	print("FAILS: ", fails)
	quit()
