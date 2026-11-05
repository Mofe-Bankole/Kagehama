## Full Bell Warden fight played by a scripted "skilled player" that reads
## every tell. Proves the encounter can be won start to finish with the real
## AI choosing attacks. Runs the game at 3x speed. Run:
## godot --headless --path . -s res://tests/warden_fight_test.gd
extends SceneTree

const SPEED := 3.0
const LIMIT_GAME_SECONDS := 420.0

var p: Player
var w: BellWarden
var clock := 0.0
var phase_two_at := -1.0
var finale_at := -1.0
var ended_at := -1.0
var last_pattern: AttackPattern
var stats := {"deflects": 0, "blocks": 0, "hits_taken": 0, "counters": 0, "evades": 0, "deaths": 0, "toll_deflects": 0, "answering_cuts": 0, "patterns": {}}


func _initialize() -> void:
	_run.call_deferred()


func f(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var scene: Node = load("res://world/estate/warden_arena.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.get_node("Player")
	w = scene.get_node("BellWarden")
	var game := root.get_node("Game")
	var intro_node := root.get_tree().get_first_node_in_group(&"warden_intro")
	if intro_node:
		await physics_frame
		await physics_frame
		intro_node.skip()

	game.base_time_scale = SPEED
	Engine.time_scale = SPEED
	w.guard.attack_resolved.connect(_on_outcome)
	w.guard.resolved.connect(func(h: Hit, o): if OS.get_environment("WDBG") != "": print("  t=%5.1f P%d %-28s -> %-7s hp %5.1f/%d posture %5.1f/%d bonus %.0f" % [clock * SPEED, w.phase, h.attack.display_name, Guard.Outcome.keys()[o], w.health.hp, w.health.max_hp, w.posture.value, w.posture.max_posture, h.bonus_posture]))
	p.health.died.connect(func(): stats.deaths += 1)
	var events := root.get_node("Events")
	events.boss_phase_changed.connect(func(_ph, _t, _s): phase_two_at = clock)
	# Only the final rite counts (the phase change is a cinematic too).
	events.cinematic_started.connect(func(): if w.defeated: finale_at = clock)
	events.cinematic_ended.connect(func(): if w.defeated: ended_at = clock)
	await f(10)
	var real_start := Time.get_ticks_msec()

	var handled: AttackData = null
	var handled_t := 99.0
	var guarding := false
	var frames := 0
	while clock < LIMIT_GAME_SECONDS and ended_at < 0.0:
		await f(1)
		frames += 1
		clock += 1.0 / Engine.physics_ticks_per_second
		if w._pattern and w._pattern != last_pattern:
			stats.patterns[w._pattern.display_name] = stats.patterns.get(w._pattern.display_name, 0) + 1
		last_pattern = w._pattern
		if p.get_state_name() == &"Cinematic" or p.health.is_dead:
			_release_all()
			guarding = false
			continue
		if w.state == EnemyBase.Mode.IDLE or not p.lock_on.target:
			p.lock_on._set_target(w)
		var r := w.runner
		var dist := p.global_position.distance_to(w.global_position)
		# Track a new swing.
		if r.is_running() and (r.attack != handled or r.time < handled_t):
			if r.attack != handled:
				handled = null
		handled_t = r.time if r.is_running() else 99.0
		var a: AttackData = r.attack if r.is_running() else null
		# Projectiles in flight.
		var proj: Projectile = null
		for n in scene.get_children():
			if n is Projectile:
				proj = n
		if proj:
			var gap := proj.global_position.distance_to(p.global_position + Vector3.UP * 1.1)
			if proj.attack.perfect_only:
				if gap <= 0.35 + proj.speed * 0.07 and not guarding:
					Input.action_press(&"guard")
					guarding = true
			elif proj.attack.undeflectable:
				if gap <= 4.0:
					_dodge(Vector3.RIGHT)
			elif not guarding:
				Input.action_press(&"guard")
				guarding = true
			continue
		if a and handled == null and r.phase == AttackRunner.Phase.STARTUP and not a.no_hit and a.projectile_speed <= 0.0:
			var remaining := a.startup - r.time
			if a.is_grab or a.undeflectable:
				if remaining <= 0.1:
					handled = a
					_release_guard()
					guarding = false
					_dodge(Vector3.BACK)
			elif a.is_thrust:
				if remaining <= 0.09:
					handled = a
					_release_guard()
					guarding = false
					_dodge(Vector3.FORWARD)
			elif remaining <= 0.1:
				handled = a
				Input.action_release(&"guard")
				await f(1)
				Input.action_press(&"guard")
				guarding = true
		if not r.is_running() and guarding:
			Input.action_release(&"guard")
			guarding = false
		# Openings.
		var open := w.state in [EnemyBase.Mode.RECOIL, EnemyBase.Mode.RECOVER, EnemyBase.Mode.BROKEN, EnemyBase.Mode.STAGGER]
		if open:
			_release_guard()
			guarding = false
			if dist > 2.0:
				Input.action_press(&"move_forward")
			else:
				Input.action_release(&"move_forward")
				if p.get_state_name() != &"Attack":
					if p.is_ringing() and w.state != EnemyBase.Mode.BROKEN:
						stats.answering_cuts += 1
						await _tap(&"heavy_attack")
					else:
						await _tap(&"attack")
		elif not r.is_running():
			# Close distance so the bow doesn't dominate.
			if dist > 3.2:
				Input.action_press(&"move_forward")
			else:
				Input.action_release(&"move_forward")
	_release_all()
	Engine.time_scale = 1.0
	game.base_time_scale = 1.0
	print("physics-frame clock: phase two at %.0f s, rite at %.0f s, over at %.0f s | real %.0f s at %.0fx" % [phase_two_at, finale_at, ended_at, (Time.get_ticks_msec() - real_start) / 1000.0, SPEED])
	print("player deaths %d | deflects %d (toll %d) | blocks %d | step-in counters %d | hits taken %d | answering cuts %d" % [stats.deaths, stats.deflects, stats.toll_deflects, stats.blocks, stats.counters, stats.hits_taken, stats.answering_cuts])
	print("patterns seen: ", stats.patterns)
	var won := ended_at > 0.0 and w.defeated and w.state == EnemyBase.Mode.DEAD
	print(("PASS" if won else "FAIL") + " a skilled player defeats the Bell Warden through both phases and the rite")
	print("FAILS: ", 0 if won else 1)
	quit()


func _on_outcome(h: Hit, o: Guard.Outcome) -> void:
	match o:
		Guard.Outcome.DEFLECT:
			stats.deflects += 1
			if h.attack.perfect_only:
				stats.toll_deflects += 1
		Guard.Outcome.BLOCK:
			stats.blocks += 1
		Guard.Outcome.HIT:
			stats.hits_taken += 1
		Guard.Outcome.COUNTER:
			stats.counters += 1
		Guard.Outcome.EVADE:
			stats.evades += 1


func _dodge(dir: Vector3) -> void:
	var action: StringName = {Vector3.FORWARD: &"move_forward", Vector3.BACK: &"move_back", Vector3.RIGHT: &"move_right"}[dir]
	Input.action_press(action)
	await _tap(&"dodge")
	Input.action_release(action)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await f(2)
	Input.action_release(action)


func _release_guard() -> void:
	Input.action_release(&"guard")


func _release_all() -> void:
	for a in [&"guard", &"attack", &"heavy_attack", &"dodge", &"move_forward", &"move_back", &"move_right"]:
		Input.action_release(a)
