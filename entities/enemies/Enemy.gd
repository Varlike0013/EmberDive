class_name Enemy
extends RefCounted

signal hp_changed(current: int, maximum: int)

var data: EnemyData
var hp: int = 0
var bonus_armor: int = 0
var arrow_stacks: int = 0
var row: String = "前排"
var slot: int = 0

func _init(enemy_data: EnemyData) -> void:
	data = enemy_data
	hp = data.max_hp

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp, data.max_hp)
