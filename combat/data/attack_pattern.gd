class_name AttackPattern
extends Resource
## A sequence of attacks an enemy commits to (a single slash or a combo).

@export var display_name: String = ""
@export var attacks: Array[AttackData] = []
## The enemy closes to this distance (centre to centre) before starting.
@export var max_range: float = 2.6
## Only chosen when the player is at least this far away (ranged patterns).
@export var min_range: float = 0.0
@export var weight: float = 1.0
## Extra weight while the player has been holding guard (punishes turtling).
@export var turtle_weight: float = 0.0
## Extra weight while the player keeps backing away (punishes retreating).
@export var retreat_weight: float = 0.0
