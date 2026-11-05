## Headless Yoin resonance test. Run:
## godot --headless --path . -s res://tests/yoin_test.gd
extends SceneTree

var p: Player
var e: TrainingEnemy
var fails := 0
var ended: Array = []
var started: Array = []


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await physics_frame


func check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))
	if not ok:
		fails += 1


func reset() -> void:
	for a in [&"guard", &"attack", &"dodge"]:
		Input.action_release(a)
	await f(3)
	p.respawn()
	p.state_machine.transition_to(&"Idle")
	p.blade_slot.silenced = false
	p.global_position = Vector3(0, 0, 4.0)
	e.call("_respawn")
	e.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 2.0))
	e.guard.ai_deflect_chance = 0.0
	e.grab_every = 99
	e.attack_interval = 2.0
	e._cooldown = 0.3
	await f(10)
	ended.clear()
	started.clear()


## Waits for the enemy's next slash and perfectly deflects it.
func deflect_next() -> bool:
	for i in 400:
		var r := e.runner
		if r.phase == AttackRunner.Phase.STARTUP and r.attack.startup - r.time <= 0.08:
			break
		await f(1)
	Input.action_press(&"guard")
	for i in 60:
		await f(1)
		if not started.is_empty():
			break
	Input.action_release(&"guard")
	await f(2)
	return not started.is_empty()


func strike() -> float:
	var before := e.posture.value
	Input.action_press(&"attack")
	await f(2)
	Input.action_release(&"attack")
	await f(25)
	return e.posture.value - before


func _run() -> void:
	var scene: Node = load("res://tests/m1_combat.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	e = scene.get_node("TrainingEnemy")
	p.blade_slot.resonance_started.connect(func(s): started.append(s))
	p.blade_slot.resonance_ended.connect(func(r): ended.append(r))
	await f(10)
	var sfx := AudioServer.get_bus_index(&"SFX")
	check("audio buses exist", sfx >= 0 and AudioServer.get_bus_index(&"Blade") >= 0)

	# Baseline: an unresonated strike on a recoiling enemy.
	await reset()
	var first := await deflect_next()
	if not first:
		print("  (baseline deflect missed its window; retrying)")
		await reset()
		first = await deflect_next()
	await f(100)  # let the ring fade (hit stop slows game time briefly)
	var faded := ended.duplicate()
	e.state = TrainingEnemy.Mode.RECOIL
	e._timer = 1.0
	var plain := await strike()
	check("ring fades by itself after 1.2 s", faded == [&"faded"], str(faded))

	# Resonated strike right after a perfect deflect.
	await reset()
	var rang := await deflect_next()
	await f(8)  # the duck ramps in over 0.08 s of real time
	var duck := AudioServer.get_bus_volume_db(sfx)
	check("perfect deflect starts the ring, storing the slash's posture", rang and started == [22.0], str(started))
	check("the rest of the mix dips while ringing", duck < -3.0, "SFX bus %.1f dB" % duck)
	var resonant := await strike()
	check("resonant strike deals more posture damage", resonant >= plain + 20.0, "%.1f vs %.1f" % [resonant, plain])
	check("landing the strike releases the ring", ended == [&"released"], str(ended))
	await f(30)
	check("mix restored after the ring", AudioServer.get_bus_volume_db(sfx) > -0.5, "%.1f dB" % AudioServer.get_bus_volume_db(sfx))

	# Whiff ends it.
	await reset()
	await deflect_next()
	e.global_position = Vector3(0, 0, -6)
	await f(2)
	await strike()
	check("whiffing ends the ring", ended == [&"whiff"], str(ended))

	# Being hit ends it.
	await reset()
	await deflect_next()
	p.guard.resolve(Hit.new(e, e.guard, e.slash))
	await f(2)
	check("being hit ends the ring", ended == [&"hit"], str(ended))

	# Silenced: deflect still works, no ring.
	await reset()
	p.blade_slot.silence(4.0)
	var outcomes: Array = []
	var cb := func(_h, o): outcomes.append(o)
	e.guard.attack_resolved.connect(cb)
	await deflect_next()
	e.guard.attack_resolved.disconnect(cb)
	check("silenced: deflect still works but no ring", outcomes == [Guard.Outcome.DEFLECT] and started.is_empty(), "%s started=%s" % [outcomes, started])
	await f(250)
	check("silence wears off after 4 s", not p.blade_slot.silenced)

	# Grabs never start a ring (undeflectable).
	await reset()
	e._attack_count = 98
	e.grab_every = 99
	Input.action_press(&"guard")
	await f(150)
	Input.action_release(&"guard")
	check("grab gives no resonance", started.is_empty(), str(started))

	print("FAILS: ", fails)
	quit()
