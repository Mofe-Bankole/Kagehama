class_name TrainingEnemy
extends CharacterBody3D
## Scripted training opponent for the combat prototype. Uses the same combat
## components as the player. Faces the player and attacks on a fixed rhythm;
## every Nth attack is an undeflectable grab. While idle it sometimes
## deflects the player's attacks. Replaced by enemy_base + retainer in M3.

enum Mode { IDLE, ATTACK, RECOIL, STAGGER, BROKEN, DEAD }

const STAGGER_TIME := 0.25
const TELL_SLASH := Color(1.0, 0.6, 0.15)
const TELL_GRAB := Color(1.0, 0.0, 0.0)

@export var display_name: String = "Training Opponent"
@export var slash: AttackData = preload("res://combat/data/enemy_slash.tres")
@export var grab: AttackData = preload("res://combat/data/enemy_grab.tres")
@export var attack_interval: float = 2.0
@export var attack_range: float = 2.4
## Every Nth attack is the grab. 6, so five deflects in a row can break posture.
@export var grab_every: int = 6
@export var turn_speed: float = 6.0
@export var recoil_time: float = 0.6
@export var respawn_delay: float = 3.0

var state: Mode = Mode.IDLE

var _timer: float = 0.0
var _cooldown: float = 1.5
var _attack_count: int = 0
var _spawn: Transform3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _body_mat: StandardMaterial3D
var _flash_time: float = 0.0

@onready var health: Health = $Health
@onready var posture: Posture = $Posture
@onready var guard: Guard = $Guard
@onready var runner: AttackRunner = $AttackRunner
@onready var _body: MeshInstance3D = $Body
@onready var _prompt: Label3D = $FinisherPrompt
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	_spawn = global_transform
	_body_mat = (_body.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	_body_mat.emission_enabled = true
	_body_mat.emission = Color.BLACK
	_body.material_override = _body_mat
	guard.resolved.connect(_on_defended)
	guard.attack_resolved.connect(_on_attack_resolved)
	posture.broken.connect(_on_posture_broken)
	posture.recovered.connect(_on_posture_recovered)
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	guard.ai_can_guard = state == Mode.IDLE
	# Fixed rhythm: the cooldown runs through recoil and stagger too.
	if state != Mode.BROKEN and state != Mode.DEAD:
		_cooldown -= delta
	match state:
		Mode.IDLE:
			_brake()
			_face_player(delta, turn_speed)
			if _cooldown <= 0.0 and _player_in_range():
				_start_attack()
		Mode.ATTACK:
			runner.update(delta)
			var lunge := -global_basis.z * runner.lunge_speed()
			velocity.x = lunge.x
			velocity.z = lunge.z
			if runner.phase == AttackRunner.Phase.STARTUP:
				_face_player(delta, 3.0)
			if not runner.is_running():
				state = Mode.IDLE
		Mode.RECOIL, Mode.STAGGER:
			_brake()
			_timer -= delta
			if _timer <= 0.0:
				state = Mode.IDLE
		Mode.BROKEN:
			_brake()
		Mode.DEAD:
			_timer -= delta
			if _timer <= 0.0:
				_respawn()
	_update_tint(delta)
	move_and_slide()


func is_targetable() -> bool:
	return state != Mode.DEAD


func is_finishable() -> bool:
	return state == Mode.BROKEN


func get_debug_text() -> String:
	return "%s  hp %d  posture %d/%d" % [Mode.keys()[state], health.hp, posture.value, posture.max_posture]


func _start_attack() -> void:
	_attack_count += 1
	var attack := grab if _attack_count % grab_every == 0 else slash
	runner.start(attack)
	state = Mode.ATTACK
	_cooldown = attack_interval
	if attack.is_grab:
		CombatFx.play(self, &"warn", 2.0)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _player_in_range() -> bool:
	var player := _player()
	if player == null or (player as Player).health.is_dead:
		return false
	return global_position.distance_to(player.global_position) <= attack_range


func _face_player(delta: float, rate: float) -> void:
	var player := _player()
	if player == null:
		return
	var dir := player.global_position - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-rate * delta))


func _brake() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


## Telegraph tint during startup (orange = deflectable, red = grab),
## white flash when hit.
func _update_tint(delta: float) -> void:
	_flash_time = maxf(_flash_time - delta, 0.0)
	var color := Color.BLACK
	if _flash_time > 0.0:
		color = Color(1, 1, 1) * 0.8
	elif state == Mode.ATTACK and runner.phase == AttackRunner.Phase.STARTUP:
		var t := runner.phase_progress()
		if runner.attack.is_grab:
			color = TELL_GRAB * (0.6 + 0.4 * absf(sin(t * TAU * 2.0)))
		else:
			color = TELL_SLASH * (0.15 + 0.6 * t)
	elif state == Mode.BROKEN:
		color = Color(0.9, 0.75, 0.2) * 0.5
	_body_mat.emission = color


func _on_defended(_hit: Hit, outcome: Guard.Outcome) -> void:
	if outcome != Guard.Outcome.HIT:
		return
	_flash_time = 0.1
	# Attacks have hyper-armour; only an idle enemy flinches.
	if state == Mode.IDLE:
		state = Mode.STAGGER
		_timer = STAGGER_TIME


func _on_attack_resolved(_hit: Hit, outcome: Guard.Outcome) -> void:
	if outcome in [Guard.Outcome.DEFLECT, Guard.Outcome.COUNTER] and state == Mode.ATTACK:
		runner.cancel()
		state = Mode.RECOIL
		_timer = recoil_time


func _on_posture_broken() -> void:
	if state == Mode.DEAD:
		return
	runner.cancel()
	state = Mode.BROKEN
	_prompt.visible = true


func _on_posture_recovered() -> void:
	_prompt.visible = false
	if state == Mode.BROKEN:
		state = Mode.IDLE
		_cooldown = 0.8


func _on_died() -> void:
	runner.cancel()
	state = Mode.DEAD
	_timer = respawn_delay
	_prompt.visible = false
	visible = false
	_shape.set_deferred(&"disabled", true)
	_hurtbox.set_deferred(&"monitorable", false)


func _respawn() -> void:
	global_transform = _spawn
	health.reset()
	posture.reset()
	visible = true
	_shape.set_deferred(&"disabled", false)
	_hurtbox.set_deferred(&"monitorable", true)
	_attack_count = 0
	_cooldown = 1.5
	state = Mode.IDLE
