extends Node3D
## The yumi's string: two thin segments from the tips to the nock point.
## At rest it runs straight, a brace-height in front of the grip; while
## drawing (pull 0..1) the nock follows the arrow hand back.

## Tips in the bow's local space (match tools/build_weapons.gd).
@export var top_tip: Vector3 = Vector3(0, 1.4, 0.05)
@export var bottom_tip: Vector3 = Vector3(0, -0.72, 0.05)
## Where the drawing hand holds the nock (set by the Warden scene).
@export var draw_hand: Node3D
## How far back a full draw pulls the string at most (metres).
@export var max_draw: float = 0.75

var pull: float = 0.0

var _upper: MeshInstance3D
var _lower: MeshInstance3D


func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.004, 1.0, 0.004)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.74, 0.62)
	mat.roughness = 0.9
	mesh.material = mat
	_upper = MeshInstance3D.new()
	_lower = MeshInstance3D.new()
	for seg in [_upper, _lower]:
		seg.mesh = mesh
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(seg)


func _process(_delta: float) -> void:
	var rest := (top_tip + bottom_tip) * 0.5 + Vector3(0, 0.0, 0.0)
	var nock := rest
	if pull > 0.0 and draw_hand and draw_hand.is_inside_tree():
		var hand := to_local(draw_hand.global_position)
		var offset := (hand - rest).limit_length(max_draw)
		nock = rest + offset * ease(pull, 0.6)
	_segment(_upper, top_tip, nock)
	_segment(_lower, nock, bottom_tip)


func _segment(seg: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := maxf(d.length(), 0.001)
	var y := d / len
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	seg.transform = Transform3D(Basis(x, y * len, z), (a + b) * 0.5)
