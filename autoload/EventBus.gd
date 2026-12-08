extends Node

signal battle_started
signal battle_ended
signal card_played(hero_id: String, card_id: String)
signal turn_started(turn: int)
signal reward_chosen(card_id: String)
signal artifact_gained(artifact_id: String)
signal run_ended(success: bool)
