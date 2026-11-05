class_name CombatPoseModifier
extends SkeletonModifier3D
## Procedural combat poses layered over the locomotion clip, for actions that
## have no Mixamo clip yet: sword-ready stance, attack swings driven by the
## AttackRunner's phase (timing stays in AttackData), guard, hit flinch,
## posture-broken slump. Placeholder until real clips arrive. Visual only:
## it reads combat state, never writes it.
##
## Directions are in skeleton space (humanoid profile after import): the
## character faces +Z, its right side is -X, up is +Y.

var runner: AttackRunner
var guard: Guard
var posture: Posture

## 0..1 weights set by CharacterAnimator.
var ready_weight: float = 0.0
var hit_weight: float = 0.0
## Constant forward slump (the Corrupted Retainer's posture).
@export var slump_deg: float = 0.0

const READY_UPPER := Vector3(-0.35, -0.75, 0.55)
const READY_FORE := Vector3(0.15, -0.25, 1.0)
const GUARD_UPPER := Vector3(-0.45, -0.2, 0.85)
const GUARD_FORE := Vector3(1.0, 0.35, 0.25)

var _guard_w: float = 0.0
var _swing_w: float = 0.0
var _broken_w: float = 0.0


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or runner == null:
		return
	var delta := get_process_delta_time()
	_guard_w = move_toward(_guard_w, 1.0 if guard.guarding else 0.0, delta * 10.0)
	_swing_w = move_toward(_swing_w, 1.0 if runner.is_running() else 0.0, delta * 14.0)
	_broken_w = move_toward(_broken_w, 1.0 if posture.is_broken else 0.0, delta * 6.0)

	var chest := sk.find_bone("Chest")
	var head := sk.find_bone("Head")
	# Torso: slump, broken posture, flinch, attack twist.
	var pitch := deg_to_rad(slump_deg + 28.0 * _broken_w - 18.0 * hit_weight)
	var twist := 0.0
	var upper := READY_UPPER
	var fore := READY_FORE
	if runner.is_running():
		var d := float(runner.attack.swing_direction)
		var wind_upper := Vector3(-0.55 * d, 0.8, -0.15)
		var wind_fore := Vector3(0.25 * d, 0.85, -0.45)
		var end_upper := Vector3(0.45 * d, -0.35, 0.82)
		var end_fore := Vector3(0.75 * d, -0.45, 0.5)
		var t := runner.phase_progress()
		match runner.phase:
			AttackRunner.Phase.STARTUP:
				var e := ease(t, 0.4)
				upper = READY_UPPER.lerp(wind_upper, e)
				fore = READY_FORE.lerp(wind_fore, e)
				twist = lerpf(0.0, -0.5 * d, e)
			AttackRunner.Phase.ACTIVE:
				upper = wind_upper.lerp(end_upper, t)
				fore = wind_fore.lerp(end_fore, t)
				twist = lerpf(-0.5 * d, 0.6 * d, t)
			AttackRunner.Phase.RECOVERY:
				var e := ease(t, 2.0)
				upper = end_upper.lerp(READY_UPPER, e)
				fore = end_fore.lerp(READY_FORE, e)
				twist = lerpf(0.6 * d, 0.0, e)
	upper = upper.lerp(GUARD_UPPER, _guard_w * (1.0 - _swing_w))
	fore = fore.lerp(GUARD_FORE, _guard_w * (1.0 - _swing_w))

	if chest >= 0:
		var g := sk.get_bone_global_pose(chest)
		g.basis = Basis(Vector3.UP, twist * _swing_w) * Basis(Vector3.RIGHT, pitch) * g.basis
		sk.set_bone_global_pose(chest, g)
	if head >= 0 and _broken_w > 0.0:
		var g := sk.get_bone_global_pose(head)
		g.basis = Basis(Vector3.RIGHT, deg_to_rad(25.0) * _broken_w) * g.basis
		sk.set_bone_global_pose(head, g)

	var arm_w := maxf(ready_weight, maxf(_swing_w, _guard_w)) * (1.0 - _broken_w * 0.7)
	if arm_w <= 0.001:
		return
	_aim(sk, "RightUpperArm", "RightLowerArm", upper, arm_w)
	_aim(sk, "RightLowerArm", "RightHand", fore, arm_w)
	# Left hand joins the grip.
	var rh := sk.find_bone("RightHand")
	var lu := sk.find_bone("LeftUpperArm")
	if rh >= 0 and lu >= 0:
		var grip := sk.get_bone_global_pose(rh).origin
		var to_grip := grip - sk.get_bone_global_pose(lu).origin
		_aim(sk, "LeftUpperArm", "LeftLowerArm", to_grip + Vector3(0, -0.15, 0), arm_w * 0.85)
		var lf := sk.find_bone("LeftLowerArm")
		_aim(sk, "LeftLowerArm", "LeftHand", grip - sk.get_bone_global_pose(lf).origin, arm_w * 0.85)


## Rotates a bone so the direction to its child points along dir.
func _aim(sk: Skeleton3D, bone_name: String, child_name: String, dir: Vector3, weight: float) -> void:
	var b := sk.find_bone(bone_name)
	var c := sk.find_bone(child_name)
	if b < 0 or c < 0 or dir.length_squared() < 0.0001:
		return
	var g := sk.get_bone_global_pose(b)
	var cur := sk.get_bone_global_pose(c).origin - g.origin
	if cur.length_squared() < 0.000001:
		return
	var q := Quaternion(cur.normalized(), dir.normalized())
	q = Quaternion.IDENTITY.slerp(q, clampf(weight, 0.0, 1.0))
	g.basis = Basis(q) * g.basis
	sk.set_bone_global_pose(b, g)
