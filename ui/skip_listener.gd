class_name SkipListener
extends Node
## Shared skip control for cinematics and story cards. The first press of
## E / A / Esc / Enter / Space asks "Press again to skip"; a second press
## within CONFIRM_TIME skips. One stray press never skips by itself.

signal skipped
signal hint_changed(text: String)

const IDLE_HINT := "E  /  Esc  /  A   skip"
const CONFIRM_HINT := "Press again to skip"
const CONFIRM_TIME := 3.0
const ACTIONS: Array[StringName] = [&"interact", &"pause", &"ui_accept", &"ui_cancel"]

var active: bool = false:
	set(value):
		active = value
		_armed = 0.0
		hint_changed.emit(IDLE_HINT if value else "")

var _armed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not active:
		return
	if _armed > 0.0:
		_armed -= delta
		if _armed <= 0.0:
			hint_changed.emit(IDLE_HINT)
	var pressed := false
	for a in ACTIONS:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			pressed = true
	if not pressed:
		return
	if _armed > 0.0:
		active = false
		skipped.emit()
	else:
		_armed = CONFIRM_TIME
		hint_changed.emit(CONFIRM_HINT)
