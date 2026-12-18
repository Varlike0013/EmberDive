extends Control

const FACILITY_INFO := {
	"inn": "旅馆\n\n在这里休整队伍，恢复角色生命与压力。\n当前旅馆等级：%d",
	"tavern": "酒馆\n\n在这里选择出战队伍、招募同伴。\n当前已解锁角色：%s",
	"blacksmith": "铁匠铺\n\n在这里查看材料背包、锻造与装配装备。\n当前持有金币：%d",
}

const INN_REST_COST := 10
const INN_MAX_LEVEL := 3
const INN_UPGRADE_GOLD_BASE := 30
const INN_UPGRADE_MATERIAL := "铁锈"
const BASIC_RECIPE_ID := "rusty_dagger"
const MATERIAL_NAMES := ["铁锈", "魂屑", "符文碎片", "兽骨", "星砂"]

var _slot_info_label: Label
var _notice_label: Label
var _facility_info_label: Label
var _inn_button: Button
var _tavern_button: Button
var _blacksmith_button: Button
var _depart_button: Button
var _title_button: Button
var _inn_panel: Control
var _tavern_panel: Control
var _blacksmith_panel: Control
var _inn_status_label: Label
var _rest_button: Button
var _upgrade_inn_button: Button
var _party_buttons: Dictionary = {}
var _tavern_hint_label: Label
var _recruit_label: Label
var _material_filter: OptionButton
var _material_label: Label
var _recipe_label: Label
var _craft_button: Button
var _equip_hero_option: OptionButton
var _equip_button: Button
var _equipment_label: Label
var _action_status_label: Label
var _material_filter_index: int = 0

func _ready() -> void:
	_slot_info_label = get_node_or_null("SlotInfoLabel") as Label
	_notice_label = get_node_or_null("NoticeLabel") as Label
	_facility_info_label = get_node_or_null("FacilityPanel/FacilityMargin/FacilityInfoLabel") as Label
	_inn_button = get_node_or_null("FacilityRow/InnButton") as Button
	_tavern_button = get_node_or_null("FacilityRow/TavernButton") as Button
	_blacksmith_button = get_node_or_null("FacilityRow/BlacksmithButton") as Button
	_depart_button = get_node_or_null("DepartButton") as Button
	_title_button = get_node_or_null("TitleButton") as Button

	var actions_root := "TownActions/ActionsMargin/ActionsVBox"
	_inn_panel = get_node_or_null(actions_root + "/InnPanel") as Control
	_tavern_panel = get_node_or_null(actions_root + "/TavernPanel") as Control
	_blacksmith_panel = get_node_or_null(actions_root + "/BlacksmithPanel") as Control
	_inn_status_label = get_node_or_null(actions_root + "/InnPanel/InnStatusLabel") as Label
	_rest_button = get_node_or_null(actions_root + "/InnPanel/RestButton") as Button
	_upgrade_inn_button = get_node_or_null(actions_root + "/InnPanel/UpgradeInnButton") as Button
	_tavern_hint_label = get_node_or_null(actions_root + "/TavernPanel/TavernHintLabel") as Label
	_recruit_label = get_node_or_null(actions_root + "/TavernPanel/RecruitLabel") as Label
	_material_filter = get_node_or_null(actions_root + "/BlacksmithPanel/MaterialFilter") as OptionButton
	_material_label = get_node_or_null(actions_root + "/BlacksmithPanel/MaterialLabel") as Label
	_recipe_label = get_node_or_null(actions_root + "/BlacksmithPanel/RecipeLabel") as Label
	_craft_button = get_node_or_null(actions_root + "/BlacksmithPanel/CraftButton") as Button
	_equip_hero_option = get_node_or_null(actions_root + "/BlacksmithPanel/EquipHeroOption") as OptionButton
	_equip_button = get_node_or_null(actions_root + "/BlacksmithPanel/EquipButton") as Button
	_equipment_label = get_node_or_null(actions_root + "/BlacksmithPanel/EquipmentLabel") as Label
	_action_status_label = get_node_or_null(actions_root + "/ActionStatusLabel") as Label

	for hero_id in ["rogue", "archer"]:
		var button_name := "RogueButton" if hero_id == "rogue" else "ArcherButton"
		var button := get_node_or_null(actions_root + "/TavernPanel/PartyButtons/" + button_name) as Button
		if button != null:
			_party_buttons[hero_id] = button
			button.pressed.connect(_on_party_toggled.bind(hero_id))

	if _inn_button != null:
		_inn_button.pressed.connect(func(): _show_facility("inn"))
	if _tavern_button != null:
		_tavern_button.pressed.connect(func(): _show_facility("tavern"))
	if _blacksmith_button != null:
		_blacksmith_button.pressed.connect(func(): _show_facility("blacksmith"))
	if _depart_button != null:
		_depart_button.pressed.connect(_on_depart_pressed)
	if _title_button != null:
		_title_button.pressed.connect(_on_title_pressed)
	if _rest_button != null:
		_rest_button.pressed.connect(_on_rest_pressed)
	if _upgrade_inn_button != null:
		_upgrade_inn_button.pressed.connect(_on_upgrade_inn_pressed)
	if _craft_button != null:
		_craft_button.pressed.connect(_on_craft_pressed)
	if _equip_button != null:
		_equip_button.pressed.connect(_on_equip_pressed)
	if _material_filter != null:
		_material_filter.clear()
		_material_filter.add_item("全部材料")
		for material_name in MATERIAL_NAMES:
			_material_filter.add_item(str(material_name))
		_material_filter.item_selected.connect(_on_material_filter_changed)
		_material_filter.select(0)

	_refresh_header()
	if _notice_label != null:
		_notice_label.text = SaveManager.consume_notice()
	if SaveManager.active_slot < 1 and _depart_button != null:
		_depart_button.disabled = true
		_depart_button.text = "F6 预览 · 需从标题进入"
	_show_facility("inn")

func _refresh_header() -> void:
	if _slot_info_label == null:
		return
	if SaveManager.active_slot < 1:
		_slot_info_label.text = "当前存档：未选择（F6 预览）"
		return
	var state_text := "地图冒险中" if SaveManager.current_status() == "in_run" else "城镇休整"
	_slot_info_label.text = "当前存档：槽位 %d · %s · 金币 %d · 旅馆 Lv.%d" % [SaveManager.active_slot, state_text, MetaState.money, MetaState.inn_level]

func _show_facility(facility_id: String) -> void:
	if _facility_info_label != null:
		var template := str(FACILITY_INFO.get(facility_id, ""))
		if facility_id == "inn":
			_facility_info_label.text = template % MetaState.inn_level
		elif facility_id == "tavern":
			_facility_info_label.text = template % _unlocked_names_text()
		elif facility_id == "blacksmith":
			_facility_info_label.text = template % MetaState.money
		else:
			_facility_info_label.text = template
	if _inn_panel != null:
		_inn_panel.visible = facility_id == "inn"
	if _tavern_panel != null:
		_tavern_panel.visible = facility_id == "tavern"
	if _blacksmith_panel != null:
		_blacksmith_panel.visible = facility_id == "blacksmith"
	_refresh_all_panels()

func _refresh_all_panels() -> void:
	_refresh_inn_panel()
	_refresh_tavern_panel()
	_refresh_blacksmith_panel()

func _unlocked_names_text() -> String:
	var names: Array[String] = []
	for hero_id in MetaState.unlocked_heroes:
		var data := Database.heroes.get(hero_id) as HeroData
		if data != null:
			names.append(data.name)
	return "、".join(names) if not names.is_empty() else "无"

func _hero_max_hp(hero_id: String) -> int:
	var data := Database.heroes.get(hero_id) as HeroData
	return int(data.max_hp) if data != null else 1

func _hero_current_hp(hero_id: String) -> int:
	return clampi(int(MetaState.hero_hp.get(hero_id, _hero_max_hp(hero_id))), 0, _hero_max_hp(hero_id))

func _inn_rest_cost() -> int:
	return INN_REST_COST

func _inn_upgrade_gold() -> int:
	return INN_UPGRADE_GOLD_BASE * maxi(1, MetaState.inn_level)

func _inn_upgrade_material() -> int:
	return maxi(1, MetaState.inn_level)

func _inn_heal_ratio() -> float:
	return 0.4 + 0.15 * float(MetaState.inn_level)

func _inn_stress_recovery() -> int:
	return 25 + 10 * MetaState.inn_level

func _party_needs_rest() -> bool:
	for hero_id in MetaState.unlocked_heroes:
		if _hero_current_hp(hero_id) < _hero_max_hp(hero_id) or int(MetaState.hero_stress.get(hero_id, 0)) > 0:
			return true
	return false

func _refresh_inn_panel() -> void:
	if _inn_status_label != null:
		var lines: Array[String] = ["旅馆等级 Lv.%d" % MetaState.inn_level]
		for hero_id in MetaState.unlocked_heroes:
			var data := Database.heroes.get(hero_id) as HeroData
			if data == null:
				continue
			lines.append("%s  HP %d/%d  压力 %d/%d" % [data.name, _hero_current_hp(hero_id), _hero_max_hp(hero_id), int(MetaState.hero_stress.get(hero_id, 0)), data.stress_cap])
		lines.append("休整：恢复 %d%% 最大生命，压力 -%d。" % [int(round(_inn_heal_ratio() * 100.0)), _inn_stress_recovery()])
		_inn_status_label.text = "\n".join(lines)
	if _rest_button != null:
		var rest_cost := _inn_rest_cost()
		_rest_button.text = "休整（%d 金币）" % rest_cost
		_rest_button.disabled = MetaState.money < rest_cost or not _party_needs_rest()
	if _upgrade_inn_button != null:
		var upgrade_gold := _inn_upgrade_gold()
		var upgrade_material := _inn_upgrade_material()
		if MetaState.inn_level >= INN_MAX_LEVEL:
			_upgrade_inn_button.text = "旅馆已满级"
			_upgrade_inn_button.disabled = true
		else:
			_upgrade_inn_button.text = "升级旅馆（%d 金币 + %s %d）" % [upgrade_gold, INN_UPGRADE_MATERIAL, upgrade_material]
			_upgrade_inn_button.disabled = MetaState.money < upgrade_gold or int(MetaState.materials.get(INN_UPGRADE_MATERIAL, 0)) < upgrade_material

func _on_rest_pressed() -> void:
	var rest_cost := _inn_rest_cost()
	if MetaState.money < rest_cost:
		_set_action_status("金币不足，无法休整。")
		return
	if not _party_needs_rest():
		_set_action_status("队伍状态已满，无需休整。")
		return
	MetaState.money -= rest_cost
	for hero_id in MetaState.unlocked_heroes:
		var max_hp := _hero_max_hp(hero_id)
		var heal := maxi(1, int(round(float(max_hp) * _inn_heal_ratio())))
		MetaState.hero_hp[hero_id] = mini(max_hp, _hero_current_hp(hero_id) + heal)
		MetaState.hero_stress[hero_id] = maxi(0, int(MetaState.hero_stress.get(hero_id, 0)) - _inn_stress_recovery())
	_write_meta()
	_refresh_header()
	_refresh_all_panels()
	_set_action_status("队伍已在旅馆休整。")

func _on_upgrade_inn_pressed() -> void:
	if MetaState.inn_level >= INN_MAX_LEVEL:
		_set_action_status("旅馆已达到最高等级。")
		return
	var upgrade_gold := _inn_upgrade_gold()
	var upgrade_material := _inn_upgrade_material()
	if MetaState.money < upgrade_gold or int(MetaState.materials.get(INN_UPGRADE_MATERIAL, 0)) < upgrade_material:
		_set_action_status("金币或%s不足，无法升级旅馆。" % INN_UPGRADE_MATERIAL)
		return
	MetaState.money -= upgrade_gold
	MetaState.materials[INN_UPGRADE_MATERIAL] = int(MetaState.materials.get(INN_UPGRADE_MATERIAL, 0)) - upgrade_material
	MetaState.inn_level += 1
	_write_meta()
	_refresh_header()
	_refresh_all_panels()
	_set_action_status("旅馆升级到 Lv.%d。" % MetaState.inn_level)

func _refresh_tavern_panel() -> void:
	if _tavern_hint_label != null:
		_tavern_hint_label.text = "选择出战队伍（%d/4）：" % MetaState.town_party.size()
	for hero_id in _party_buttons.keys():
		var button := _party_buttons[hero_id] as Button
		if button == null:
			continue
		var data := Database.heroes.get(hero_id) as HeroData
		if data == null:
			button.disabled = true
			continue
		button.set_pressed_no_signal(MetaState.town_party.has(hero_id))
		var equipped_count := EquipmentSystem.equipped_for(hero_id).size()
		button.text = "%s\nHP %d/%d · 压力 %d\n装备 %d/%d" % [data.name, _hero_current_hp(hero_id), _hero_max_hp(hero_id), int(MetaState.hero_stress.get(hero_id, 0)), equipped_count, EquipmentSystem.equip_slots_for(hero_id)]
		button.disabled = not MetaState.unlocked_heroes.has(hero_id)
	if _recruit_label != null:
		_recruit_label.text = "招募：当前已解锁 %s。\nMVP 暂无更多可招募角色，后续角色将在这里显示解锁条件。" % _unlocked_names_text()

func _on_party_toggled(hero_id: String) -> void:
	var button := _party_buttons.get(hero_id) as Button
	if button == null:
		return
	var pressed := not MetaState.town_party.has(hero_id)
	if not MetaState.unlocked_heroes.has(hero_id):
		button.set_pressed_no_signal(false)
		return
	if pressed:
		if MetaState.town_party.size() >= 4:
			button.set_pressed_no_signal(false)
			_set_action_status("队伍最多 4 人。")
			return
		MetaState.town_party.append(hero_id)
		_set_action_status("%s 已加入出战队伍。" % (Database.heroes.get(hero_id) as HeroData).name)
	else:
		if MetaState.town_party.size() <= 1:
			button.set_pressed_no_signal(true)
			_set_action_status("至少需要保留 1 名出战角色。")
			return
		MetaState.town_party.remove_at(MetaState.town_party.find(hero_id))
		_set_action_status("%s 已离开出战队伍。" % (Database.heroes.get(hero_id) as HeroData).name)
	_write_meta()
	_refresh_header()
	_show_facility("tavern")

func _material_filter_text() -> String:
	if _material_filter_index <= 0 or _material_filter_index > MATERIAL_NAMES.size():
		var parts: Array[String] = []
		for material_name in MATERIAL_NAMES:
			parts.append("%s %d" % [material_name, int(MetaState.materials.get(material_name, 0))])
		return "材料背包：%s" % " · ".join(parts)
	var selected_name := str(MATERIAL_NAMES[_material_filter_index - 1])
	return "材料背包 · %s：%d" % [selected_name, int(MetaState.materials.get(selected_name, 0))]

func _refresh_blacksmith_panel() -> void:
	if _material_label != null:
		_material_label.text = _material_filter_text()
	var recipe := Database.get_equipment(BASIC_RECIPE_ID)
	if _recipe_label != null:
		if recipe != null:
			_recipe_label.text = "配方：%s（%s）\n%s" % [recipe.name, EquipmentSystem.recipe_cost_text(recipe), recipe.description]
		else:
			_recipe_label.text = "配方未加载"
	if _craft_button != null:
		_craft_button.disabled = recipe == null or not EquipmentSystem.can_craft(recipe)
		_craft_button.text = "锻造 %s" % (recipe.name if recipe != null else "装备")
	var hero_ids: Array[String] = []
	for hero_id in MetaState.unlocked_heroes:
		if Database.heroes.has(hero_id):
			hero_ids.append(hero_id)
	if _equip_hero_option != null:
		var previous_text := _equip_hero_option.get_item_text(_equip_hero_option.selected) if _equip_hero_option.item_count > 0 else ""
		_equip_hero_option.clear()
		for hero_id in hero_ids:
			var data := Database.heroes[hero_id] as HeroData
			_equip_hero_option.add_item(str(data.name))
		if _equip_hero_option.item_count > 0:
			var wanted_index := 0
			for index in range(_equip_hero_option.item_count):
				if _equip_hero_option.get_item_text(index) == previous_text:
					wanted_index = index
					break
			_equip_hero_option.select(wanted_index)
	if _equip_button != null:
		_equip_button.disabled = MetaState.equipment.is_empty() or hero_ids.is_empty()
		if _equip_hero_option != null and _equip_hero_option.item_count > 0:
			_equip_button.text = "装备给 %s" % _equip_hero_option.get_item_text(_equip_hero_option.selected)
	if _equipment_label != null:
		var lines: Array[String] = []
		var inventory_counts: Dictionary = {}
		for item_id in MetaState.equipment:
			inventory_counts[item_id] = int(inventory_counts.get(item_id, 0)) + 1
		if inventory_counts.is_empty():
			lines.append("背包：空")
		else:
			var inventory_parts: Array[String] = []
			for item_id in inventory_counts.keys():
				var item := Database.get_equipment(str(item_id))
				inventory_parts.append("%s ×%d" % [item.name if item != null else str(item_id), int(inventory_counts[item_id])])
			lines.append("背包：%s" % "、".join(inventory_parts))
		for hero_id in hero_ids:
			var data := Database.heroes[hero_id] as HeroData
			var equipped_names: Array[String] = []
			for item_id in EquipmentSystem.equipped_for(hero_id):
				var item := Database.get_equipment(item_id)
				equipped_names.append(item.name if item != null else item_id)
			lines.append("%s 装备（%d/%d）：%s" % [data.name, equipped_names.size(), EquipmentSystem.equip_slots_for(hero_id), "、".join(equipped_names) if not equipped_names.is_empty() else "空"])
		_equipment_label.text = "\n".join(lines)

func _on_material_filter_changed(index: int) -> void:
	_material_filter_index = index
	_refresh_blacksmith_panel()

func _on_craft_pressed() -> void:
	var recipe := Database.get_equipment(BASIC_RECIPE_ID)
	if recipe == null:
		return
	if not EquipmentSystem.craft(recipe):
		_set_action_status("金币或材料不足，无法锻造%s。" % recipe.name)
		return
	_write_meta()
	_refresh_header()
	_refresh_all_panels()
	_set_action_status("成功锻造：%s。" % recipe.name)

func _on_equip_pressed() -> void:
	if _equip_hero_option == null or _equip_hero_option.item_count <= 0:
		return
	var hero_id := ""
	var selected_hero_index := _equip_hero_option.selected
	var unlocked_index := 0
	for candidate_id in MetaState.unlocked_heroes:
		if not Database.heroes.has(candidate_id):
			continue
		if unlocked_index == selected_hero_index:
			hero_id = candidate_id
			break
		unlocked_index += 1
	if hero_id.is_empty() or MetaState.equipment.is_empty():
		_set_action_status("没有可装备的物品。")
		return
	var item_id := str(MetaState.equipment[0])
	var item := Database.get_equipment(item_id)
	var item_name := item.name if item != null else item_id
	if not EquipmentSystem.equip_from_inventory(hero_id, item_id):
		_set_action_status("%s 的装备槽已满。" % (Database.heroes.get(hero_id) as HeroData).name)
		return
	_write_meta()
	_refresh_all_panels()
	_set_action_status("已将 %s 装备给 %s。" % [item_name, (Database.heroes.get(hero_id) as HeroData).name])

func _write_meta() -> void:
	if SaveManager.active_slot >= 1:
		SaveManager.write_slot()

func _set_action_status(text: String) -> void:
	if _action_status_label != null:
		_action_status_label.text = text

func _on_depart_pressed() -> void:
	if SaveManager.active_slot < 1:
		return
	if SaveManager.current_status() == "in_run":
		RunManager.goto_map()
		return
	if SaveManager.start_map_from_town():
		RunManager.goto_map()

func _on_title_pressed() -> void:
	if SaveManager.active_slot >= 1 and SaveManager.current_status() != "in_run":
		SaveManager.save_town_state()
	RunManager.goto_title()
