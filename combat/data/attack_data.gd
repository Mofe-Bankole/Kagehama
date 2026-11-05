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

@export_group("Placeholder visuals")
## 1 = right-to-left swing, -1 = left-to-right.
@export var swing_direction: int = 1


func total() -> float:
	return startup + active + recovery
