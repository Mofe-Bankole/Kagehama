class_name AttackData
extends Resource
## One attack. Combat timing lives here, never in animations.

@export var display_name: String = ""

@export_group("Timing (seconds)")
@export var startup: float = 0.15
@export var active: float = 0.1
@export var recovery: float = 0.3
## From this time (since the attack started) the next combo input is accepted.
@export var chain_from: float = 0.25
## From this time guard or dodge can cancel the attack.
@export var cancel_from: float = 0.3

@export_group("Damage")
@export var damage: float = 10.0
@export var posture_damage: float = 10.0
## How long a clean hit staggers the defender.
@export var hit_stun: float = 0.3
## Distance the attacker travels forward during startup and active.
@export var lunge_distance: float = 0.5

@export_group("Rules")
## Ignores guard entirely; only a dodge avoids it.
@export var undeflectable: bool = false
@export var is_grab: bool = false
## A thrust: stepping in toward it during a dodge counters it (COUNTER).
@export var is_thrust: bool = false
## Only a perfect deflect stops it; a late guard is a clean hit.
@export var perfect_only: bool = false
## Wasurene's ringing strike: silences the defender's blade on HIT/BLOCK.
@export var silences: bool = false
## No hitbox (weapon switches, ritual steps, the shot itself is a projectile).
@export var no_hit: bool = false

@export_group("Special")
## Landing this (HIT or BLOCK) restores the attacker's own posture by this much.
@export var self_posture_restore: float = 0.0
## Multiplies the blade's resonance bonus carried by this strike (Yoin x1 by default).
@export var resonance_multiplier: float = 1.0
## Scales the hitbox's forward reach.
@export var reach: float = 1.0
## > 0: fires a projectile at this speed (m/s) instead of using the hitbox.
@export var projectile_speed: float = 0.0
## Weapons this attack needs in hand (the Warden switches before it).
@export var weapon_set: StringName = &"katana"

@export_group("Placeholder visuals")
## 1 = right-to-left swing, -1 = left-to-right.
@export var swing_direction: int = 1
## Procedural pose family: swing, overhead, thrust, iai, stab_left, bow,
## toll, bow_ritual, grab, none.
@export var pose: StringName = &"swing"


func total() -> float:
	return startup + active + recovery
