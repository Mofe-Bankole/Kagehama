class_name WeaponHolster
extends Node
## Moves weapons between mounts (hand, saya, back) without teleporting: the
## weapon is re-parented keeping its world transform, then eased into the
## new mount. A new move of a weapon still travelling retargets it from
## where it is now (no snap). finish()/finish_all() settle instantly and are
## for non-visible moments (resets). Either way a weapon always ends in
## exactly one mount: never detached, duplicated, or lost.

var _moves: Dictionary = {}  # weapon -> Tween


## Starts moving `weapon` into `mount` over `duration` seconds.
func move(weapon: Node3D, mount: Node3D, duration: float) -> void:
	var running: Tween = _moves.get(weapon)
	if running and running.is_valid():
		running.kill()  # retarget from the current pose, no snap
	_moves.erase(weapon)
	if duration <= 0.0 or not weapon.is_inside_tree() or not mount.is_inside_tree():
		_seat(weapon, mount)
		return
	var world := weapon.global_transform
	if weapon.get_parent() != mount:
		weapon.reparent(mount, false)
	weapon.global_transform = world
	var tween := create_tween()
	tween.tween_property(weapon, "transform", Transform3D.IDENTITY, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(func() -> void: _moves.erase(weapon))
	_moves[weapon] = tween


## Completes any move in progress for this weapon immediately.
func finish(weapon: Node3D) -> void:
	var tween: Tween = _moves.get(weapon)
	if tween and tween.is_valid():
		tween.kill()
		weapon.transform = Transform3D.IDENTITY
	_moves.erase(weapon)


func finish_all() -> void:
	for weapon: Node3D in _moves.keys():
		finish(weapon)


func is_moving(weapon: Node3D) -> bool:
	return _moves.has(weapon)


func _seat(weapon: Node3D, mount: Node3D) -> void:
	if weapon.get_parent() != mount:
		weapon.reparent(mount, false)
	weapon.transform = Transform3D.IDENTITY
