## The Fallen Estate gate level. Run:
## godot --headless --path . -s res://tests/estate_test.gd
extends SceneTree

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


func wait_scene(path: String, limit: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		if current_scene and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


func _run() -> void:
	var village: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	check("the village path leads to the estate gate", village.get_node("PathToEstate").target_scene == "res://world/estate/estate_gate.tscn")
	village.free()
	change_scene_to_file("res://world/estate/estate_gate.tscn")
	await wait_scene("res://world/estate/estate_gate.tscn", 10.0)
	await f(10)
	var scene := current_scene
	var p: Player = scene.get_node("Player")
	var retainers := scene.find_children("Retainer*", "CharacterBody3D", false, false)
	check("two Corrupted Retainers hold the corridor", retainers.size() == 2, str(retainers.size()))
	for r in retainers:
		r.process_mode = Node.PROCESS_MODE_DISABLED
	# Walk by the game's own cinematic walk (real physics, real colliders).
	p.slow_walk_speed = 4.0
	p.state_machine.transition_to(&"Cinematic")
	# Walls hold: push east and west across broken stretches.
	for target in [Vector3(12, 0, 8.5), Vector3(-12, 0, 13), Vector3(12, 0, -8.5)]:
		p.global_position = Vector3(0, 0.1, target.z)
		await f(3)
		p.cinematic_target = target
		await f(150)
		check("the corridor wall holds near z=%.0f" % target.z, absf(p.global_position.x) < 4.0 and absf(p.global_position.x) > 2.5, "x %.2f" % p.global_position.x)
	# Out through the front gate is open ground (the way back to the village).
	p.global_position = Vector3(0, 0.1, 22)
	await f(3)
	p.cinematic_target = Vector3(0, 0, 32)
	await f(150)
	check("the front gate is open", p.global_position.z > 26.5, "z %.1f" % p.global_position.z)
	# The inner gate leads on to the courtyard.
	p.global_position = Vector3(0, 0.1, -13)
	await f(3)
	p.cinematic_target = Vector3(0, 0, -25)
	check("the inner gate opens on the bell courtyard", await wait_scene("res://world/estate/warden_arena.tscn", 10.0))
	print("FAILS: ", fails)
	quit()
