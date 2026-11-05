class_name BellWarden
extends EnemyBase
## The Bell Warden. Two health bars:
##   1. The Guardian      deliberate Wasurene forms, the hidden needle, the bow
##   2. The Broken Pact   tanto always drawn, interleaved strings, volleys,
##                        the toll arrow, and the Final Toll (perfect deflect)
## A bar falls when its HP runs out (or to a deathblow on a broken posture).
## The first fall plays the transition; the second, the final rite.
## Combat goes through the shared components; this script adds the phase
## structure, weapon changes, projectiles, barks and the two sequences.

const BARK_COOLDOWN := 9.0
## Phase two returns to the Final Toll on a rhythm (canon: the deflection
## that ends the fight must be met, not avoided by staying close).
const FIRST_TOLL := 6.0
const TOLL_INTERVAL := 16.0
const TRANSITION_STAGGER := 1.0
## Held on the Warden under the phase title before control returns.
const TRANSITION_HOLD := 1.6

@export var phase_two_data: EnemyData
@export var arrow_scene: PackedScene
@export var wave_scene: PackedScene
@export var arms: Node
@export var pose_modifier: CombatPoseModifier
## Plays the chest-bell strike during the transition (no hitbox).
@export var transition_toll: AttackData

var phase: int = 1
var bars_left: int = 2
var max_bars: int = 2
var defeated: bool = false

var _phase_one_data: EnemyData
var _engaged: bool = false
var _seq: int = 0
var _bark_ready: float = 0.0
var _toll_clock: float = FIRST_TOLL


func _ready() -> void:
	super()
	_phase_one_data = data
	display_name = "The Bell Warden"
	get_node(^"/root/Events").player_healed.connect(func() -> void:
		if _engaged and state != Mode.FINALE and state != Mode.DEAD:
			_say("Mending what should end.", 2.2))


func _physics_process(delta: float) -> void:
	_bark_ready -= delta
	if phase == 2 and state != Mode.FINALE:
		_toll_clock -= delta
	if not _engaged and state == Mode.IDLE:
		var player := _player()
		if _alive(player) and _distance(player) <= data.alert_range:
			_engage()
	super(delta)


func _engage() -> void:
	_engaged = true
	var music := get_tree().get_first_node_in_group(&"boss_music")
	if music:
		music.set_phase(1)
	_say("The hour is late. Everything is owed.", 3.0)
	get_tree().create_timer(3.1).timeout.connect(_say.bind("You carry an unrung soul, oath-breaker. I will collect it.", 3.4))


func get_debug_text() -> String:
	return "P%d bars %d  %s" % [phase, bars_left, super()]


# --- Hooks from EnemyBase ---------------------------------------------------------

func _choose_pattern() -> AttackPattern:
	if phase == 2 and _toll_clock <= 0.0:
		for p in data.patterns:
			if p.display_name == "The Final Toll":
				_toll_clock = TOLL_INTERVAL
				return p
	return super()


func _on_step_started(attack: AttackData) -> void:
	if attack.weapon_set != arms.current_set:
		arms.set_weapons(attack.weapon_set)
	if attack.silences and _bark_ready <= 0.0:
		_say("Be still. Be forgotten.", 2.0)


func _on_active_started(attack: AttackData) -> void:
	if attack.projectile_speed <= 0.0:
		return
	var player := _player()
	if player == null:
		return
	var chest := player.global_position + Vector3.UP * 1.1
	if attack.pose == &"toll":
		# He strikes the bell in his chest; the sound travels as a wave.
		CombatFx.play(self, &"toll", 2.0)
		get_node(^"/root/Events").screen_flash.emit(Color(0.85, 0.6, 0.3, 0.18), 0.05, 0.6)
		_launch(wave_scene, attack, global_position + Vector3.UP * 1.1 - global_basis.z * 0.8, Vector3(chest.x, global_position.y + 1.1, chest.z))
	else:
		CombatFx.play(self, &"arrow", 0.0)
		_launch(arrow_scene, attack, global_position + Vector3.UP * 1.45 - global_basis.z * 0.6, chest)


func _on_attack_resolved(hit: Hit, outcome: Guard.Outcome) -> void:
	super(hit, outcome)
	if hit.attack.perfect_only and outcome == Guard.Outcome.HIT:
		_say("Again. It is always again.", 2.2)
	elif outcome == Guard.Outcome.DEFLECT and _bark_ready <= 0.0 and randf() < 0.35:
		_say("You hold on to what is not yours.", 2.2)


## A health bar is gone (HP to zero, or a deathblow).
func _on_died() -> void:
	runner.cancel()
	_pattern = null
	_prompt.visible = false
	if bars_left > 1:
		_begin_transition()
	else:
		_begin_finale()


func _scripted_update(delta: float) -> void:
	if runner.is_running():
		runner.update(delta)


## Back to the start of the fight (the player died). Never after the rite.
func reset() -> void:
	if defeated:
		return
	_seq += 1
	phase = 1
	bars_left = max_bars
	data = _phase_one_data
	_apply_data()
	arms.recover_katana()
	arms.set_weapons(&"katana", false)
	arms.set_glow(false)
	pose_modifier.kneel = 0.0
	pose_modifier.ritual = 0.0
	pose_modifier.bow_forward = 0.0
	_engaged = false
	var music := get_tree().get_first_node_in_group(&"boss_music")
	if music:
		music.stop_now()
	if state == Mode.TRANSITION:
		_end_camera(get_tree().get_first_node_in_group(&"cinematic_camera") as Camera3D)
		get_node(^"/root/Events").cinematic_ended.emit()
	super()


# --- Introduction (directed by world/estate/warden_intro.gd) ----------------------

## Beneath the bell, back to the courtyard, every weapon in its place.
func begin_intro(at: Transform3D) -> void:
	_seq += 1
	runner.cancel()
	_pattern = null
	global_transform = at
	velocity = Vector3.ZERO
	state = Mode.INTRO
	guard.invulnerable = true
	arms.set_weapons(&"sheathed", false)


## The fight begins.
func end_intro() -> void:
	if state != Mode.INTRO:
		return
	guard.invulnerable = false
	arms.set_weapons(&"katana", false)
	_engaged = true
	var music := get_tree().get_first_node_in_group(&"boss_music")
	if music:
		music.set_phase(1)
	_cooldown = 1.2
	_enter_circle()


# --- Phase transition ----------------------------------------------------------------

func _begin_transition() -> void:
	var id := _begin_sequence(Mode.TRANSITION)
	bars_left = 1
	posture.reset()
	var events := get_node(^"/root/Events")
	events.cinematic_started.emit()
	var cam := _transition_camera()
	_say("Then let the bell answer for me.", 3.0)
	# Staggers back, steadies, raises his fist to the bell in his chest.
	velocity = global_basis.z * 2.0
	await _wait(TRANSITION_STAGGER)
	if id != _seq:
		return
	runner.start(transition_toll)
	await _wait(transition_toll.startup)
	if id != _seq:
		return
	# Cut in close as the fist meets the bell.
	if cam:
		var t := cam.create_tween()
		var close := global_position + global_basis * Vector3(0.6, 1.45, -1.7)
		cam.global_position = close
		cam.look_at(global_position + Vector3.UP * 1.25)
		t.tween_property(cam, "fov", 34.0, 1.2).from(40.0).set_trans(Tween.TRANS_SINE)
	CombatFx.play(self, &"toll", 3.0)
	get_node(^"/root/Events").screen_flash.emit(Color(0.9, 0.62, 0.3, 0.35), 0.08, 1.2)
	var player := _player() as Player
	if player:
		player.camera_rig.shake(0.25)
	var music := get_tree().get_first_node_in_group(&"boss_music")
	if music:
		music.set_phase(2)
	arms.set_weapons(&"katana_dagger")
	arms.set_glow(true)
	await _wait(transition_toll.active + transition_toll.recovery)
	if id != _seq:
		return
	phase = 2
	_toll_clock = FIRST_TOLL
	data = phase_two_data
	_apply_data()
	health.reset()
	events.boss_phase_changed.emit(2, "破約", "The Broken Pact")
	# Hold on him under the title, then back to the fight.
	await _wait(TRANSITION_HOLD)
	if id != _seq:
		return
	_end_camera(cam)
	events.cinematic_ended.emit()
	_cooldown = 1.0
	_enter_circle()


## Wide from his front-left, slowly closing; the player is in frame.
func _transition_camera() -> Camera3D:
	var cam := get_tree().get_first_node_in_group(&"cinematic_camera") as Camera3D
	if cam == null:
		return null
	cam.fov = 48.0
	var from := global_position + global_basis * Vector3(-2.8, 1.5, -4.2)
	var to := global_position + global_basis * Vector3(-2.0, 1.4, -3.2)
	cam.global_position = from
	cam.look_at(global_position + Vector3.UP * 1.2)
	cam.current = true
	var t := cam.create_tween()
	t.tween_method(func(k: float) -> void:
		cam.global_position = from.lerp(to, k)
		cam.look_at(global_position + Vector3.UP * 1.2), 0.0, 1.0, TRANSITION_STAGGER + 0.6)
	return cam


# --- The final rite ------------------------------------------------------------------

func _begin_finale() -> void:
	if defeated:
		return
	defeated = true
	bars_left = 0
	var id := _begin_sequence(Mode.FINALE)
	var events := get_node(^"/root/Events")
	events.cinematic_started.emit()
	var music := get_tree().get_first_node_in_group(&"boss_music")
	if music:
		music.fade_out(4.0)
	var cam := _start_camera()
	# He staggers. Wasurene leaves his hand.
	pose_modifier.hit_weight = 1.0
	velocity = global_basis.z * 1.2
	await _wait(0.7)
	if id != _seq:
		return
	arms.drop_katana()
	await _wait(0.6)
	# He kneels.
	var t := create_tween()
	t.tween_property(pose_modifier, "kneel", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	await _wait(1.7)
	# He draws the tanto and turns it toward himself.
	arms.set_weapons(&"ritual")
	var t2 := create_tween()
	t2.tween_property(pose_modifier, "ritual", 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	await _wait(1.0)
	events.subtitle.emit("THE BELL WARDEN", "…It was never finished. The toll.", 2.6)
	await _wait(2.7)
	events.subtitle.emit("THE BELL WARDEN", "It was never—", 1.1)
	await _wait(1.0)
	# The act itself is not shown: a cut to black, and one toll.
	events.screen_flash.emit(Color.BLACK, 1.6, 1.4)
	CombatFx.play(self, &"toll", 4.0)
	await _wait(0.3)
	pose_modifier.bow_forward = 1.0
	arms.set_glow(false)
	await _wait(4.2)
	if id != _seq:
		return
	# Stillness, then control returns. He stays as he is.
	_end_camera(cam)
	events.cinematic_ended.emit()
	state = Mode.DEAD
	_shape.set_deferred(&"disabled", true)
	_hurtbox.set_deferred(&"monitorable", false)


func _start_camera() -> Camera3D:
	var cam := get_tree().get_first_node_in_group(&"cinematic_camera") as Camera3D
	if cam == null:
		return null
	# Low, from his left front, slowly closing in.
	var side := global_basis.x * -2.6 + global_basis.z * -3.4
	cam.global_position = global_position + side + Vector3.UP * 1.2
	cam.look_at(global_position + Vector3.UP * 0.9)
	cam.current = true
	var target := global_position + side * 0.62 + Vector3.UP * 1.0
	var t := cam.create_tween()
	t.tween_property(cam, "global_position", target, 8.0).set_trans(Tween.TRANS_SINE)
	return cam


func _end_camera(cam: Camera3D) -> void:
	if cam:
		cam.current = false
	var player := _player() as Player
	if player:
		player.camera_rig.get_camera().current = true


# --- Helpers ---------------------------------------------------------------------------

func _begin_sequence(mode: Mode) -> int:
	_seq += 1
	runner.cancel()
	_pattern = null
	state = mode
	return _seq


func _apply_data() -> void:
	health.max_hp = data.max_hp
	posture.max_posture = data.max_posture
	posture.regen_delay = data.posture_regen_delay
	posture.regen_rate = data.posture_regen_rate
	guard.ai_deflect_chance = data.deflect_chance
	guard.ai_block_chance = data.block_chance


func _launch(scene: PackedScene, attack: AttackData, from: Vector3, toward: Vector3) -> void:
	var proj := scene.instantiate() as Projectile
	get_tree().current_scene.add_child(proj)
	proj.launch(attack, self, guard, from, toward)


func _say(text: String, seconds: float) -> void:
	_bark_ready = BARK_COOLDOWN
	get_node(^"/root/Events").subtitle.emit("THE BELL WARDEN", text, seconds)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
