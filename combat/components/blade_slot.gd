class_name BladeSlot
extends Node
## The equipped named blade. Forwards this fighter's combat events to the
## blade's ability and hands its posture bonus to Guard for outgoing hits.

signal resonance_started(stored_posture: float)
## reason: released, hit, whiff, deflected, faded, silenced
signal resonance_ended(reason: StringName)
signal silenced_changed(silenced: bool)

const SILENCE_TIME := 4.0

@export var blade: BladeData
@export var guard: Guard
@export var runner: AttackRunner

var ability: BladeAbility
var silenced: bool = false

var _silence_left: float = 0.0


func _ready() -> void:
	if blade and blade.ability:
		ability = blade.ability.new() as BladeAbility
		ability.slot = self
	guard.resolved.connect(_on_defended)
	guard.attack_resolved.connect(_on_attack_resolved)
	runner.swing_ended.connect(_on_swing_ended)


func _physics_process(delta: float) -> void:
	if silenced:
		_silence_left -= delta
		if _silence_left <= 0.0:
			silenced = false
			silenced_changed.emit(false)
	if ability:
		ability.physics_update(delta)
		guard.posture_bonus = ability.posture_bonus()


## Wasurene's ringing strikes call this (M5).
func silence(duration: float) -> void:
	_silence_left = maxf(_silence_left, duration)
	if not silenced:
		silenced = true
		silenced_changed.emit(true)
		if ability:
			ability.on_silenced()


func _on_defended(hit: Hit, outcome: Guard.Outcome) -> void:
	if hit.attack.silences and outcome in [Guard.Outcome.HIT, Guard.Outcome.BLOCK]:
		silence(SILENCE_TIME)
	if ability:
		ability.on_defended(hit, outcome)


func _on_attack_resolved(hit: Hit, outcome: Guard.Outcome) -> void:
	if ability:
		ability.on_attack_resolved(hit, outcome)


func _on_swing_ended(connected: bool) -> void:
	if ability:
		ability.on_swing_ended(connected)
