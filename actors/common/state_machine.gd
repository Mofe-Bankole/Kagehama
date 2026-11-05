class_name StateMachine
extends Node
## Plain node-based state machine. Child nodes are States; one is active.
## The owning fighter calls physics_update() from its own _physics_process.

signal state_changed(state_name: StringName)

@export var initial_state: State

var current: State
var _states: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		if child is State:
			var state := child as State
			state.actor = get_parent() as Node3D
			state.finished.connect(transition_to)
			_states[state.name] = state
	current = initial_state
	current.enter()


func physics_update(delta: float) -> void:
	var before := current
	current.physics_update(delta)
	# A state that hands over this tick lets the new state act in the same
	# tick, so input never waits an extra physics frame. Runs at most once.
	if current != before:
		current.physics_update(delta)


func transition_to(state_name: StringName) -> void:
	var next: State = _states.get(state_name)
	if next == null:
		push_error("StateMachine: unknown state '%s'" % state_name)
		return
	if next == current:
		return
	current.exit()
	current = next
	current.enter()
	state_changed.emit(state_name)
