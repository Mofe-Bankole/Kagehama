class_name BladeAbility
extends RefCounted
## Base for a blade's ability. BladeSlot forwards combat events here; each
## blade overrides only what it needs. Abilities sharpen deflection, they
## never replace it.

var slot: BladeSlot


## This fighter was attacked (see Guard.resolved).
func on_defended(_hit: Hit, _outcome: Guard.Outcome) -> void:
	pass


## This fighter's attack connected (see Guard.attack_resolved).
func on_attack_resolved(_hit: Hit, _outcome: Guard.Outcome) -> void:
	pass


## A swing's active time ended; connected is false for a whiff.
func on_swing_ended(_connected: bool) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


## Extra posture damage the next strike carries.
func posture_bonus() -> float:
	return 0.0


func on_silenced() -> void:
	pass
