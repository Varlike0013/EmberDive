class_name SaveFlowTest
extends TestSuite

func run(stats: Array) -> void:
	var test_save_dir := "user://test_saves_%d" % Time.get_ticks_usec()
	SaveManager.reset_state_for_tests(test_save_dir)
	var slot_a := SaveManager.create_new_game()
	var slot_b := SaveManager.create_new_game()
	var slot_c := SaveManager.create_new_game()
	var slot_d := SaveManager.create_new_game()
	_mark(stats, slot_a == 1 and slot_b == 2 and slot_c == 3 and slot_d == -1, "新游戏自动使用首个空槽，最多 3 个存档")
	_mark(stats, SaveManager.load_slot(1), "可读取指定存档槽")
	SaveManager.save_map_progress(98765, 15, 7, 4, [1, 7], "battle")
	_mark(stats, SaveManager.load_slot(1), "MAP 进度可重新读取")
	var loaded_run: Dictionary = SaveManager.get_run_state()
	_mark(stats, int(loaded_run.get("seed", 0)) == 98765 and int(loaded_run.get("current_node_id", -1)) == 7 and (loaded_run.get("path", []) as Array).size() == 2 and SaveManager.current_status() == "in_run", "读档恢复 MAP 种子与当前路径")
	var reward := SaveManager.finish_run(true)
	_mark(stats, reward == SaveManager.VICTORY_REWARD and SaveManager.current_status() == "town" and SaveManager.consume_notice().contains("深潜成功"), "对局结束结算奖励并回到城镇状态")
	SaveManager.save_map_progress(54321, 15, 2, 0, [2, 5], "")
	var map_scene := load("res://scenes/Map/MapScene.tscn") as PackedScene
	var managed_map := map_scene.instantiate() as Control
	managed_map.call("_ready")
	var managed_path: Array = managed_map.get("path")
	_mark(stats, int(managed_map.get("seed_value")) == 54321 and managed_path == [2, 5], "MAP 场景从存档恢复地图与路径")
	managed_map.free()
	SaveManager.load_slot(1)
	SaveManager.start_map_from_town()
	var initial_party: Array = SaveManager.get_party_states()
	_mark(stats, initial_party.size() == 2 and int((initial_party[0] as Dictionary).get("hp", 0)) == 52 and ((initial_party[0] as Dictionary).get("cards", []) as Array).size() == 3 and not ((initial_party[0] as Dictionary).get("cards", []) as Array).has("pickpocket"), "出发时生成初始队伍状态与已解锁牌池")
	(initial_party[0] as Dictionary)["hp"] = 17
	(initial_party[0] as Dictionary)["cards"] = ["backstab"]
	var reward_options := SaveManager.reward_card_options(initial_party, 3)
	var reward_filtered := reward_options.size() == 3
	for card_id in reward_options:
		var option_card := Database.get_card(card_id)
		if option_card == null or not ["rogue", "archer"].has(option_card.owner_hero_id):
			reward_filtered = false
	_mark(stats, reward_filtered, "战斗奖励三选一按队伍角色过滤")
	var picked_card := reward_options[0]
	var states_with_reward := SaveManager.apply_reward_card(initial_party, picked_card)
	var reward_owner := Database.get_card(picked_card).owner_hero_id
	var reward_added := false
	for entry in states_with_reward:
		if str((entry as Dictionary).get("id", "")) == reward_owner and (entry as Dictionary).get("cards", []).has(picked_card):
			reward_added = true
	_mark(stats, reward_added, "奖励卡牌加入对应角色牌池")
	var states_duplicate := SaveManager.apply_reward_card(states_with_reward, picked_card)
	var duplicate_ok := false
	for index in range(states_with_reward.size()):
		if str((states_with_reward[index] as Dictionary).get("id", "")) == reward_owner:
			var before_cards: Array = (states_with_reward[index] as Dictionary).get("cards", [])
			var after_cards: Array = (states_duplicate[index] as Dictionary).get("cards", [])
			duplicate_ok = after_cards.size() == before_cards.size() + 1 and after_cards.count(picked_card) == before_cards.count(picked_card) + 1
	_mark(stats, duplicate_ok, "重复奖励卡牌只扩充本局牌池")
	SaveManager.commit_battle_victory(states_with_reward, 15, 7, 4, [1, 7], [1, 7])
	SaveManager.load_slot(1)
	var committed_run: Dictionary = SaveManager.get_run_state()
	var committed_party: Array = SaveManager.get_party_states()
	var completed_ids: Array = []
	for raw_id in committed_run.get("completed_nodes", []):
		completed_ids.append(int(raw_id))
	_mark(stats, SaveManager.current_status() == "in_run" and int(committed_run.get("current_node_id", -1)) == 7 and completed_ids.has(7) and int(committed_run.get("gold", 0)) == 15, "战斗胜利提交节点完成与局内金币")
	var party_restore_ok := committed_party.size() == 2 and int((committed_party[0] as Dictionary).get("hp", 0)) == 17
	if party_restore_ok:
		var rogue_cards: Array = (committed_party[0] as Dictionary).get("cards", [])
		party_restore_ok = rogue_cards.size() >= 1 and str(rogue_cards[0]) == "backstab"
		if reward_owner == "rogue":
			party_restore_ok = party_restore_ok and rogue_cards.has(picked_card)
		else:
			var archer_cards: Array = (committed_party[1] as Dictionary).get("cards", [])
			party_restore_ok = party_restore_ok and archer_cards.has(picked_card)
	_mark(stats, party_restore_ok, "读档恢复战斗后的队伍生命与牌池")
	var money_before_retreat := MetaState.money
	var retreat_gold := SaveManager.retreat_run()
	_mark(stats, retreat_gold == 15 and MetaState.money == money_before_retreat + 15 and SaveManager.current_status() == "town" and SaveManager.consume_notice().contains("撤离"), "MAP 主动撤离带出金币并回到城镇")
	for test_slot in range(1, SaveManager.MAX_SLOTS + 1):
		var test_slot_path := ProjectSettings.globalize_path(test_save_dir + "/slot_%d.json" % test_slot)
		if FileAccess.file_exists(test_slot_path):
			DirAccess.remove_absolute(test_slot_path)
	var test_dir_abs := ProjectSettings.globalize_path(test_save_dir)
	if DirAccess.dir_exists_absolute(test_dir_abs):
		DirAccess.remove_absolute(test_dir_abs)
	SaveManager.restore_default_state()
	var title_scene := load("res://scenes/Title/TitleScreen.tscn") as PackedScene
	var title := title_scene.instantiate() as Control
	title.call("_ready")
	_mark(stats, title.get_node_or_null("Menu/NewGameButton") != null and title.get_node_or_null("Menu/ContinueButton") != null and title.get_node_or_null("Menu/SettingsButton") != null and title.get_node_or_null("Menu/ExitButton") != null, "标题界面包含新游戏/继续/设置/退出")
	_mark(stats, title.get_node_or_null("SlotPanel") != null and title.get_node_or_null("SettingsPanel") != null, "标题界面包含选档与设置面板")
	title.free()
	var town_scene := load("res://scenes/Town/TownScene.tscn") as PackedScene
	var town := town_scene.instantiate() as Control
	town.call("_ready")
	var facility_label := town.get_node_or_null("FacilityPanel/FacilityMargin/FacilityInfoLabel") as Label
	_mark(stats, town.get_node_or_null("FacilityRow/InnButton") != null and town.get_node_or_null("FacilityRow/TavernButton") != null and town.get_node_or_null("FacilityRow/BlacksmithButton") != null and facility_label != null and not facility_label.text.is_empty(), "城镇界面包含旅馆/酒馆/铁匠铺入口")
	_mark(stats, town.get_node_or_null("DepartButton") != null and town.get_node_or_null("TitleButton") != null, "城镇界面包含出发与返回标题")
	town.free()
	RunManager.reward_context = {"gold_reward": 15, "card_options": ["backstab", "long_shot", "dodge"]}
	var reward_scene := load("res://scenes/Reward/RewardScene.tscn") as PackedScene
	var reward_view := reward_scene.instantiate() as Control
	reward_view.call("_ready")
	var reward_info := reward_view.get_node_or_null("InfoLabel") as Label
	var reward_button1 := reward_view.get_node_or_null("CardRow/CardButton1") as Button
	var reward_button2 := reward_view.get_node_or_null("CardRow/CardButton2") as Button
	var reward_button3 := reward_view.get_node_or_null("CardRow/CardButton3") as Button
	_mark(stats, reward_info != null and reward_info.text.contains("15") and reward_button1 != null and not reward_button1.disabled and reward_button1.text.contains("背刺") and reward_button2 != null and not reward_button2.disabled and reward_button3 != null and not reward_button3.disabled, "奖励界面展示金币与三选一卡牌")
	RunManager.reward_context = {}
	reward_view.free()
