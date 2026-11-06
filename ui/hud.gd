extends CanvasLayer
## Combat HUD. Player: name, health and posture (bottom). Enemy: name with
## rules, health and posture (top), fading in when one is near or locked.
## Yoin's ring, first-time canon hints, and the "Forgotten" death screen.
## Polls values each frame; it never changes combat state.

const ENEMY_SHOW_RANGE := 15.0
const RESONANCE_HINT := "Yoin rings after a perfect deflect. Strike while it rings."
const SILENCED_HINT := "Yoin has been silenced. Your blade is still your own."
const DEATH_TEXT := "Forgotten"
const PLAYER_NAME := "AKITSUNE"
const RING_COLOR := Color(0.72, 0.86, 1.0)
const GOURD_COLOR := Color(0.72, 0.5, 0.26)
const HEAL_COLOR := Color(1.0, 0.86, 0.6)
const GOURD_LINES := {"empty": "The gourd is empty.", "whole": "You are whole."}
const PHASE_NAMES := {1: "I  ·  THE GUARDIAN", 2: "II  ·  THE BROKEN PACT"}


## Three gourd silhouettes: filled while charges remain.
class GourdIcons extends Control:
	var charges: int = 3
	var max_charges: int = 3
	var deny: float = 0.0
	var glow: float = 0.0

	func _draw() -> void:
		for i in max_charges:
			var c := Vector2(9 + i * 20, 10)
			var full := i < charges
			var col := GOURD_COLOR if full else Color(0.35, 0.3, 0.26, 0.6)
			col = col.lerp(Color(0.9, 0.2, 0.15), deny).lerp(HEAL_COLOR, glow * (1.0 if full else 0.0))
			if full:
				draw_circle(c + Vector2(0, 3), 5.5, col)
				draw_circle(c + Vector2(0, -4), 3.8, col)
			else:
				draw_arc(c + Vector2(0, 3), 5.5, 0, TAU, 16, col, 1.2, true)
				draw_arc(c + Vector2(0, -4), 3.8, 0, TAU, 12, col, 1.2, true)
			draw_line(c + Vector2(-3, -0.5), c + Vector2(3, -0.5), Color(0.55, 0.14, 0.1, col.a), 1.5)
const GILT := Color(0.8, 0.7, 0.5)
const INK := Color(0.02, 0.02, 0.03)

const SERIF := preload("res://ui/fonts/ui_serif.tres")
const SERIF_CAPS := preload("res://ui/fonts/ui_serif_caps.tres")
const SERIF_LIGHT := preload("res://ui/fonts/ui_serif_light.tres")
const MINCHO := preload("res://ui/fonts/ui_mincho.tres")

# Posture colour ramp: calm pale gold -> strained orange -> breaking vermilion.
const POSTURE_CALM := Color(0.86, 0.76, 0.5)
const POSTURE_STRAIN := Color(0.96, 0.55, 0.18)
const POSTURE_BREAK := Color(0.92, 0.2, 0.1)


## Thin double ring that drains with Yoin's resonance.
class ResonanceRing extends Control:
	var amount: float = 0.0

	func _draw() -> void:
		if amount <= 0.0:
			return
		var c := RING_COLOR
		var center := size * 0.5
		c.a = 0.35 * amount
		draw_arc(center, 15.0, 0.0, TAU, 48, c, 1.0, true)
		c.a = minf(1.0, amount * 1.4)
		draw_arc(center, 11.0, -PI * 0.5, -PI * 0.5 + TAU * amount, 48, c, 2.5, true)
		draw_circle(center, 2.0 * amount, c)


var _player_hp: InkBar
var _player_posture: InkBar
var _player_block: Control
var _enemy_block: Control
var _enemy_name: Label
var _enemy_hp: InkBar
var _enemy_posture: InkBar
var _broken_label: Label
var _status: Label
var _fade: ColorRect
var _ring: ResonanceRing
var _ring_label: Label
var _hint: Label
var _hint_time: float = 0.0
var _shown_hints: Dictionary = {}
var _bound_slot: BladeSlot
var _bound_enemy: Node
var _was_dead: bool = false
var _subtitle: Label
var _subtitle_time: float = 0.0
var _phase_title: Label
var _phase_sub: Label
var _phase_time: float = 0.0
var _flash: ColorRect
var _flash_tween: Tween
var _cinematic: bool = false
var _layout_size: Vector2 = Vector2.ZERO
var _shown_bars: int = -1
var _hp_label: Label
var _gourds: GourdIcons
var _phase_label: Label
var _vignette: ColorRect
var _bound_player: Player
var _bars: Array[ColorRect] = []
var _bar_amount: float = 0.0
var _cine_hint: Label


func _ready() -> void:
	add_child(PauseMenu.new())
	# Player, bottom-left.
	_player_block = Control.new()
	_player_block.position = Vector2(44, 628)
	add_child(_player_block)
	var name_label := _label(PLAYER_NAME, SERIF_CAPS, 17, GILT)
	name_label.position = Vector2(2, -4)
	_player_block.add_child(name_label)
	_player_hp = _bar(Vector2(0, 26), Vector2(300, 12), _player_block)
	_player_hp.notches = 4
	_hp_label = _label("", SERIF_LIGHT, 15, Color(0.85, 0.8, 0.72))
	_hp_label.position = Vector2(310, 18)
	_player_block.add_child(_hp_label)
	_gourds = GourdIcons.new()
	_gourds.position = Vector2(0, 46)
	_gourds.size = Vector2(80, 22)
	_player_block.add_child(_gourds)

	# Player posture, centred at the bottom.
	_player_posture = _bar(Vector2(470, 664), Vector2(340, 8), self)
	_posture_style(_player_posture)
	_broken_label = _label("", SERIF, 20, POSTURE_BREAK)
	_broken_label.position = Vector2(0, 634)
	_broken_label.size = Vector2(1280, 26)
	_broken_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_broken_label)

	# Yoin ring, above the posture bar.
	_ring = ResonanceRing.new()
	_ring.position = Vector2(624, 610)
	_ring.size = Vector2(32, 32)
	add_child(_ring)
	# The blade's name, shown while it rings.
	_ring_label = _label("余韻", MINCHO, 18, RING_COLOR)
	_ring_label.size = Vector2(120, 24)
	_ring_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ring_label.modulate.a = 0.0
	add_child(_ring_label)

	# Enemy, top-centre.
	_enemy_block = Control.new()
	_enemy_block.position = Vector2(0, 18)
	_enemy_block.size = Vector2(1280, 80)
	_enemy_block.modulate.a = 0.0
	_enemy_block.draw.connect(_draw_enemy_rules)
	add_child(_enemy_block)
	_enemy_name = _label("", SERIF_CAPS, 24, Color(0.9, 0.86, 0.78))
	_enemy_name.size = Vector2(1280, 32)
	_enemy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_block.add_child(_enemy_name)
	_enemy_hp = _bar(Vector2(440, 40), Vector2(400, 9), _enemy_block)
	_enemy_hp.notches = 4
	_enemy_posture = _bar(Vector2(500, 60), Vector2(280, 7), _enemy_block)
	_posture_style(_enemy_posture)
	_phase_label = _label("", SERIF_LIGHT, 14, Color(0.78, 0.72, 0.62))
	_phase_label.size = Vector2(1280, 20)
	_phase_label.position = Vector2(0, 92)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_block.add_child(_phase_label)
	# Low-health vignette (a faint red breath at the edges).
	_vignette = ColorRect.new()
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := ShaderMaterial.new()
	vs.shader = Shader.new()
	vs.shader.code = "shader_type canvas_item;\nuniform float amount = 0.0;\nvoid fragment() {\n\tvec2 d = UV - 0.5;\n\tfloat v = smoothstep(0.35, 0.75, length(d * vec2(1.2, 1.0)));\n\tCOLOR = vec4(0.45, 0.02, 0.02, v * amount);\n}\n"
	_vignette.material = vs
	add_child(_vignette)
	move_child(_vignette, 0)

	# First-time hints.
	_hint = _label("", SERIF_LIGHT, 22, RING_COLOR)
	_hint.position = Vector2(0, 560)
	_hint.size = Vector2(1280, 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)

	# Death: fade to black, then the word.
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.size = Vector2(1280, 720)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	# Subtitles (speaker in caps, line in the serif).
	_subtitle = _label("", SERIF, 26, Color(0.92, 0.9, 0.85))
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.modulate.a = 0.0
	add_child(_subtitle)
	# Boss phase title card.
	_phase_title = _label("", MINCHO, 64, Color(0.86, 0.62, 0.32))
	_phase_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_title.modulate.a = 0.0
	add_child(_phase_title)
	_phase_sub = _label("", SERIF_CAPS, 26, Color(0.85, 0.8, 0.7))
	_phase_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_sub.modulate.a = 0.0
	add_child(_phase_sub)
	# Letterbox for cinematics.
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 1)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		_bars.append(bar)
	_cine_hint = _label("", SERIF_LIGHT, 15, Color(0.6, 0.58, 0.54))
	_cine_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_cine_hint)
	_flash = ColorRect.new()
	_flash.color = Color(0, 0, 0, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	var events := get_node(^"/root/Events")
	events.subtitle.connect(_on_subtitle)
	events.boss_phase_changed.connect(_on_phase_changed)
	events.title_card.connect(func(title: String, sub: String) -> void: _on_phase_changed(0, title, sub))
	events.screen_flash.connect(_on_flash)
	events.cinematic_started.connect(func() -> void: _cinematic = true)
	events.cinematic_ended.connect(func() -> void: _cinematic = false)
	events.cinematic_hint.connect(func(text: String) -> void: _cine_hint.text = text)
	_status = _label(DEATH_TEXT, SERIF_CAPS, 64, Color(0.82, 0.78, 0.7))
	_status.position = Vector2(0, 300)
	_status.size = Vector2(1280, 90)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.modulate.a = 0.0
	add_child(_status)


## Positions everything from the visible area, so the HUD stays centred
## whatever the window's aspect ratio (stretch mode is "expand").
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs == _layout_size:
		return
	_layout_size = vs
	var cx := vs.x * 0.5
	_player_block.position = Vector2(44, vs.y - 92)
	_player_posture.position = Vector2(cx - _player_posture.size.x * 0.5, vs.y - 56)
	_broken_label.position = Vector2(0, vs.y - 88)
	_broken_label.size.x = vs.x
	_ring.position = Vector2(cx - 16, vs.y - 112)
	_ring_label.position = Vector2(cx - 60, vs.y - 140)
	_enemy_block.size.x = vs.x
	_enemy_name.size.x = vs.x
	_enemy_hp.position.x = cx - _enemy_hp.size.x * 0.5
	_enemy_posture.position.x = cx - _enemy_posture.size.x * 0.5
	_enemy_block.queue_redraw()
	_hint.position = Vector2(0, vs.y - 168)
	_hint.size.x = vs.x
	_fade.size = vs
	_vignette.size = vs
	_cine_hint.position = Vector2(vs.x - 340, vs.y - 34)
	_cine_hint.size = Vector2(300, 24)
	_phase_label.size.x = vs.x
	_status.position = Vector2(0, vs.y * 0.5 - 60)
	_status.size.x = vs.x
	_subtitle.position = Vector2(vs.x * 0.15, vs.y - 230)
	_subtitle.size = Vector2(vs.x * 0.7, 60)
	_phase_title.position = Vector2(0, vs.y * 0.32)
	_phase_title.size = Vector2(vs.x, 80)
	_phase_sub.position = Vector2(0, vs.y * 0.32 + 82)
	_phase_sub.size = Vector2(vs.x, 36)
	_flash.size = vs


func _process(delta: float) -> void:
	_layout()
	_hint_time = maxf(_hint_time - delta, 0.0)
	_hint.modulate.a = clampf(_hint_time, 0.0, 1.0)
	_bar_amount = move_toward(_bar_amount, 1.0 if _cinematic else 0.0, delta * 2.2)
	var vs2 := get_viewport().get_visible_rect().size
	var bh := vs2.y * 0.11 * ease(_bar_amount, -2.0)
	_bars[0].position = Vector2(0, 0)
	_bars[0].size = Vector2(vs2.x, bh)
	_bars[1].position = Vector2(0, vs2.y - bh)
	_bars[1].size = Vector2(vs2.x, bh)
	_cine_hint.visible = _cinematic
	_subtitle_time = maxf(_subtitle_time - delta, 0.0)
	_subtitle.modulate.a = clampf(_subtitle_time * 3.0, 0.0, 1.0)
	_phase_time = maxf(_phase_time - delta, 0.0)
	var pa := clampf(minf(_phase_time, 4.0 - _phase_time) * 1.5, 0.0, 1.0)
	_phase_title.modulate.a = pa
	_phase_sub.modulate.a = pa
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var dead := player.health.is_dead
	_fade.color.a = move_toward(_fade.color.a, 0.85 if dead else 0.0, delta * (1.1 if dead else 2.5))
	_status.modulate.a = move_toward(_status.modulate.a, 1.0 if dead and _fade.color.a > 0.35 else 0.0, delta * (1.6 if dead else 3.0))
	if _was_dead and not dead:
		_player_hp.snap()
		_player_posture.snap()
	_was_dead = dead

	_bind_blade(player.blade_slot)
	_bind_player(player)
	_hp_label.text = "%d / %d" % [ceili(player.health.hp), int(player.health.max_hp)]
	_gourds.charges = player.gourd_charges
	_gourds.max_charges = player.gourd_charges_max
	_gourds.deny = move_toward(_gourds.deny, 0.0, delta * 2.0)
	_gourds.glow = move_toward(_gourds.glow, 0.0, delta * 1.2)
	_gourds.queue_redraw()
	var low := clampf(1.0 - player.health.hp / (player.health.max_hp * 0.25), 0.0, 1.0) if not dead else 0.0
	(_vignette.material as ShaderMaterial).set_shader_parameter(&"amount", low * (0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.004)))
	var ability := player.blade_slot.ability
	var ringing := ability != null and ability.posture_bonus() > 0.0
	_ring.amount = clampf(float(ability.get(&"time_left")) / 1.2, 0.0, 1.0) if ringing else 0.0
	_ring.queue_redraw()
	_ring_label.modulate.a = _ring.amount

	_player_hp.set_values(player.health.hp, player.health.max_hp)
	_player_hp.pulse = clampf(1.0 - player.health.hp / (player.health.max_hp * 0.3), 0.0, 1.0)
	_update_posture(_player_posture, player.posture)
	_broken_label.text = "Posture broken" if player.posture.is_broken else ""
	_player_block.modulate.a = move_toward(_player_block.modulate.a, 0.0 if dead else 1.0, delta * 3.0)

	var enemy := _nearest_enemy(player)
	if _cinematic:
		enemy = null
	_player_block.visible = not _cinematic
	_player_posture.visible = not _cinematic
	_enemy_block.modulate.a = move_toward(_enemy_block.modulate.a, 1.0 if enemy else 0.0, delta * 3.0)
	if enemy:
		if enemy != _bound_enemy:
			_bound_enemy = enemy
			var display_name: Variant = enemy.get(&"display_name")
			_enemy_name.text = str(display_name).to_upper() if display_name else String(enemy.name).to_upper()
			_enemy_block.queue_redraw()
		var health := enemy.get_node(^"Health") as Health
		var posture := enemy.get_node(^"Posture") as Posture
		var bars: Variant = enemy.get(&"bars_left")
		if bars != null and int(bars) != _shown_bars:
			_shown_bars = int(bars)
			_enemy_block.queue_redraw()
		_enemy_hp.set_values(health.hp, health.max_hp)
		var phase: Variant = enemy.get(&"phase")
		_phase_label.text = PHASE_NAMES.get(int(phase), "") if phase != null else ""
		var bronze := phase != null and int(phase) == 2
		_enemy_hp.fill_color = Color(0.55, 0.22, 0.08) if bronze else Color(0.62, 0.09, 0.08)
		_enemy_hp.fill_light = Color(0.88, 0.5, 0.22) if bronze else Color(0.86, 0.22, 0.16)
		_update_posture(_enemy_posture, posture)


func _update_posture(bar: InkBar, posture: Posture) -> void:
	var ratio := posture.value / maxf(posture.max_posture, 0.001)
	bar.set_values(posture.value, posture.max_posture)
	var col := POSTURE_CALM.lerp(POSTURE_STRAIN, clampf(ratio / 0.7, 0.0, 1.0))
	if ratio > 0.7:
		col = POSTURE_STRAIN.lerp(POSTURE_BREAK, clampf((ratio - 0.7) / 0.3, 0.0, 1.0))
	bar.fill_color = col.darkened(0.25)
	bar.fill_light = col
	bar.pulse = 1.0 if posture.is_broken else clampf((ratio - 0.8) / 0.2, 0.0, 1.0)


## Thin gilt rules either side of the enemy's name, with a small diamond.
func _draw_enemy_rules() -> void:
	if _enemy_name.text.is_empty():
		return
	var text_w := SERIF_CAPS.get_string_size(_enemy_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var y := 17.0
	var cx := _enemy_block.size.x * 0.5
	var half := text_w * 0.5 + 18.0
	var c := Color(GILT, 0.6)
	_enemy_block.draw_line(Vector2(cx - half - 140, y), Vector2(cx - half, y), c, 1.0, true)
	_enemy_block.draw_line(Vector2(cx + half, y), Vector2(cx + half + 140, y), c, 1.0, true)
	for sx: float in [-1.0, 1.0]:
		var p := Vector2(cx + sx * (half + 4), y)
		_enemy_block.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3), p + Vector2(3, 0), p + Vector2(0, 3), p + Vector2(-3, 0)]), GILT)
	# Health bars remaining (bosses): filled diamonds under the name.
	var max_bars: Variant = _bound_enemy.get(&"max_bars") if _bound_enemy else null
	if max_bars != null:
		for i in int(max_bars):
			var p := Vector2(cx - (int(max_bars) - 1) * 9.0 + i * 18.0, 83.0)
			var pts := PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)])
			if i < _shown_bars:
				_enemy_block.draw_colored_polygon(pts, Color(0.75, 0.15, 0.12))
			pts.append(pts[0])
			_enemy_block.draw_polyline(pts, GILT, 1.0, true)


func _on_subtitle(speaker: String, text: String, seconds: float) -> void:
	_subtitle.text = ("%s\n%s" % [speaker, text]) if speaker != "" else text
	_subtitle.text = text
	_subtitle_time = seconds


func _on_phase_changed(_phase: int, title: String, sub: String) -> void:
	_phase_title.text = title
	_phase_sub.text = sub.to_upper()
	_phase_time = 4.0


func _on_flash(color: Color, hold: float, fade: float) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.color = color
	_flash_tween = create_tween()
	_flash_tween.tween_interval(hold)
	_flash_tween.tween_property(_flash, "color:a", 0.0, fade)


func _bind_player(player: Player) -> void:
	if player == _bound_player:
		return
	_bound_player = player
	player.health.healed.connect(func(_a: float) -> void: _player_hp.flash(HEAL_COLOR))
	var events := get_node(^"/root/Events")
	events.heal_refused.connect(func(reason: String) -> void:
		_gourds.deny = 1.0
		if GOURD_LINES.has(reason):
			_hint.text = GOURD_LINES[reason]
			_hint.add_theme_color_override(&"font_color", Color(0.85, 0.75, 0.62))
			_hint_time = 1.6)
	events.gourd_refilled.connect(func() -> void:
		_gourds.glow = 1.0
		_hint.text = "The gourd is filled at the shrine."
		_hint.add_theme_color_override(&"font_color", HEAL_COLOR)
		_hint_time = 2.4)


func _bind_blade(slot: BladeSlot) -> void:
	if slot == _bound_slot:
		return
	_bound_slot = slot
	slot.resonance_started.connect(func(_s: float) -> void: _show_hint_once(RESONANCE_HINT))
	slot.silenced_changed.connect(func(on: bool) -> void:
		if on:
			_show_hint_once(SILENCED_HINT))


func _show_hint_once(text: String) -> void:
	if _shown_hints.has(text):
		return
	_shown_hints[text] = true
	_hint.text = text
	_hint.add_theme_color_override(&"font_color", RING_COLOR)
	_hint_time = 4.0


func _nearest_enemy(player: Player) -> Node3D:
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


func _posture_style(bar: InkBar) -> void:
	bar.centered = true
	bar.trail_color = Color(1.0, 0.95, 0.85, 0.5)
	bar.value = 0.0
	bar.snap()


func _bar(pos: Vector2, bar_size: Vector2, parent: Node) -> InkBar:
	var bar := InkBar.new()
	bar.position = pos
	bar.size = bar_size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	return bar


func _label(text: String, font: Font, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(INK, 0.85))
	label.add_theme_constant_override(&"outline_size", 5)
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.5))
	label.add_theme_constant_override(&"shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
