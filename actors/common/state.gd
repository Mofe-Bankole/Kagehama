class_name State
extends Node
## One state in a StateMachine. Emits `finished` to request a transition
## (signals up); never changes state itself.

signal finished(next_state: StringName)

## The fighter this state drives. Set by the StateMachine.
var actor: Node3D


func enter() -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> void:
	pass
