class_name TestRunner
extends RefCounted

func run() -> Array:
	var stats := [0, 0]

	var rogue_data := Database.heroes.get("rogue") as RogueData
	_mark(stats, rogue_data != null, "加载 RogueData")
	var archer_data := Database.heroes.get("archer") as ArcherData
	_mark(stats, archer_data != null, "加载 ArcherData")
	var skeleton_data := Database.enemies.get("skeleton") as EnemyData
	_mark(stats, skeleton_data != null, "加载 EnemyData")
	_mark(stats, Database.cards.size() == 8, "卡牌资源数量为 8")
	if rogue_data == null or archer_data == null or skeleton_data == null:
		return stats

	_mark(stats, is_equal_approx(rogue_data.heavy_armor_bonus, 0.15), "盗贼破甲系数")
	_mark(stats, Database.get_card("long_shot").tags.has("箭矢"), "远射带箭矢 tag")
	var tag_db_script := load("res://scripts/TagInfoDB.gd") as Script
	var tag_db = tag_db_script.new()
	var arrow_desc: String = tag_db.call("describe", "箭矢")
	_mark(stats, arrow_desc.contains("1 层") and arrow_desc.contains("+5%"), "TAG 文案由 JSON 模板与数值组合")
	var arrow_template: String = tag_db.call("template_of", "箭矢")
	var arrow_values: Array = tag_db.call("values_of", "箭矢")
	_mark(stats, arrow_template.contains("%s") and arrow_values.size() == 2, "TAG 模板与数值分离")

	var archer := Archer.new(archer_data)
	var long_shot := Database.get_card("long_shot")
	archer.add_card(long_shot)
	archer.on_turn_start()
	_mark(stats, archer.ap == 2, "弓手回合开始 AP")
	_mark(stats, archer.can_play_card(long_shot), "弓手可打出远射")
	_mark(stats, archer.play_card(long_shot), "远射出牌成功")
	_mark(stats, archer.ap == 1, "远射只扣 1 AP")
	_mark(stats, is_equal_approx(archer.get_arrow_damage_mult(2), 1.1), "目标 2 层箭矢使下一箭 +10%")

	var golem_data := Database.enemies.get("stone_golem") as EnemyData
	var golem := Enemy.new(golem_data)
	var rogue := Rogue.new(rogue_data)
	rogue.rng.seed = 1
	rogue.on_attack_hit(golem, 20)
	_mark(stats, golem.hp == 137, "盗贼对重甲追加 15% 无视护甲伤害")

	var skeleton := Enemy.new(skeleton_data)
	var backstab := Database.get_card("backstab")
	var dealt := EffectSystem.resolve_damage(rogue, backstab, skeleton)
	_mark(stats, dealt == 19, "背刺伤害 = 11 基础 + 11 物强 - 3 护甲")
	_mark(stats, skeleton.hp == 51, "敌人扣血正确")
	var runtime_card := Card.new(backstab, 2)
	_mark(stats, runtime_card.compute_base_damage() == 19, "技能加点后基础伤害")

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var picked := DeckSystem.weighted_pick(archer.card_pool, rng)
	_mark(stats, picked != null, "加权抽牌返回卡牌")
	var physical_cards := TagSystem.filter_cards([backstab, Database.get_card("dodge")], "物理")
	_mark(stats, physical_cards.size() == 1, "Tag 过滤")

	var hero := Hero.new(rogue_data)
	hero.ap = 4
	hero.on_turn_start()
	_mark(stats, hero.ap == 5, "行动点累积上限 5")
	hero.gain_stress(150)
	_mark(stats, hero.stress == 100, "压力上限 100")

	var battle_scene := load("res://scenes/Battle/BattleScene.tscn") as PackedScene
	_mark(stats, battle_scene != null, "加载战斗场景")
	if battle_scene != null:
		var battle := battle_scene.instantiate() as Control
		battle.call("_ready")
		var battle_party: Array = battle.get("party")
		var battle_enemies: Array = battle.get("enemies")
		var battle_hand: Array = battle.get("hand")
		_mark(stats, battle_party.size() == 2, "战斗场景默认我方 2 人")
		_mark(stats, battle_enemies.size() == 2, "战斗场景默认敌方 2 人")
		_mark(stats, battle_hand.size() == 5, "首回合供牌 5 张")
		var bg := battle.find_child("Background", true, false) as TextureRect
		_mark(stats, bg != null and bg.texture != null and bg.texture.get_size() == Vector2(1280, 720), "背景占位图已加载且尺寸正确")
		var player_container := battle.get_node_or_null("MidLayer/BattlefieldMargin/BattlefieldContent/PlayerUnits") as HBoxContainer
		var enemy_container := battle.get_node_or_null("MidLayer/BattlefieldMargin/BattlefieldContent/EnemyUnits") as HBoxContainer
		_mark(stats, player_container != null and enemy_container != null, "战场绑定场景中的双方区域")
		var hero_rows: Dictionary = battle.get("_hero_rows")
		var enemy_rows: Dictionary = battle.get("_enemy_rows")
		_mark(stats, hero_rows.has("前排") and hero_rows.has("后排"), "我方前后排按单位动态生成")
		_mark(stats, enemy_rows.has("前排") and not enemy_rows.has("后排"), "敌方只生成前排")
		var hero_row_order: Array = hero_rows.keys()
		var enemy_row_order: Array = enemy_rows.keys()
		_mark(stats, hero_row_order.size() >= 2 and str(hero_row_order[0]) == "后排" and str(hero_row_order[1]) == "前排", "我方后排在左、前排在右")
		_mark(stats, enemy_row_order.size() >= 1 and str(enemy_row_order[0]) == "前排", "敌方前排在左")
		var hero0 := battle_party[0] as Hero
		var hero1 := battle_party[1] as Hero
		_mark(stats, hero0.row == "前排" and hero1.row == "后排", "盗贼前排、弓手后排")
		_mark(stats, hero0.slot == 1 and hero1.slot == 1, "每排槽位独立编号")
		_mark(stats, int(battle.call("_distance_between", hero0, battle_enemies[0])) == 2, "前排对前排距离 2")
		_mark(stats, int(battle.call("_distance_between", hero1, battle_enemies[0])) == 3, "后排对前排距离 3")
		_mark(stats, Database.get_card("long_shot").range == 4, "远射射程为 4")
		var hero_panels: Dictionary = battle.get("_hero_panels")
		var enemy_panels: Dictionary = battle.get("_enemy_panels")
		var hero_card := (hero_panels[battle_party[0]] as Dictionary).get("node") as UnitCard
		var enemy_card := (enemy_panels[battle_enemies[0]] as Dictionary).get("node") as UnitCard
		_mark(stats, hero_card != null and hero_card.portrait_texture() != null and hero_card.portrait_texture().get_size() == Vector2(256, 256), "盗贼立绘占位图已加载")
		_mark(stats, enemy_card != null and enemy_card.portrait_texture() != null and enemy_card.portrait_texture().get_size() == Vector2(256, 256), "骷髅立绘占位图已加载")
		_mark(stats, hero_card != null and hero_card.get_pos_text() == "距中 1", "卡面只显示离中点距离")
		_mark(stats, hero_card.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN and hero_card.size_flags_vertical == Control.SIZE_SHRINK_BEGIN, "HeroCard 禁止容器拉伸")
		_mark(stats, int(hero_card.call("buff_icon_count")) > 0 and int(enemy_card.call("buff_icon_count")) > 0, "角色标签生成默认 Buff 图标")
		var end_button := battle.get("_end_turn_button") as Button
		_mark(stats, end_button != null and end_button.name == "EndTurnButton" and is_equal_approx(end_button.offset_top, 454.0), "结束回合按钮使用场景原坐标")
		_mark(stats, is_equal_approx(float(battle.get("hand_fan_angle")), 3.0), "扇形弧度可配置")
		var hand_control := battle.get("_hand_box") as Control
		var first_hand_card := hand_control.get_child(0) as Control
		_mark(stats, first_hand_card != null and absf(first_hand_card.rotation) > 0.0, "手牌按弧度旋转")
		var bound_owner := first_hand_card.get("card_owner") as Hero
		_mark(stats, bound_owner != null, "手牌绑定来源角色")
		if bound_owner != null:
			_mark(stats, int(first_hand_card.call("owner_ap")) == bound_owner.ap and int(first_hand_card.call("owner_attack")) == bound_owner.data.physical_power, "手牌可读取角色行动点与攻击力")
		var cost_card_node: Control = null
		for child in hand_control.get_children():
			var child_card := child.get("card") as CardData
			if child_card != null and child_card.cost > 0 and child.get("card_owner") != null:
				cost_card_node = child as Control
				break
		if cost_card_node != null:
			var cost_owner := cost_card_node.get("card_owner") as Hero
			var ap_before: int = cost_owner.ap
			cost_owner.ap = 0
			cost_card_node.call("refresh_owner_state")
			var cost_label := cost_card_node.get_node("CardDesign/CostRegion/Cost") as Label
			_mark(stats, cost_label.modulate.r > 0.9 and cost_label.modulate.g < 0.4, "行动点不足时费用数字变红")
			cost_owner.ap = ap_before
			cost_card_node.call("refresh_owner_state")
		var source_marker := battle.get_node_or_null("MidLayer/BattlefieldMargin/BattlefieldContent/SourceMarker") as Label
		_mark(stats, source_marker != null, "来源箭头标记存在")
		if source_marker != null and bound_owner != null:
			battle.call("_show_source_marker", bound_owner)
			_mark(stats, source_marker.visible, "悬停时显示来源角色箭头")
			battle.call("_hide_source_marker")
			_mark(stats, not source_marker.visible, "移开手牌后隐藏箭头")
		var discard_zone := battle.get("_discard_zone") as Control
		var hand_status := battle.get("_hand_status_label") as Label
		_mark(stats, discard_zone != null and hand_status != null and hand_status.text.contains("5"), "丢弃区与手牌数量显示已绑定")
		_mark(stats, discard_zone != null and not discard_zone.visible, "丢弃区默认隐藏")
		if discard_zone != null:
			var panel_style := discard_zone.get_theme_stylebox("panel") as StyleBoxFlat
			_mark(stats, panel_style != null and panel_style.border_color.r > 0.8 and panel_style.border_color.g < 0.4, "丢弃区使用红色边框")
			var zone_rect := discard_zone.get_global_rect()
			_mark(stats, bool(battle.call("_is_over_discard_zone", zone_rect.position + zone_rect.size * 0.5)), "丢弃区命中检测")
			battle.call("_set_discard_zone_visible", true)
			_mark(stats, discard_zone.visible, "拖拽进入时显示丢弃区")
			battle.call("_set_discard_zone_visible", false)
			_mark(stats, not discard_zone.visible, "拖拽离开时隐藏丢弃区")
		var discard_target := battle_hand[0] as CardData
		var hand_before_discard: int = (battle.get("hand") as Array).size()
		battle.call("_discard_card", discard_target)
		_mark(stats, (battle.get("hand") as Array).size() == hand_before_discard - 1, "卡牌可拖入丢弃区丢弃")
		(battle.get("hand") as Array).append(discard_target)
		battle.call("_rebuild_hand")
		var card_sizes: Array[String] = []
		for child in hand_control.get_children():
			card_sizes.append(str((child as Control).size))
		var sizes_consistent := true
		for size_text in card_sizes:
			if size_text != card_sizes[0]:
				sizes_consistent = false
		_mark(stats, sizes_consistent, "所有手牌尺寸一致")
		var detail_card := battle.get("_detail_card") as HandCardInfo
		_mark(stats, detail_card != null, "右键详情卡存在")
		var ui_control := battle.get_node("UI/DetailOverlay") as Control
		_mark(stats, ui_control != null and ui_control.get_child_count() == 1, "右键不新建详情卡")
		battle.call("_show_card_detail", Database.get_card("long_shot"))
		_mark(stats, ui_control.get_child_count() == 1, "右键仅更新 UI 层详情卡")
		_mark(stats, detail_card.visible and ui_control.visible and detail_card.tag_details_text().contains("箭矢"), "HandCardInfo TagRegion 显示箭矢说明")
		battle.call("_hide_card_detail")
		_mark(stats, not detail_card.visible and not ui_control.visible, "详情卡可关闭")
		var info_scene := load("res://scenes/Battle/HandCardInfo.tscn") as PackedScene
		var standalone_info := info_scene.instantiate() as HandCardInfo
		standalone_info.call("_ready")
		var info_card := Database.get_card("long_shot")
		standalone_info.setup(info_card)
		_mark(stats, standalone_info.display_text().contains("远射") and standalone_info.tag_details_text().contains("箭矢"), "HandCardInfo 场景可单独实例化")
		_mark(stats, standalone_info.tag_line_count() == info_card.tags.size(), "每个 tag 生成一行 TagLine")
		var info_scale_before := standalone_info.scale
		standalone_info.call("_on_mouse_entered")
		_mark(stats, standalone_info.scale == info_scale_before, "HandCardInfo 悬停不放大")
		standalone_info.call("_on_mouse_exited")
		var tag_line_scene := load("res://scenes/Battle/TagLine.tscn") as PackedScene
		var standalone_tag_line := tag_line_scene.instantiate() as Node
		standalone_tag_line.call("_ready")
		standalone_tag_line.call("setup", "箭矢", "测试说明")
		_mark(stats, standalone_tag_line.call("title_text") == "箭矢" and standalone_tag_line.call("info_text") == "测试说明", "TagLine 场景可单独复用")
		standalone_tag_line.free()
		standalone_info.free()
		var hand_scene := load("res://scenes/Battle/HandCard.tscn") as PackedScene
		var standalone_hand := hand_scene.instantiate() as HandCard
		standalone_hand.call("_ready")
		standalone_hand.setup(Database.get_card("long_shot"))
		_mark(stats, is_equal_approx(standalone_hand.size.x, 180.0) and is_equal_approx(standalone_hand.size.y, 255.0) and standalone_hand.scale == Vector2.ONE, "HandCard 原生尺寸且无缩放")
		var children_ignore_mouse := true
		for child in standalone_hand.find_children("*", "Control", true, false):
			if (child as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				children_ignore_mouse = false
		_mark(stats, children_ignore_mouse, "HandCard 子区域不拦截悬停事件")
		standalone_hand.free()
		var zone_scene := load("res://scenes/Battle/HandZone.tscn") as PackedScene
		var standalone_zone := zone_scene.instantiate() as HandZone
		standalone_zone.call("_ready")
		var zone_cards: Array[CardData] = [Database.get_card("long_shot")]
		standalone_zone.set_cards(zone_cards)
		_mark(stats, standalone_zone.get_child_count() == 1 and is_equal_approx((standalone_zone.get_child(0) as HandCard).size.y, 255.0), "HandZone 场景可单独实例化并设置卡牌尺寸")
		standalone_zone.free()
		var hero_card_scene := load("res://scenes/Battle/HeroCard.tscn") as PackedScene
		var standalone_hero_card := hero_card_scene.instantiate() as Node
		standalone_hero_card.call("_ready")
		standalone_hero_card.call("setup", hero0)
		_mark(stats, standalone_hero_card.call("portrait_texture") != null, "HeroCard 场景可单独实例化")
		var hero_card_root := standalone_hero_card as Control
		var portrait := hero_card_root.get_node("CardPanel/Margin/Content/Portrait") as TextureRect
		var pos_label := hero_card_root.get_node("CardPanel/Margin/Content/Pos") as Label
		_mark(stats, is_equal_approx(portrait.custom_minimum_size.x, 150.0) and is_equal_approx(portrait.custom_minimum_size.y, 225.0), "HeroCard 立绘为 150×225")
		_mark(stats, hero_card_root.get_node_or_null("CardPanel/Margin/Content/StressBar") == null, "HeroCard 已删除压力条")
		_mark(stats, hero_card_root.custom_minimum_size == Vector2(162, 326) and hero_card_root.size == Vector2(162, 326), "HeroCard 根节点为 162×326")
		standalone_hero_card.call("set_pos_text", "距中 2")
		standalone_hero_card.call("refresh", {"armor": 4, "armor_type": "轻甲", "ap": 2, "ap_cap": 3, "buffs": [{"id": "armor", "stacks": 2}, {"id": "gold", "stacks": 7}]})
		var hero_buff_layer := hero_card_root.get_node("BuffLayer") as Control
		_mark(stats, pos_label.text == "距中 2" and int(standalone_hero_card.call("buff_icon_count")) == 2, "HeroCard 显示位置与 Buff 图标")
		var hero_buff_icon := hero_buff_layer.get_child(0) as Control
		_mark(stats, hero_buff_layer is GridContainer and (hero_buff_layer as GridContainer).columns == 4 and hero_buff_layer.position.y >= hero_card_root.size.y - 1.0, "BuffLayer 位于卡外并采用网格布局")
		_mark(stats, int(hero_buff_icon.get("stacks")) == 2 and str(hero_buff_icon.call("detail_text")).contains("临时护甲 2"), "BuffIcon 显示层数与展开信息")
		hero_buff_icon.call("_on_mouse_entered")
		_mark(stats, bool(hero_buff_icon.call("is_detail_visible")), "悬停 Buff 图标显示展开信息")
		hero_buff_icon.call("_on_mouse_exited")
		_mark(stats, not bool(hero_buff_icon.call("is_detail_visible")), "移开 Buff 图标隐藏展开信息")
		standalone_hero_card.free()
		var enemy_card_scene := load("res://scenes/Battle/EnemyCard.tscn") as PackedScene
		var standalone_enemy_card := enemy_card_scene.instantiate() as Node
		standalone_enemy_card.call("_ready")
		standalone_enemy_card.call("setup", battle_enemies[0])
		_mark(stats, standalone_enemy_card.call("portrait_texture") != null, "EnemyCard 场景可单独实例化")
		var enemy_card_root := standalone_enemy_card as Control
		var enemy_portrait := enemy_card_root.get_node("CardPanel/Margin/Content/Portrait") as TextureRect
		_mark(stats, is_equal_approx(enemy_portrait.custom_minimum_size.x, 150.0) and is_equal_approx(enemy_portrait.custom_minimum_size.y, 225.0), "EnemyCard 立绘为 150×225")
		var enemy_card_panel := enemy_card_root.get_node("CardPanel") as Control
		_mark(stats, enemy_card_root.custom_minimum_size == Vector2(162, 326) and enemy_card_root.size == Vector2(162, 326) and is_equal_approx(enemy_card_panel.anchor_right, 1.0) and is_equal_approx(enemy_card_panel.anchor_bottom, 1.0), "EnemyCard 根节点与卡面均为 162×326")
		_mark(stats, enemy_card_root.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN and enemy_card_root.size_flags_vertical == Control.SIZE_SHRINK_BEGIN, "EnemyCard 禁止容器拉伸")
		standalone_enemy_card.call("refresh", {"name": "骷髅", "hp": 10, "max_hp": 20, "armor": 3, "intent_text": "意图 攻击 7", "buffs": [{"id": "armor", "stacks": 1}, {"id": "arrow", "stacks": 2}, {"id": "mark", "stacks": 1}]})
		var enemy_armor_label := enemy_card_root.get_node("CardPanel/Margin/Content/HBoxContainer/Aplayer/ApLabel") as Label
		_mark(stats, enemy_armor_label.text == "甲3" and int(standalone_enemy_card.call("buff_icon_count")) == 3, "EnemyCard 显示护甲与 Buff 图标")
		var enemy_buff_layer := enemy_card_root.get_node("BuffLayer") as Control
		_mark(stats, enemy_buff_layer is GridContainer and (enemy_buff_layer as GridContainer).columns == 4 and enemy_buff_layer.position.y >= enemy_card_root.size.y - 1.0, "EnemyCard Buff 位于卡外并采用网格布局")
		var enemy_buff_icon := enemy_buff_layer.get_child(1)
		_mark(stats, str(enemy_buff_icon.call("detail_text")).contains("箭矢 2 层"), "敌人箭矢 Buff 显示展开说明")
		standalone_enemy_card.free()
		var damage_card: CardData = null
		for card in battle_hand:
			if not card.damage.is_empty():
				damage_card = card
				break
		if damage_card != null:
			var second_enemy := battle_enemies[1] as Enemy
			var hp_before: int = second_enemy.hp
			var hand_box := battle.get("_hand_box") as Control
			var card_button := hand_box.get_child(0) as Control
			battle.call("_start_card_drag", damage_card, card_button)
			_mark(stats, battle.get("_dragging_card") == damage_card, "拖拽开始")
			_mark(stats, bool(battle.call("_is_valid_target", damage_card, second_enemy)), "敌人是攻击牌有效目标")
			battle.call("_cancel_card_drag")
			_mark(stats, battle.get("_dragging_card") == null, "拖拽取消后状态清空")
			battle.call("_play_card", damage_card, second_enemy)
			_mark(stats, second_enemy.hp < hp_before, "指定敌人受到伤害")
		var first_card: CardData = null
		for card in battle_hand:
			var owner := battle.call("_find_owner", card) as Hero
			if card.id != "pickpocket" and owner != null and owner.can_play_card(card):
				first_card = card
				break
		if first_card != null:
			battle.call("_on_card_pressed", first_card)
		var expected_hand := 5
		if damage_card != null:
			expected_hand -= 1
		if first_card != null:
			expected_hand -= 1
		_mark(stats, (battle.get("hand") as Array).size() == expected_hand, "出牌后手牌减少 1")
		battle.call("_on_end_turn")
		_mark(stats, int(battle.get("turn")) == 2, "结束回合后进入第 2 回合")
		_mark(stats, end_button != null and not end_button.disabled, "新回合结束回合按钮重新可用")
		battle.call("_on_end_turn")
		_mark(stats, int(battle.get("turn")) == 3, "结束回合可重复触发")
		hero0.hp = 0
		battle.call("_refresh_formation")
		_mark(stats, hero1.row == "前排" and hero1.slot == 1, "死亡后后排自动顶到前排")
		_mark(stats, int(battle.call("_distance_between", hero1, battle_enemies[0])) == 2, "收缩后距离缩短为 2")
		var hero_bonus: Dictionary = battle.get("_hero_bonus_armor")
		hero_bonus[hero1] = 2
		var buff_enemy := battle_enemies[0] as Enemy
		buff_enemy.arrow_stacks = 3
		var mark_dict: Dictionary = battle.get("_marks")
		mark_dict[buff_enemy] = 2
		battle.call("_refresh_all")
		var hero1_panel := (hero_panels[hero1] as Dictionary).get("node") as UnitCard
		var enemy0_panel := (enemy_panels[buff_enemy] as Dictionary).get("node") as UnitCard
		var hlayer := hero1_panel.get_node("BuffLayer") as Control
		var elayer := enemy0_panel.get_node("BuffLayer") as Control
		var hicon := hlayer.get_child(0) as Control if hlayer.get_child_count() > 0 else null
		var eicon := elayer.get_child(0) as Control if elayer.get_child_count() > 0 else null
		_mark(stats, hicon != null and hicon.size.x >= 32.0 and hicon.get_global_rect().position.y >= hero1_panel.size.y - 1.0, "我方 Buff 图标在卡外有效显示")
		_mark(stats, eicon != null and eicon.size.x >= 32.0 and eicon.get_global_rect().position.y >= enemy0_panel.size.y - 1.0, "敌方 Buff 图标在卡外有效显示")
		_mark(stats, int(hero1_panel.call("buff_icon_count")) >= 1 and int(enemy0_panel.call("buff_icon_count")) >= 2, "敌我双方显示 Buff 图标")
		battle.call("dispose")
		battle.free()
	var map_generator := load("res://Map/MapGenerator.gd") as Script
	var generated_map = map_generator.call("generate", 12345, 15)
	_mark(stats, generated_map != null and generated_map.nodes.size() > 30, "随机地图生成多层节点")
	var boss_nodes: Array[Dictionary] = generated_map.nodes_on_floor(14)
	_mark(stats, boss_nodes.size() == 1 and str(boss_nodes[0].get("type", "")) == "boss", "地图终点为唯一首领节点")
	var edges_valid := true
	for node in generated_map.nodes:
		for next_id in node.get("next", []):
			var next_node: Dictionary = generated_map.get_node(int(next_id))
			if int(next_node.get("floor", -1)) != int(node.get("floor", -1)) + 1:
				edges_valid = false
	_mark(stats, edges_valid, "地图连线只连接相邻层")
	var all_reachable: Dictionary = {}
	for node in generated_map.nodes_on_floor(0):
		var reachable: Dictionary = generated_map.call("all_reachable_from", int(node.get("id", -1)))
		for node_id in reachable.keys():
			all_reachable[node_id] = true
	_mark(stats, all_reachable.size() == generated_map.nodes.size(), "地图所有节点均可从起点到达")
	var same_map = map_generator.call("generate", 12345, 15)
	_mark(stats, _map_signature(generated_map) == _map_signature(same_map), "相同种子生成相同地图")
	var map_scene := load("res://Map/MapScene.tscn") as PackedScene
	var standalone_map := map_scene.instantiate() as Control
	standalone_map.call("_ready")
	var scene_map = standalone_map.get("map_data")
	var node_buttons: Dictionary = standalone_map.get("_node_buttons")
	_mark(stats, scene_map != null and node_buttons.size() == scene_map.nodes.size(), "地图场景生成全部节点按钮")
	var start_node_id: int = int((scene_map.nodes_on_floor(0) as Array[Dictionary])[0].get("id", -1))
	_mark(stats, bool(standalone_map.call("select_node", start_node_id)), "地图起点可选择")
	_mark(stats, (standalone_map.get("path") as Array).size() == 1, "地图路径可推进")
	var map_scroll := standalone_map.get_node_or_null("MapScroll") as ScrollContainer
	var map_content := standalone_map.get_node_or_null("MapScroll/MapContent") as Control
	_mark(stats, map_scroll != null and map_content != null and map_content.custom_minimum_size.y > 900.0, "地图加入垂直滚动条")
	var floor0_node: Dictionary = (scene_map.nodes_on_floor(0) as Array[Dictionary])[0]
	var floor1_node: Dictionary = (scene_map.nodes_on_floor(1) as Array[Dictionary])[0]
	var pos0: Vector2 = standalone_map.call("_node_position", int(floor0_node.get("id", -1)))
	var pos1: Vector2 = standalone_map.call("_node_position", int(floor1_node.get("id", -1)))
	_mark(stats, is_equal_approx(absf(pos0.y - pos1.y), float(standalone_map.get("floor_spacing"))), "地图相邻层间距固定")
	standalone_map.free()
	return stats

func _map_signature(data) -> String:
	var parts: Array[String] = []
	for node in data.nodes:
		parts.append("%d:%s:%s" % [int(node.get("id", -1)), str(node.get("type", "")), str(node.get("next", []))])
	return "|".join(parts)

func _mark(stats: Array, condition: bool, label: String) -> void:
	if condition:
		stats[0] = int(stats[0]) + 1
	else:
		stats[1] = int(stats[1]) + 1
		push_error("[TEST FAIL] " + label)
