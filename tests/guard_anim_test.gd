## Headless test: guarding must not play the looking-around idle, and must
## return to the right clip on release. Run:
## godot --headless --path . -s res://tests/guard_anim_test.gd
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


func head_drift(sk: Skeleton3D, frames: int) -> float:
	var head := sk.find_bone("Head")
	var first := sk.get_bone_global_pose(head).basis.get_rotation_quaternion()
	var worst := 0.0
	for i in frames:
		await f(1)
		var q := sk.get_bone_global_pose(head).basis.get_rotation_quaternion()
		worst = maxf(worst, rad_to_deg(first.angle_to(q)))
	return worst


func _run() -> void:
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var p: Player = scene.get_node("Player")
	scene.get_node("Retainer").process_mode = Node.PROCESS_MODE_DISABLED
	var ap: AnimationPlayer = p.get_node("Visual/Akitsune/AnimationPlayer")
	var sk: Skeleton3D = p.get_node("Visual/Akitsune/Model/Samurai_metarig/GeneralSkeleton")
	await f(30)
	Input.action_press(&"guard")
	await f(20)
	var clip := ap.current_animation
	var drift := await head_drift(sk, 180)
	check("guarding does not play the looking-around idle", clip != &"idle", "clip=%s" % clip)
	check("head holds still while guarding (3 s)", drift < 6.0, "%.1f deg" % drift)
	Input.action_press(&"move_right")
	await f(30)
	var moving_clip := ap.current_animation
	Input.action_release(&"move_right")
	check("moving while guarding uses guard locomotion", moving_clip == &"guard_walk", "clip=%s" % moving_clip)
	Input.action_release(&"guard")
	await f(30)
	check("release returns to a non-guard clip", ap.current_animation in [&"idle", &"stance"], "clip=%s" % ap.current_animation)
	# Locked on.
	p.lock_on._set_target(scene.get_node("Retainer"))
	Input.action_press(&"guard")
	await f(20)
	check("guarding while locked uses the stance", ap.current_animation == &"stance", "clip=%s" % ap.current_animation)
	Input.action_release(&"guard")
	print("FAILS: ", fails)
	quit()
