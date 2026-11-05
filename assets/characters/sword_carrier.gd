extends Node
## Moves a sword between the hand mount and the saya mount: drawn in a
## fight, sheathed after a calm spell, and the iai snap of the Answering
## Cut. Presentation only; combat never waits on it.

@export var sword: Node3D
@export var hand_mount: Node3D
@export var saya_mount: Node3D
@export var pose: CombatPoseModifier

var drawn: bool = false
var _reach_t: float = 0.0


func _ready() -> void:
	_place(false)


func set_drawn(value: bool, animate: bool = true) -> void:
	if value == drawn:
		return
	drawn = value
	if animate:
		_reach_t = 0.22
		CombatFx.play(self, &"draw" if value else &"sheathe", -6.0)
	_place(value)


## Snap into the saya and straight back out (iai), with the draw sound.
func iai() -> void:
	_place(false)
	_reach_t = 0.18
	await get_tree().create_timer(0.12).timeout
	_place(true)
	drawn = true
	CombatFx.play(self, &"draw", -2.0)


func _process(delta: float) -> void:
	_reach_t = maxf(_reach_t - delta, 0.0)
	if pose:
		pose.reach_hip = clampf(_reach_t / 0.22, 0.0, 1.0)


func _place(in_hand: bool) -> void:
	var target := hand_mount if in_hand else saya_mount
	if sword.get_parent() != target:
		sword.reparent(target, false)
	sword.transform = Transform3D.IDENTITY
