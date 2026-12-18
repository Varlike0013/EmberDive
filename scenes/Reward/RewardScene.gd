extends Control

var _card_options: Array = []

func _ready() -> void:
	var info_label := get_node_or_null("InfoLabel") as Label
	var skip_button := get_node_or_null("SkipButton") as Button
	if skip_button != null:
		skip_button.pressed.connect(_on_skip_pressed)
	var context: Dictionary = RunManager.reward_context
	_card_options = context.get("card_options", [])
	if info_label != null:
		if context.is_empty():
			info_label.text = "F6 预览：未连接到战斗奖励。"
		else:
			info_label.text = "获得金币 +%d。选择一张卡牌加入对应角色牌池，或跳过。" % int(context.get("gold_reward", 0))
	for index in range(3):
		var button := get_node_or_null("CardRow/CardButton%d" % (index + 1)) as Button
		if button == null:
			continue
		if index < _card_options.size():
			var card := Database.get_card(str(_card_options[index]))
			button.text = _card_button_text(card)
			button.disabled = card == null
			button.pressed.connect(_on_card_selected.bind(index))
		else:
			button.text = "无可用奖励"
			button.disabled = true
	if skip_button != null and context.is_empty():
		skip_button.disabled = true

func _card_button_text(card: CardData) -> String:
	if card == null:
		return "未知卡牌"
	var owner_name := card.owner_hero_id
	var hero_data := Database.heroes.get(card.owner_hero_id) as HeroData
	if hero_data != null:
		owner_name = hero_data.name
	var lines: Array[String] = [
		card.name,
		"所属：%s" % owner_name,
		"类型：%s  费用：%d" % [card.type, card.cost],
	]
	if not card.damage.is_empty():
		var damage_parts: Array[String] = []
		for segment in card.damage:
			if segment is Dictionary:
				damage_parts.append("%s %d" % [str((segment as Dictionary).get("type", "")), int((segment as Dictionary).get("value", 0))])
		lines.append("伤害：%s" % " / ".join(damage_parts))
	elif card.value > 0:
		lines.append("数值：%d" % card.value)
	if not card.tags.is_empty():
		lines.append("Tag：%s" % " / ".join(card.tags))
	return "\n".join(lines)

func _on_card_selected(index: int) -> void:
	if index < 0 or index >= _card_options.size():
		return
	RunManager.claim_battle_reward(str(_card_options[index]))

func _on_skip_pressed() -> void:
	RunManager.claim_battle_reward("")
