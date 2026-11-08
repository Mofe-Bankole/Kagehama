class_name CombatPoseModifier
extends SkeletonModifier3D
## Procedural combat poses layered over the locomotion clip, standing in for
## sword clips the project doesn't have yet. Each attack names a pose family
## (AttackData.pose); the family's key poses are blended by the
## AttackRunner's phase, so timing stays in AttackData. Visual only: reads
## combat state, never writes it.
##
## Directions are in skeleton space (humanoid profile after import): the
## character faces +Z, its right side is -X, up is +Y. Arm poses are given
## as target directions for upper arm and forearm, which is robust to
## differences in bone roll between rigs.

var runner: AttackRunner
var guard: Guard
var posture: Posture

## 0..1 weights set by CharacterAnimator / SwordCarrier / boss scripts.
var ready_weight: float = 0.0
var hit_weight: float = 0.0
var reach_hip: float = 0.0
## 0..1: cautious slow walk (lean, hand hovering near the hilt).
var caution: float = 0.0
## 0..1: left hand to the tanto at the front of the obi / to the bow on the back.
var reach_tanto: float = 0.0
var reach_back: float = 0.0
## 0..1: left hand raised to the lips (drinking from the gourd).
var drink: float = 0.0
## Left hand joins the sword grip (false while it holds a dagger or bow).
var two_handed: bool = true
## Finale (Bell Warden): kneel, then hands to the abdomen, then bow forward.
var kneel: float = 0.0
var ritual: float = 0.0
var bow_forward: float = 0.0
## Constant forward slump (the Corrupted Retainer).
@export var slump_deg: float = 0.0
## Hips height drop when fully kneeling (skeleton units).
@export var kneel_drop: float = 0.48

# Key poses: [right upper, right fore, left upper, left fore] (null = keep).
const READY := [Vector3(-0.35, -0.75, 0.55), Vector3(0.15, -0.25, 1.0)]
const GUARD_POSE := [Vector3(-0.45, -0.2, 0.85), Vector3(1.0, 0.35, 0.25)]
## Head block: where the sword hand sits, relative to the Head bone, as a
## fraction of the arm's length (right of centre, face height, out front),
## and which way the blade and its edge point. The blade lies flat across the
## face, tip to the left, edge up to meet the cut, well clear of the body.
const GUARD_HAND := Vector3(-0.3, 0.3, 0.95)
const GUARD_BLADE := Vector3(1.0, 0.06, 0.22)
const GUARD_EDGE := Vector3(0.0, 1.0, 0.3)
const GUARD_ELBOW_POLE := Vector3(-1.0, -0.7, -0.2)

var _guard_w: float = 0.0
## The jolt of a parried blade: set to 1 on a deflect (0.6 on a block) by
## the animator and decays; the chest gives back and the guard lifts.
var parry_kick: float = 0.0
var _swing_w: float = 0.0
var _broken_w: float = 0.0
# Left arm blends between "free", "joins the grip" and an explicit pose, so
# a change of weapon set or pose family never makes the hand (and what it
# holds) jump in a single frame.
var _grip_w: float = 0.0
var _explicit_w: float = 0.0
var _l_up: Vector3 = Vector3(0.12, 0.0, 1.0)
var _l_fore: Vector3 = Vector3(0.0, 0.0, 1.0)
var _r_up: Vector3 = READY[0]
var _r_fore: Vector3 = READY[1]


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or runner == null:
		return
	var delta := get_process_delta_time()
	# Eased, not linear: most of the way up within 0.1 s, settling softly.
	var guard_t := 1.0 if guard.guarding else 0.0
	_guard_w = lerpf(_guard_w, guard_t, 1.0 - exp(-24.0 * delta))
	if absf(_guard_w - guard_t) < 0.01:
		_guard_w = guard_t
	parry_kick = move_toward(parry_kick, 0.0, delta * 4.5)
	_swing_w = move_toward(_swing_w, 1.0 if runner.is_running() else 0.0, delta * 14.0)
	_broken_w = move_toward(_broken_w, 1.0 if posture.is_broken else 0.0, delta * 6.0)

	var pose := _attack_pose()
	var r_up_t: Vector3 = (pose.r_up as Vector3).lerp(GUARD_POSE[0], _guard_w * (1.0 - _swing_w))
	var r_fore_t: Vector3 = (pose.r_fore as Vector3).lerp(GUARD_POSE[1], _guard_w * (1.0 - _swing_w))
	# Fast follow: responsive enough for a 0.1 s strike, never a one-frame pop.
	var follow := 1.0 - exp(-30.0 * delta)
	_r_up = _r_up.lerp(r_up_t, follow)
	_r_fore = _r_fore.lerp(r_fore_t, follow)
	var r_up := _r_up
	var r_fore := _r_fore
	var explicit := (pose.l_up as Vector3) != Vector3.ZERO
	_explicit_w = move_toward(_explicit_w, 1.0 if explicit else 0.0, delta * 9.0)
	_grip_w = move_toward(_grip_w, 1.0 if two_handed and not explicit else 0.0, delta * 7.0)
	if explicit:
		_l_up = _l_up.lerp(pose.l_up, follow)
		_l_fore = _l_fore.lerp(pose.l_fore, follow)

	# Torso.
	var kick := ease(parry_kick, 0.6) * _guard_w
	var pitch: float = deg_to_rad(slump_deg + 28.0 * _broken_w - 18.0 * hit_weight - 9.0 * kick) + float(pose.pitch) * _swing_w
	pitch += deg_to_rad(40.0) * bow_forward + deg_to_rad(8.0) * caution * (1.0 - _swing_w)
	var chest := sk.find_bone("Chest")
	if chest >= 0:
		var g := sk.get_bone_global_pose(chest)
		g.basis = Basis(Vector3.UP, float(pose.twist) * _swing_w + deg_to_rad(12.0) * kick) * Basis(Vector3.RIGHT, pitch) * g.basis
		sk.set_bone_global_pose(chest, g)
	var head := sk.find_bone("Head")
	if head >= 0 and (_broken_w > 0.0 or bow_forward > 0.0):
		var g := sk.get_bone_global_pose(head)
		g.basis = Basis(Vector3.RIGHT, deg_to_rad(25.0) * maxf(_broken_w, bow_forward)) * g.basis
		sk.set_bone_global_pose(head, g)
	if kneel > 0.0:
		_kneel(sk, kneel)

	# Arms.
	var arm_w := maxf(ready_weight, maxf(_swing_w, _guard_w)) * (1.0 - _broken_w * 0.7) * (1.0 - ritual)
	if arm_w > 0.001:
		_aim(sk, "RightUpperArm", "RightLowerArm", r_up, arm_w)
		_aim(sk, "RightLowerArm", "RightHand", r_fore, arm_w)
		var gw := _guard_w * (1.0 - _swing_w) * arm_w
		if gw > 0.001:
			_head_block(sk, gw, kick)
		if _explicit_w > 0.0:
			_aim(sk, "LeftUpperArm", "LeftLowerArm", _l_up, arm_w * _explicit_w)
			_aim(sk, "LeftLowerArm", "LeftHand", _l_fore, arm_w * _explicit_w)
		if _grip_w > 0.0:
			_join_grip(sk, arm_w * 0.85 * _grip_w)
	var hip := maxf(reach_hip, caution * 0.45 * (1.0 - arm_w))
	if hip > 0.0:
		_aim(sk, "RightUpperArm", "RightLowerArm", Vector3(0.3, -0.75, 0.45), hip)
		_aim(sk, "RightLowerArm", "RightHand", Vector3(0.85, -0.35, 0.05), hip)
	if reach_tanto > 0.0:
		_aim(sk, "LeftUpperArm", "LeftLowerArm", Vector3(-0.1, -0.8, 0.4), reach_tanto)
		_aim(sk, "LeftLowerArm", "LeftHand", Vector3(-0.85, -0.25, 0.25), reach_tanto)
	if drink > 0.0:
		_aim(sk, "LeftUpperArm", "LeftLowerArm", Vector3(0.3, -0.3, 0.85), drink)
		_aim(sk, "LeftLowerArm", "LeftHand", Vector3(-0.5, 0.78, 0.25), drink)
		var hd := sk.find_bone("Head")
		if hd >= 0:
			var g := sk.get_bone_global_pose(hd)
			g.basis = Basis(Vector3.RIGHT, deg_to_rad(-18.0) * drink) * g.basis
			sk.set_bone_global_pose(hd, g)
	if reach_back > 0.0:
		_aim(sk, "LeftUpperArm", "LeftLowerArm", Vector3(-0.2, 0.75, 0.1), reach_back)
		_aim(sk, "LeftLowerArm", "LeftHand", Vector3(-0.55, 0.45, -0.6), reach_back)
	if ritual > 0.0:
		# Both hands drawn in to the abdomen, holding the blade point-inward.
		_aim(sk, "RightUpperArm", "RightLowerArm", Vector3(-0.25, -0.75, 0.6), ritual)
		_aim(sk, "RightLowerArm", "RightHand", Vector3(0.75, 0.05, -0.2), ritual)
		_aim(sk, "LeftUpperArm", "LeftLowerArm", Vector3(0.25, -0.75, 0.6), ritual)
		_aim(sk, "LeftLowerArm", "LeftHand", Vector3(-0.75, 0.05, -0.2), ritual)


## The current attack's pose, blended across startup -> active -> recovery.
func _attack_pose() -> Dictionary:
	var result := {"r_up": READY[0], "r_fore": READY[1], "l_up": Vector3.ZERO, "l_fore": Vector3.ZERO, "twist": 0.0, "pitch": 0.0}
	if not runner.is_running():
		return result
	var a := runner.attack
	var d := float(a.swing_direction)
	# Each family: wind (end of startup) and strike (end of active).
	var wind := {}
	var strike := {}
	match a.pose:
		&"overhead":
			wind = {"r_up": Vector3(-0.15, 0.95, -0.1), "r_fore": Vector3(0.0, 0.85, -0.5), "twist": 0.0, "pitch": -0.15}
			strike = {"r_up": Vector3(-0.1, -0.35, 0.92), "r_fore": Vector3(0.0, -0.6, 0.8), "twist": 0.0, "pitch": 0.32}
		&"thrust":
			wind = {"r_up": Vector3(-0.45, -0.25, -0.6), "r_fore": Vector3(0.1, -0.05, 1.0), "twist": -0.45, "pitch": 0.0}
			strike = {"r_up": Vector3(-0.12, 0.02, 1.0), "r_fore": Vector3(0.0, 0.0, 1.0), "twist": 0.25, "pitch": 0.25}
		&"sweep":
			# Low and flat: the blade held back at the hip, cut across the knees.
			wind = {"r_up": Vector3(0.6 * d, -0.45, -0.45), "r_fore": Vector3(0.8 * d, -0.4, 0.15), "twist": 0.7 * d, "pitch": 0.3}
			strike = {"r_up": Vector3(-0.55 * d, -0.42, 0.72), "r_fore": Vector3(-0.72 * d, -0.45, 0.5), "twist": -0.75 * d, "pitch": 0.42}
		&"rising":
			# From low behind the hip up through the target.
			wind = {"r_up": Vector3(0.35, -0.85, -0.35), "r_fore": Vector3(0.3, -0.9, 0.2), "twist": 0.45, "pitch": 0.35}
			strike = {"r_up": Vector3(-0.2, 0.9, 0.35), "r_fore": Vector3(-0.1, 0.85, 0.5), "twist": -0.35, "pitch": -0.25}
		&"spin":
			# Arm drawn across the chest, then flung wide as the body turns.
			wind = {"r_up": Vector3(-0.7, 0.1, 0.5), "r_fore": Vector3(-0.8, 0.0, 0.45), "twist": -0.8, "pitch": 0.1}
			strike = {"r_up": Vector3(0.95, 0.05, 0.3), "r_fore": Vector3(1.0, 0.0, 0.1), "twist": 0.25, "pitch": 0.15}
		&"slam":
			# Both arms high at the top of the leap, driven down on landing.
			wind = {"r_up": Vector3(-0.1, 0.98, -0.2), "r_fore": Vector3(0.0, 0.8, -0.6), "twist": 0.0, "pitch": -0.25}
			strike = {"r_up": Vector3(-0.1, -0.6, 0.8), "r_fore": Vector3(0.0, -0.75, 0.65), "twist": 0.0, "pitch": 0.55}
		&"iai":
			wind = {"r_up": Vector3(0.3, -0.75, 0.45), "r_fore": Vector3(0.85, -0.35, 0.05), "twist": 0.45, "pitch": 0.1}
			strike = {"r_up": Vector3(-0.85, 0.05, 0.55), "r_fore": Vector3(-0.75, 0.05, 0.65), "twist": -0.55, "pitch": 0.15}
		&"stab_left":
			wind = {"l_up": Vector3(0.45, -0.4, -0.45), "l_fore": Vector3(0.15, -0.15, 1.0), "twist": 0.35, "pitch": 0.0}
			strike = {"l_up": Vector3(0.12, 0.05, 1.0), "l_fore": Vector3(0.0, 0.02, 1.0), "twist": -0.3, "pitch": 0.2}
		&"bow":
			# Bow arm straight out; draw hand pulled back to the cheek.
			wind = {"l_up": Vector3(0.12, 0.12, 1.0), "l_fore": Vector3(0.0, 0.1, 1.0), "r_up": Vector3(-0.55, 0.3, -0.55), "r_fore": Vector3(0.65, 0.3, 0.45), "twist": 0.6, "pitch": -0.05}
			strike = {"l_up": Vector3(0.12, 0.12, 1.0), "l_fore": Vector3(0.0, 0.1, 1.0), "r_up": Vector3(-0.7, 0.25, -0.5), "r_fore": Vector3(-0.3, 0.2, -0.9), "twist": 0.6, "pitch": -0.05}
		&"toll":
			# Raise the right fist high, then strike the bell in the chest.
			wind = {"r_up": Vector3(-0.35, 0.92, 0.1), "r_fore": Vector3(0.2, 0.9, 0.3), "twist": -0.25, "pitch": -0.2}
			strike = {"r_up": Vector3(-0.35, -0.45, 0.55), "r_fore": Vector3(0.75, 0.45, 0.15), "twist": 0.1, "pitch": 0.25}
		&"bow_ritual":
			wind = {"r_up": Vector3(-0.15, -1.0, 0.1), "r_fore": Vector3(-0.05, -1.0, 0.25), "twist": 0.0, "pitch": 0.6}
			strike = wind
		&"grab":
			wind = {"r_up": Vector3(-0.5, 0.1, 0.4), "r_fore": Vector3(-0.3, 0.1, 0.9), "l_up": Vector3(0.5, 0.1, 0.4), "l_fore": Vector3(0.3, 0.1, 0.9), "twist": 0.0, "pitch": -0.1}
			strike = {"r_up": Vector3(-0.2, 0.0, 1.0), "r_fore": Vector3(0.25, 0.0, 1.0), "l_up": Vector3(0.2, 0.0, 1.0), "l_fore": Vector3(-0.25, 0.0, 1.0), "twist": 0.0, "pitch": 0.3}
		&"none":
			return result
		_:  # swing
			wind = {"r_up": Vector3(-0.55 * d, 0.8, -0.15), "r_fore": Vector3(0.25 * d, 0.85, -0.45), "twist": -0.5 * d, "pitch": 0.0}
			strike = {"r_up": Vector3(0.45 * d, -0.35, 0.82), "r_fore": Vector3(0.75 * d, -0.45, 0.5), "twist": 0.6 * d, "pitch": 0.1}
	var rest := result.duplicate()
	var t := runner.phase_progress()
	var from: Dictionary
	var to: Dictionary
	var w: float
	match runner.phase:
		AttackRunner.Phase.STARTUP:
			from = rest
			to = wind
			w = ease(t, 0.4)
		AttackRunner.Phase.ACTIVE:
			from = wind
			to = strike
			w = t
		_:
			from = strike
			to = rest
			w = ease(t, 2.0)
	for key in result:
		var a0: Variant = from.get(key, rest[key])
		var a1: Variant = to.get(key, rest[key])
		if a0 is Vector3:
			if a0 == Vector3.ZERO or a1 == Vector3.ZERO:
				result[key] = a1 if w > 0.5 else a0
			else:
				result[key] = (a0 as Vector3).lerp(a1, w)
		else:
			result[key] = lerpf(a0, a1, w)
	return result


## Places the sword hand in front of the face and turns it so the blade
## lies horizontal across the face (two-bone reach plus a hand orientation).
## Weapon mounts are defined at the hand's rest pose in character space
## (blade +Z, edge -Y), so the hand's rotation away from rest is exactly the
## blade's rotation away from pointing forward.
func _head_block(sk: Skeleton3D, w: float, kick: float) -> void:
	var head := sk.find_bone("Head")
	var up := sk.find_bone("RightUpperArm")
	var lo := sk.find_bone("RightLowerArm")
	var hand := sk.find_bone("RightHand")
	if head < 0 or up < 0 or lo < 0 or hand < 0:
		return
	var a := sk.get_bone_global_pose(up).origin
	var l1 := a.distance_to(sk.get_bone_global_pose(lo).origin)
	var l2 := sk.get_bone_global_pose(lo).origin.distance_to(sk.get_bone_global_pose(hand).origin)
	var reach := l1 + l2
	var target := sk.get_bone_global_pose(head).origin + GUARD_HAND * reach + Vector3(0, 0.12 * reach * kick, 0)
	_reach(sk, "RightUpperArm", "RightLowerArm", "RightHand", target, GUARD_ELBOW_POLE, w)
	var z := GUARD_BLADE.normalized()
	var y := -(GUARD_EDGE - z * GUARD_EDGE.dot(z)).normalized()
	var rot := Basis(y.cross(z), y, z)
	var g := sk.get_bone_global_pose(hand)
	var rest := sk.get_bone_global_rest(hand).basis
	var want := rot * rest
	var scale := g.basis.get_scale()
	var q := g.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(w, 0.0, 1.0))
	g.basis = Basis(q).scaled_local(scale)
	sk.set_bone_global_pose(hand, g)


## Two-bone reach: bends the limb at the joint (towards pole) so its end
## lands on target, as far as the limb's length allows.
func _reach(sk: Skeleton3D, upper: String, lower: String, end: String, target: Vector3, pole: Vector3, w: float) -> void:
	var u := sk.find_bone(upper)
	var l := sk.find_bone(lower)
	var e := sk.find_bone(end)
	var a := sk.get_bone_global_pose(u).origin
	var b := sk.get_bone_global_pose(l).origin
	var c := sk.get_bone_global_pose(e).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var to := target - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := to.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * l1 * cos_a + bend * l1 * sqrt(1.0 - cos_a * cos_a)
	_aim(sk, upper, lower, elbow - a, w)
	_aim(sk, lower, end, a + dir * d - sk.get_bone_global_pose(l).origin, w)


func _join_grip(sk: Skeleton3D, weight: float) -> void:
	var rh := sk.find_bone("RightHand")
	var lu := sk.find_bone("LeftUpperArm")
	var lf := sk.find_bone("LeftLowerArm")
	if rh < 0 or lu < 0 or lf < 0:
		return
	var grip := sk.get_bone_global_pose(rh).origin
	_aim(sk, "LeftUpperArm", "LeftLowerArm", grip - sk.get_bone_global_pose(lu).origin + Vector3(0, -0.15, 0), weight)
	_aim(sk, "LeftLowerArm", "LeftHand", grip - sk.get_bone_global_pose(lf).origin, weight)


## Seiza-like kneel: hips lowered, thighs forward, shins folded back.
func _kneel(sk: Skeleton3D, w: float) -> void:
	var hips := sk.find_bone("Hips")
	if hips >= 0:
		var g := sk.get_bone_global_pose(hips)
		g.origin.y -= kneel_drop * w
		sk.set_bone_global_pose(hips, g)
	for side in ["Left", "Right"]:
		var sx := 1.0 if side == "Left" else -1.0
		_aim(sk, side + "UpperLeg", side + "LowerLeg", Vector3(0.12 * sx, -0.25, 1.0), w)
		_aim(sk, side + "LowerLeg", side + "Foot", Vector3(0.05 * sx, -0.25, -1.0), w)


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
