extends Node
## Global game state: checkpoint, settings, pause (M3/M7), and hit stop.

## A heavy slow-down rather than a dead stop: reads as weight, not a stutter.
const HIT_STOP_SCALE := 0.15

## Time scale restored after hit stop (tests run the game faster).
var base_time_scale: float = 1.0

## The 3D view renders at most this many pixels (720p); larger windows are
## upscaled, so a maximised or recorded window costs the GPU no more than
## the 720p target. UI stays at full resolution.
const MAX_3D_PIXELS := 1280.0 * 720.0

var _hit_stop_until_ms: int = 0
var _hit_stop_id: int = 0


func _ready() -> void:
	get_tree().root.size_changed.connect(_fit_3d_resolution)
	_fit_3d_resolution()


func _fit_3d_resolution() -> void:
	var size := Vector2(get_tree().root.size)
	var pixels := size.x * size.y
	var scale := clampf(sqrt(MAX_3D_PIXELS / pixels), 0.5, 1.0) if pixels > 0.0 else 1.0
	get_tree().root.scaling_3d_scale = scale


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
