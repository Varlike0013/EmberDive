class_name Card
extends RefCounted

var data: CardData
var skill_points: int = 0

func _init(card_data: CardData, points: int = 0) -> void:
	data = card_data
	skill_points = points

func compute_base_damage() -> int:
	return data.value + skill_points * data.mastery_per_point

func get_total_bonus(equip_bonus: int = 0, artifact_bonus: int = 0) -> int:
	return equip_bonus + artifact_bonus

func has_tag(tag: String) -> bool:
	return data.tags.has(tag)
