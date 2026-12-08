class_name TurnController
extends RefCounted

var turn: int = 0

func start_turn(party: Array) -> void:
	turn += 1
	for hero in party:
		hero.on_turn_start()
