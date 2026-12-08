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
		_mark(stats, (battle.get("_battle_line") as HBoxContainer) != null, "战场为动态单线")
		var hero_rows: Dictionary = battle.get("_hero_rows")
		var enemy_rows: Dictionary = battle.get("_enemy_rows")
		_mark(stats, hero_rows.has("前排") and hero_rows.has("后排"), "我方前后排按单位动态生成")
		_mark(stats, enemy_rows.has("前排") and not enemy_rows.has("后排"), "敌方只生成前排")
		var hero0 := battle_party[0] as Hero
		var hero1 := battle_party[1] as Hero
		_mark(stats, hero0.row == "前排" and hero1.row == "后排", "盗贼前排、弓手后排")
		_mark(stats, hero0.slot == 1 and hero1.slot == 1, "每排槽位独立编号")
		_mark(stats, int(battle.call("_distance_between", hero0, battle_enemies[0])) == 2, "前排对前排距离 2")
		_mark(stats, int(battle.call("_distance_between", hero1, battle_enemies[0])) == 3, "后排对前排距离 3")
		_mark(stats, Database.get_card("long_shot").range == 4, "远射射程为 4")
		var hero_panels: Dictionary = battle.get("_hero_panels")
		var enemy_panels: Dictionary = battle.get("_enemy_panels")
		var hero_portrait := (hero_panels[battle_party[0]] as Dictionary).get("portrait") as TextureRect
		var enemy_portrait := (enemy_panels[battle_enemies[0]] as Dictionary).get("portrait") as TextureRect
		_mark(stats, hero_portrait != null and hero_portrait.texture != null and hero_portrait.texture.get_size() == Vector2(256, 256), "盗贼立绘占位图已加载")
		_mark(stats, enemy_portrait != null and enemy_portrait.texture != null and enemy_portrait.texture.get_size() == Vector2(256, 256), "骷髅立绘占位图已加载")
		var pos_label := (hero_panels[battle_party[0]] as Dictionary).get("pos") as Label
		_mark(stats, pos_label != null and pos_label.text == "距中 1", "卡面只显示离中点距离")
		var end_button := battle.get("_end_turn_button") as Button
		_mark(stats, end_button != null and is_equal_approx(end_button.anchor_left, 1.0) and is_equal_approx(end_button.anchor_top, 0.5), "结束回合锚定右侧中点")
		_mark(stats, is_equal_approx(float(battle.get("hand_fan_angle")), 3.0), "扇形弧度可配置")
		var hand_control := battle.get("_hand_box") as Control
		var first_hand_card := hand_control.get_child(0) as Control
		_mark(stats, first_hand_card != null and absf(first_hand_card.rotation) > 0.0, "手牌按弧度旋转")
		var card_sizes: Array[String] = []
		for child in hand_control.get_children():
			card_sizes.append(str((child as Control).size))
		var sizes_consistent := true
		for size_text in card_sizes:
			if size_text != card_sizes[0]:
				sizes_consistent = false
		_mark(stats, sizes_consistent, "所有手牌尺寸一致")
		var info_panel := battle.get("_card_info_panel") as PanelContainer
		_mark(stats, info_panel != null, "右侧 tag 信息栏存在")
		var info_body := battle.get("_card_info_body") as Label
		battle.call("_update_card_info", Database.get_card("long_shot"))
		_mark(stats, info_body != null and info_body.text.contains("箭矢"), "箭矢 tag 显示说明")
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
		var first_card := battle_hand[0] as CardData
		for card in battle_hand:
			if card.id != "pickpocket":
				first_card = card
				break
		battle.call("_on_card_pressed", first_card)
		var expected_hand := 3 if damage_card != null else 4
		_mark(stats, (battle.get("hand") as Array).size() == expected_hand, "出牌后手牌减少 1")
		battle.call("_on_end_turn")
		_mark(stats, int(battle.get("turn")) == 2, "结束回合后进入第 2 回合")
		hero0.hp = 0
		battle.call("_refresh_formation")
		_mark(stats, hero1.row == "前排" and hero1.slot == 1, "死亡后后排自动顶到前排")
		_mark(stats, int(battle.call("_distance_between", hero1, battle_enemies[0])) == 2, "收缩后距离缩短为 2")
		battle.call("dispose")
		battle.free()
	return stats

func _mark(stats: Array, condition: bool, label: String) -> void:
	if condition:
		stats[0] = int(stats[0]) + 1
	else:
		stats[1] = int(stats[1]) + 1
		push_error("[TEST FAIL] " + label)
