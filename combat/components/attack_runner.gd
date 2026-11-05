class_name AttackRunner
extends Node
## Plays one AttackData: startup -> active (hitbox live) -> recovery.
## The fighter calls update() from its physics step.

enum Phase { NONE, STARTUP, ACTIVE, RECOVERY }

## The active window closed; connected is false for a whiff.
signal swing_ended(connected: bool)
## The active window opened (projectile attacks fire here).
signal active_started(attack: AttackData)

@export var hitbox: Hitbox

var attack: AttackData
var phase: Phase = Phase.NONE
var time: float = 0.0


func start(p_attack: AttackData) -> void:
	attack = p_attack
	time = 0.0
	phase = Phase.STARTUP
	hitbox.begin_swing(attack)


func cancel() -> void:
	if phase == Phase.NONE:
		return
	hitbox.end_swing()
	phase = Phase.NONE
	attack = null


func update(delta: float) -> void:
	if phase == Phase.NONE:
		return
	time += delta
	if phase == Phase.STARTUP and time >= attack.startup:
		phase = Phase.ACTIVE
		hitbox.active = not attack.no_hit and attack.projectile_speed <= 0.0
		active_started.emit(attack)
	if phase == Phase.ACTIVE and time >= attack.startup + attack.active:
		phase = Phase.RECOVERY
		hitbox.active = false
		if not attack.no_hit and attack.projectile_speed <= 0.0:
			swing_ended.emit(hitbox.struck_count() > 0)
	if phase == Phase.RECOVERY and time >= attack.total():
		cancel()


func is_running() -> bool:
	return phase != Phase.NONE


func can_chain() -> bool:
	return is_running() and time >= attack.chain_from


func can_cancel() -> bool:
	return is_running() and time >= attack.cancel_from


## Forward speed the attack applies during startup and active.
func lunge_speed() -> float:
	if phase != Phase.STARTUP and phase != Phase.ACTIVE:
		return 0.0
	return attack.lunge_distance / maxf(attack.startup + attack.active, 0.01)


## 0..1 progress through the current phase (for placeholder visuals).
func phase_progress() -> float:
	match phase:
		Phase.STARTUP:
			return clampf(time / maxf(attack.startup, 0.001), 0.0, 1.0)
		Phase.ACTIVE:
			return clampf((time - attack.startup) / maxf(attack.active, 0.001), 0.0, 1.0)
		Phase.RECOVERY:
			return clampf((time - attack.startup - attack.active) / maxf(attack.recovery, 0.001), 0.0, 1.0)
	return 0.0
