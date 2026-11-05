extends Node3D
## Placeholder sword animation. Reads the AttackRunner's phase and poses the
## sword pivot; it never drives timing or hits.

@export var runner: AttackRunner
@export var guard: Guard

const REST := Vector3(-35.0, 0.0, 0.0)
const GUARD_POSE := Vector3(15.0, 75.0, 0.0)


func _process(delta: float) -> void:
	if runner.is_running():
		var d := float(runner.attack.swing_direction)
		var windup := Vector3(30.0, -85.0 * d, 0.0)
		var follow := Vector3(-25.0, 85.0 * d, 0.0)
		var t := runner.phase_progress()
		match runner.phase:
			AttackRunner.Phase.STARTUP:
				rotation_degrees = REST.lerp(windup, ease(t, 0.4))
			AttackRunner.Phase.ACTIVE:
				rotation_degrees = windup.lerp(follow, t)
			AttackRunner.Phase.RECOVERY:
				rotation_degrees = follow.lerp(REST, ease(t, 2.0))
		return
	var target := GUARD_POSE if guard.guarding else REST
	rotation_degrees = rotation_degrees.lerp(target, 1.0 - exp(-25.0 * delta))
