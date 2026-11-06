## The tang moment in Nanashi Village. Run:
## godot --headless --path . -s res://tests/tang_test.gd
## SHOTS=1 SHOT_DIR=... (windowed) saves frames.
extends SceneTree

var fails := 0
var subs: Array = []
var cards: Array = []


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


func _run() -> void:
	var events := root.get_node("Events")
	events.subtitle.connect(func(_s, t, _d): subs.append(t))
	events.title_card.connect(func(t, s): cards.append(t + " " + s))
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await f(10)
	var p: Player = scene.get_node("Player")
	var r: EnemyBase = scene.get_node("Retainer")
	var tang: Node = scene.get_node("TangMoment")
	var carrier: Node = p.get_node("Visual/Akitsune/SwordCarrier")
	check("not on arrival", not tang.playing and not tang.done)
	p.global_position = r.global_position + Vector3(0, 0, 15.5)
	await f(5)
	check("plays on first sight of the Retainer", tang.playing and p.get_state_name() == &"Cinematic")
	var r0 := r.global_position
	check("the Retainer is untouchable while it plays", r.state == EnemyBase.Mode.INTRO and r.guard.invulnerable and not r.is_targetable())
	var shots := OS.get_environment("SHOTS") != ""
	var marks := [1.0, 2.6, 4.2, 6.0, 8.6]
	var t0 := Time.get_ticks_msec()
	var k := 0
	while tang.playing and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		if shots and k < marks.size() and (Time.get_ticks_msec() - t0) / 1000.0 >= marks[k]:
			root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/tang_%d.png" % k)
			k += 1
	check("he walked toward Akitsune and stopped short", r.global_position.distance_to(r0) > 4.0 and r.global_position.distance_to(p.global_position) > 5.0, "moved %.1f, now %.1f m away" % [r.global_position.distance_to(r0), r.global_position.distance_to(p.global_position)])
	check("canon lines", subs == ["The smith's name is gone.", "…Sayo."], str(subs))
	check("Yoin's title card", cards.size() == 1 and cards[0].begins_with("余韻"), str(cards))
	await f(5)
	check("then control returns, Yoin drawn, the Retainer moves", not tang.playing and p.get_state_name() != &"Cinematic" and carrier.drawn and r.state != EnemyBase.Mode.INTRO and not r.guard.invulnerable and p.camera_rig.get_camera().current)
	p.global_position = r.global_position + Vector3(0, 0, 30)
	await f(5)
	p.global_position = r.global_position + Vector3(0, 0, 15)
	await f(5)
	check("only once", not tang.playing)
	print("FAILS: ", fails)
	quit()
