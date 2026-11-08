## Headless test: the guard is a head block. The blade lies roughly flat
## across the face, in front of it, and clear of the body. Run:
## godot --headless --path . -s res://tests/guard_pose_test.gd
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


func measure(who: String, body: Node3D, sword: Node3D, sk: Skeleton3D) -> void:
	var fwd := sk.global_basis.z.normalized()  # characters face +Z in skeleton space
	var blade := sword.global_basis.y.normalized()
	var aabb := (sword as MeshInstance3D).get_aabb()
	var tip := sword.global_transform * Vector3(0, aabb.end.y, 0)
	var base := sword.global_transform * Vector3(0, 0, 0)
	var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
	var chest := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Chest")).origin
	var tilt := rad_to_deg(asin(clampf(blade.y, -1, 1)))
	var across := rad_to_deg(acos(clampf(absf(blade.dot(fwd)), 0, 1)))
	var mid := (tip + base) * 0.5
	var front := (mid - head).dot(fwd)
	var dy := mid.y - head.y
	# Clearance: blade samples vs a capsule down the body axis (head to hips).
	var hips := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	var worst := INF
	for i in 21:
		var pt := base.lerp(tip, i / 20.0)
		var seg := Geometry3D.get_closest_point_to_segment(pt, hips, head)
		worst = minf(worst, pt.distance_to(seg))
	print("%s: tilt %.1f deg, across %.1f deg, front %.2f m, height vs head %.2f m, body clearance %.2f m" % [who, tilt, across, front, dy, worst])
	check(who + " blade near horizontal", absf(tilt) < 15.0, "%.1f" % tilt)
	check(who + " blade across the face", across > 70.0, "%.1f" % across)
	check(who + " blade in front of the face", front > 0.2, "%.2f" % front)
	check(who + " blade at face height", absf(dy) < 0.25, "%.2f" % dy)
	check(who + " blade clear of the body", worst > 0.15, "%.2f" % worst)


func _run() -> void:
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var p: Player = scene.get_node("Player")
	scene.get_node("Retainer").process_mode = Node.PROCESS_MODE_DISABLED
	await f(30)
	Input.action_press(&"guard")
	await f(40)
	var sk: Skeleton3D = p.get_node("Visual/Akitsune/Model/Samurai_metarig/GeneralSkeleton")
	measure("player", p.get_node("Visual/Akitsune"), p.get_node("Visual/Akitsune/RightHand/Grip/Katana"), sk)
	Input.action_release(&"guard")
	print("FAILS: ", fails)
	quit()
