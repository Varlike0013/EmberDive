extends Node

var heroes: Dictionary = {}
var cards: Dictionary = {}
var enemies: Dictionary = {}
var equipment: Dictionary = {}

func _ready() -> void:
	_register_hero("rogue", "res://data/heroes/rogue.tres")
	_register_hero("archer", "res://data/heroes/archer.tres")
	_register_card("backstab", "res://data/cards/backstab.tres")
	_register_card("dodge", "res://data/cards/dodge.tres")
	_register_card("poison_blade", "res://data/cards/poison_blade.tres")
	_register_card("pickpocket", "res://data/cards/pickpocket.tres")
	_register_card("long_shot", "res://data/cards/long_shot.tres")
	_register_card("volley", "res://data/cards/volley.tres")
	_register_card("pierce", "res://data/cards/pierce.tres")
	_register_card("mark", "res://data/cards/mark.tres")
	_register_enemy("skeleton", "res://data/enemies/skeleton.tres")
	_register_enemy("stone_golem", "res://data/enemies/stone_golem.tres")
	_register_enemy("ember_warden", "res://data/enemies/ember_warden.tres")
	_register_equipment("rusty_dagger", "res://data/equipment/rusty_dagger.tres")

func _register_hero(id: String, path: String) -> void:
	var resource_data := load(path) as HeroData
	if resource_data == null:
		push_error("[Database] 无法加载角色资源: " + path)
		return
	heroes[id] = resource_data

func _register_card(id: String, path: String) -> void:
	var resource_data := load(path) as CardData
	if resource_data == null:
		push_error("[Database] 无法加载卡牌资源: " + path)
		return
	cards[id] = resource_data

func _register_enemy(id: String, path: String) -> void:
	var resource_data := load(path) as EnemyData
	if resource_data == null:
		push_error("[Database] 无法加载敌人资源: " + path)
		return
	enemies[id] = resource_data

func _register_equipment(id: String, path: String) -> void:
	var resource_data := load(path) as EquipmentData
	if resource_data == null:
		push_error("[Database] 无法加载装备资源: " + path)
		return
	equipment[id] = resource_data

func get_card(id: String) -> CardData:
	return cards.get(id) as CardData

func get_equipment(id: String) -> EquipmentData:
	return equipment.get(id) as EquipmentData
