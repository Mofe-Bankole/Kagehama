extends CanvasLayer
## F3 debug overlay: fps, frame time (avg / worst over 0.5 s), draw calls,
## memory and player state. Stays for the whole project.

const REFRESH_INTERVAL := 0.5

@onready var _label: Label = $Label

var _elapsed: float = 0.0
var _frames: int = 0
var _worst_ms: float = 0.0


func _ready() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible
		Hitbox.debug_draw = visible


func _process(delta: float) -> void:
	_elapsed += delta
	_frames += 1
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	if _elapsed < REFRESH_INTERVAL:
		return
	if visible:
		_label.text = _build_text(_elapsed * 1000.0 / _frames, _worst_ms)
	_elapsed = 0.0
	_frames = 0
	_worst_ms = 0.0


func _build_text(avg_ms: float, worst_ms: float) -> String:
	var static_mem := Performance.get_monitor(Performance.MEMORY_STATIC)
	var lines: PackedStringArray = [
		"FPS: %d" % Performance.get_monitor(Performance.TIME_FPS),
		"Frame: %.1f ms avg / %.1f ms worst" % [avg_ms, worst_ms],
		"Draw calls: %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"Static mem: %s" % (_mib(static_mem) if static_mem > 0 else "n/a (release build)"),
		"Video mem: %s" % _mib(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"Player: %s" % _player_state(),
		"Blade: %s" % _blade_state(),
		"Target: %s" % _enemy_state(),
	]
	return "\n".join(lines)


func _player_state() -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return "-"
	return "%s  hp %d  posture %d/%d  deflect window %.2f s" % [
		player.get_state_name(), player.health.hp, player.posture.value,
		player.posture.max_posture, player.guard.deflect_window()]


func _blade_state() -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.blade_slot.ability == null:
		return "-"
	var text := player.blade_slot.blade.display_name
	if player.blade_slot.silenced:
		text += "  SILENCED"
	var bonus := player.blade_slot.ability.posture_bonus()
	if bonus > 0.0:
		text += "  ringing (+%d posture)" % bonus
	return text


func _enemy_state() -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var enemy: Node = player.lock_on.target if player and player.lock_on.target \
			else get_tree().get_first_node_in_group(&"enemy")
	return enemy.call(&"get_debug_text") if enemy else "-"


func _mib(bytes: float) -> String:
	return "%.1f MiB" % (bytes / 1048576.0)
