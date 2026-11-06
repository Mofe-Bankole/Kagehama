## Headless test of the Bell Warden's introduction cinematic. Run:
## godot --headless --path . -s res://tests/intro_test.gd
## SHOTS=1 SHOT_DIR=... (windowed) saves a frame per shot.
extends SceneTree

var fails := 0
var subs: Array = []
var starts := 0
var ends := 0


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


func press_interact(hold: float = 1.0) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	await secs(hold)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func _run() -> void:
	var events := root.get_node("Events")
	events.subtitle.connect(func(_s, t, _d): subs.append(t))
	events.cinematic_started.connect(func(): starts += 1)
	events.cinematic_ended.connect(func(): ends += 1)
	var scene: Node = load("res://world/estate/warden_arena.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var p: Player = scene.get_node("Player")
	var w: BellWarden = scene.get_node("BellWarden")
	var intro: Node = scene.get_node("WardenIntro")
	var arms: Node = w.get_node("Visual/WardenVisual/Arms")
	var carrier: Node = p.get_node("Visual/Akitsune/SwordCarrier")
	var hud: Node = scene.get_node("HUD")
	await f(5)

	check("the introduction starts on arrival", intro.playing and starts == 1)
	check("Akitsune is locked and protected", p.get_state_name() == &"Cinematic" and p.guard.invulnerable)
	check("the Warden waits, untouchable and untargetable, weapons sheathed",
			w.state == EnemyBase.Mode.INTRO and w.guard.invulnerable and not w.is_targetable() and arms.current_set == &"sheathed")
	check("letterbox on, gameplay HUD hidden", hud.get("_cinematic") == true)
	var shots := OS.get_environment("SHOTS") != ""
	var marks := [1.5, 5.0, 8.4, 10.5, 13.6, 16.0, 18.4, 19.6]
	var t0 := Time.get_ticks_msec()
	var i := 0
	while intro.playing and Time.get_ticks_msec() - t0 < 30000:
		await physics_frame
		if shots and i < marks.size() and (Time.get_ticks_msec() - t0) / 1000.0 >= marks[i]:
			root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/intro_%d.png" % i)
			i += 1
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	check("plays through (%.1f s)" % took, not intro.playing and ends == 1 and took > 15.0)
	var want := ["The hour is late. Everything is owed.", "You carry an unrung soul, oath-breaker. I will collect it.", "You'll have to take it."]
	check("canon lines, in order", subs == want, str(subs))
	check("Akitsune walked in and drew Yoin", p.global_position.z < 7.5 and carrier.drawn, "z %.1f drawn %s" % [p.global_position.z, carrier.drawn])
	await f(10)
	check("the Warden drew Wasurene and the fight begins", arms.current_set == &"katana" and w._engaged and w.state != EnemyBase.Mode.INTRO and not w.guard.invulnerable)
	check("control and the gameplay camera return", p.get_state_name() != &"Cinematic" and p.camera_rig.get_camera().current and not p.guard.invulnerable)

	# Every time: after a death, the introduction plays again.
	w.health.damage(999)
	await f(3)
	var trans_cine: bool = p.get_state_name() == &"Cinematic" and scene.get_node("CinematicCamera").current
	await secs(5.0)
	var phase2: bool = w.phase == 2 and p.get_state_name() != &"Cinematic" and p.camera_rig.get_camera().current
	check("the phase 2 change is a cinematic, then play resumes", trans_cine and phase2, "cine %s after %s" % [trans_cine, phase2])
	# Count only introductions from here (the transition had its own cinematic).
	starts = 1
	ends = 1
	p.health.damage(999)
	for k in 400:
		if starts == 2:
			break
		await f(1)
	await f(3)
	check("after the player dies it plays again, from The Guardian", starts == 2 and intro.playing and phase2 and w.phase == 1 and w.bars_left == 2 and w.state == EnemyBase.Mode.INTRO, "starts %d phase %d" % [starts, w.phase])

	# One press only asks; a second press skips.
	await secs(1.0)
	await press_interact(0.15)
	await f(5)
	check("one press of E does not skip (asks to confirm)", intro.playing)
	await press_interact(0.15)
	await f(5)
	check("a second press skips it", not intro.playing and ends == 2)
	check("after a skip: both blades drawn, positions set", carrier.drawn and arms.current_set == &"katana" and p.global_position.distance_to(scene.get_node("PlayerMark").global_position) < 0.5)
	await f(30)
	check("after a skip the Warden fights and can be hurt", w.state != EnemyBase.Mode.INTRO and w._engaged and w.is_targetable() and w.health.hp == w.health.max_hp)
	check("after a skip the gameplay camera is live", p.camera_rig.get_camera().current and p.get_state_name() != &"Cinematic")
	# Skip on the very first frame of a replay.
	intro.play()
	await f(1)
	intro.skip()
	await f(10)
	check("an instant skip is still clean", not intro.playing and w.state != EnemyBase.Mode.INTRO and p.get_state_name() != &"Cinematic" and starts == 3 and ends == 3)
	print("FAILS: ", fails)
	quit()
