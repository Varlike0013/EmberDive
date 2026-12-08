extends Node

enum Phase { HUB, MAP, BATTLE, REWARD, RESULT }

var phase: Phase = Phase.HUB

func start_run(hero_ids: Array[String], start_depth: int = 1) -> void:
	GameState.clear_run_state()
	GameState.depth = maxi(1, start_depth)
	phase = Phase.MAP
	print("[RunManager] 出发，深度 ", GameState.depth, "，队伍 ", hero_ids)

func enter_battle() -> void:
	phase = Phase.BATTLE
	EventBus.battle_started.emit()

func end_battle() -> void:
	phase = Phase.REWARD
	EventBus.battle_ended.emit()

func return_to_hub() -> void:
	phase = Phase.HUB
	EventBus.run_ended.emit(true)
