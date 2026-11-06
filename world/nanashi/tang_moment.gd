extends Node
## The tang moment (NARRATIVE_SCRIPT section 2): the first time Akitsune
## draws Yoin, as he comes in sight of the Retainer. A close-up on the
## blade; the smith's name is scratched over and another shows through.
## The Retainer holds still while it plays. Hold E / A to skip.

const TRIGGER_RANGE := 16.0
const SKIP_HOLD := 0.8

@export var player: Player
@export var retainer: Node3D

var done: bool = false
var playing: bool = false
var _camera: Camera3D
var _cam_tween: Tween
var _held: float = 0.0
var _seq: int = 0


func _ready() -> void:
	add_to_group(&"tang_moment")
	_camera = Camera3D.new()
	add_child(_camera)


func _physics_process(delta: float) -> void:
	if playing:
		_held = _held + delta if Input.is_action_pressed(&"interact") else 0.0
		if _held >= SKIP_HOLD:
			_finish()
		return
	if done or not is_instance_valid(retainer) or player.health.is_dead:
		return
	if player.global_position.distance_to(retainer.global_position) <= TRIGGER_RANGE:
		play()


func play() -> void:
	done = true
	playing = true
	_seq += 1
	var id := _seq
	var events := get_node(^"/root/Events")
	retainer.process_mode = Node.PROCESS_MODE_DISABLED
	events.cinematic_started.emit()
	events.cinematic_hint.emit("Hold  E  /  A  to skip")
	player.face_point(retainer.global_position)
	var carrier: Node = player.get_node(^"Visual/Akitsune/SwordCarrier")
	var sword := carrier.get(&"sword") as Node3D
	var blade: BladeData = player.blade_slot.blade
	_camera.current = true

	# He sees the figure at the gate, and draws.
	var b := player.global_basis
	var p := player.global_position
	_shot(p + b * Vector3(0.9, 1.5, 1.6), p + b * Vector3(0.75, 1.45, 1.2), retainer.global_position + Vector3.UP * 1.0, 2.2, 45.0)
	await _wait(0.6)
	if id != _seq: return
	carrier.set_drawn(true)
	await _wait(1.4)
	if id != _seq: return

	# The blade, close, by the hilt. It rings faintly and pales.
	_track(b * Vector3(1.05, 1.4, -1.0), b * Vector3(0.9, 1.35, -0.85), sword, 4.6, 30.0)
	CombatFx.play(self, &"ring", -8.0, &"Blade")
	_glow(sword, blade.glow_color if blade else Color(0.72, 0.86, 1.0))
	await _wait(0.6)
	if id != _seq: return
	events.subtitle.emit("AKITSUNE", "The smith's name is gone.", 2.2)
	await _wait(2.5)
	if id != _seq: return
	events.subtitle.emit("AKITSUNE", "…%s." % (blade.tang_name if blade else "Sayo"), 2.0)
	await _wait(2.2)
	if id != _seq: return

	# Its name.
	# Wide and low in frame, so the title sits above him.
	_shot(p + b * Vector3(-1.6, 1.5, -3.4), p + b * Vector3(-1.4, 1.45, -3.0), p + Vector3.UP * 2.1, 3.6, 46.0)
	if blade:
		events.title_card.emit(blade.reading, "%s  ·  %s" % [blade.display_name, blade.meaning])
	await _wait(3.4)
	if id != _seq: return
	_finish()


func _finish() -> void:
	if not playing:
		return
	_seq += 1
	playing = false
	if _cam_tween:
		_cam_tween.kill()
	var carrier: Node = player.get_node(^"Visual/Akitsune/SwordCarrier")
	carrier.set_drawn(true, false)
	_camera.current = false
	player.camera_rig.get_camera().current = true
	if is_instance_valid(retainer):
		retainer.process_mode = Node.PROCESS_MODE_INHERIT
	var events := get_node(^"/root/Events")
	events.cinematic_hint.emit("")
	events.cinematic_ended.emit()


func _shot(from: Vector3, to: Vector3, look: Vector3, time: float, fov: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	_camera.fov = fov
	_camera.global_position = from
	_camera.look_at(look)
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(k: float) -> void:
		_camera.global_position = from.lerp(to, k)
		_camera.look_at(look), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)


## Near the player (offsets in world axes), looking at a moving target.
func _track(off_from: Vector3, off_to: Vector3, target: Node3D, time: float, fov: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	_camera.fov = fov
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(k: float) -> void:
		_camera.global_position = player.global_position + off_from.lerp(off_to, k)
		_camera.look_at(target.global_position), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)


func _glow(sword: Node3D, color: Color) -> void:
	var mi := sword as MeshInstance3D
	if mi == null:
		return
	var mat := mi.get_active_material(0) as BaseMaterial3D
	if mat == null:
		return
	var glow := mat.duplicate() as BaseMaterial3D
	glow.emission_enabled = true
	glow.emission = color * 1.4
	mi.set_surface_override_material(0, glow)
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_property(glow, "emission", Color.BLACK, 2.0)
	t.tween_callback(mi.set_surface_override_material.bind(0, null))


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
