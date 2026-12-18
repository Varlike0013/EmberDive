extends Node

enum Phase { HUB, MAP, BATTLE, REWARD, RESULT }

const TITLE_SCENE := "res://scenes/Title/TitleScreen.tscn"
const TOWN_SCENE := "res://scenes/Town/TownScene.tscn"
const MAP_SCENE := "res://scenes/Map/MapScene.tscn"
const BATTLE_SCENE := "res://scenes/Battle/BattleScene.tscn"
const REWARD_SCENE := "res://scenes/Reward/RewardScene.tscn"

const NORMAL_REWARD_GOLD := 15
const ELITE_REWARD_GOLD := 25

var phase: Phase = Phase.HUB
var battle_context: Dictionary = {}
var reward_context: Dictionary = {}

func start_run(hero_ids: Array[String], start_depth: int = 1) -> void:
	GameState.clear_run_state()
	GameState.depth = maxi(1, start_depth)
	phase = Phase.MAP
	print("[RunManager] 出发，深度 ", GameState.depth, "，队伍 ", hero_ids)

func enter_battle() -> void:
	phase = Phase.BATTLE
	EventBus.battle_started.emit()

func enter_map_battle(node_type: String = "battle", node_id: int = -1, node_floor: int = -1, path: Array = [], completed_nodes: Array = []) -> void:
	var run: Dictionary = SaveManager.get_run_state()
	if node_id < 0:
		node_id = int(run.get("current_node_id", -1))
	if node_floor < 0:
		node_floor = maxi(0, int(run.get("current_floor", 0)))
	if path.is_empty():
		path = (run.get("path", []) as Array).duplicate()
		if node_id >= 0 and not path.has(node_id):
			path.append(node_id)
	if completed_nodes.is_empty():
		completed_nodes = SaveManager.get_completed_nodes()
	battle_context = {
		"node_type": node_type,
		"node_id": node_id,
		"node_floor": node_floor,
		"path": path.duplicate(),
		"completed_nodes": completed_nodes.duplicate(),
	}
	enter_battle()
	get_tree().change_scene_to_file(BATTLE_SCENE)

func finish_battle(victory: bool, party_states: Array = [], run_gold: int = 0) -> void:
	EventBus.battle_ended.emit()
	if not victory:
		battle_context = {}
		finish_run(false)
		return
	var context := _resolved_battle_context()
	var node_type := str(context.get("node_type", "battle"))
	var node_id := int(context.get("node_id", -1))
	var node_floor := int(context.get("node_floor", 0))
	var path: Array = context.get("path", [])
	var completed_nodes: Array = (context.get("completed_nodes", []) as Array).duplicate()
	if node_id >= 0 and not completed_nodes.has(node_id):
		completed_nodes.append(node_id)
	if node_type == "boss":
		SaveManager.commit_battle_victory(party_states, run_gold, node_id, node_floor, path, completed_nodes)
		battle_context = {}
		finish_run(true)
		return
	var gold_reward := ELITE_REWARD_GOLD if node_type == "elite" else NORMAL_REWARD_GOLD
	reward_context = {
		"node_type": node_type,
		"node_id": node_id,
		"node_floor": node_floor,
		"path": path,
		"completed_nodes": completed_nodes,
		"party_states": party_states.duplicate(true),
		"run_gold": run_gold,
		"gold_reward": gold_reward,
		"card_options": SaveManager.reward_card_options(party_states, 3),
	}
	battle_context = {}
	phase = Phase.REWARD
	get_tree().change_scene_to_file(REWARD_SCENE)

func claim_battle_reward(card_id: String = "") -> void:
	if reward_context.is_empty():
		return
	var context: Dictionary = reward_context.duplicate(true)
	var party_states: Array = context.get("party_states", [])
	party_states = SaveManager.apply_reward_card(party_states, card_id)
	var final_gold := int(context.get("run_gold", 0)) + int(context.get("gold_reward", 0))
	SaveManager.commit_battle_victory(
		party_states,
		final_gold,
		int(context.get("node_id", -1)),
		int(context.get("node_floor", 0)),
		context.get("path", []),
		context.get("completed_nodes", [])
	)
	reward_context = {}
	phase = Phase.MAP
	get_tree().change_scene_to_file(MAP_SCENE)

func _resolved_battle_context() -> Dictionary:
	if not battle_context.is_empty():
		return battle_context
	var run: Dictionary = SaveManager.get_run_state()
	return {
		"node_type": str(run.get("pending_node_type", "battle")),
		"node_id": int(run.get("current_node_id", -1)),
		"node_floor": int(run.get("current_floor", 0)),
		"path": (run.get("path", []) as Array).duplicate(),
		"completed_nodes": SaveManager.get_completed_nodes(),
	}

func finish_run(victory: bool) -> void:
	SaveManager.finish_run(victory)
	phase = Phase.HUB
	EventBus.run_ended.emit(victory)
	get_tree().change_scene_to_file(TOWN_SCENE)

func retreat_to_town() -> void:
	SaveManager.retreat_run()
	phase = Phase.HUB
	EventBus.run_ended.emit(false)
	goto_town()

func end_battle() -> void:
	phase = Phase.REWARD
	EventBus.battle_ended.emit()

func return_to_hub() -> void:
	phase = Phase.HUB
	EventBus.run_ended.emit(true)
	goto_town()

func goto_title() -> void:
	phase = Phase.HUB
	get_tree().change_scene_to_file(TITLE_SCENE)

func goto_town() -> void:
	phase = Phase.HUB
	get_tree().change_scene_to_file(TOWN_SCENE)

func goto_map() -> void:
	phase = Phase.MAP
	get_tree().change_scene_to_file(MAP_SCENE)
