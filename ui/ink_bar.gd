@tool
class_name InkBar
extends Control
## A brush-stroke style bar: tapered ink ends, gradient fill, a pale trail
## that holds after damage and then drains, optional centre-out growth
## (posture), notches, and a pulse for danger states. Draw-only.

@export var fill_color: Color = Color(0.62, 0.09, 0.08)
@export var fill_light: Color = Color(0.86, 0.22, 0.16)
@export var trail_color: Color = Color(0.9, 0.84, 0.7, 0.7)
@export var back_color: Color = Color(0.03, 0.03, 0.04, 0.72)
@export var edge_color: Color = Color(0.78, 0.68, 0.48, 0.55)
## Grow outward from the centre instead of from the left.
@export var centered: bool = false
## Divide the bar into this many sections with faint notches (0 = none).
@export var notches: int = 0
## 0..1: brightens the bar and its edge (low HP, near posture break).
@export_range(0.0, 1.0) var pulse: float = 0.0

var max_value: float = 100.0
var value: float = 100.0

var _shown: float = 1.0
var _trail: float = 1.0
var _trail_hold: float = 0.0
var _time: float = 0.0
var _flash_t: float = 0.0
var _flash_color: Color = Color.WHITE


## A brief glow along the bar (healing).
func flash(color: Color) -> void:
	_flash_color = color
	_flash_t = 1.0


func set_values(new_value: float, new_max: float) -> void:
	var ratio := clampf(new_value / maxf(new_max, 0.001), 0.0, 1.0)
	if ratio < _shown - 0.001:
		_trail = maxf(_trail, _shown)
		_trail_hold = 0.45
	value = new_value
	max_value = new_max


## Jump to the current value with no animation (e.g. on respawn).
func snap() -> void:
	_shown = clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	_trail = _shown


func _process(delta: float) -> void:
	_time += delta
	_flash_t = maxf(_flash_t - delta * 1.3, 0.0)
	var target := clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	_shown = lerpf(_shown, target, 1.0 - exp(-18.0 * delta))
	if _trail_hold > 0.0:
		_trail_hold -= delta
	else:
		_trail = lerpf(_trail, _shown, 1.0 - exp(-3.5 * delta))
	if _trail < _shown:
		_trail = _shown
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var tip := h * 0.9
	var glow := pulse * (0.5 + 0.5 * sin(_time * 9.0))
	# Backing stroke, a hair larger than the bar.
	_stroke(-3.0, w + 3.0, -2.0, h + 2.0, tip + 2.0, back_color, back_color)
	# Damage trail, then the fill.
	if _trail > _shown + 0.002:
		var tr := _span(_trail)
		_stroke(tr.x, tr.y, 0.0, h, tip, trail_color, trail_color)
	if _shown > 0.002:
		var fr := _span(_shown)
		var top := fill_light.lerp(Color.WHITE, glow * 0.35)
		var bottom := fill_color.lerp(fill_light, glow * 0.5)
		_stroke(fr.x, fr.y, 0.0, h, tip, top, bottom)
		# Wet highlight along the top of the ink.
		var hl := Color(1, 1, 1, 0.18 + glow * 0.2)
		draw_line(Vector2(fr.x + tip, 1.0), Vector2(fr.y - tip, 1.0), hl, 1.0, true)
	if _flash_t > 0.0 and _shown > 0.002:
		var fr2 := _span(_shown)
		var c := _flash_color
		c.a = 0.55 * _flash_t
		_stroke(fr2.x, fr2.y, -1.0, h + 1.0, tip + 1.0, c, Color(c, c.a * 0.3))
	# Notches.
	if notches > 1:
		for i in range(1, notches):
			var x := w * i / notches
			draw_line(Vector2(x, 1.0), Vector2(x, h - 1.0), Color(0, 0, 0, 0.45), 1.0)
	if centered:
		draw_line(Vector2(w * 0.5, -3.0), Vector2(w * 0.5, h + 3.0), edge_color, 1.0, true)
	# Fine gilt edges above and below.
	var edge := edge_color.lerp(Color(1.0, 0.75, 0.45, 1.0), glow)
	draw_line(Vector2(tip, -3.5), Vector2(w - tip, -3.5), edge, 1.0, true)
	draw_line(Vector2(tip, h + 3.5), Vector2(w - tip, h + 3.5), Color(edge, edge.a * 0.6), 1.0, true)


func _span(ratio: float) -> Vector2:
	if centered:
		var half := size.x * ratio * 0.5
		return Vector2(size.x * 0.5 - half, size.x * 0.5 + half)
	return Vector2(0.0, size.x * ratio)


## Hexagonal "ink" stroke from x0 to x1 with pointed ends.
func _stroke(x0: float, x1: float, y0: float, y1: float, tip: float, top: Color, bottom: Color) -> void:
	var t := minf(tip, (x1 - x0) * 0.5)
	var mid := (y0 + y1) * 0.5
	var pts := PackedVector2Array([
		Vector2(x0, mid), Vector2(x0 + t, y0), Vector2(x1 - t, y0),
		Vector2(x1, mid), Vector2(x1 - t, y1), Vector2(x0 + t, y1)])
	var mid_col := top.lerp(bottom, 0.5)
	var cols := PackedColorArray([mid_col, top, top, mid_col, bottom, bottom])
	draw_polygon(pts, cols)
