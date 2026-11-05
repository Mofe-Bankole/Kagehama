class_name CharacterAnimator
extends Node
## Plays the character's clips from gameplay state. Reads the fighter
## (get_anim_state(), velocity) and its combat components; never writes
## them. Combat actions without clips are layered by CombatPoseModifier.
##
## Base-clip priority (highest first):
##   dead  -> no clip change (the body falls)
##   dodge -> roll section
##   guard, attack, hit, broken, or combat-ready -> stance / guard_walk / run
##   otherwise -> idle / walk / run
## The looking-around idle can therefore never play during a fight.

@export var fighter: CharacterBody3D
@export var anim_player: AnimationPlayer
@export var pose: CombatPoseModifier
## The node that tips over on death (left alone if the fighter animates its own).
@export var fall_root: Node3D
@export var animate_death: bool = true
## Optional: draws/sheathes the sword with the fight (sword_carrier.gd).
@export var carrier: Node
## Seconds of calm before the sword goes back in the saya.
@export var sheathe_delay: float = 2.5
## Clip for standing still out of combat. The Bell Warden uses "stance":
## he never idles or looks around.
@export var idle_clip: StringName = &"idle"
## Walk clip covers this speed at scale 1; run clip likewise.
@export var walk_clip_speed: float = 1.5
@export var run_clip_speed: float = 5.0
## Roll section of "falling to roll" used for the dodge.
@export var roll_start: float = 0.25
@export var roll_speed: float = 2.0

var _state: StringName = &""
var _clip: StringName = &""
var _fall_tween: Tween
var _calm: float = 0.0
var _last_attack: AttackData
var _last_phase: int = -1


func _ready() -> void:
	var guard := fighter.get_node(^"Guard") as Guard
	pose.runner = fighter.get_node(^"AttackRunner") as AttackRunner
	pose.guard = guard
	pose.posture = fighter.get_node(^"Posture") as Posture
	guard.resolved.connect(func(_h: Hit, o: Guard.Outcome) -> void:
		if o == Guard.Outcome.HIT:
			pose.hit_weight = 1.0)


func _process(delta: float) -> void:
	var state: StringName = fighter.call(&"get_anim_state")
	pose.hit_weight = move_toward(pose.hit_weight, 0.0, delta * 4.0)
	var in_combat: bool = fighter.call(&"is_combat_ready")
	pose.ready_weight = move_toward(pose.ready_weight, 1.0 if in_combat else 0.0, delta * 4.0)
	if state != _state:
		_enter(state)
	_update_carrier(state, in_combat, delta)
	var speed := Vector2(fighter.velocity.x, fighter.velocity.z).length()
	if state == &"dead" or state == &"dodge":
		return
	var combat := state in [&"guard", &"attack", &"hit", &"broken"] or in_combat
	if speed > 3.2:
		_play(&"run", clampf(speed / run_clip_speed, 0.8, 1.6))
	elif speed > 0.4:
		_play(&"guard_walk" if combat else &"walk", clampf(speed / walk_clip_speed, 0.7, 1.8))
	else:
		_play(&"stance" if combat else idle_clip, 1.0)


func _update_carrier(state: StringName, in_combat: bool, delta: float) -> void:
	if carrier == null:
		return
	var fighting := in_combat or state in [&"attack", &"guard", &"hit", &"broken", &"dodge"]
	_calm = 0.0 if fighting else _calm + delta
	if fighting and not carrier.drawn:
		carrier.set_drawn(true)
	elif _calm > sheathe_delay and carrier.drawn:
		carrier.set_drawn(false)
	# The iai cut flashes a crescent along its reach as it goes active.
	var phase := pose.runner.phase
	if phase != _last_phase:
		_last_phase = phase
		if phase == AttackRunner.Phase.ACTIVE and pose.runner.attack.pose == &"iai":
			var xf := fighter.global_transform
			xf.origin += Vector3.UP * 1.15
			xf.basis = xf.basis.rotated(xf.basis.z.normalized(), deg_to_rad(-12))
			CombatFx.arc(fighter.get_tree().current_scene, xf, Color(0.8, 0.9, 1.0, 0.9), 3.0)
	# Iai techniques snap the blade home and draw it on the cut.
	var attack := pose.runner.attack if pose.runner.is_running() else null
	if attack != _last_attack:
		_last_attack = attack
		if attack and attack.pose == &"iai":
			carrier.iai()


func _enter(state: StringName) -> void:
	var previous := _state
	_state = state
	if state == &"dodge":
		_clip = &"roll"
		anim_player.speed_scale = 1.0
		anim_player.play(&"roll", 0.05, roll_speed)
		anim_player.seek(roll_start, true)
	if animate_death and fall_root:
		if state == &"dead":
			_tween_fall(-PI * 0.45, -0.1)
		elif previous == &"dead":
			_tween_fall(0.0, 0.0)


func _play(clip: StringName, speed: float) -> void:
	anim_player.speed_scale = speed
	if clip == _clip:
		return
	_clip = clip
	anim_player.play(clip, 0.2, 1.0)


func _tween_fall(angle: float, drop: float) -> void:
	if _fall_tween:
		_fall_tween.kill()
	_fall_tween = create_tween().set_parallel()
	var time := 0.6 if angle != 0.0 else 0.01
	_fall_tween.tween_property(fall_root, "rotation:x", angle, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.tween_property(fall_root, "position:y", drop, time)
