extends Node
## The Bell Warden's introduction. Plays every time the encounter begins:
## when the estate loads, and again after every player death / reset.
## Built from canon only: the arrival lines, Akitsune's reply, Yoin waking
## before the Warden is seen, the Warden beneath the bell "not turning".
## E / gamepad A skips to the end state (both blades drawn, AI started).

const SKIP_HINT := "Hold  E  /  A  to skip"
## Seconds the skip button must be held (a tap never skips).
const SKIP_HOLD := 0.8

@export var warden: BellWarden
@export var player: Player
@export var camera: Camera3D
@export var bell: Node3D
## Where the Warden waits, and where Akitsune's walk ends.
@export var warden_mark: Node3D
@export var player_start: Node3D
@export var player_mark: Node3D

var playing: bool = false
var _seq: int = 0
var _cam_tween: Tween
var _bell_tween: Tween
var _skip_held: float = 0.0


func _ready() -> void:
	add_to_group(&"warden_intro")
	get_node(^"/root/Events").player_respawned.connect(func() -> void: play.call_deferred())
	play.call_deferred()


func _process(delta: float) -> void:
	if not playing:
		_skip_held = 0.0
		return
	_skip_held = _skip_held + delta if Input.is_action_pressed(&"interact") else 0.0
	if _skip_held >= SKIP_HOLD:
		_skip_held = 0.0
		skip()


func play() -> void:
	if warden.defeated:
		return
	_seq += 1
	var id := _seq
	playing = true
	var events := get_node(^"/root/Events")
	warden.begin_intro(_facing(warden_mark, bell.global_position, true))
	player.global_transform = player_start.global_transform
	player.velocity = Vector3.ZERO
	events.cinematic_started.emit()
	events.cinematic_hint.emit(SKIP_HINT)
	var carrier: Node = player.get_node(^"Visual/Akitsune/SwordCarrier")
	carrier.set_drawn(false, false)
	camera.current = true

	# 1. The estate: high over the courtyard toward the bell, pushing in.
	_shot(Vector3(1.5, 6.0, 4.5), Vector3(0.8, 4.6, -0.5), bell.global_position + Vector3(0, 1.0, 0), 3.2, 55.0)
	await _wait(0.5)
	if id != _seq: return
	CombatFx.play(self, &"toll", -12.0, &"Ambient")
	await _wait(2.7)
	if id != _seq: return

	# 2. Akitsune enters, cautious, hand near the hilt.
	player.cinematic_target = player_mark.global_position
	_follow_shot(Vector3(0.7, 1.4, 2.8), Vector3(0.6, 1.2, 2.2), 4.0, 50.0)
	await _wait(4.0)
	if id != _seq: return

	# 3. Yoin wakes before the Warden is seen.
	player.cinematic_target = null
	var hip := player.global_position + Vector3.UP * 0.95
	_shot_world(hip + player.global_basis * Vector3(-0.9, 0.25, -0.6), hip + player.global_basis * Vector3(-0.75, 0.3, -0.45), hip, 2.4, 38.0)
	_yoin_stirs()
	await _wait(2.4)
	if id != _seq: return

	# 4. The Warden beneath the bell. He does not turn.
	var shoulder := player.global_position + player.global_basis * Vector3(0.95, 1.75, 1.3)
	_shot_world(shoulder, shoulder + Vector3(0, 0, -0.4), warden.global_position + Vector3.UP * 1.3, 3.2, 32.0)
	_say("The hour is late. Everything is owed.", 3.0)
	await _wait(3.2)
	if id != _seq: return

	# 5. He turns. His weapons, then his face. He draws Wasurene.
	var face_player := _facing(warden, player.global_position, false)
	# Turn by yaw (a clean rotation; interpolating the basis would shear it).
	var yaw0 := warden.rotation.y
	var yaw1 := face_player.basis.get_euler().y
	var turn := warden.create_tween()
	turn.tween_method(func(t: float) -> void: warden.rotation.y = lerp_angle(yaw0, yaw1, t), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	var low := warden.global_position + face_player.basis * Vector3(0.9, 0.9, -1.5)
	_shot_world(low, warden.global_position + face_player.basis * Vector3(0.7, 1.75, -2.2), warden.global_position + Vector3.UP * 1.0, 2.4, 40.0)
	await _wait(1.7)
	if id != _seq: return
	# Close on Wasurene at his hip, following the blade as it comes out.
	_track_shot(face_player.basis * Vector3(-0.55, 1.05, -0.85), face_player.basis * Vector3(-0.4, 1.3, -1.05), warden.arms.wasurene, 1.6, 30.0)
	await _wait(0.35)
	if id != _seq: return
	warden.arms.set_weapons(&"katana")
	await _wait(1.25)
	if id != _seq: return

	# 6. His claim.
	var medium := warden.global_position + face_player.basis * Vector3(-0.8, 1.6, -3.0)
	_shot_world(medium, medium + face_player.basis * Vector3(0, 0, 0.4), warden.global_position + Vector3.UP * 1.35, 2.8, 42.0)
	_say("You carry an unrung soul, oath-breaker. I will collect it.", 2.8)
	await _wait(2.8)
	if id != _seq: return

	# 7. Akitsune's answer, and Yoin drawn.
	var reverse := player.global_position + player.global_basis * Vector3(-0.7, 1.55, -1.6)
	player.face_point(warden.global_position)
	_shot_world(reverse, reverse + player.global_basis * Vector3(0.1, 0, 0.3), player.global_position + Vector3.UP * 1.4, 2.0, 40.0)
	events.subtitle.emit("AKITSUNE", "You'll have to take it.", 1.8)
	await _wait(0.6)
	if id != _seq: return
	carrier.set_drawn(true)
	await _wait(1.4)
	if id != _seq: return

	# 8. The bell answers. The fight begins.
	CombatFx.play(self, &"toll", 2.0)
	_swing_bell()
	events.screen_flash.emit(Color(0.85, 0.6, 0.3, 0.2), 0.05, 0.8)
	await _wait(0.5)
	if id != _seq: return
	_finish()


## Jump to the end state, cleanly.
func skip() -> void:
	if not playing:
		return
	_seq += 1
	player.cinematic_target = null
	player.global_transform = _facing(player_mark, warden_mark.global_position, false)
	warden.global_transform = _facing(warden_mark, player_mark.global_position, false)
	var carrier: Node = player.get_node(^"Visual/Akitsune/SwordCarrier")
	carrier.set_drawn(true, false)
	_finish()


func _finish() -> void:
	playing = false
	if _cam_tween:
		_cam_tween.kill()
	camera.current = false
	player.camera_rig.get_camera().current = true
	player.lock_on.release()
	var events := get_node(^"/root/Events")
	events.cinematic_hint.emit("")
	events.cinematic_ended.emit()
	warden.end_intro()


# --- Staging helpers ------------------------------------------------------------

## A transform at `node` facing `point` (or facing away if `away`).
func _facing(node: Node3D, point: Vector3, away: bool) -> Transform3D:
	var dir := point - node.global_position
	dir.y = 0.0
	if away:
		dir = -dir
	var yaw := atan2(-dir.x, -dir.z) + (PI if away else 0.0)
	return Transform3D(Basis(Vector3.UP, yaw), node.global_position)


## Camera move in courtyard space (relative to the player's start).
func _shot(from: Vector3, to: Vector3, look: Vector3, time: float, fov: float) -> void:
	_shot_world(player_start.global_position + from, player_start.global_position + to, look, time, fov)


func _shot_world(from: Vector3, to: Vector3, look: Vector3, time: float, fov: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	camera.fov = fov
	camera.global_position = from
	camera.look_at(look)
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(t: float) -> void:
		camera.global_position = from.lerp(to, t)
		camera.look_at(look), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)


## Near the Warden (offsets in world axes, relative to him), always
## looking at `target` as it moves.
func _track_shot(off_from: Vector3, off_to: Vector3, target: Node3D, time: float, fov: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	camera.fov = fov
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(t: float) -> void:
		camera.global_position = warden.global_position + off_from.lerp(off_to, t)
		camera.look_at(target.global_position), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)


## Low behind Akitsune, following his walk.
func _follow_shot(offset_from: Vector3, offset_to: Vector3, time: float, fov: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	camera.fov = fov
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(t: float) -> void:
		var o := offset_from.lerp(offset_to, t)
		camera.global_position = player.global_position + player.global_basis * Vector3(o.x, o.y, o.z)
		camera.look_at(player.global_position + Vector3.UP * 1.1 - player.global_basis.z * 4.0), 0.0, 1.0, time)


## Yoin gives a faint after-tone and a pale glow; his hand goes to the hilt.
func _yoin_stirs() -> void:
	CombatFx.play(self, &"ring", -10.0, &"Blade")
	var sword := player.get_node(^"Visual/Akitsune/SwordCarrier").get(&"sword") as MeshInstance3D
	var mat := sword.get_active_material(0) as BaseMaterial3D
	if mat:
		var glow := mat.duplicate() as BaseMaterial3D
		glow.emission_enabled = true
		glow.emission = Color(0.72, 0.86, 1.0) * 1.2
		sword.set_surface_override_material(0, glow)
		var t := create_tween()
		t.tween_property(glow, "emission", Color.BLACK, 2.2)
		t.tween_callback(sword.set_surface_override_material.bind(0, null))
	var pose: CombatPoseModifier = player.get_node(^"Visual/Akitsune/Model/Samurai_metarig/GeneralSkeleton/CombatPose")
	var r := create_tween()
	r.tween_property(pose, "reach_hip", 0.6, 0.6).set_trans(Tween.TRANS_SINE)
	r.tween_interval(1.2)
	r.tween_property(pose, "reach_hip", 0.0, 0.5)


func _swing_bell() -> void:
	var b := bell.get_node_or_null(^"Bell") as Node3D
	if b == null:
		return
	if _bell_tween:
		_bell_tween.kill()
	_bell_tween = create_tween()
	_bell_tween.tween_property(b, "rotation:x", 0.06, 0.5).set_trans(Tween.TRANS_SINE)
	_bell_tween.tween_property(b, "rotation:x", -0.04, 0.9).set_trans(Tween.TRANS_SINE)
	_bell_tween.tween_property(b, "rotation:x", 0.0, 1.2).set_trans(Tween.TRANS_SINE)


func _say(text: String, seconds: float) -> void:
	get_node(^"/root/Events").subtitle.emit("THE BELL WARDEN", text, seconds)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
