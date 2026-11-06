extends Control
## A full-screen text card (canon: NARRATIVE_SCRIPT.md, opening and ending).
## Lines fade in one by one over black, hold, then the next scene loads.
## Holding E / A / Enter / Space for 0.8 s skips.

const SERIF_LIGHT := preload("res://ui/fonts/ui_serif_light.tres")
const SERIF_CAPS := preload("res://ui/fonts/ui_serif_caps.tres")
const TEXT := Color(0.88, 0.85, 0.78)
const SKIP_HOLD := 0.8

## "" lines are paragraph gaps.
@export var lines: PackedStringArray
@export var title: String = ""
@export var subtitle: String = ""
@export var next_scene: String = ""
@export var line_time: float = 2.4
@export var hold_time: float = 3.5
## A distant bell at the start, cut short (the opening).
@export var cut_bell: bool = false
## A full toll at the end (the ending).
@export var final_toll: bool = false

var _held: float = 0.0
var _leaving: bool = false
var _fade: ColorRect


func _ready() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.014, 0.022)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 10)
	add_child(col)
	var labels: Array[Label] = []
	for text in lines:
		var l := _label(text, SERIF_LIGHT, 26, TEXT)
		if text == "":
			l.custom_minimum_size.y = 18
		col.add_child(l)
		labels.append(l)
	var title_label: Label = null
	var sub_label: Label = null
	if title != "":
		var gap := Control.new()
		gap.custom_minimum_size.y = 30
		col.add_child(gap)
		title_label = _label(title, SERIF_CAPS, 46, Color(0.86, 0.74, 0.52))
		col.add_child(title_label)
		if subtitle != "":
			sub_label = _label(subtitle, SERIF_LIGHT, 20, Color(0.62, 0.6, 0.56))
			col.add_child(sub_label)
	var hint := _label("Hold  E  /  A  to skip", SERIF_LIGHT, 14, Color(0.42, 0.41, 0.4))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.position = Vector2(-260, -40)
	hint.size = Vector2(230, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate.a = 1.0
	add_child(hint)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_play(labels, title_label, sub_label)


func _process(delta: float) -> void:
	var down := Input.is_action_pressed(&"interact") or Input.is_action_pressed(&"ui_accept")
	_held = _held + delta if down else 0.0
	if _held >= SKIP_HOLD:
		_leave()


func _play(labels: Array[Label], title_label: Label, sub_label: Label) -> void:
	if cut_bell:
		var bell := CombatFx.play(self, &"toll", -10.0, &"Ambient")
		get_tree().create_timer(1.1).timeout.connect(func() -> void:
			if is_instance_valid(bell):
				bell.create_tween().tween_property(bell, "volume_db", -60.0, 0.15))
		await _wait(1.6)
	else:
		await _wait(0.8)
	for l in labels:
		if _leaving:
			return
		if l.text == "":
			continue
		create_tween().tween_property(l, "modulate:a", 1.0, 1.2)
		await _wait(line_time)
	if title_label:
		if final_toll:
			CombatFx.play(self, &"toll", -6.0, &"Ambient")
		create_tween().tween_property(title_label, "modulate:a", 1.0, 2.0)
		await _wait(1.4)
		if sub_label:
			create_tween().tween_property(sub_label, "modulate:a", 1.0, 1.6)
	await _wait(hold_time)
	_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 1.0)
	await t.finished
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)


func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.modulate.a = 0.0
	return l


func _wait(s: float) -> Signal:
	return get_tree().create_timer(s).timeout
