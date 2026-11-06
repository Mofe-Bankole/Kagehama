extends Node
## The Bell Warden's Memory Echo, "The Night the Bell Cracked"
## (MEMORY_ECHO_SYSTEM.md section 5; lines from NARRATIVE_SCRIPT.md section 5).
## After the rite a prompt appears: Sheathe Yoin. Yoin listens, the courtyard
## loses its colour, and the Warden's memory plays with translucent figures.
## The lord is only a voice. Then the present: the Warden is gone, Wasurene
## lies where it fell. The ending card follows. Hold E / A for 1 s to skip.

const ENDING := "res://ui/ending_card.tscn"
const PROMPT_RANGE := 3.2

@export var warden: BellWarden
@export var player: Player
@export var camera: Camera3D
@export var bell: Node3D
@export var courtyard: Node3D

var playing: bool = false
var _prompt: Label3D
var _armed: bool = false
var _skip: SkipListener
var _ghosts: Array[Node3D] = []
var _ghost_mat: StandardMaterial3D
var _cam_tween: Tween
var _leaving: bool = false


func _ready() -> void:
	add_to_group(&"warden_echo")
	_skip = SkipListener.new()
	add_child(_skip)
	_skip.skipped.connect(_finish)
	_skip.hint_changed.connect(func(t: String) -> void: get_node(^"/root/Events").cinematic_hint.emit(t))
	_prompt = Label3D.new()
	_prompt.text = "Sheathe Yoin\nE  /  A"
	_prompt.font = preload("res://ui/fonts/ui_serif.tres")
	_prompt.font_size = 44
	_prompt.pixel_size = 0.004
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.modulate = Color(0.86, 0.8, 0.66)
	_prompt.outline_size = 8
	_prompt.no_depth_test = true
	_prompt.visible = false
	add_child(_prompt)
	get_node(^"/root/Events").cinematic_ended.connect(func() -> void:
		if warden.defeated and not playing:
			_arm.call_deferred())


func _arm() -> void:
	_armed = true
	_prompt.global_position = warden.global_position + Vector3.UP * 2.1


func _process(_delta: float) -> void:
	if playing:
		return
	if not _armed:
		return
	var near := player.global_position.distance_to(warden.global_position) <= PROMPT_RANGE
	_prompt.visible = near
	if near and Input.is_action_just_pressed(&"interact"):
		play()


func play() -> void:
	if playing:
		return
	playing = true
	_armed = false
	_prompt.visible = false
	var events := get_node(^"/root/Events")
	events.cinematic_started.emit()
	_skip.set_deferred(&"active", true)  # not on the press that started it
	player.lock_on.release()
	player.face_point(warden.global_position)

	# Akitsune sheathes Yoin at the spot. The blade listens.
	var carrier: Node = player.get_node(^"Visual/Akitsune/SwordCarrier")
	camera.current = true
	var side := player.global_position + player.global_basis * Vector3(1.4, 1.3, -1.2)
	_shot(side, side + Vector3(0, 0.1, 0), player.global_position + Vector3.UP * 1.0, 2.6, 40.0)
	carrier.set_drawn(false)
	await _wait(1.0)
	if not playing: return
	CombatFx.play(self, &"ring", -6.0, &"Blade")

	# The courtyard loses its colour; the fog comes in.
	var env := (courtyard.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	var t := create_tween().set_parallel()
	t.tween_property(env, "adjustment_saturation", 0.1, 2.5)
	t.tween_property(env, "fog_density", 0.07, 2.5)
	t.tween_property(env, "fog_light_color", Color(0.1, 0.12, 0.17), 2.5)
	await _wait(1.6)
	if not playing: return

	# That night. The Warden at the rope; Akitsune by the bell; a shrouded
	# body on the veranda. The lord is never seen.
	var b := bell.global_position
	b.y = 0.0
	var ghost_warden := _ghost(preload("res://assets/characters/warden/warden_visual.tscn"), b + Vector3(-1.3, 0, 1.4), b + Vector3(0, 0, 0))
	var ghost_akitsune := _ghost(preload("res://assets/characters/akitsune/akitsune.tscn"), b + Vector3(1.6, 0, 2.2), b)
	ghost_akitsune.scale = Vector3.ONE * 0.84
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.26
	capsule.height = 1.6
	body.mesh = capsule
	body.material_override = _ghost_mat
	add_child(body)
	# On the lord's veranda (east), facing the bell.
	body.global_position = Vector3(12.6, 0.95, b.z + 7.5)
	body.rotation = Vector3(0, 0.0, PI * 0.5)
	_ghosts.append(body)
	create_tween().tween_property(_ghost_mat, "albedo_color:a", 0.42, 2.0)
	_shot(b + Vector3(4.2, 2.4, 8.5), b + Vector3(3.2, 2.0, 6.8), b + Vector3(0, 1.4, 0), 9.0, 46.0)
	await _wait(1.4)
	if not playing: return

	# He begins the toll.
	_swing_bell()
	CombatFx.play(self, &"toll", -8.0, &"Ambient")
	await _wait(1.6)
	if not playing: return
	await _line("THE LORD", "Stop it.", 1.8)
	if not playing: return
	await _line("THE BELL WARDEN", "My lord, the pact—", 2.2)
	if not playing: return
	await _line("THE LORD", "I said stop it. Akitsune.", 2.4)
	if not playing: return
	_shot(ghost_akitsune.global_position + Vector3(1.1, 1.6, 1.6), ghost_akitsune.global_position + Vector3(0.9, 1.5, 1.3), ghost_akitsune.global_position + Vector3.UP * 1.3, 5.0, 38.0)
	await _line("AKITSUNE", "My lord…", 1.8)
	if not playing: return
	await _line("THE LORD", "She is all I have left. Do not let it take her.", 3.2)
	if not playing: return

	# He draws and strikes the bell. The toll is cut off halfway; light runs
	# from the crack into his blade and into the Warden.
	var ghost_carrier := ghost_akitsune.get_node_or_null(^"SwordCarrier")
	if ghost_carrier:
		ghost_carrier.set_drawn(true)
	await _wait(0.5)
	if not playing: return
	var lunge := create_tween()
	lunge.tween_property(ghost_akitsune, "global_position", ghost_akitsune.global_position.lerp(b, 0.45), 0.18)
	await _wait(0.18)
	var toll := CombatFx.play(self, &"toll", 4.0)
	_swing_bell()
	events.screen_flash.emit(Color(1.0, 0.85, 0.6, 0.55), 0.05, 0.7)
	CombatFx.motes(self, b + Vector3.UP * 1.6)
	if player.camera_rig:
		player.camera_rig.shake(0.3)
	await _wait(0.55)
	if is_instance_valid(toll):
		toll.stop()
	events.screen_flash.emit(Color.BLACK, 2.6, 1.2)
	await _wait(0.4)
	if not playing: return

	# The present. The Warden is gone; Wasurene lies where it fell.
	for g in _ghosts:
		g.queue_free()
	_ghosts.clear()
	warden.visible = false
	var back := create_tween().set_parallel()
	back.tween_property(env, "adjustment_saturation", 0.85, 1.5)
	back.tween_property(env, "fog_density", 0.045, 1.5)
	back.tween_property(env, "fog_light_color", Color(0.09, 0.1, 0.13), 1.5)
	var blade: Node3D = warden.arms.wasurene
	var at := blade.global_position
	# From the far side of the blade, so Akitsune never blocks it.
	var away := at - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	var across := away.cross(Vector3.UP) * 0.5
	_shot(at + away * 1.5 + across + Vector3.UP * 0.8, at + away * 1.15 + across + Vector3.UP * 0.6, at, 7.0, 38.0)
	await _wait(2.4)
	if not playing: return
	await _line("AKITSUNE", "I knew what I did.", 2.4)
	if not playing: return
	await _line("AKITSUNE", "I never asked who it was for.", 3.0)
	if not playing: return
	await _wait(0.6)
	_finish()


func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	playing = true
	get_node(^"/root/Events").screen_flash.emit(Color.BLACK, 5.0, 1.0)
	var music := get_tree().get_first_node_in_group(&"boss_music")
	if music:
		music.call(&"fade_out", 1.0)
	await get_tree().create_timer(1.1).timeout
	get_tree().change_scene_to_file(ENDING)


# --- Helpers ------------------------------------------------------------------

func _ghost(scene: PackedScene, at: Vector3, look: Vector3) -> Node3D:
	if _ghost_mat == null:
		_ghost_mat = StandardMaterial3D.new()
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.albedo_color = Color(0.62, 0.76, 0.95, 0.0)
		_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := scene.instantiate() as Node3D
	add_child(g)
	g.global_position = at
	var dir := look - at
	dir.y = 0.0
	g.rotation.y = atan2(-dir.x, -dir.z) + PI
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ap: AnimationPlayer in g.find_children("*", "AnimationPlayer", true, false):
		for clip in [&"stance", &"idle"]:
			if ap.has_animation(clip):
				ap.play(clip)
				break
	_ghosts.append(g)
	return g


func _line(speaker: String, text: String, seconds: float) -> Signal:
	get_node(^"/root/Events").subtitle.emit(speaker, text, seconds)
	return _wait(seconds + 0.35)


func _shot(from: Vector3, to: Vector3, look: Vector3, time: float, fov: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	camera.fov = fov
	camera.global_position = from
	camera.look_at(look)
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(k: float) -> void:
		camera.global_position = from.lerp(to, k)
		camera.look_at(look), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)


func _swing_bell() -> void:
	var b := bell.get_node_or_null(^"Bell") as Node3D
	if b == null:
		return
	var t := create_tween()
	t.tween_property(b, "rotation:x", 0.06, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "rotation:x", -0.04, 0.9).set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "rotation:x", 0.0, 1.2).set_trans(Tween.TRANS_SINE)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
