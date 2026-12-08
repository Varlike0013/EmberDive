class_name HeroData
extends Resource

@export var id: String = ""
@export var name: String = ""
@export var role: String = ""
@export var level: int = 1
@export var max_hp: int = 50
@export var physical_power: int = 0
@export var armor: int = 0
@export var armor_type: String = "轻甲"
@export var arcane_power: int = 0
@export var resistance: int = 0
@export var preferred_slot: String = "任意"
@export var passive: String = ""
@export var passive_desc: String = ""
@export var cards: Array[String] = []
@export var cards_per_turn: int = 2
@export var carry_min: int = 2
@export var carry_max: int = 4
@export var action_points_per_turn: int = 2
@export var equip_slots: int = 2
@export var stress_cap: int = 100
@export var frail_debuff: String = "frail"
@export var tags: Array[String] = []
@export var art_key: String = ""
