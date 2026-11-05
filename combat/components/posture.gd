class_name Posture
extends Node
## Posture fills up with pressure and breaks at max. It drains after a delay
## without being hit. A break lasts break_duration, then posture resets to 0.

signal broken
signal recovered

@export var max_posture: float = 100.0
@export var regen_delay: float = 1.5
## Posture drained per second once regen starts.
@export var regen_rate: float = 8.0
@export var break_duration: float = 1.2

var value: float = 0.0
var is_broken: bool = false

var _since_hit: float = 0.0
var _break_left: float = 0.0


func add(amount: float) -> void:
	if is_broken or amount <= 0.0:
		return
	_since_hit = 0.0
	value = minf(value + amount, max_posture)
	if value >= max_posture:
		is_broken = true
		_break_left = break_duration
		broken.emit()


## Regains composure (e.g. a landed Bell Strike). No effect while broken.
func recover(amount: float) -> void:
	if not is_broken:
		value = maxf(value - amount, 0.0)


func reset() -> void:
	value = 0.0
	is_broken = false
	_since_hit = 0.0


func _physics_process(delta: float) -> void:
	if is_broken:
		_break_left -= delta
		if _break_left <= 0.0:
			reset()
			recovered.emit()
		return
	_since_hit += delta
	if _since_hit >= regen_delay:
		value = maxf(value - regen_rate * delta, 0.0)
