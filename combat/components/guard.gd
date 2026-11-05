class_name Guard
extends Node
## The one hit resolver. Every hit on this fighter goes through resolve(),
## which decides DEFLECT, BLOCK, HIT or EVADE and applies the consequences.

enum Outcome { HIT, BLOCK, DEFLECT, EVADE, COUNTER }

## This fighter was attacked.
signal resolved(hit: Hit, outcome: Outcome)
## This fighter's own attack connected with someone.
signal attack_resolved(hit: Hit, outcome: Outcome)

const DEFLECT_WINDOW := 0.15
const SPAM_DEFLECT_WINDOW := 0.08
## More presses than this within SPAM_PERIOD shrinks the deflect window.
const SPAM_PRESSES := 2
const SPAM_PERIOD := 1.0
const DEFLECT_DEFENDER_POSTURE := 0.25
const DEFLECT_ATTACKER_POSTURE := 0.5
## Extra posture a Step-In counter deals on top of the thrust's own value.
const COUNTER_POSTURE := 20.0

@export var health: Health
@export var posture: Posture
## Posture damage scale for clean hits. Blocks take 100%.
@export var hit_posture_scale: float = 0.5
## AI only: chance to deflect a deflectable hit while ai_can_guard is true.
@export_range(0.0, 1.0) var ai_deflect_chance: float = 0.0
## AI only: chance to block (posture damage, no HP) when it doesn't deflect.
@export_range(0.0, 1.0) var ai_block_chance: float = 0.0

var guarding: bool = false
## Bonus posture damage our outgoing hits carry (set by BladeSlot).
var posture_bonus: float = 0.0
## Scales HP and posture damage from clean hits (armour while an enemy attacks).
var damage_scale: float = 1.0
var invulnerable: bool = false
## Set by the dodge while it moves toward the attacker: thrusts are countered.
var step_in: bool = false
var ai_can_guard: bool = false

var _clock: float = 0.0
var _pressed_at: float = -INF
var _presses: Array[float] = []


func _physics_process(delta: float) -> void:
	_clock += delta


## press_age: seconds since the guard button was pressed (INF if guard was
## just held through, which gives no deflect window).
func start_guarding(press_age: float) -> void:
	guarding = true
	if is_inf(press_age):
		_pressed_at = -INF
		return
	_pressed_at = _clock - press_age
	_presses.append(_pressed_at)
	while not _presses.is_empty() and _clock - _presses[0] > SPAM_PERIOD:
		_presses.pop_front()


func stop_guarding() -> void:
	guarding = false


func deflect_window() -> float:
	return SPAM_DEFLECT_WINDOW if _presses.size() > SPAM_PRESSES else DEFLECT_WINDOW


func resolve(hit: Hit) -> Outcome:
	if health.is_dead:
		return Outcome.EVADE
	var outcome := Outcome.HIT
	if invulnerable and step_in and hit.attack.is_thrust:
		outcome = Outcome.COUNTER
	elif invulnerable:
		outcome = Outcome.EVADE
	elif hit.attack.undeflectable or posture.is_broken:
		outcome = Outcome.HIT
	elif guarding:
		var perfect := _clock - _pressed_at <= deflect_window()
		if perfect:
			outcome = Outcome.DEFLECT
		else:
			outcome = Outcome.HIT if hit.attack.perfect_only else Outcome.BLOCK
	elif ai_can_guard:
		var roll := randf()
		if roll < ai_deflect_chance:
			outcome = Outcome.DEFLECT
		elif roll < ai_deflect_chance + ai_block_chance:
			outcome = Outcome.BLOCK
	_apply(hit, outcome)
	resolved.emit(hit, outcome)
	if hit.source_guard:
		hit.source_guard.attack_resolved.emit(hit, outcome)
	return outcome


func _apply(hit: Hit, outcome: Outcome) -> void:
	var pd := hit.attack.posture_damage
	match outcome:
		Outcome.HIT:
			health.damage(hit.attack.damage * damage_scale)
			posture.add(pd * hit_posture_scale * damage_scale + hit.bonus_posture)
		Outcome.BLOCK:
			posture.add(pd + hit.bonus_posture)
		Outcome.DEFLECT:
			posture.add(pd * DEFLECT_DEFENDER_POSTURE)
			if hit.source_guard:
				hit.source_guard.posture.add(pd * DEFLECT_ATTACKER_POSTURE)
		Outcome.COUNTER:
			# Stepping into a thrust: the attacker eats its own momentum.
			if hit.source_guard:
				hit.source_guard.posture.add(pd + COUNTER_POSTURE)
	if outcome in [Outcome.HIT, Outcome.BLOCK] and hit.attack.self_posture_restore > 0.0 and hit.source_guard:
		hit.source_guard.posture.recover(hit.attack.self_posture_restore)
