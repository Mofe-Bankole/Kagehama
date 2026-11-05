extends Node
## The Bell Warden's three weapons: where each one is, and visible changes
## between them. Wasurene (katana) at the left hip or in the right hand; the
## tanto in the obi or the left hand; the yumi across the back or in the
## left hand. Presentation only; the boss script asks for a weapon set.

@export var pose: CombatPoseModifier
@export var wasurene: Node3D
@export var tanto: Node3D
@export var yumi: Node3D
@export var arrow: Node3D
@export var right_grip: Node3D
@export var left_grip: Node3D
@export var bow_grip: Node3D
@export var katana_sheath: Node3D
@export var tanto_sheath: Node3D
@export var bow_back: Node3D
@export var chest_bell: MeshInstance3D

var current_set: StringName = &""
var _bell_mat: StandardMaterial3D
var _glow: float = 0.0
var _glow_target: float = 0.0
var _time: float = 0.0
var _dropped: bool = false


func _ready() -> void:
	_bell_mat = (chest_bell.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	_bell_mat.emission_enabled = true
	_bell_mat.emission = Color.BLACK
	chest_bell.material_override = _bell_mat
	set_weapons(&"katana", false)


## katana | katana_dagger | bow | ritual
func set_weapons(weapon_set: StringName, animate: bool = true) -> void:
	if weapon_set == current_set:
		return
	var previous := current_set
	current_set = weapon_set
	var sound := &""
	match weapon_set:
		&"katana":
			_put(wasurene, right_grip)
			_put(tanto, tanto_sheath)
			_put(yumi, bow_back)
			sound = &"draw" if previous == &"bow" else &"sheathe"
		&"katana_dagger":
			_put(wasurene, right_grip)
			_put(tanto, left_grip)
			_put(yumi, bow_back)
			sound = &"dagger"
		&"bow":
			_put(wasurene, katana_sheath)
			_put(tanto, tanto_sheath)
			_put(yumi, bow_grip)
			sound = &"bow_draw"
		&"ritual":
			_put(tanto, right_grip)
			_put(yumi, bow_back)
			sound = &"dagger"
	if pose:
		pose.two_handed = weapon_set == &"katana"
	if animate and sound != &"":
		CombatFx.play(self, sound, -3.0)


## Wasurene falls from his hand and lies where it lands.
func drop_katana() -> void:
	if _dropped:
		return
	_dropped = true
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
	wasurene.reparent(right_grip, false)
	wasurene.transform = Transform3D.IDENTITY


## Phase two: the bell in his chest shows through as a dull bronze glow.
func set_glow(on: bool) -> void:
	_glow_target = 1.0 if on else 0.0


func _process(delta: float) -> void:
	_time += delta
	_glow = move_toward(_glow, _glow_target, delta * 0.8)
	_bell_mat.emission = Color(0.9, 0.55, 0.22) * _glow * (0.6 + 0.4 * sin(_time * 3.1))
	# The arrow is only in hand while he draws.
	var runner := pose.runner if pose else null
	arrow.visible = current_set == &"bow" and runner != null and runner.is_running() \
			and runner.attack.pose == &"bow" and runner.phase == AttackRunner.Phase.STARTUP


func _put(weapon: Node3D, mount: Node3D) -> void:
	if weapon.get_parent() != mount:
		weapon.reparent(mount, false)
	weapon.transform = Transform3D.IDENTITY
