extends CanvasLayer
## Combat HUD: player health and posture (bottom), nearest enemy (top).
## Polls values each frame; it never changes combat state.

const ENEMY_SHOW_RANGE := 15.0

var _player_hp: ProgressBar
var _player_posture: ProgressBar
var _enemy_box: Control
var _enemy_hp: ProgressBar
var _enemy_posture: ProgressBar
var _enemy_name: Label
var _status: Label
var _fade: ColorRect


func _ready() -> void:
	_player_hp = _bar(Color(0.75, 0.12, 0.12), Vector2(40, 670), Vector2(320, 14))
	_player_posture = _bar(Color(0.95, 0.7, 0.2), Vector2(490, 640), Vector2(300, 8))
	_enemy_box = Control.new()
	add_child(_enemy_box)
	_enemy_name = Label.new()
	_enemy_name.position = Vector2(440, 14)
	_enemy_name.add_theme_constant_override(&"outline_size", 4)
	_enemy_name.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_enemy_box.add_child(_enemy_name)
	_enemy_hp = _bar(Color(0.75, 0.12, 0.12), Vector2(440, 42), Vector2(400, 12), _enemy_box)
	_enemy_posture = _bar(Color(0.95, 0.7, 0.2), Vector2(490, 60), Vector2(300, 8), _enemy_box)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.size = Vector2(1280, 720)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_status = Label.new()
	_status.position = Vector2(0, 300)
	_status.size = Vector2(1280, 60)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override(&"font_size", 32)
	_status.add_theme_constant_override(&"outline_size", 8)
	_status.add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_child(_status)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var dead := player != null and player.health.is_dead
	_fade.color.a = move_toward(_fade.color.a, 0.8 if dead else 0.0, delta * (0.8 if dead else 2.5))
	if player:
		_set_bar(_player_hp, player.health.hp, player.health.max_hp)
		_set_bar(_player_posture, player.posture.value, player.posture.max_posture)
		_status.text = "You died" if player.health.is_dead \
				else ("Posture broken" if player.posture.is_broken else "")
	var enemy := _nearest_enemy(player)
	_enemy_box.visible = enemy != null
	if enemy:
		var health := enemy.get_node(^"Health") as Health
		var posture := enemy.get_node(^"Posture") as Posture
		_set_bar(_enemy_hp, health.hp, health.max_hp)
		_set_bar(_enemy_posture, posture.value, posture.max_posture)
		var display_name: Variant = enemy.get(&"display_name")
		_enemy_name.text = str(display_name) if display_name else String(enemy.name)


func _nearest_enemy(player: Node3D) -> Node3D:
	if player == null:
		return null
	if player.lock_on.target:
		return player.lock_on.target
	var best: Node3D = null
	var best_dist := ENEMY_SHOW_RANGE
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not enemy.call(&"is_targetable"):
			continue
		var dist := player.global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best = enemy
			best_dist = dist
	return best


func _set_bar(bar: ProgressBar, value: float, max_value: float) -> void:
	bar.max_value = max_value
	bar.value = value


func _bar(color: Color, pos: Vector2, size: Vector2, parent: Node = self) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.position = pos
	bar.size = size
	bar.custom_minimum_size = size
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.55)
	bar.add_theme_stylebox_override(&"fill", fill)
	bar.add_theme_stylebox_override(&"background", background)
	parent.add_child(bar)
	return bar
