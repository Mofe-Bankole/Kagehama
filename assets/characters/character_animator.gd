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
## Optional gourd (healing item): travels hip -> left hand -> hip while drinking.
@export var gourd: Node3D
@export var gourd_hip: Node3D
@export var gourd_hand: Node3D
@export var holster: WeaponHolster
## Above this ground speed (m/s) the run clip plays; below it the walk clip.
@export var run_threshold: float = 2.3
## Below this, out of combat, the walk is a cautious slow walk.
@export var slow_threshold: float = 1.3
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
	guard.resolved.connect(_on_guard_resolved)


func _on_guard_resolved(_hit: Hit, outcome: Guard.Outcome) -> void:
	if outcome == Guard.Outcome.HIT:
		pose.hit_weight = 1.0
	elif outcome == Guard.Outcome.DEFLECT:
		pose.parry_kick = 1.0
	elif outcome == Guard.Outcome.BLOCK:
		pose.parry_kick = maxf(pose.parry_kick, 0.6)


func _process(delta: float) -> void:
	var state: StringName = fighter.call(&"get_anim_state")
	pose.hit_weight = move_toward(pose.hit_weight, 0.0, delta * 4.0)
	var in_combat: bool = fighter.call(&"is_combat_ready")
	pose.ready_weight = move_toward(pose.ready_weight, 1.0 if in_combat else 0.0, delta * 4.0)
	if state != _state:
		_enter(state)
	_update_carrier(state, in_combat, delta)
	_update_heal(state)
	var speed := Vector2(fighter.velocity.x, fighter.velocity.z).length()
	if state == &"cinematic":
		state = &"idle"
	if state == &"dead" or state == &"dodge" or state == &"finale":
		pose.caution = move_toward(pose.caution, 0.0, delta * 4.0)
		return
	var combat := state in [&"guard", &"attack", &"hit", &"broken"] or in_combat
	# Playback rate = ground speed / the clip's stride speed for this body,
	# so feet stay planted at every speed.
	if speed > run_threshold:
		_play(&"run", clampf(speed / _stride(&"run"), 0.6, 2.4))
	elif speed > 0.15:
		_play(&"guard_walk" if combat else &"walk", clampf(speed / _stride(&"walk"), 0.4, 2.2))
	else:
		_play(&"stance" if combat else idle_clip, 1.0)
	var cautious := not combat and speed > 0.15 and speed < slow_threshold
	pose.caution = move_toward(pose.caution, 1.0 if cautious else 0.0, delta * 3.0)


## Drinking from the gourd: reach to the hip, raise to the lips, return.
func _update_heal(state: StringName) -> void:
	if gourd == null:
		return
	var t: float = fighter.get_meta(&"heal_progress", 0.0) if state == &"heal" else 0.0
	pose.reach_tanto = clampf(t / 0.28, 0.0, 1.0) * (1.0 - clampf((t - 0.3) / 0.15, 0.0, 1.0)) if state == &"heal" else move_toward(pose.reach_tanto, 0.0, 0.1)
	pose.drink = clampf((t - 0.3) / 0.2, 0.0, 1.0) * (1.0 - clampf((t - 0.82) / 0.15, 0.0, 1.0))
	var want := gourd_hand if state == &"heal" and t >= 0.26 and t < 0.9 else gourd_hip
	if gourd.get_parent() != want and not holster.is_moving(gourd):
		holster.move(gourd, want, 0.16)


func _update_carrier(state: StringName, in_combat: bool, delta: float) -> void:
	if carrier == null:
		return
	# A cinematic directs the sword itself.
	if state == &"cinematic":
		_calm = 0.0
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
	# No swing with a sheathed blade: an attack completes any draw at once.
	if attack and attack.pose != &"iai" and carrier.has_method(&"ensure_in_hand"):
		carrier.ensure_in_hand()
	if attack != _last_attack:
		_last_attack = attack
		if attack and attack.pose == &"iai":
			carrier.iai()


## The clip's natural ground speed (m/s) on this body.
func _stride(clip: StringName) -> float:
	var lib := anim_player.get_animation_library(&"")
	var units: float = lib.get_meta(String(clip) + "_stride", 1.7 if clip == &"walk" else 4.6)
	var sk := pose.get_skeleton()
	var body := sk.motion_scale * sk.global_basis.get_scale().x if sk else 0.6
	return maxf(units * body, 0.1)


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
