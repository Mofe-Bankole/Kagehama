## Boots the configured main scene (as a fresh launch does) and drives the
## menu with keyboard and gamepad events. Run:
## godot --headless --path . -s res://tests/menu_test.gd
## Set SHOTS=1 (windowed) to save screenshots to $SHOT_DIR.
extends SceneTree

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await process_frame


func secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await process_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


func shot(n: String) -> void:
	if OS.get_environment("SHOTS") != "":
		await f(2)
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/menu_" + n + ".png")


func action(a: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = true
	Input.parse_input_event(ev)
	await f(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await f(2)


func pad(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	Input.parse_input_event(ev)
	await f(2)
	var up := ev.duplicate() as InputEventJoypadButton
	up.pressed = false
	Input.parse_input_event(up)
	await f(2)


func _run() -> void:
	var boot: String = ProjectSettings.get_setting("application/run/main_scene")
	check("boot scene is the main menu", boot == "res://ui/main_menu.tscn", boot)
	change_scene_to_file(boot)
	await secs(2.0)
	var menu := current_scene
	var buttons: Array = []
	for b: Button in menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			buttons.append(b.text)
	check("options: PLAY, CONTROLS, CREDITS", buttons == ["PLAY", "CONTROLS", "CREDITS"], str(buttons))
	var focused := root.get_viewport().gui_get_focus_owner()
	check("PLAY has focus on boot", focused is Button and focused.text == "PLAY")
	await shot("main")
	await action(&"ui_down")
	focused = root.get_viewport().gui_get_focus_owner()
	check("down moves focus to CONTROLS (keyboard)", focused and focused.text == "CONTROLS")
	await pad(JOY_BUTTON_A)
	await f(5)
	check("A on CONTROLS shows the controls", menu.get("_controls").visible)
	await shot("controls")
	await pad(JOY_BUTTON_B)
	await f(5)
	focused = root.get_viewport().gui_get_focus_owner()
	check("B closes them, CONTROLS focused", not menu.get("_controls").visible and focused and focused.text == "CONTROLS")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	focused = root.get_viewport().gui_get_focus_owner()
	check("d-pad wraps focus back to PLAY (gamepad)", focused and focused.text == "PLAY")
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	await f(5)
	var credits_open: bool = menu.get("_credits").visible
	check("A on CREDITS opens the credits", credits_open)
	await shot("credits")
	await pad(JOY_BUTTON_B)
	await f(5)
	focused = root.get_viewport().gui_get_focus_owner()
	check("B returns to the menu with CREDITS focused", not menu.get("_credits").visible and focused and focused.text == "CREDITS")
	await action(&"ui_down")
	await action(&"ui_accept")
	var t0 := Time.get_ticks_msec()
	var saw_card := false
	while Time.get_ticks_msec() - t0 < 40000 and (current_scene == null or current_scene.scene_file_path != "res://world/nanashi/nanashi_gameplay.tscn"):
		if current_scene and current_scene.scene_file_path == "res://ui/opening_card.tscn":
			saw_card = true
		await process_frame
	await f(10)
	check("PLAY plays the opening card first", saw_card)
	var scene := current_scene
	check("PLAY enters the village", scene != null and scene.scene_file_path == "res://world/nanashi/nanashi_gameplay.tscn", scene.scene_file_path if scene else "none")
	var player := scene.get_node_or_null("Player") as Player if scene else null
	check("the player starts at the village entrance, healthy, gourd full", player != null and player.global_position.z > 50.0 and player.health.hp == player.health.max_hp and player.gourd_charges == 3)
	check("no boss encounter is active", get_nodes_in_group(&"boss_music").is_empty() and scene.find_children("*", "BellWarden", true, false).is_empty())
	check("no menu UI or audio left behind", not is_instance_valid(menu) and Engine.time_scale == 1.0)
	await shot("after_play")
	print("FAILS: ", fails)
	quit()
