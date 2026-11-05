extends Node
## The Bell Warden's three weapons and every change between them. Each
## change is a timed reach (procedural pose) followed by the weapon
## travelling with the hand (WeaponHolster), never a teleport:
##   Wasurene  left hip saya <-> right hand      (right hand crosses to the hilt)
##   tanto     obi, front right <-> left hand    (left hand to the obi)
##   yumi      across the back <-> left hand     (left hand over the shoulder)
## Interrupting a change settles every weapon in its target mount first.

## Reach then travel times per weapon: the tanto is a flick, the katana a
## draw, the 2.1 m yumi a deliberate swing off the back.
const TIMES := {"tanto": [0.12, 0.2], "katana": [0.16, 0.26], "yumi": [0.26, 0.36]}

@export var pose: CombatPoseModifier
@export var holster: WeaponHolster
@export var wasurene: Node3D
@export var tanto: Node3D
@export var yumi: Node3D
@export var arrow: Node3D
@export var bow_string: Node
@export var right_grip: Node3D
@export var left_grip: Node3D
@export var bow_grip: Node3D
@export var katana_sheath: Node3D
@export var tanto_sheath: Node3D
@export var bow_back: Node3D
@export var arrow_nock: Node3D
@export var chest_bell: MeshInstance3D

var current_set: StringName = &""
var _bell_mat: StandardMaterial3D
var _glow: float = 0.0
var _glow_target: float = 0.0
var _time: float = 0.0
var _dropped: bool = false
var _seq: int = 0


func _ready() -> void:
	_bell_mat = (chest_bell.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	_bell_mat.emission_enabled = true
	_bell_mat.emission = Color.BLACK
	chest_bell.material_override = _bell_mat
	set_weapons(&"katana", false)


## sheathed | katana | katana_dagger | bow | ritual
func set_weapons(weapon_set: StringName, animate: bool = true) -> void:
	if weapon_set == current_set:
		return
	current_set = weapon_set
	_seq += 1
	var targets := _targets(weapon_set)
	if pose:
		pose.two_handed = weapon_set == &"katana"
	if not animate:
		holster.finish_all()
		for weapon: Node3D in targets:
			if not (weapon == wasurene and _dropped):
				holster.move(weapon, targets[weapon], 0.0)
		pose.reach_hip = 0.0
		pose.reach_tanto = 0.0
		pose.reach_back = 0.0
		return
	for weapon: Node3D in targets:
		if weapon == wasurene and _dropped:
			continue
		# Already there (or already travelling there): leave it be.
		if weapon.get_parent() != targets[weapon]:
			_change(weapon, targets[weapon], _seq)


## Wasurene falls from his hand and lies where it lands.
func drop_katana() -> void:
	if _dropped:
		return
	_dropped = true
	holster.finish(wasurene)
	var world := wasurene.get_tree().current_scene
	var xf := wasurene.global_transform
	wasurene.reparent(world, false)
	wasurene.global_transform = xf
	var ground := xf.origin
	ground.y = 0.06
	var lie := Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, randf_range(-0.4, 0.4))
	var tween := wasurene.create_tween().set_parallel()
	tween.tween_property(wasurene, "global_position", ground + xf.basis.y * 0.3, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(wasurene, "global_basis", lie, 0.45)
	tween.chain().tween_callback(CombatFx.play.bind(self, &"sheathe", 0.0))


## Restore after a reset: Wasurene back in hand.
func recover_katana() -> void:
	if not _dropped:
		return
	_dropped = false
	holster.move(wasurene, right_grip, 0.0)


func set_glow(on: bool) -> void:
	_glow_target = 1.0 if on else 0.0


func _process(delta: float) -> void:
	_time += delta
	_glow = move_toward(_glow, _glow_target, delta * 0.8)
	_bell_mat.emission = Color(0.9, 0.55, 0.22) * _glow * (0.6 + 0.4 * sin(_time * 3.1))
	# The arrow is nocked, and the string pulled, only while he draws.
	var runner := pose.runner if pose else null
	var drawing := current_set == &"bow" and runner != null and runner.is_running() \
			and runner.attack.pose == &"bow" and runner.phase == AttackRunner.Phase.STARTUP
	arrow.visible = drawing
	bow_string.set(&"pull", runner.phase_progress() if drawing else 0.0)


func _targets(weapon_set: StringName) -> Dictionary:
	match weapon_set:
		&"katana_dagger":
			return {wasurene: right_grip, tanto: left_grip, yumi: bow_back}
		&"bow":
			return {wasurene: katana_sheath, tanto: tanto_sheath, yumi: bow_grip}
		&"ritual":
			return {tanto: right_grip, yumi: bow_back}
		&"sheathed":
			return {wasurene: katana_sheath, tanto: tanto_sheath, yumi: bow_back}
	return {wasurene: right_grip, tanto: tanto_sheath, yumi: bow_back}


## One weapon changes mount: reach for it, then it travels with the hand.
func _change(weapon: Node3D, mount: Node3D, id: int) -> void:
	var reach_prop := &"reach_hip"
	var sound := &"draw"
	var times: Array = TIMES.katana
	if weapon == tanto:
		times = TIMES.tanto
	elif weapon == yumi:
		times = TIMES.yumi
	if weapon == tanto:
		reach_prop = &"reach_tanto" if mount != right_grip else &"reach_hip"
		sound = &"dagger"
	elif weapon == yumi:
		reach_prop = &"reach_back"
		sound = &"bow_draw"
	elif mount == katana_sheath:
		sound = &"sheathe"
	var reach := create_tween()
	reach.tween_property(pose, String(reach_prop), 1.0, times[0]).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(times[0]).timeout
	if id != _seq:
		pose.set(reach_prop, 0.0)
		return
	holster.move(weapon, mount, times[1])
	CombatFx.play(self, sound, -4.0)
	var back := create_tween()
	back.tween_property(pose, String(reach_prop), 0.0, times[1]).set_trans(Tween.TRANS_SINE)
