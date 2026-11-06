extends Node3D
## Main menu: the village at dusk behind a restrained title; PLAY,
## CONTROLS, CREDITS. Keyboard, mouse and gamepad through ui_* actions.
## PLAY fades to the village; CREDITS shows the credits roll.
## Development: launch a scene directly to skip it, e.g.
##   godot --path . res://world/nanashi/nanashi_gameplay.tscn

const GAME_SCENE := "res://ui/opening_card.tscn"
const SERIF := preload("res://ui/fonts/ui_serif.tres")
const SERIF_CAPS := preload("res://ui/fonts/ui_serif_caps.tres")
const SERIF_LIGHT := preload("res://ui/fonts/ui_serif_light.tres")
const GILT := Color(0.8, 0.7, 0.5)
const TEXT := Color(0.88, 0.84, 0.76)
const TOLL_EVERY := 19.0

@export var camera: Camera3D

var _ui: CanvasLayer
var _menu: Control
var _credits: Control
var _play: Button
var _credits_button: Button
var _controls_button: Button
var _controls: ControlsPanel
var _back: Button
var _fade: ColorRect
var _wind: AudioStreamPlayer
var _toll_clock: float = 6.0
var _time: float = 0.0
var _leaving: bool = false
var _cam_start: Transform3D


func _ready() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Over Akitsune's shoulder, toward the bell tower on the headland.
	camera.look_at(get_node(^"LookAt").global_position)
	_cam_start = camera.global_transform
	var anim := get_node_or_null(^"Akitsune/AnimationPlayer") as AnimationPlayer
	if anim:
		anim.play(&"stance")
	_build_ui()
	_wind = AudioStreamPlayer.new()
	_wind.stream = CombatFx.wind_loop()
	_wind.bus = &"Ambient"
	_wind.volume_db = -8.0
	add_child(_wind)
	_wind.play()
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.6)
	_play.grab_focus()


func _process(delta: float) -> void:
	_time += delta
	# A slow drift and breath, never a spin.
	var drift := Vector3(sin(_time * 0.05) * 0.8, sin(_time * 0.11) * 0.08, -fposmod(_time * 0.06, 6.0) + 3.0)
	camera.global_position = _cam_start.origin + _cam_start.basis * drift * Vector3(1, 1, 0.25)
	camera.rotation.y = _cam_start.basis.get_euler().y + sin(_time * 0.04) * 0.04
	_toll_clock -= delta
	if _toll_clock <= 0.0 and not _leaving:
		_toll_clock = TOLL_EVERY
		CombatFx.play(self, &"toll", -14.0, &"Ambient")


func _unhandled_input(event: InputEvent) -> void:
	if _controls.visible:
		return
	if _credits.visible and event.is_action_pressed(&"ui_cancel"):
		_show_credits(false)
		get_viewport().set_input_as_handled()


func _on_play() -> void:
	if _leaving:
		return
	_leaving = true
	_play.disabled = true
	_controls_button.disabled = true
	_credits_button.disabled = true
	CombatFx.play(self, &"draw", -8.0)
	var t := create_tween().set_parallel()
	t.tween_property(_fade, "color:a", 1.0, 1.2)
	t.tween_property(_wind, "volume_db", -60.0, 1.2)
	await t.finished
	get_tree().change_scene_to_file(GAME_SCENE)


func _show_credits(on: bool) -> void:
	_menu.visible = not on
	_credits.visible = on
	if on:
		(_credits.get_node(^"Scroll") as ScrollContainer).scroll_vertical = 0
		_back.grab_focus()
	else:
		_credits_button.grab_focus()


# --- UI construction --------------------------------------------------------

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	# Darken the left side for the title without hiding the landscape.
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tfloat a = smoothstep(0.62, 0.0, UV.x) * 0.72 + smoothstep(0.55, 1.0, UV.y) * 0.25;\n\tCOLOR = vec4(0.01, 0.012, 0.02, a);\n}\n"
	shade.material = sm
	root.add_child(shade)

	_menu = VBoxContainer.new()
	_menu.position = Vector2(96, 0)
	_menu.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_menu.offset_left = 96
	_menu.offset_right = 700
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override(&"separation", 10)
	root.add_child(_menu)
	var title := _text("THE BELL\nTHAT REMEMBERS", SERIF_CAPS, 52, TEXT)
	title.add_theme_constant_override(&"line_spacing", -6)
	_menu.add_child(title)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(320, 18)
	rule.draw.connect(func() -> void:
		rule.draw_line(Vector2(2, 9), Vector2(300, 9), Color(GILT, 0.7), 1.0, true)
		rule.draw_colored_polygon(PackedVector2Array([Vector2(306, 5), Vector2(310, 9), Vector2(306, 13), Vector2(302, 9)]), GILT))
	_menu.add_child(rule)
	_menu.add_child(_text("Kagehama paid for its safety by forgetting its dead.", SERIF_LIGHT, 20, Color(0.72, 0.7, 0.66)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 46)
	_menu.add_child(gap)
	_play = _option("PLAY")
	_play.pressed.connect(_on_play)
	_controls_button = _option("CONTROLS")
	_credits_button = _option("CREDITS")
	_credits_button.pressed.connect(_show_credits.bind(true))
	_play.focus_neighbor_top = _play.get_path_to(_credits_button)
	_credits_button.focus_neighbor_bottom = _credits_button.get_path_to(_play)
	_controls = ControlsPanel.new()
	_controls_button.pressed.connect(func() -> void:
		_menu.visible = false
		_controls.open())
	_controls.closed.connect(func() -> void:
		_menu.visible = true
		_controls_button.grab_focus())

	_credits = _build_credits()
	_credits.visible = false
	root.add_child(_credits)
	root.add_child(_controls)

	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)


func _option(label: String) -> Button:
	var b := Button.new()
	b.text = label
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override(&"font", SERIF_CAPS)
	b.add_theme_font_size_override(&"font_size", 30)
	b.add_theme_color_override(&"font_color", Color(0.62, 0.6, 0.56))
	b.add_theme_color_override(&"font_hover_color", TEXT)
	b.add_theme_color_override(&"font_focus_color", TEXT)
	b.add_theme_color_override(&"font_pressed_color", GILT)
	var empty := StyleBoxEmpty.new()
	for st in [&"normal", &"hover", &"pressed", &"disabled"]:
		b.add_theme_stylebox_override(st, empty)
	# Focus: a gilt rule under the word rather than a box.
	var focus := StyleBoxLine.new()
	focus.color = GILT
	focus.thickness = 1
	focus.grow_begin = -2.0
	focus.grow_end = -140.0
	focus.vertical = false
	var fb := StyleBoxFlat.new()
	fb.draw_center = false
	fb.border_width_bottom = 1
	fb.border_color = GILT
	fb.content_margin_bottom = 4
	b.add_theme_stylebox_override(&"focus", fb)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: CombatFx.play(self, &"sheathe", -22.0))
	_menu.add_child(b)
	return b


func _text(t: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override(&"shadow_offset_y", 2)
	return l


func _build_credits() -> Control:
	var panel := Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.012, 0.02, 0.86)
	panel.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = 40
	scroll.offset_bottom = -90
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 6)
	scroll.add_child(col)
	for entry in _credit_lines():
		var l := _text(entry[1], SERIF_CAPS if entry[0] == "h" else (SERIF_CAPS if entry[0] == "t" else SERIF_LIGHT),
				{"t": 40, "h": 18, "b": 19, "s": 15}[entry[0]], GILT if entry[0] == "h" else (TEXT if entry[0] != "s" else Color(0.62, 0.6, 0.56)))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if entry[0] == "h":
			var pad := Control.new()
			pad.custom_minimum_size = Vector2(0, 18)
			col.add_child(pad)
		col.add_child(l)
	_back = Button.new()
	_back.text = "RETURN"
	_back.flat = true
	_back.add_theme_font_override(&"font", SERIF_CAPS)
	_back.add_theme_font_size_override(&"font_size", 22)
	_back.add_theme_color_override(&"font_color", Color(0.62, 0.6, 0.56))
	_back.add_theme_color_override(&"font_focus_color", TEXT)
	_back.add_theme_color_override(&"font_hover_color", TEXT)
	var fb := StyleBoxFlat.new()
	fb.draw_center = false
	fb.border_width_bottom = 1
	fb.border_color = GILT
	_back.add_theme_stylebox_override(&"focus", fb)
	for st in [&"normal", &"hover", &"pressed"]:
		_back.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_back.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_back.offset_top = -70
	_back.offset_bottom = -30
	_back.offset_left = -80
	_back.offset_right = 80
	_back.pressed.connect(_show_credits.bind(false))
	panel.add_child(_back)
	var hint := _text("Esc  /  B  to return", SERIF_LIGHT, 14, Color(0.5, 0.48, 0.45))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -28
	hint.offset_left = -100
	hint.offset_right = 100
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(hint)
	return panel


## Only real contributors and assets present in this project (see
## CREDITS.md and CHARACTER_ASSET_MANIFEST.md).
func _credit_lines() -> Array:
	return [
		["t", "THE BELL THAT REMEMBERS"],
		["s", "A vertical slice"],
		["h", "Game development, design and creative direction"],
		["b", "Mofe Bankole"],
		["h", "Programming"],
		["b", "Mofe Bankole"],
		["s", "Developed with the assistance of Claude Code (Anthropic)"],
		["h", "Art and 3D assets"],
		["b", "Characters: \"LOWPO: Samurai Pack\" by Standout 7  ·  CC0 1.0"],
		["b", "Japanese Village Props and Nature samples by SceneForge  ·  SceneForge Standard License"],
		["b", "\"JAPANESE SHRINE\" asset kit (free sampler)  ·  royalty-free asset licence"],
		["b", "Katana models: katana_003 by AdrigonStudios (CGTrader); katana_001 and katana_002, third-party models used with permission for games"],
		["s", "Village and Fallen Estate architecture, memorial stones, bell tower, forest and grass; the tanto, yumi and arrows; the Kagehama colour grade: made for this project"],
		["h", "Animation"],
		["b", "Locomotion and roll: Mixamo (Adobe)"],
		["s", "Combat, draw, guard, healing and ritual poses: procedural, made for this project"],
		["h", "Music and sound"],
		["b", "All music and sound effects are synthesised in code for this project"],
		["h", "Typefaces"],
		["b", "Cormorant Garamond by Christian Thalmann  ·  SIL Open Font License 1.1"],
		["b", "Shippori Mincho by FONTDASU  ·  SIL Open Font License 1.1"],
		["h", "Engine"],
		["b", "Godot Engine  ·  MIT License  ·  godotengine.org/license"],
		["s", "Jolt Physics  ·  MIT License"],
		["h", " "],
		["s", "Third-party assets are used under their licences and are not original to this project."],
	]
