class_name EnemyBase
extends CharacterBody3D
## Shared enemy: the player's combat components plus an AI loop driven by
## EnemyData. Circles at mid range, picks a weighted AttackPattern, closes
## in and commits to it. The Bell Warden will extend this.

enum Mode { IDLE, CIRCLE, APPROACH, ATTACK, RECOVER, RECOIL, STAGGER, BROKEN, DEAD, TRANSITION, FINALE, INTRO }

const TELL_COLOR := Color(1.0, 0.5, 0.12)
const GRAB_COLOR := Color(1.0, 0.0, 0.0)
const GLINT_COLOR := Color(1.0, 0.95, 0.8)
const THRUST_COLOR := Color(0.55, 0.75, 1.0)
const TOLL_COLOR := Color(0.85, 0.6, 0.25)
## Mesh names treated as blades (glint on the steel surface only).
const BLADE_NAMES: Array[StringName] = [&"Sword", &"Kaatna", &"Katana", &"Wasurene", &"Tanto"]
## The last part of every wind-up glints: "now".
const GLINT_TIME := 0.12
const HIT_MEMORY := 1.5

@export var data: EnemyData
## Seconds before a dead enemy stands up again. Negative: stays dead until
## the player respawns.
@export var respawn_delay: float = -1.0

var state: Mode = Mode.IDLE
var display_name: String = ""

var _pattern: AttackPattern
var _step: int = 0
var _timer: float = 0.0
var _cooldown: float = 1.0
var _circle_dir: float = 1.0
var _circle_flip: float = 2.0
var _player_guard_time: float = 0.0
var _player_retreat_time: float = 0.0
var _recent_hits: int = 0
var _hit_memory: float = 0.0
var _last_phase: AttackRunner.Phase = AttackRunner.Phase.NONE
var _spawn: Transform3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _body_mats: Array[BaseMaterial3D] = []
var _blade_mats: Array[BaseMaterial3D] = []
var _flash: float = 0.0

@onready var health: Health = $Health
@onready var posture: Posture = $Posture
@onready var guard: Guard = $Guard
@onready var runner: AttackRunner = $AttackRunner
@onready var _visual: Node3D = $Visual
@onready var _prompt: Label3D = $FinisherPrompt
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	_spawn = global_transform
	display_name = data.display_name
	health.max_hp = data.max_hp
	health.reset()
	posture.max_posture = data.max_posture
	posture.regen_delay = data.posture_regen_delay
	posture.regen_rate = data.posture_regen_rate
	guard.ai_deflect_chance = data.deflect_chance
	guard.ai_block_chance = data.block_chance
	_collect_tint_materials()
	guard.resolved.connect(_on_defended)
	guard.attack_resolved.connect(_on_attack_resolved)
	posture.broken.connect(_on_posture_broken)
	posture.recovered.connect(_on_posture_recovered)
	health.died.connect(_on_died)
	runner.active_started.connect(_on_active_started)
	# Looked up by path so headless test scripts (-s) can compile this file.
	get_node(^"/root/Events").player_respawned.connect(reset)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var player := _player()
	_update_awareness(player, delta)
	match state:
		Mode.IDLE:
			_brake()
			if _alive(player) and _distance(player) <= data.alert_range:
				_enter_circle()
		Mode.CIRCLE:
			if not _alive(player):
				state = Mode.IDLE
			else:
				_face(player, data.turn_speed, delta)
				_circle(player, delta)
				_cooldown -= delta
				if _cooldown <= 0.0:
					_pattern = _choose_pattern()
					state = Mode.APPROACH
		Mode.APPROACH:
			if not _alive(player):
				state = Mode.IDLE
			else:
				_face(player, data.turn_speed, delta)
				var d := _distance(player)
				if d <= _pattern.max_range:
					_start_pattern()
				else:
					var far := data.run_speed > 0.0 and d > data.run_distance
					_move_toward(player, data.run_speed if far else data.move_speed)
		Mode.ATTACK:
			_update_attack(player, delta)
		Mode.RECOVER, Mode.RECOIL, Mode.STAGGER:
			_brake()
			_timer -= delta
			if _timer <= 0.0:
				_enter_circle()
		Mode.BROKEN:
			_brake()
		Mode.TRANSITION, Mode.FINALE, Mode.INTRO:
			_brake()
			if state == Mode.INTRO and scripted_walk_to is Vector3:
				_walk_toward(scripted_walk_to, delta)
			_scripted_update(delta)
		Mode.DEAD:
			_brake()
			if respawn_delay >= 0.0:
				_timer -= delta
				if _timer <= 0.0:
					reset()
	guard.ai_can_guard = state in [Mode.IDLE, Mode.CIRCLE, Mode.APPROACH, Mode.STAGGER]
	guard.damage_scale = data.attacking_damage_scale if state == Mode.ATTACK else 1.0
	_update_tint(delta)
	move_and_slide()


func is_targetable() -> bool:
	return state != Mode.DEAD and state != Mode.FINALE and state != Mode.INTRO


func is_finishable() -> bool:
	return state == Mode.BROKEN


## For the character animator (read-only view of gameplay state).
func get_anim_state() -> StringName:
	match state:
		Mode.DEAD:
			return &"dead"
		Mode.BROKEN:
			return &"broken"
		Mode.ATTACK:
			return &"attack"
		Mode.RECOIL, Mode.STAGGER, Mode.TRANSITION:
			return &"hit"
		Mode.FINALE:
			return &"finale"
	return &"move"


func is_combat_ready() -> bool:
	return state != Mode.IDLE and state != Mode.DEAD


func get_debug_text() -> String:
	var step := ""
	if _pattern and state == Mode.ATTACK:
		step = " %s %d/%d" % [_pattern.display_name, _step + 1, _pattern.attacks.size()]
	return "%s%s  hp %d  posture %d/%d  deflect %.0f%%" % [Mode.keys()[state], step,
			health.hp, posture.value, posture.max_posture, guard.ai_deflect_chance * 100.0]


## Back to spawn, full health. Called when the player respawns.
func reset() -> void:
	runner.cancel()
	global_transform = _spawn
	velocity = Vector3.ZERO
	health.reset()
	posture.reset()
	_visual.rotation = Vector3.ZERO
	_visual.position = Vector3.ZERO
	_prompt.visible = false
	_shape.set_deferred(&"disabled", false)
	_hurtbox.set_deferred(&"monitorable", true)
	_recent_hits = 0
	_cooldown = 1.0
	state = Mode.IDLE


# --- Behaviour ------------------------------------------------------------------

func _enter_circle() -> void:
	state = Mode.CIRCLE
	_circle_flip = randf_range(1.5, 3.0)


func _choose_pattern() -> AttackPattern:
	var dist := _distance(_player()) if _player() else 0.0
	var weights: Array[float] = []
	var total := 0.0
	for p in data.patterns:
		var w := _pattern_weight(p, dist)
		weights.append(w)
		total += w
	if total <= 0.0:
		return data.patterns[0]
	var roll := randf() * total
	for i in data.patterns.size():
		roll -= weights[i]
		if roll <= 0.0:
			return data.patterns[i]
	return data.patterns[0]


## Weight of a pattern right now: gated by range, boosted against turtling
## and retreating. Subclasses may extend.
func _pattern_weight(p: AttackPattern, dist: float) -> float:
	if dist < p.min_range:
		return 0.0
	var w := p.weight
	if _player_guard_time >= data.turtle_time:
		w += p.turtle_weight
	if _player_retreat_time >= 1.0:
		w += p.retreat_weight
	return w


func _start_pattern() -> void:
	state = Mode.ATTACK
	_step = 0
	_start_step()


func _start_step() -> void:
	var attack := _pattern.attacks[_step]
	runner.start(attack)
	_last_phase = AttackRunner.Phase.STARTUP
	if attack.is_grab or (attack.undeflectable and not attack.no_hit):
		CombatFx.play(self, &"warn", 2.0)
	elif attack.is_thrust:
		CombatFx.play(self, &"thrust_warn", 0.0)
	_on_step_started(attack)


func _update_attack(player: Node3D, delta: float) -> void:
	runner.update(delta)
	var lunge := -global_basis.z * runner.lunge_speed()
	velocity.x = lunge.x
	velocity.z = lunge.z
	if runner.phase == AttackRunner.Phase.STARTUP and player:
		_face(player, data.attack_turn_speed, delta)
	if runner.phase == AttackRunner.Phase.ACTIVE and _last_phase != AttackRunner.Phase.ACTIVE \
			and not runner.attack.no_hit and runner.attack.projectile_speed <= 0.0:
		CombatFx.play(self, &"swing", -2.0)
	_last_phase = runner.phase
	if runner.is_running():
		return
	_step += 1
	if _step < _pattern.attacks.size():
		_start_step()
	else:
		_end_pattern(Mode.RECOVER, data.recover_time)


func _end_pattern(next: Mode, time: float) -> void:
	runner.cancel()
	_pattern = null
	state = next
	_timer = time
	_cooldown = randf_range(data.cooldown_min, data.cooldown_max)


func _circle(player: Node3D, delta: float) -> void:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var radial := to_player / maxf(dist, 0.01)
	var tangent := radial.cross(Vector3.UP) * _circle_dir
	var radial_speed := clampf((dist - data.circle_distance) * 2.0, -1.5, 1.5)
	var v := tangent * data.circle_speed + radial * radial_speed
	velocity.x = v.x
	velocity.z = v.z
	_circle_flip -= delta
	if _circle_flip <= 0.0 or is_on_wall():
		_circle_dir = -_circle_dir
		_circle_flip = randf_range(1.5, 3.0)


func _update_awareness(player: Node3D, delta: float) -> void:
	var p := player as Player
	if p and p.guard.guarding and _distance(p) <= 4.0:
		_player_guard_time += delta
	else:
		_player_guard_time = 0.0
	if p:
		var away := (p.global_position - global_position)
		away.y = 0.0
		var receding := p.velocity.dot(away.normalized()) > 1.5 and away.length() > 5.0
		_player_retreat_time = _player_retreat_time + delta if receding else maxf(_player_retreat_time - delta * 2.0, 0.0)
	_hit_memory -= delta
	if _hit_memory <= 0.0:
		_recent_hits = 0
	guard.ai_deflect_chance = minf(data.deflect_chance + _recent_hits * data.deflect_chance_per_hit,
			data.max_deflect_chance)


# --- Combat reactions ---------------------------------------------------------------

func _on_defended(_hit: Hit, outcome: Guard.Outcome) -> void:
	match outcome:
		Guard.Outcome.HIT:
			_flash = 0.1
			_recent_hits += 1
			_hit_memory = HIT_MEMORY
			# Attacks have hyper-armour. Otherwise only the first hit of a
			# flurry makes it flinch; after that it holds its guard (deflect
			# chance rises per hit) and counters when it deflects, so mashing
			# can't stun-lock it.
			if state in [Mode.IDLE, Mode.CIRCLE, Mode.APPROACH, Mode.RECOVER]:
				if _recent_hits == 1:
					state = Mode.STAGGER
					_timer = data.stagger_time
				elif state == Mode.RECOVER:
					_enter_circle()
		Guard.Outcome.DEFLECT:
			# Deflected the player's attack: counter immediately.
			_cooldown = 0.0


func _on_attack_resolved(_hit: Hit, outcome: Guard.Outcome) -> void:
	if state != Mode.ATTACK:
		return
	if outcome == Guard.Outcome.COUNTER:
		_end_pattern(Mode.RECOIL, data.recoil_time + 0.4)
	# A deflected combo hit doesn't stop the form; deflecting the last one does.
	elif outcome == Guard.Outcome.DEFLECT and _step == _pattern.attacks.size() - 1 \
			and _pattern.attacks[_step].projectile_speed <= 0.0:
		_end_pattern(Mode.RECOIL, data.recoil_time)


func _on_posture_broken() -> void:
	if state == Mode.DEAD:
		return
	runner.cancel()
	_pattern = null
	state = Mode.BROKEN
	_prompt.visible = true


func _on_posture_recovered() -> void:
	_prompt.visible = false
	if state == Mode.BROKEN:
		_enter_circle()
		_cooldown = 0.3


func _on_died() -> void:
	runner.cancel()
	_pattern = null
	state = Mode.DEAD
	_timer = respawn_delay
	_prompt.visible = false
	_shape.set_deferred(&"disabled", true)
	_hurtbox.set_deferred(&"monitorable", false)
	var tween := create_tween().set_parallel()
	tween.tween_property(_visual, "rotation:x", -PI * 0.5, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position:y", -0.3, 0.5)


# --- Subclass hooks -----------------------------------------------------------------

## A pattern step is starting (weapon switches, barks).
func _on_step_started(_attack: AttackData) -> void:
	pass


## An attack's active window opened (projectile attacks fire here).
func _on_active_started(_attack: AttackData) -> void:
	pass


## Per-frame update while in TRANSITION or FINALE.
## A cinematic director's walk target while in Mode.INTRO (null: stand).
var scripted_walk_to: Variant = null


func _walk_toward(target: Vector3, delta: float) -> void:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.3:
		scripted_walk_to = null
		return
	var dir := to.normalized()
	velocity.x = dir.x * data.move_speed
	velocity.z = dir.z * data.move_speed
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-data.turn_speed * delta))


func _scripted_update(_delta: float) -> void:
	pass


# --- Helpers ------------------------------------------------------------------------

func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _alive(player: Node3D) -> bool:
	return player != null and not (player as Player).health.is_dead


func _distance(node: Node3D) -> float:
	return global_position.distance_to(node.global_position)


func _face(node: Node3D, rate: float, delta: float) -> void:
	var dir := node.global_position - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-rate * delta))


func _move_toward(node: Node3D, speed: float) -> void:
	var dir := node.global_position - global_position
	dir.y = 0.0
	var v := dir.normalized() * speed
	velocity.x = v.x
	velocity.z = v.z


func _brake() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


## Telegraph tints go on whatever is visible under Visual: the capsule
## placeholder, or a character model (blade meshes get the glint).
func _collect_tint_materials() -> void:
	for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.is_in_group(&"no_tint"):
			continue
		var is_blade := mi.name in BLADE_NAMES
		# Blades glint on the steel surface only; bodies tint every surface.
		var surfaces := 1 if is_blade else mi.mesh.get_surface_count()
		for s in surfaces:
			var source := mi.get_active_material(s)
			if not (source is BaseMaterial3D):
				continue
			var mat := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
			mat.emission_enabled = true
			mat.emission = Color.BLACK
			mi.set_surface_override_material(s, mat)
			(_blade_mats if is_blade else _body_mats).append(mat)


## Wind-up tint (orange = deflect, red = grab), glint at the moment of
## impact, white flash when hit, gold while broken.
func _update_tint(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	var body := Color.BLACK
	var blade := Color.BLACK
	if _flash > 0.0:
		body = Color(0.8, 0.8, 0.8)
	elif state == Mode.ATTACK and runner.phase == AttackRunner.Phase.STARTUP:
		var attack := runner.attack
		var remaining := attack.startup - runner.time
		var t := runner.phase_progress()
		if attack.no_hit:
			pass
		elif attack.is_grab or attack.undeflectable:
			body = GRAB_COLOR * (0.6 + 0.4 * absf(sin(t * TAU * 2.0)))
			blade = body
		elif attack.perfect_only:
			body = TOLL_COLOR * (0.3 + 0.7 * absf(sin(t * TAU * 1.5)))
			blade = body
		elif attack.is_thrust:
			body = THRUST_COLOR * (0.2 + 0.7 * t)
			blade = GLINT_COLOR * 1.8 if remaining <= GLINT_TIME else THRUST_COLOR
		else:
			body = TELL_COLOR * (0.1 + 0.4 * t)
			blade = GLINT_COLOR * 1.5 if remaining <= GLINT_TIME else TELL_COLOR * (0.2 + 0.6 * t)
	elif state == Mode.BROKEN:
		body = Color(0.9, 0.75, 0.2) * 0.5
	for mat in _body_mats:
		mat.emission = body
	for mat in _blade_mats:
		mat.emission = blade
