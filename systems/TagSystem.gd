class_name TagSystem
extends RefCounted

static func filter_cards(cards: Array[CardData], tag: String) -> Array[CardData]:
	var result: Array[CardData] = []
	for card in cards:
		if card.tags.has(tag):
			result.append(card)
	return result
