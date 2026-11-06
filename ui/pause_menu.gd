class_name PauseMenu
extends CanvasLayer
## Esc / Start pauses play: RESUME, CONTROLS, RETURN TO MAIN MENU.
## Not available during cinematics (there Esc asks to skip).

const MENU_SCENE := "res://ui/main_menu.tscn"
const SERIF_CAPS := preload("res://ui/fonts/ui_serif_caps.tres")
const GILT := Color(0.8, 0.7, 0.5)
const TEXT := Color(0.88, 0.84, 0.76)
const DIM := Color(0.62, 0.6, 0.56)

var _root: Control
var _list: VBoxContainer
var _resume: Button
var _controls: ControlsPanel
var _cinematic: bool = false
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var events := get_node(^"/root/Events")
	events.cinematic_started.connect(func() -> void: _cinematic = true)
	events.cinematic_ended.connect(func() -> void: _cinematic = false)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.012, 0.02, 0.72)
	_root.add_child(bg)
	_list = VBoxContainer.new()
	_list.set_anchors_preset(Control.PRESET_FULL_RECT)
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.add_theme_constant_override(&"separation", 8)
	_root.add_child(_list)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", SERIF_CAPS)
	title.add_theme_font_size_override(&"font_size", 40)
	title.add_theme_color_override(&"font_color", TEXT)
	_list.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	_list.add_child(gap)
	_resume = _option("RESUME", resume)
	var controls := _option("CONTROLS", _show_controls)
	var quit := _option("RETURN TO MAIN MENU", _to_menu)
	_resume.focus_neighbor_top = _resume.get_path_to(quit)
	quit.focus_neighbor_bottom = quit.get_path_to(_resume)
	_controls = ControlsPanel.new()
	_root.add_child(_controls)
	_controls.closed.connect(func() -> void:
		_list.visible = true
		controls.grab_focus())
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	if _root.visible:
		if not _controls.visible:
			get_viewport().set_input_as_handled()
			resume()
	elif not _cinematic and not get_tree().paused:
		get_viewport().set_input_as_handled()
		pause()


func pause() -> void:
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	_root.visible = true
	_list.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume.grab_focus()


func resume() -> void:
	_controls.visible = false
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_before


func is_open() -> bool:
	return _root.visible


func _show_controls() -> void:
	_list.visible = false
	_controls.open()


func _to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MENU_SCENE)


func _option(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override(&"font", SERIF_CAPS)
	b.add_theme_font_size_override(&"font_size", 26)
	b.add_theme_color_override(&"font_color", DIM)
	b.add_theme_color_override(&"font_focus_color", TEXT)
	b.add_theme_color_override(&"font_hover_color", TEXT)
	var fb := StyleBoxFlat.new()
	fb.draw_center = false
	fb.border_width_bottom = 1
	fb.border_color = GILT
	b.add_theme_stylebox_override(&"focus", fb)
	for st in [&"normal", &"hover", &"pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.mouse_entered.connect(b.grab_focus)
	_list.add_child(b)
	return b
