extends Node
## Global game state: checkpoint, settings, pause (M3/M7), and hit stop.

## A heavy slow-down rather than a dead stop: reads as weight, not a stutter.
const HIT_STOP_SCALE := 0.15

## Time scale restored after hit stop (tests run the game faster).
var base_time_scale: float = 1.0

var _hit_stop_until_ms: int = 0
var _hit_stop_id: int = 0


## Briefly near-freezes game time. Overlapping calls keep the longest.
func hit_stop(duration: float) -> void:
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	if until <= _hit_stop_until_ms:
		return
	_hit_stop_until_ms = until
	_hit_stop_id += 1
	var id := _hit_stop_id
	Engine.time_scale = HIT_STOP_SCALE * base_time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	# Only the latest (longest) hit stop restores time. Timers can fire a few
	# ms early, so compare call ids, not clock times.
	if id == _hit_stop_id:
		Engine.time_scale = base_time_scale
		_hit_stop_until_ms = 0
