## Skipping: one press asks, a second skips, on cards and cinematics, with
## each key a player is likely to try. Run:
## godot --headless --path . -s res://tests/skip_test.gd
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


func wait_scene(path: String, limit: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		if current_scene and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


func _run() -> void:
	for k in [KEY_ESCAPE, KEY_E, KEY_ENTER, KEY_SPACE]:
		change_scene_to_file("res://ui/opening_card.tscn")
		await wait_scene("res://ui/opening_card.tscn", 5.0)
		await f(10)
		await key(k)
		await f(20)
		var still := current_scene.scene_file_path == "res://ui/opening_card.tscn"
		await key(k)
		check("opening card: %s twice skips (once does not)" % OS.get_keycode_string(k), still and await wait_scene("res://world/nanashi/nanashi_gameplay.tscn", 20.0))
	await f(10)
	var scene := current_scene
	var tang: Node = scene.get_node("TangMoment")
	var p: Player = scene.get_node("Player")
	p.global_position = scene.get_node("Retainer").global_position + Vector3(0, 0, 15.0)
	await f(10)
	check("tang moment playing", tang.playing)
	await key(KEY_ESCAPE)
	await f(5)
	check("tang: one Esc does not skip", tang.playing)
	await key(KEY_ESCAPE)
	await f(5)
	check("tang: a second Esc skips, control returns", not tang.playing and p.get_state_name() != &"Cinematic")
	print("FAILS: ", fails)
	quit()
