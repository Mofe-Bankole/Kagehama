## Pause menu. Run: godot --headless --path . -s res://tests/pause_test.gd
extends SceneTree

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await process_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await f(3)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await f(3)


func _run() -> void:
	var scene: Node = load("res://world/nanashi/nanashi_gameplay.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.get_node("TangMoment").done = true
	await f(10)
	var menu: PauseMenu = scene.find_children("*", "PauseMenu", true, false)[0]
	await key(KEY_ESCAPE)
	check("Esc pauses and shows the menu", paused and menu.is_open())
	var focused := root.get_viewport().gui_get_focus_owner() as Button
	check("RESUME has focus", focused != null and focused.text == "RESUME")
	await key(KEY_ESCAPE)
	check("Esc again resumes", not paused and not menu.is_open())
	await key(KEY_ESCAPE)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	var panel: ControlsPanel = menu.find_children("*", "ControlsPanel", true, false)[0]
	check("CONTROLS shows the controls while paused", paused and panel.visible)
	await key(KEY_ESCAPE)
	check("Esc closes the controls, stays paused", paused and not panel.visible and menu.is_open())
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 10000 and (current_scene == null or current_scene.scene_file_path != "res://ui/main_menu.tscn"):
		await process_frame
	check("RETURN TO MAIN MENU goes to the menu, unpaused", current_scene != null and current_scene.scene_file_path == "res://ui/main_menu.tscn" and not paused)
	# Not during a cinematic.
	scene = load("res://world/estate/warden_arena.tscn").instantiate()
	root.add_child(scene)
	current_scene.queue_free()
	current_scene = scene
	await f(10)
	menu = scene.find_children("*", "PauseMenu", true, false)[0]
	await key(KEY_ESCAPE)
	check("during the intro, Esc does not pause", not paused and not menu.is_open())
	print("FAILS: ", fails)
	quit()
