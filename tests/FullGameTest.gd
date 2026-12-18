class_name FullGameTest
extends TestSuite

const SUITE_SCRIPTS := [
	preload("res://tests/suites/RulesTest.gd"),
	preload("res://tests/suites/BattleTest.gd"),
	preload("res://tests/suites/MapTest.gd"),
	preload("res://tests/suites/TownTest.gd"),
	preload("res://tests/suites/SaveFlowTest.gd"),
]

const REQUIRED_SCENES := [
	"res://scenes/Title/TitleScreen.tscn",
	"res://scenes/Town/TownScene.tscn",
	"res://scenes/Map/MapScene.tscn",
	"res://scenes/Battle/BattleScene.tscn",
	"res://scenes/Reward/RewardScene.tscn",
]

func run(stats: Array) -> void:
	for suite_script in SUITE_SCRIPTS:
		var suite = (suite_script as Script).new()
		suite.call("run", stats)
	_run_end_to_end(stats)

func _run_end_to_end(stats: Array) -> void:
	var all_scenes_exist := true
	for scene_path in REQUIRED_SCENES:
		if not ResourceLoader.exists(scene_path):
			all_scenes_exist = false
	_mark(stats, all_scenes_exist, "全功能：标题/城镇/MAP/战斗场景资源存在")

	var e2e_dir := "user://test_e2e_%d" % Time.get_ticks_usec()
	SaveManager.reset_state_for_tests(e2e_dir)
	var slot := SaveManager.create_new_game()
	var started := SaveManager.start_map_from_town()
	var run_after_start: Dictionary = SaveManager.get_run_state()
	var map_seed := int(run_after_start.get("seed", 0))
	_mark(stats, slot == 1 and started and SaveManager.current_status() == "in_run" and map_seed > 0 and SaveManager.get_party_states().size() == 2, "全功能：新游戏→城镇→出发进入 MAP 并初始化队伍")

	SaveManager.load_slot(1)
	var pre_battle_run: Dictionary = SaveManager.get_run_state()
	var pre_battle_path: Array = pre_battle_run.get("path", [])
	_mark(stats, int(pre_battle_run.get("current_node_id", -2)) == -1 and pre_battle_path.is_empty(), "全功能：战斗中途退出不覆盖 MAP 存档")

	var battle_party_states: Array = SaveManager.get_party_states()
	(battle_party_states[0] as Dictionary)["hp"] = 21
	battle_party_states = SaveManager.apply_reward_card(battle_party_states, "long_shot")
	SaveManager.commit_battle_victory(battle_party_states, 15, 3, 1, [0, 3], [3])
	SaveManager.load_slot(1)
	var victory_run: Dictionary = SaveManager.get_run_state()
	var victory_path: Array = victory_run.get("path", [])
	var victory_party: Array = SaveManager.get_party_states()
	var victory_completed: Array = []
	for raw_id in victory_run.get("completed_nodes", []):
		victory_completed.append(int(raw_id))
	var victory_progress_ok := SaveManager.current_status() == "in_run" and victory_path.size() == 2 and int(victory_path[0]) == 0 and int(victory_path[1]) == 3 and victory_completed.has(3) and int(victory_run.get("gold", 0)) == 15
	_mark(stats, victory_progress_ok and int((victory_party[0] as Dictionary).get("hp", 0)) == 21, "全功能：战斗胜利持久化节点完成与队伍状态")
	var archer_cards: Array = (victory_party[1] as Dictionary).get("cards", [])
	_mark(stats, archer_cards.has("long_shot"), "全功能：奖励卡牌写入角色牌池并读档保留")

	var reward := SaveManager.finish_run(false)
	_mark(stats, reward == SaveManager.DEFEAT_REWARD + 15 and SaveManager.current_status() == "town" and SaveManager.consume_notice().contains("深潜失败"), "全功能：对局结束结算奖励并回到城镇")

	for test_slot in range(1, SaveManager.MAX_SLOTS + 1):
		var test_slot_path := ProjectSettings.globalize_path(e2e_dir + "/slot_%d.json" % test_slot)
		if FileAccess.file_exists(test_slot_path):
			DirAccess.remove_absolute(test_slot_path)
	var e2e_dir_abs := ProjectSettings.globalize_path(e2e_dir)
	if DirAccess.dir_exists_absolute(e2e_dir_abs):
		DirAccess.remove_absolute(e2e_dir_abs)
	SaveManager.restore_default_state()
