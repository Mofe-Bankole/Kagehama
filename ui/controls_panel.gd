class_name ControlsPanel
extends Control
## The controls, keyboard and mouse beside gamepad (bindings as in the
## project's Input Map). Shown from the main menu and the pause menu.

signal closed

const SERIF := preload("res://ui/fonts/ui_serif.tres")
const SERIF_CAPS := preload("res://ui/fonts/ui_serif_caps.tres")
const SERIF_LIGHT := preload("res://ui/fonts/ui_serif_light.tres")
const GILT := Color(0.8, 0.7, 0.5)
const TEXT := Color(0.88, 0.84, 0.76)
const DIM := Color(0.62, 0.6, 0.56)

const ROWS := [
	["Move", "W  A  S  D", "Left stick"],
	["Look", "Mouse", "Right stick"],
	["Walk slowly", "Hold Ctrl", "Tilt the stick lightly"],
	["Run", "Hold Shift", "Click L3"],
	["Attack", "Left mouse", "RB"],
	["Heavy attack", "R  /  Mouse side button", "RT"],
	["Guard  ·  deflect on the glint", "Right mouse", "LB"],
	["Dodge", "Space", "B"],
	["Lock on", "Middle mouse  /  Q", "R3"],
	["Switch target", "Mouse wheel", "D-pad left / right"],
	["Drink from the gourd", "F", "X"],
	["Interact", "E", "A"],
	["Pause", "Esc", "Start"],
]
const TIPS := [
	"Deflect the moment the blade glints. Yoin rings after a perfect deflect: strike while it rings.",
	"Blue glow, rising whistle: a thrust. Dodge into it to counter.   Red pulse: undeflectable, dodge away.",
	"Attack during a dodge: Shadow Step.   Heavy attack while Yoin rings: Answering Cut.",
	"Attack while running: Running Slash.   Heavy attack while running: Falling Crescent.",
]

var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.012, 0.02, 0.9)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 28
	col.offset_bottom = -80
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 4)
	add_child(col)
	col.add_child(_label("CONTROLS", SERIF_CAPS, 34, TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 48)
	grid.add_theme_constant_override(&"v_separation", 3)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	for h in ["", "KEYBOARD  &  MOUSE", "GAMEPAD"]:
		grid.add_child(_label(h, SERIF_CAPS, 15, GILT))
	for row in ROWS:
		grid.add_child(_label(row[0], SERIF, 19, TEXT))
		grid.add_child(_label(row[1], SERIF_LIGHT, 19, DIM))
		grid.add_child(_label(row[2], SERIF_LIGHT, 19, DIM))
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	col.add_child(gap)
	for tip in TIPS:
		var l := _label(tip, SERIF_LIGHT, 16, Color(0.7, 0.66, 0.58), HORIZONTAL_ALIGNMENT_CENTER)
		col.add_child(l)
	_back = Button.new()
	_back.text = "RETURN"
	_back.flat = true
	_back.add_theme_font_override(&"font", SERIF_CAPS)
	_back.add_theme_font_size_override(&"font_size", 22)
	_back.add_theme_color_override(&"font_color", DIM)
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
	_back.offset_top = -66
	_back.offset_bottom = -26
	_back.offset_left = -80
	_back.offset_right = 80
	_back.pressed.connect(close)
	add_child(_back)
	visible = false


func open() -> void:
	visible = true
	_back.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


func _label(t: String, font: Font, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l
