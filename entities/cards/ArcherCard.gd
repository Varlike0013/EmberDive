class_name ArcherCard
extends Card

var arrow_cost: int = 1

func _init(card_data: CardData, points: int = 0) -> void:
	super._init(card_data, points)
	if card_data is ArcherCardData:
		arrow_cost = (card_data as ArcherCardData).arrow_cost
