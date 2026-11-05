class_name Health
extends Node

signal damaged(amount: float)
signal healed(amount: float)
signal died

@export var max_hp: float = 100.0

var hp: float
var is_dead: bool = false


func _ready() -> void:
	hp = max_hp


func damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	damaged.emit(amount)
	if hp <= 0.0:
		is_dead = true
		died.emit()


## Restores HP up to max. No effect while dead. Returns the amount restored.
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(hp + amount, max_hp)
	if hp > before:
		healed.emit(hp - before)
	return hp - before


func reset() -> void:
	hp = max_hp
	is_dead = false
