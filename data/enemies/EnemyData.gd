class_name EnemyData
extends Resource

@export var id: String = ""
@export var name: String = ""
@export var tier: String = "普通"
@export var max_hp: int = 50
@export var physical_power: int = 0
@export var armor: int = 0
@export var armor_type: String = "轻甲"
@export var arcane_power: int = 0
@export var resistance: int = 0
@export var preferred_slot: String = "前排"
@export var intent: Array[Dictionary] = []
@export var tags: Array[String] = []
@export var art_key: String = ""
