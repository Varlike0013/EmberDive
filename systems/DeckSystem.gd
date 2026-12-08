class_name DeckSystem
extends RefCounted

static func weighted_pick(cards: Array[CardData], rng: RandomNumberGenerator = null) -> CardData:
	if cards.is_empty():
		return null
	var total := 0
	for card in cards:
		total += maxi(0, card.weight)
	if total <= 0:
		return cards[0]
	var roll := 0
	if rng == null:
		roll = randi() % total
	else:
		roll = rng.randi_range(0, total - 1)
	var accumulated := 0
	for card in cards:
		accumulated += maxi(0, card.weight)
		if roll < accumulated:
			return card
	return cards[cards.size() - 1]
