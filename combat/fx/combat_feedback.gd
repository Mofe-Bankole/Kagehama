extends Node
## Turns this fighter's hit outcomes into spark, sound and hit stop.
## Purely presentation: it never changes combat state.

@export var fighter: Node3D
@export var guard: Guard


static var _prewarmed: bool = false


func _ready() -> void:
	guard.resolved.connect(_on_resolved)
	if not _prewarmed:
		_prewarmed = true
		_prewarm.call_deferred()


func _prewarm() -> void:
	var root := fighter.get_tree().current_scene
	CombatFx.prewarm(root if root else fighter.get_parent())


func _on_resolved(hit: Hit, outcome: Guard.Outcome) -> void:
	var to_attacker := hit.attacker.global_position - fighter.global_position
	to_attacker.y = 0.0
	var point := fighter.global_position + Vector3.UP * 1.2 + to_attacker.normalized() * 0.45
	var scene_root := fighter.get_tree().current_scene
	match outcome:
		Guard.Outcome.DEFLECT:
			CombatFx.spark(scene_root, point, Color(1.0, 0.95, 0.7), 1.8)
			CombatFx.play(fighter, &"deflect")
			Game.hit_stop(0.1)
		Guard.Outcome.BLOCK:
			CombatFx.spark(scene_root, point, Color(1.0, 0.55, 0.2), 1.0)
			CombatFx.play(fighter, &"block")
			Game.hit_stop(0.04)
		Guard.Outcome.HIT:
			CombatFx.spark(scene_root, point, Color(0.85, 0.08, 0.08), 1.3)
			CombatFx.play(fighter, &"hit")
			Game.hit_stop(0.06)
		Guard.Outcome.COUNTER:
			CombatFx.spark(scene_root, point, Color(0.85, 0.93, 1.0), 2.4)
			CombatFx.play(fighter, &"counter", 2.0)
			Game.hit_stop(0.14)
		Guard.Outcome.EVADE:
			pass
