class_name EnemyData
extends Resource
## One enemy archetype. Tune in the Inspector.

@export var display_name: String = "Enemy"

@export_group("Stats")
@export var max_hp: float = 120.0
@export var max_posture: float = 100.0
@export var posture_regen_delay: float = 2.0
@export var posture_regen_rate: float = 6.0
## Chance to deflect the player's attacks while not attacking.
@export_range(0.0, 1.0) var deflect_chance: float = 0.3
## Each recent hit taken adds this to deflect_chance (stops mashing).
@export var deflect_chance_per_hit: float = 0.2
@export var max_deflect_chance: float = 0.8
## Chance to block when it doesn't deflect (while not attacking).
@export_range(0.0, 1.0) var block_chance: float = 0.5

## HP damage taken while attacking (armour). Trading hits loses; deflect instead.
@export var attacking_damage_scale: float = 0.5

@export_group("Movement")
## Walking approach (m/s). Circling is a slow, cautious walk.
@export var move_speed: float = 1.8
@export var circle_speed: float = 1.0
## Runs to close distance beyond run_distance (0 = never runs).
@export var run_speed: float = 4.0
@export var run_distance: float = 8.0
@export var circle_distance: float = 3.2
@export var alert_range: float = 12.0
@export var turn_speed: float = 7.0
## Turn rate while winding up; low enough that a sidestep can beat tracking.
@export var attack_turn_speed: float = 4.0

@export_group("Aggression")
@export var cooldown_min: float = 0.8
@export var cooldown_max: float = 1.6
## Seconds of the player holding guard before turtle_weight patterns kick in.
@export var turtle_time: float = 1.5

@export_group("Reactions")
@export var stagger_time: float = 0.3
## Punish window after the player deflects the last hit of a pattern.
@export var recoil_time: float = 0.8
@export var recover_time: float = 0.45

@export_group("Attacks")
@export var patterns: Array[AttackPattern] = []
