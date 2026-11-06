class_name Player
extends CharacterBody3D
## The player fighter. States decide intent; this script owns movement,
## the input buffer and reactions to combat outcomes.
## (Movement moves into a shared Motor component when enemies arrive in M3.)

const INPUT_BUFFER := 0.15
## A light attack started this soon after the previous chain hit continues the chain.
const CHAIN_GRACE := 0.3
## Attacks snap to face the nearest enemy within this range.
const SOFT_TARGET_RANGE := 4.0
## Centre-to-centre distance for a finisher (about 0.8 m between bodies).
const FINISHER_RANGE := 1.7
## Stagger after one of our attacks is deflected.
const RECOIL_TIME := 0.45

## Movement modes (m/s). Slow walk plays the walk clip at its natural rate;
## walk is the default; run needs the run control.
@export var slow_walk_speed: float = 1.05
@export var walk_speed: float = 1.6
@export var sprint_speed: float = 5.0
## Stick tilt below this walks slowly (analog slow walk).
@export var slow_tilt: float = 0.55
## m/s^2. High values make starts and stops crisp (7.5 m/s stops in 0.09 s).
@export var acceleration: float = 60.0
@export var deceleration: float = 80.0
## Exponential turn rate; higher is snappier.
@export var turn_speed: float = 14.0

@export_group("Combat")
@export var guard_walk_speed: float = 1.1
@export var dodge_speed: float = 10.0
@export var dodge_duration: float = 0.4
@export var dodge_iframes: float = 0.2
@export var light_chain: Array[AttackData] = [
	preload("res://combat/data/player_light_1.tres"),
	preload("res://combat/data/player_light_2.tres"),
	preload("res://combat/data/player_light_3.tres"),
]
@export var finisher_attack: AttackData = preload("res://combat/data/player_finisher.tres")
@export_group("Techniques")
## Heavy: committed overhead; landing it restores some of your own posture.
@export var bell_strike: AttackData = preload("res://combat/data/player_bell_strike.tres")
## Attack during or just after a dodge: a lunging gap-closer.
@export var shadow_step: AttackData = preload("res://combat/data/player_shadow_step.tres")
## Heavy while Yoin rings: iai cut that releases the ring at 1.5x bonus.
@export var answering_cut: AttackData = preload("res://combat/data/player_answering_cut.tres")
## Attack while running: a low lunging sweep.
@export var running_slash: AttackData = preload("res://combat/data/player_running_slash.tres")
## Heavy while running: a leap into a vertical crescent.
@export var falling_crescent: AttackData = preload("res://combat/data/player_falling_crescent.tres")

@export_group("Gourd")
## Omiki gourd [Proposed name]: one heal item, three charges (canon).
@export var gourd_charges_max: int = 3
@export var gourd_heal: float = 40.0
## Seconds into the drink at which the health returns.
@export var gourd_drink_at: float = 0.65
@export var gourd_duration: float = 1.1

var gourd_charges: int = 3

## A dodge's last moment and the attack that follows it become a Shadow Step.
const SHADOW_STEP_GRACE := 0.2
## A dodge toward an enemy within this cone (dot) and range is a Step-In.
const STEP_IN_DOT := 0.6
const STEP_IN_RANGE := 6.0

## Set by the gamepad sprint toggle (L3); cleared when the player stops.
var sprint_latched: bool = false
## Game-time clock (respects hit stop).
var clock: float = 0.0
## Index into light_chain of the current/last chain hit, -1 for none.
var chain_index: int = -1
var last_attack_end: float = -INF
## Remaining stagger time, read by the Stagger state.
var stagger_remaining: float = 0.0
## Set by a cinematic director: walk here (slowly) while in the Cinematic state.
var cinematic_target: Variant = null
## A technique queued for the Attack state (cleared when it starts).
var pending_attack: AttackData
var last_dodge_end: float = -INF

var _buffered: StringName = &""
var _was_down: Dictionary = {}
var _buffered_at: float = -INF
var _spawn: Vector3

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var state_machine: StateMachine = $StateMachine
@onready var camera_rig: CameraRig = $CameraRig
@onready var health: Health = $Health
@onready var posture: Posture = $Posture
@onready var guard: Guard = $Guard
@onready var runner: AttackRunner = $AttackRunner
@onready var lock_on: LockOn = $LockOn
@onready var blade_slot: BladeSlot = $BladeSlot


func _ready() -> void:
	_spawn = global_position
	guard.resolved.connect(_on_defended)
	guard.attack_resolved.connect(_on_attack_resolved)
	posture.broken.connect(_on_posture_broken)
	health.died.connect(_on_died)
	var events := get_node(^"/root/Events")
	events.cinematic_started.connect(_on_cinematic_started)
	events.cinematic_ended.connect(func() -> void:
		_buffered = &""
		state_machine.transition_to(&"Idle"))


func _physics_process(delta: float) -> void:
	clock += delta
	_read_presses()
	if not is_on_floor():
		velocity.y -= _gravity * delta
	state_machine.physics_update(delta)
	move_and_slide()


## Movement mode from input: &"slow", &"walk" or &"run".
func get_move_mode() -> StringName:
	if sprint_latched or Input.is_action_pressed(&"sprint"):
		return &"run"
	var tilt := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length()
	if Input.is_action_pressed(&"slow_walk") or tilt < slow_tilt:
		return &"slow"
	return &"walk"


func speed_for_mode(mode: StringName) -> float:
	match mode:
		&"run":
			return sprint_speed
		&"slow":
			return slow_walk_speed
	return walk_speed


## Camera-relative movement direction from the Input Map, length 0..1.
func get_move_direction() -> Vector3:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input == Vector2.ZERO:
		return Vector3.ZERO
	return camera_rig.get_yaw_basis() * Vector3(input.x, 0.0, input.y)


func move(direction: Vector3, speed: float, delta: float) -> void:
	var target := direction * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if target.length() >= horizontal.length() else deceleration
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func face(direction: Vector3, delta: float) -> void:
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


const _ANIM_STATES := {&"Idle": &"idle", &"Move": &"move", &"Attack": &"attack", &"Guarding": &"guard",
		&"Dodge": &"dodge", &"Stagger": &"hit", &"Broken": &"broken", &"Dead": &"dead", &"Cinematic": &"cinematic", &"Heal": &"heal"}


## For the character animator (read-only view of gameplay state).
func get_anim_state() -> StringName:
	return _ANIM_STATES.get(get_state_name(), &"idle")


## Sword-ready stance: locked on, a living enemy within 9 m, or mid-exchange.
func is_combat_ready() -> bool:
	if lock_on.target != null or get_anim_state() in [&"attack", &"guard", &"hit"]:
		return true
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy and enemy.call(&"is_targetable") and global_position.distance_to(enemy.global_position) <= 9.0:
			return true
	return false


func get_state_name() -> StringName:
	return state_machine.current.name if state_machine.current else &""


## Buffers each fresh press exactly once, whether the engine reports it as
## just_pressed or only as a pressed edge (and catches sub-frame taps).
func _read_presses() -> void:
	for action: StringName in [&"attack", &"heavy_attack", &"dodge", &"guard", &"heal"]:
		var down := Input.is_action_pressed(action)
		var was_down: bool = _was_down.get(action, false)
		var fresh := (down or Input.is_action_just_pressed(action)) and not was_down
		if fresh:
			_buffered = action
			_buffered_at = clock
		_was_down[action] = down or fresh


func forward() -> Vector3:
	return -global_basis.z


func face_point(point: Vector3) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		rotation.y = atan2(-dir.x, -dir.z)


# --- Input buffer -----------------------------------------------------------

## True (and clears the buffer) if `action` was pressed within INPUT_BUFFER.
func consume(action: StringName) -> bool:
	if _buffered == action and clock - _buffered_at <= INPUT_BUFFER:
		_buffered = &""
		return true
	return false


func has_buffered(action: StringName) -> bool:
	return _buffered == action and clock - _buffered_at <= INPUT_BUFFER


## Seconds since a buffered guard press (consumes it), or INF if none.
func take_guard_press_age() -> float:
	if has_buffered(&"guard"):
		var age := clock - _buffered_at
		_buffered = &""
		return age
	return INF


## The action state to enter from Idle/Move, or &"" to stay.
func pick_action_state() -> StringName:
	if consume(&"dodge"):
		return &"Dodge"
	if consume(&"heal") and can_heal(true):
		return &"Heal"
	if has_buffered(&"guard") or Input.is_action_pressed(&"guard"):
		return &"Guarding"
	if queue_heavy():
		return &"Attack"
	if consume(&"attack"):
		if clock - last_dodge_end <= SHADOW_STEP_GRACE:
			pending_attack = shadow_step
		elif is_running():
			pending_attack = running_slash
		return &"Attack"
	return &""


## Whether the gourd can be used now; optionally tells the HUD why not.
func can_heal(report: bool = false) -> bool:
	var reason := ""
	if health.is_dead or posture.is_broken or get_state_name() in [&"Cinematic", &"Dead", &"Heal", &"Attack", &"Broken"]:
		reason = "busy"
	elif gourd_charges <= 0:
		reason = "empty"
	elif health.hp >= health.max_hp:
		reason = "whole"
	if reason != "" and report:
		get_node(^"/root/Events").heal_refused.emit(reason)
	return reason == ""


## Refill at a rest point (and on respawn).
func refill_gourd() -> bool:
	if gourd_charges >= gourd_charges_max:
		return false
	gourd_charges = gourd_charges_max
	return true


## Consumes a buffered heavy press and queues the right technique.
func queue_heavy() -> bool:
	if not consume(&"heavy_attack"):
		return false
	if is_ringing():
		pending_attack = answering_cut
	elif is_running():
		pending_attack = falling_crescent
	else:
		pending_attack = bell_strike
	return true


## Running flat out (the run input held and moving at speed).
func is_running() -> bool:
	return get_move_mode() == &"run" and Vector2(velocity.x, velocity.z).length() > 3.0


func is_ringing() -> bool:
	return blade_slot.ability != null and blade_slot.ability.posture_bonus() > 0.0


# --- Targeting ----------------------------------------------------------------

## The locked target if any, else the nearest living enemy within SOFT_TARGET_RANGE.
func find_target() -> Node3D:
	if lock_on.target:
		return lock_on.target
	var best: Node3D = null
	var best_dist := SOFT_TARGET_RANGE
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not enemy.call(&"is_targetable"):
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best = enemy
			best_dist = dist
	return best


# --- Combat reactions -----------------------------------------------------------

func _on_defended(hit: Hit, outcome: Guard.Outcome) -> void:
	match outcome:
		Guard.Outcome.HIT:
			camera_rig.shake(0.12)
			_stagger(hit.attack.hit_stun)
		Guard.Outcome.BLOCK:
			camera_rig.shake(0.05)
		Guard.Outcome.DEFLECT:
			camera_rig.shake(0.08)
		Guard.Outcome.COUNTER:
			camera_rig.shake(0.16)
			if get_state_name() == &"Dodge":
				state_machine.transition_to(&"Idle")


func _on_attack_resolved(_hit: Hit, outcome: Guard.Outcome) -> void:
	match outcome:
		Guard.Outcome.DEFLECT:
			camera_rig.shake(0.06)
			_stagger(RECOIL_TIME)
		Guard.Outcome.HIT:
			camera_rig.shake(0.04)


func _stagger(duration: float) -> void:
	if health.is_dead or posture.is_broken or get_state_name() == &"Cinematic":
		return
	stagger_remaining = maxf(stagger_remaining, duration)
	state_machine.transition_to(&"Stagger")


## A scripted sequence starts. If it caught the player dead (a last-moment
## trade with a boss), the victory stands: restore them first.
func _on_cinematic_started() -> void:
	if health.is_dead:
		health.reset()
		posture.reset()
	state_machine.transition_to(&"Cinematic")


func _on_posture_broken() -> void:
	if not health.is_dead:
		state_machine.transition_to(&"Broken")


func _on_died() -> void:
	state_machine.transition_to(&"Dead")
	# Looked up by path so headless test scripts (-s) can compile this file.
	get_node(^"/root/Events").player_died.emit()


## True while locked on and not sprinting: face the target and strafe.
func is_strafing() -> bool:
	return lock_on.target != null and not (sprint_latched or Input.is_action_pressed(&"sprint"))


## Turns smoothly toward a world point.
func face_toward(point: Vector3, delta: float) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		face(dir.normalized(), delta)


## Placeholder death loop until checkpoints exist (M3).
func respawn() -> void:
	lock_on.release()
	health.reset()
	posture.reset()
	gourd_charges = gourd_charges_max
	global_position = _spawn
	velocity = Vector3.ZERO
	get_node(^"/root/Events").player_respawned.emit()
