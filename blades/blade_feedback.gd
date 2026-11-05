extends Node
## Presentation for the equipped blade's resonance: after-tone, edge glow,
## and a dip in the rest of the mix. Never changes combat state.

const DUCK_DB := -7.0
const BUSES_TO_DUCK: Array[StringName] = [&"SFX", &"Ambient", &"Music"]

@export var slot: BladeSlot
@export var sword: MeshInstance3D

var _mat: StandardMaterial3D
var _ring: AudioStreamPlayer
var _glow_tween: Tween
var _duck_tween: Tween


func _ready() -> void:
	var source := sword.mesh.surface_get_material(0) as StandardMaterial3D
	_mat = source.duplicate() as StandardMaterial3D
	_mat.emission_enabled = true
	_mat.emission = Color.BLACK
	sword.material_override = _mat
	slot.resonance_started.connect(_on_started)
	slot.resonance_ended.connect(_on_ended)


func _on_started(_stored: float) -> void:
	if _ring and is_instance_valid(_ring):
		_ring.stop()
	_ring = CombatFx.play(slot, &"ring", 0.0, &"Blade")
	var glow := slot.blade.glow_color
	if _glow_tween:
		_glow_tween.kill()
	_mat.emission = glow * 1.6
	_glow_tween = create_tween()
	_glow_tween.tween_property(_mat, "emission", glow * 0.5, 1.2)
	_duck(DUCK_DB, 0.08)


func _on_ended(reason: StringName) -> void:
	if _glow_tween:
		_glow_tween.kill()
	match reason:
		&"released":
			_stop_ring()
			CombatFx.play(slot, &"release", 0.0, &"Blade")
			_mat.emission = slot.blade.glow_color * 2.5
			_glow_tween = create_tween()
			_glow_tween.tween_property(_mat, "emission", Color.BLACK, 0.25)
		&"faded":
			_glow_tween = create_tween()
			_glow_tween.tween_property(_mat, "emission", Color.BLACK, 0.2)
		_:
			# Hit, whiff, deflected, silenced: audible cut-off.
			_stop_ring()
			CombatFx.play(slot, &"choke", 0.0, &"Blade")
			_mat.emission = Color.BLACK
	_duck(0.0, 0.3)


func _stop_ring() -> void:
	if _ring and is_instance_valid(_ring):
		_ring.stop()
		_ring.queue_free()
	_ring = null


func _duck(volume_db: float, time: float) -> void:
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween().set_parallel()
	_duck_tween.set_ignore_time_scale(true)
	for bus_name in BUSES_TO_DUCK:
		var index := AudioServer.get_bus_index(bus_name)
		if index >= 0:
			_duck_tween.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(index, v),
					AudioServer.get_bus_volume_db(index), volume_db, time)
