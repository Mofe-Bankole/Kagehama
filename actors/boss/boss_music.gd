extends Node
## Two synthesized loops on the Music bus: a low drone for The Guardian, the
## drone plus a taiko pulse for The Broken Pact. Crossfades between them.

var _one: AudioStreamPlayer
var _two: AudioStreamPlayer
var _tween: Tween


func _ready() -> void:
	add_to_group(&"boss_music")
	_one = _player(CombatFx.drone_loop(false))
	_two = _player(CombatFx.drone_loop(true))


func set_phase(phase: int) -> void:
	_fade_to(_one, 0.0 if phase == 1 else -80.0, 2.5)
	_fade_to(_two, 0.0 if phase == 2 else -80.0, 1.2)


func fade_out(seconds: float) -> void:
	_fade_to(_one, -80.0, seconds)
	_fade_to(_two, -80.0, seconds)


func stop_now() -> void:
	_one.volume_db = -80.0
	_two.volume_db = -80.0


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"Music"
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


func _fade_to(p: AudioStreamPlayer, db: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(p, "volume_db", db, seconds)
