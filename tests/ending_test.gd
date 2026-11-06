## The ending path: rite -> Sheathe Yoin -> Memory Echo -> ending card -> menu.
## Also PLAY -> opening card -> village. Run:
## godot --headless --path . -s res://tests/ending_test.gd
## SHOTS=1 SHOT_DIR=... (windowed) saves frames from the Echo.
extends SceneTree

var fails := 0
var subs: Array = []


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


func wait_scene(path: String, limit: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		if current_scene and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


func _run() -> void:
	var events := root.get_node("Events")
	events.subtitle.connect(func(sp, t, _d): subs.append(sp + ": " + t))
	# PLAY goes through the opening card to the village.
	change_scene_to_file("res://ui/main_menu.tscn")
	await secs(1.0)
	current_scene.call("_on_play")
	check("PLAY shows the opening card", await wait_scene("res://ui/opening_card.tscn", 5.0))
	var card := current_scene
	await secs(3.0)
	var shown: Array = []
	for l: Label in card.find_children("*", "Label", true, false):
		if l.modulate.a > 0.5:
			shown.append(l.text)
	check("its first canon line fades in", shown.has("In Kagehama, the dead were rung away."), str(shown))
	check("then the village", await wait_scene("res://world/nanashi/nanashi_gameplay.tscn", 30.0))

	# The arena, through to the end.
	change_scene_to_file("res://world/estate/warden_arena.tscn")
	await wait_scene("res://world/estate/warden_arena.tscn", 10.0)
	await f(3)
	var scene := current_scene
	get_first_node_in_group(&"warden_intro").skip()
	await f(5)
	var w: BellWarden = scene.get_node("BellWarden")
	var p: Player = scene.get_node("Player")
	var echo: Node = scene.get_node("WardenEcho")
	w.global_position = p.global_position + Vector3(0, 0, -2.5)
	w.health.damage(999)
	await secs(5.5)
	w.health.damage(999)
	for i in 1200:
		if w.state == EnemyBase.Mode.DEAD:
			break
		await f(1)
	await f(10)
	check("after the rite, the Warden rests", w.state == EnemyBase.Mode.DEAD)
	p.global_position = w.global_position + w.global_basis * Vector3(0, 0, -1.8)
	await f(5)
	check("the prompt appears near him: Sheathe Yoin", echo.get("_prompt").visible and echo.get("_prompt").text.begins_with("Sheathe Yoin"))
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await f(2)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await f(5)
	check("sheathing Yoin starts the Echo", echo.playing and p.get_state_name() == &"Cinematic")
	var shots := OS.get_environment("SHOTS") != ""
	var marks := [2.0, 5.0, 9.0, 14.0, 20.0, 23.5, 27.0, 31.0]
	var t0 := Time.get_ticks_msec()
	var k := 0
	while current_scene == scene and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
		if shots and k < marks.size() and (Time.get_ticks_msec() - t0) / 1000.0 >= marks[k]:
			root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/echo_%d.png" % k)
			k += 1
	var want := ["THE LORD: Stop it.", "THE BELL WARDEN: My lord, the pact—", "THE LORD: I said stop it. Akitsune.", "AKITSUNE: My lord…", "THE LORD: She is all I have left. Do not let it take her.", "AKITSUNE: I knew what I did.", "AKITSUNE: I never asked who it was for."]
	var tail := subs.slice(subs.size() - want.size())
	check("the Echo's canon lines, in order", tail == want, str(tail))
	check("then the ending card", await wait_scene("res://ui/ending_card.tscn", 5.0))
	check("and back to the main menu", await wait_scene("res://ui/main_menu.tscn", 45.0))
	print("FAILS: ", fails)
	quit()
