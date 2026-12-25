class_name TownTest
extends TestSuite

func run(stats: Array) -> void:
	var town_dir := "user://test_town_%d" % Time.get_ticks_usec()
	SaveManager.reset_state_for_tests(town_dir)
	SaveManager.create_new_game()
	var town_scene := load("res://scenes/Town/TownScene.tscn") as PackedScene
	var town := town_scene.instantiate() as Control
	town.call("_ready")
	_mark(stats, MetaState.money == SaveManager.STARTER_MONEY and int(MetaState.materials.get("铁锈", 0)) == 4 and MetaState.town_party == ["rogue", "archer"], "新游戏初始化城镇资源与默认队伍")

	MetaState.money = 100
	MetaState.hero_hp["rogue"] = 10
	MetaState.hero_stress["rogue"] = 60
	town.call("_show_facility", "inn")
	town.call("_on_rest_pressed")
	_mark(stats, MetaState.money == 90 and int(MetaState.hero_hp.get("rogue", 0)) == 39 and int(MetaState.hero_stress.get("rogue", 0)) == 25, "旅馆休整扣除金币并恢复生命与压力")
	var inn_upgrade_ok := MetaState.money == 90 and MetaState.inn_level == 1
	town.call("_on_upgrade_inn_pressed")
	_mark(stats, inn_upgrade_ok and MetaState.inn_level == 2 and MetaState.money == 60 and int(MetaState.materials.get("铁锈", 0)) == 3, "旅馆升级消耗金币与材料并提升等级")
	SaveManager.load_slot(1)
	_mark(stats, int(MetaState.hero_hp.get("rogue", 0)) == 39 and int(MetaState.hero_stress.get("rogue", 0)) == 25 and MetaState.inn_level == 2 and MetaState.money == 60, "旅馆操作写入存档并读档恢复")

	town.call("_on_party_toggled", "archer")
	_mark(stats, MetaState.town_party == ["rogue"], "酒馆可调整出战队伍")
	town.call("_on_party_toggled", "rogue")
	_mark(stats, MetaState.town_party == ["rogue"], "酒馆至少保留 1 名出战角色")
	town.call("_on_party_toggled", "archer")
	_mark(stats, MetaState.town_party == ["rogue", "archer"], "酒馆可重新加入角色")

	MetaState.money = 100
	MetaState.materials = SaveManager.STARTER_MATERIALS.duplicate(true)
	MetaState.equipment.clear()
	MetaState.hero_equipment = {"rogue": [], "archer": []}
	town.call("_show_facility", "blacksmith")
	town.call("_on_material_filter_changed", 1)
	var material_label := town.get_node_or_null("TownActions/ActionsMargin/ActionsVBox/BlacksmithPanel/MaterialLabel") as Label
	_mark(stats, material_label != null and material_label.text.contains("铁锈") and material_label.text.contains("4") and not material_label.text.contains("魂屑"), "铁匠铺材料背包支持分类筛选")
	town.call("_on_craft_pressed")
	_mark(stats, MetaState.money == 90 and int(MetaState.materials.get("铁锈", 0)) == 2 and int(MetaState.materials.get("兽骨", 0)) == 1 and MetaState.equipment.has("rusty_dagger"), "铁匠铺消耗金币与材料锻造装备")
	var equip_option := town.get_node_or_null("TownActions/ActionsMargin/ActionsVBox/BlacksmithPanel/EquipHeroOption") as OptionButton
	if equip_option != null:
		equip_option.select(0)
	town.call("_on_equip_pressed")
	_mark(stats, not MetaState.equipment.has("rusty_dagger") and EquipmentSystem.equipped_for("rogue").has("rusty_dagger"), "铁匠铺装备进入角色槽位")
	SaveManager.load_slot(1)
	_mark(stats, EquipmentSystem.equipped_for("rogue").has("rusty_dagger") and MetaState.equipment.is_empty() and int(MetaState.materials.get("铁锈", 0)) == 2, "锻造与装配写入存档并读档恢复")

	town.call("_show_facility", "training")
	town.call("_on_level_up_pressed")
	_mark(stats, MetaState.get_hero_level("rogue") == 2 and MetaState.money == 70 and int(MetaState.materials.get("魂屑", 0)) == 1 and MetaState.is_card_unlocked("rogue", "pickpocket"), "训练升级消耗资源并解锁新卡牌")
	MetaState.money = 50
	MetaState.materials["魂屑"] = 2
	town.call("_show_facility", "training")
	var skill_option := town.get_node_or_null("TownActions/ActionsMargin/ActionsVBox/TrainingPanel/SkillRow/SkillCardOption") as OptionButton
	if skill_option != null and skill_option.item_count > 0:
		skill_option.select(0)
	town.call("_on_add_skill_pressed")
	_mark(stats, MetaState.get_skill_points("rogue", "backstab") == 1 and MetaState.money == 40 and int(MetaState.materials.get("魂屑", 0)) == 1, "训练加点消耗资源并提升技能点")
	town.call("_on_training_card_toggled", 3)
	_mark(stats, MetaState.get_loadout("rogue").has("pickpocket") and not MetaState.set_loadout("rogue", ["backstab"]), "训练界面可调整携带牌组并校验 2–4 张下限")
	SaveManager.load_slot(1)
	_mark(stats, MetaState.get_hero_level("rogue") == 2 and MetaState.get_skill_points("rogue", "backstab") == 1 and MetaState.get_loadout("rogue").has("pickpocket"), "等级/技能点/携带牌组写入存档并读档恢复")

	MetaState.town_party.clear()
	MetaState.town_party.append("rogue")
	MetaState.hero_hp["rogue"] = 39
	MetaState.hero_stress["rogue"] = 25
	SaveManager.start_map_from_town()
	var started_party: Array = SaveManager.get_party_states()
	var started_cards: Array = (started_party[0] as Dictionary).get("cards", []) if started_party.size() == 1 else []
	_mark(stats, started_party.size() == 1 and str((started_party[0] as Dictionary).get("id", "")) == "rogue" and int((started_party[0] as Dictionary).get("hp", 0)) == 39 and int((started_party[0] as Dictionary).get("stress", 0)) == 25 and started_cards.has("pickpocket"), "出发队伍使用酒馆编成、旅馆恢复状态与携带牌组")

	town.free()
	for test_slot in range(1, SaveManager.MAX_SLOTS + 1):
		var test_slot_path := ProjectSettings.globalize_path(town_dir + "/slot_%d.json" % test_slot)
		if FileAccess.file_exists(test_slot_path):
			DirAccess.remove_absolute(test_slot_path)
	var town_dir_abs := ProjectSettings.globalize_path(town_dir)
	if DirAccess.dir_exists_absolute(town_dir_abs):
		DirAccess.remove_absolute(town_dir_abs)
	SaveManager.restore_default_state()
