extends BladeAbility
## Yoin, "the after-tone of a bell". A perfect deflect leaves the blade
## ringing for 1.2 s; the next landed strike returns the deflected attack's
## posture value. Being hit, whiffing, or being deflected ends the ring.
## Silenced: deflects still work, no ring starts.

const DURATION := 1.2

var time_left: float = 0.0
var stored: float = 0.0


func is_ringing() -> bool:
	return time_left > 0.0


func on_defended(hit: Hit, outcome: Guard.Outcome) -> void:
	if outcome == Guard.Outcome.DEFLECT or outcome == Guard.Outcome.COUNTER:
		if slot.silenced or hit.attack.posture_damage <= 0.0:
			return
		time_left = DURATION
		stored = hit.attack.posture_damage
		slot.resonance_started.emit(stored)
	elif outcome == Guard.Outcome.HIT and is_ringing():
		_end(&"hit")


func on_attack_resolved(_hit: Hit, outcome: Guard.Outcome) -> void:
	if not is_ringing():
		return
	match outcome:
		Guard.Outcome.HIT, Guard.Outcome.BLOCK:
			_end(&"released")  # The bonus already rode on the Hit.
		Guard.Outcome.DEFLECT:
			_end(&"deflected")


func on_swing_ended(connected: bool) -> void:
	if is_ringing() and not connected:
		_end(&"whiff")


func physics_update(delta: float) -> void:
	if is_ringing():
		time_left -= delta
		if time_left <= 0.0:
			_end(&"faded")


func posture_bonus() -> float:
	return stored if is_ringing() else 0.0


func on_silenced() -> void:
	if is_ringing():
		_end(&"silenced")


func _end(reason: StringName) -> void:
	time_left = 0.0
	stored = 0.0
	slot.resonance_ended.emit(reason)
