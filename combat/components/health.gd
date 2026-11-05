class_name Health
extends Node

signal damaged(amount: float)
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


func reset() -> void:
	hp = max_hp
	is_dead = false
