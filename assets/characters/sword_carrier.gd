extends Node
## Draws and sheathes a sword between the saya and the hand, as timed
## phases on top of the procedural reach pose:
##   draw:    reach to the hilt (sword stays sheathed) -> grip: the sword
##            leaves the saya with the hand -> settles into the stance
##   sheathe: carry the blade to the koiguchi -> it slides home -> click
## Combat never waits: ensure_in_hand() completes a draw at once (an attack
## pressed mid-draw), and every interruption settles through WeaponHolster.

enum Phase { SHEATHED, DRAWING, DRAWN, SHEATHING }

const REACH_TIME := 0.18
const DRAW_TIME := 0.26
const SHEATHE_CARRY := 0.16
const SHEATHE_TIME := 0.24

@export var sword: Node3D
@export var hand_mount: Node3D
@export var saya_mount: Node3D
@export var pose: CombatPoseModifier
@export var holster: WeaponHolster

var phase: Phase = Phase.SHEATHED
var drawn: bool:
	get:
		return phase == Phase.DRAWN or phase == Phase.DRAWING

var _seq: int = 0
var _reach: Tween


func _ready() -> void:
	holster.move(sword, saya_mount, 0.0)


func set_drawn(value: bool, animate: bool = true) -> void:
	if value == drawn:
		return
	if not animate:
		_seq += 1
		holster.move(sword, hand_mount if value else saya_mount, 0.0)
		phase = Phase.DRAWN if value else Phase.SHEATHED
		_set_reach(0.0, 0.0)
		return
	if value:
		_draw()
	else:
		_sheathe()


## The sword must be in hand now (an attack started mid-draw).
func ensure_in_hand() -> void:
	if phase == Phase.DRAWN and not holster.is_moving(sword):
		return
	_seq += 1
	holster.move(sword, hand_mount, 0.0)
	phase = Phase.DRAWN
	_set_reach(0.0, 0.08)


## Iai: snap home and draw on the cut.
func iai() -> void:
	_seq += 1
	var id := _seq
	holster.move(sword, saya_mount, 0.05)
	phase = Phase.SHEATHED
	_set_reach(1.0, 0.06)
	await get_tree().create_timer(0.1).timeout
	if id != _seq:
		return
	holster.move(sword, hand_mount, 0.08)
	phase = Phase.DRAWN
	CombatFx.play(self, &"draw", -2.0)
	_set_reach(0.0, 0.12)


func _draw() -> void:
	_seq += 1
	var id := _seq
	phase = Phase.DRAWING
	_set_reach(1.0, REACH_TIME)
	await get_tree().create_timer(REACH_TIME).timeout
	if id != _seq:
		return
	# Hand on the hilt: the blade leaves the saya with it.
	holster.move(sword, hand_mount, DRAW_TIME)
	CombatFx.play(self, &"draw", -6.0)
	_set_reach(0.0, DRAW_TIME)
	await get_tree().create_timer(DRAW_TIME).timeout
	if id != _seq:
		return
	phase = Phase.DRAWN


func _sheathe() -> void:
	_seq += 1
	var id := _seq
	phase = Phase.SHEATHING
	_set_reach(1.0, SHEATHE_CARRY)
	await get_tree().create_timer(SHEATHE_CARRY).timeout
	if id != _seq:
		return
	holster.move(sword, saya_mount, SHEATHE_TIME)
	await get_tree().create_timer(SHEATHE_TIME).timeout
	if id != _seq:
		return
	CombatFx.play(self, &"sheathe", -6.0)
	_set_reach(0.0, 0.2)
	phase = Phase.SHEATHED


func _set_reach(value: float, time: float) -> void:
	if _reach:
		_reach.kill()
	if time <= 0.0:
		pose.reach_hip = value
		return
	_reach = create_tween()
	_reach.tween_property(pose, "reach_hip", value, time).set_trans(Tween.TRANS_SINE)
