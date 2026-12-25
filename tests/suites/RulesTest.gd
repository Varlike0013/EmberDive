class_name RulesTest
extends TestSuite

func run(stats: Array) -> void:
	var rogue_data := Database.heroes.get("rogue") as RogueData
	_mark(stats, rogue_data != null, "加载 RogueData")
	var archer_data := Database.heroes.get("archer") as ArcherData
	_mark(stats, archer_data != null, "加载 ArcherData")
	var skeleton_data := Database.enemies.get("skeleton") as EnemyData
	_mark(stats, skeleton_data != null, "加载 EnemyData")
	_mark(stats, Database.cards.size() == 8, "卡牌资源数量为 8")
	if rogue_data == null or archer_data == null or skeleton_data == null:
		return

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

	var saved_levels := MetaState.hero_levels.duplicate(true)
	var saved_loadouts := MetaState.hero_loadouts.duplicate(true)
	var saved_skill_points := MetaState.skill_points.duplicate(true)
	MetaState.hero_levels = {"rogue": 1, "archer": 1}
	MetaState.hero_loadouts = {}
	MetaState.skill_points = {}
	_mark(stats, MetaState.is_card_unlocked("archer", "long_shot") and not MetaState.is_card_unlocked("archer", "mark"), "角色等级控制卡牌解锁")
	MetaState.hero_levels["archer"] = 2
	_mark(stats, MetaState.is_card_unlocked("archer", "pierce") and not MetaState.is_card_unlocked("archer", "mark"), "升级后解锁对应等级卡牌")
	MetaState.ensure_loadouts()
	var archer_loadout := MetaState.get_loadout("archer")
	_mark(stats, archer_loadout.size() == 3 and archer_loadout.has("long_shot") and archer_loadout.has("volley") and archer_loadout.has("pierce") and not archer_loadout.has("mark"), "默认携带牌组由已解锁卡牌组成")
	_mark(stats, not MetaState.toggle_loadout_card("archer", "mark"), "未解锁卡牌不能加入携带牌组")
	MetaState.hero_levels["rogue"] = 2
	MetaState.add_skill_point("rogue", "backstab")
	MetaState.add_skill_point("rogue", "backstab")
	var no_point_damage := EffectSystem.resolve_damage(rogue, backstab, Enemy.new(skeleton_data), 0)
	var two_point_damage := EffectSystem.resolve_damage(rogue, backstab, Enemy.new(skeleton_data), 2)
	_mark(stats, two_point_damage == no_point_damage + 8 and MetaState.get_skill_points("rogue", "backstab") == 2, "技能加点按每点加成参与基础伤害")
	MetaState.hero_levels = saved_levels
	MetaState.hero_loadouts = saved_loadouts
	MetaState.skill_points = saved_skill_points
