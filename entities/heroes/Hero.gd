class_name Hero
extends RefCounted

signal hp_changed(current: int, maximum: int)
signal ap_changed(current: int, maximum: int)
signal stress_changed(current: int, cap: int)
signal died()

var data: HeroData
var hp: int = 0
var ap: int = 0
var ap_cap: int = 5
var stress: int = 0
var stress_cap: int = 100
var skill_points: Dictionary = {}
var card_pool: Array[CardData] = []
var hand: Array[CardData] = []
var row: String = "前排"
var slot: int = 0

func _init(hero_data: HeroData) -> void:
	data = hero_data
	hp = data.max_hp
	stress_cap = data.stress_cap

func on_turn_start() -> void:
	ap = mini(ap + data.action_points_per_turn, ap_cap)
	ap_changed.emit(ap, ap_cap)

func can_play_card(card: CardData) -> bool:
	return ap >= card.cost

func play_card(card: CardData) -> bool:
	if not can_play_card(card):
		return false
	ap -= card.cost
	ap_changed.emit(ap, ap_cap)
	return true

func draw_card() -> CardData:
	return DeckSystem.weighted_pick(card_pool)

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp, data.max_hp)
	if hp == 0:
		died.emit()

func gain_stress(amount: int) -> void:
	stress = mini(stress_cap, stress + amount)
	stress_changed.emit(stress, stress_cap)

func get_skill_points(card_id: String) -> int:
	return int(skill_points.get(card_id, 0))

func add_card(card: CardData) -> void:
	if card != null:
		card_pool.append(card)
