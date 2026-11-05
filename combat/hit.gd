class_name Hit
extends RefCounted
## One swing connecting with one hurtbox. Passed to Guard.resolve().

var attacker: Node3D
var source_guard: Guard
var attack: AttackData
## Extra posture damage carried by this strike (e.g. Yoin's resonance).
var bonus_posture: float = 0.0


func _init(p_attacker: Node3D, p_source_guard: Guard, p_attack: AttackData) -> void:
	attacker = p_attacker
	source_guard = p_source_guard
	attack = p_attack
	if source_guard:
		bonus_posture = source_guard.posture_bonus * p_attack.resonance_multiplier
