## Headless movement-mode test: slow walk / walk / run for the player and
## enemies, clip choice, and foot-slide ratio (ground speed vs. clip stride
## at its playback rate; 1.0 = feet planted). Run:
## godot --headless --path . -s res://tests/movement_test.gd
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


func sample(body: CharacterBody3D, animator: CharacterAnimator) -> Dictionary:
	var ap := animator.anim_player
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var clip := ap.current_animation
	var stride := animator._stride(&"run" if clip == &"run" else &"walk")
	var ratio := speed / maxf(stride * ap.speed_scale * ap.get_playing_speed() / maxf(ap.speed_scale, 0.001), 0.001)
	return {"speed": speed, "clip": clip, "ratio": ratio, "caution": animator.pose.caution}


func _run() -> void:
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.get_node("TangMoment").done = true  # covered by tang_test
	var p: Player = scene.get_node("Player")
	var e: EnemyBase = scene.get_node("Retainer")
	e.process_mode = Node.PROCESS_MODE_DISABLED
	var anim: CharacterAnimator = p.get_node("CharacterAnimator")
	await f(20)

	for spec in [["slow walk (Ctrl)", [&"move_forward", &"slow_walk"], 1.05], ["walk (default)", [&"move_forward"], 1.6], ["run (Shift)", [&"move_forward", &"sprint"], 5.0]]:
		p.global_position = Vector3(0, 0, 30)
		await f(5)
		for a in spec[1]:
			Input.action_press(a)
		await f(60)
		var s := sample(p, anim)
		for a in spec[1]:
			Input.action_release(a)
		var want_clip := &"run" if spec[2] > 3.0 else &"walk"
		check("player %s: %.2f m/s on '%s', slide ratio %.2f" % [spec[0], s.speed, s.clip, s.ratio],
				absf(s.speed - spec[2]) < 0.1 and s.clip == want_clip and absf(s.ratio - 1.0) < 0.08)
		if spec[2] < 1.2:
			check("slow walk is cautious (lean, hand near the hilt)", s.caution > 0.9, "caution %.2f" % s.caution)
		await f(30)
	# Analog stick: light tilt walks slowly.
	Input.action_press(&"move_forward", 0.4)
	await f(60)
	var tilt := sample(p, anim)
	Input.action_release(&"move_forward")
	check("light stick tilt walks slowly", absf(tilt.speed - 1.05) < 0.1, "%.2f m/s" % tilt.speed)
	await f(40)
	var idle := anim.anim_player.current_animation
	check("releasing input returns to idle", Vector2(p.velocity.x, p.velocity.z).length() < 0.05 and idle in [&"idle", &"stance"], str(idle))

	# Retainer: cautious circling and walking approach, matched to its stride.
	e.process_mode = Node.PROCESS_MODE_INHERIT
	var ea: CharacterAnimator = e.get_node("CharacterAnimator")
	p.global_position = Vector3(0, 0, 1.5)
	e.global_position = Vector3(0, 0, -1.6)
	e._enter_circle()
	e._cooldown = 99.0
	await f(60)
	var circ := sample(e, ea)
	check("retainer circles at a slow walk, feet planted", circ.speed < 1.2 and circ.clip == &"guard_walk" and absf(circ.ratio - 1.0) < 0.1, "%.2f m/s %s ratio %.2f" % [circ.speed, circ.clip, circ.ratio])
	p.global_position = Vector3(0, 0, 14)
	e.global_position = Vector3(0, 0, -2)
	e._pattern = e.data.patterns[0]
	e.state = EnemyBase.Mode.APPROACH
	await f(40)
	var run := sample(e, ea)
	check("retainer runs to close a long gap", run.clip == &"run" and absf(run.ratio - 1.0) < 0.1, "%.2f m/s %s ratio %.2f" % [run.speed, run.clip, run.ratio])
	print("FAILS: ", fails)
	quit()
