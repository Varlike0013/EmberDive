class_name BattleScene
extends Control

# 可直接在 Inspector 修改；运行时也可用界面上的输入框改 ID 后点“重开”
@export var hero_ids: PackedStringArray = PackedStringArray(["rogue", "archer"])
@export var enemy_ids: PackedStringArray = PackedStringArray(["skeleton", "stone_golem"])
@export var hand_fan_angle: float = 3.0  # 手牌扇形弧度：每张牌相对底边中点的旋转角度（度）

const BG_PATH := "res://assets/art/backgrounds/battle_bg_placeholder.png"
const CARD_ART_PATH := "res://assets/art/cards/card_art_placeholder.png"

var party: Array[Hero] = []
var enemies: Array[Enemy] = []
var hand: Array[CardData] = []
var turn: int = 0

var _hero_panels: Dictionary = {}
var _enemy_panels: Dictionary = {}
var _intent_index: Dictionary = {}
var _hero_bonus_armor: Dictionary = {}
var _marks: Dictionary = {}
var _turn_controller: TurnController = TurnController.new()
var _finished: bool = false

var _turn_label: Label
var _heroes_input: LineEdit
var _enemies_input: LineEdit
var _battle_line: HBoxContainer
var _hero_rows: Dictionary = {}
var _enemy_rows: Dictionary = {}
var _hand_box: Control
var _log: RichTextLabel
var _end_turn_button: Button
var _card_info_panel: PanelContainer
var _card_info_title: Label
var _card_info_body: Label

var _dragging_card: CardData = null
var _drag_source_button: Control = null
var _drag_ghost: PanelContainer = null
var _drag_line: Line2D = null
var _drag_press_position: Vector2 = Vector2.ZERO

func _ready() -> void:
	_build_layout()
	_start_battle(_to_array(hero_ids), _to_array(enemy_ids))

func _build_layout() -> void:
	var bg := TextureRect.new()
	bg.name = "Background"
	bg.texture = _load_texture(BG_PATH)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_fill_rect(bg)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	add_child(margin)
	_fill_rect(margin)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 10)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)
	var title := Label.new()
	title.text = "余烬深潜 · 战斗测试"
	top.add_child(title)
	_turn_label = Label.new()
	top.add_child(_turn_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_labeled_text("我方ID:", _heroes_input, ", ".join(hero_ids), 140))
	top.add_child(_labeled_text("敌方ID:", _enemies_input, ", ".join(enemy_ids), 160))
	var restart := Button.new()
	restart.text = "重开"
	restart.pressed.connect(_on_restart_pressed)
	top.add_child(restart)

	# 动态队形：单位自带 row/slot，前后排与每排槽位按存活单位生成
	var field := VBoxContainer.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(field)
	var line_center := CenterContainer.new()
	line_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.add_child(line_center)
	_battle_line = HBoxContainer.new()
	_battle_line.add_theme_constant_override("separation", 24)
	line_center.add_child(_battle_line)

	root.add_child(_section_title("手牌（拖到敌人/队友出牌；单击自动出牌）"))
	_hand_box = Control.new()
	_hand_box.custom_minimum_size = Vector2(0, 150)
	_hand_box.resized.connect(func(): if _dragging_card == null: _rebuild_hand())
	root.add_child(_hand_box)

	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 80)
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	bottom.add_child(_log)

	# 结束回合按钮固定在视口右侧垂直中点
	_end_turn_button = Button.new()
	_end_turn_button.text = "结束回合"
	add_child(_end_turn_button)
	_end_turn_button.anchor_left = 1.0
	_end_turn_button.anchor_right = 1.0
	_end_turn_button.anchor_top = 0.5
	_end_turn_button.anchor_bottom = 0.5
	_end_turn_button.offset_left = -150
	_end_turn_button.offset_right = -20
	_end_turn_button.offset_top = -24
	_end_turn_button.offset_bottom = 24
	_end_turn_button.pressed.connect(_on_end_turn)

	# 右侧卡牌信息栏：按 tag 显示额外信息
	_card_info_panel = PanelContainer.new()
	add_child(_card_info_panel)
	_card_info_panel.anchor_left = 1.0
	_card_info_panel.anchor_right = 1.0
	_card_info_panel.anchor_top = 0.58
	_card_info_panel.anchor_bottom = 0.96
	_card_info_panel.offset_left = -230
	_card_info_panel.offset_right = -20
	_card_info_panel.offset_top = 0
	_card_info_panel.offset_bottom = 0
	var info_style := StyleBoxFlat.new()
	info_style.bg_color = Color(0.09, 0.08, 0.09, 0.92)
	info_style.border_color = Color(0.55, 0.42, 0.22)
	info_style.set_border_width_all(2)
	info_style.set_corner_radius_all(4)
	info_style.content_margin_left = 10
	info_style.content_margin_right = 10
	info_style.content_margin_top = 8
	info_style.content_margin_bottom = 8
	_card_info_panel.add_theme_stylebox_override("panel", info_style)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 6)
	_card_info_panel.add_child(info_box)
	_card_info_title = Label.new()
	_card_info_title.add_theme_font_size_override("font_size", 15)
	info_box.add_child(_card_info_title)
	_card_info_body = Label.new()
	_card_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(_card_info_body)
	_update_card_info(null)

func _labeled_text(label_text: String, target: LineEdit, initial: String, width: float) -> HBoxContainer:
	var box := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	box.add_child(label)
	target = LineEdit.new()
	target.text = initial
	target.custom_minimum_size = Vector2(width, 0)
	box.add_child(target)
	if label_text == "我方ID:":
		_heroes_input = target
	else:
		_enemies_input = target
	return box

func _section_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label

func _load_texture(path: String) -> Texture2D:
	var texture: Texture2D
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture == null:
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null:
			texture = ImageTexture.create_from_image(image)
	return texture

func _portrait_path(id: String) -> String:
	match id:
		"rogue":
			return "res://assets/art/portraits/hero_rogue_placeholder.png"
		"archer":
			return "res://assets/art/portraits/hero_archer_placeholder.png"
		"skeleton":
			return "res://assets/art/portraits/enemy_skeleton_placeholder.png"
		"stone_golem":
			return "res://assets/art/portraits/enemy_stone_golem_placeholder.png"
		_:
			return "res://assets/art/portraits/portrait_placeholder.png"

func _bordered_panel(border_color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(104, 150)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.09, 0.10, 0.95)
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _clear_rows() -> void:
	for child in _battle_line.get_children():
		_battle_line.remove_child(child)
	for row_dict in [_hero_rows, _enemy_rows]:
		for row_key in row_dict.keys():
			var box: HBoxContainer = row_dict[row_key]
			for child in box.get_children():
				box.remove_child(child)
			box.free()
		row_dict.clear()

func dispose() -> void:
	_cancel_card_drag()
	_clear_rows()
	for panel_dict in [_hero_panels, _enemy_panels]:
		for unit in panel_dict.keys():
			var panel := (panel_dict[unit] as Dictionary).get("panel") as Control
			if panel != null and is_instance_valid(panel):
				panel.free()
		panel_dict.clear()

func _assign_rows(units: Array) -> void:
	units.sort_custom(func(a, b):
		if a.row != b.row:
			return a.row == "前排"
		return a.slot < b.slot
	)
	var has_front := false
	for unit in units:
		if unit.row == "前排":
			has_front = true
			break
	if not has_front and not units.is_empty():
		for unit in units:
			unit.row = "前排"
	var front_index := 0
	var back_index := 0
	for unit in units:
		if unit.row == "前排":
			front_index += 1
			unit.slot = front_index
		else:
			back_index += 1
			unit.slot = back_index

func _build_rows(units: Array, row_dict: Dictionary, panels: Dictionary) -> void:
	for unit in units:
		if not row_dict.has(unit.row):
			var box := HBoxContainer.new()
			box.add_theme_constant_override("separation", 8)
			row_dict[unit.row] = box
		var unit_panel := panels.get(unit, {}).get("panel") as Control
		if unit_panel != null:
			(row_dict[unit.row] as HBoxContainer).add_child(unit_panel)
		var slot_label := panels.get(unit, {}).get("pos") as Label
		if slot_label != null:
			slot_label.text = "距中 %d" % absi(_coord(unit))

func _refresh_formation() -> void:
	_clear_rows()
	var hero_alive: Array = []
	for unit in party:
		if unit.hp > 0:
			hero_alive.append(unit)
	var enemy_alive: Array = []
	for unit in enemies:
		if unit.hp > 0:
			enemy_alive.append(unit)
	_assign_rows(hero_alive)
	_assign_rows(enemy_alive)
	_build_rows(hero_alive, _hero_rows, _hero_panels)
	_build_rows(enemy_alive, _enemy_rows, _enemy_panels)
	for row_key in ["后排", "前排"]:
		if _hero_rows.has(row_key):
			_battle_line.add_child(_hero_rows[row_key])
	for row_key in ["前排", "后排"]:
		if _enemy_rows.has(row_key):
			_battle_line.add_child(_enemy_rows[row_key])

func _coord(unit) -> int:
	var base := 1 if unit is Enemy else -1
	return base * (1 if unit.row == "前排" else 2)

func _distance_between(a, b) -> int:
	if a == null or b == null:
		return 99
	return absi(_coord(a) - _coord(b))

func _fill_rect(control: Control) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0

func _to_array(ids: PackedStringArray) -> Array[String]:
	var result: Array[String] = []
	for raw in ids:
		var id := raw.strip_edges()
		if not id.is_empty():
			result.append(id)
	return result

func _parse_ids(text: String) -> Array[String]:
	var result: Array[String] = []
	for raw in text.split(",", false):
		var id := raw.strip_edges()
		if not id.is_empty():
			result.append(id)
	return result

func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()

func _start_battle(hero_ids_to_use: Array[String], enemy_ids_to_use: Array[String]) -> void:
	_cancel_card_drag()
	_finished = false
	party.clear()
	enemies.clear()
	hand.clear()
	_clear_rows()
	for panel_dict in [_hero_panels, _enemy_panels]:
		for unit in panel_dict.keys():
			var old_panel := (panel_dict[unit] as Dictionary).get("panel") as Control
			if old_panel != null and is_instance_valid(old_panel):
				old_panel.free()
		panel_dict.clear()
	_intent_index.clear()
	_hero_bonus_armor.clear()
	_marks.clear()
	_turn_controller = TurnController.new()
	_clear_children(_hand_box)
	_log.clear()

	for id in hero_ids_to_use:
		var data := Database.heroes.get(id) as HeroData
		if data == null:
			_log_line("未知角色: " + id)
			continue
		var hero: Hero
		if data is RogueData:
			hero = Rogue.new(data)
		elif data is ArcherData:
			hero = Archer.new(data)
		else:
			hero = Hero.new(data)
		for card_id in data.cards:
			var card := Database.get_card(card_id)
			if card != null:
				hero.add_card(card)
				hero.skill_points[card_id] = MetaState.get_skill_points(data.id, card_id)
		party.append(hero)
		_connect_hero(hero)
		hero.row = "后排" if data.preferred_slot == "后排" else "前排"
		_make_hero_panel(hero)

	for id in enemy_ids_to_use:
		var data := Database.enemies.get(id) as EnemyData
		if data == null:
			_log_line("未知敌人: " + id)
			continue
		var enemy := Enemy.new(data)
		enemies.append(enemy)
		enemy.row = "后排" if data.preferred_slot == "后排" else "前排"
		_make_enemy_panel(enemy)

	_log_line("战斗开始：我方 %d 人 / 敌方 %d 人" % [party.size(), enemies.size()])
	_refresh_formation()
	_start_turn()
	_end_turn_button.disabled = false
	_refresh_all()

func _connect_hero(hero: Hero) -> void:
	hero.hp_changed.connect(func(_c, _m): _refresh_all())
	hero.ap_changed.connect(func(_c, _m): _refresh_all())
	hero.stress_changed.connect(func(_c, _m): _refresh_all())
	if hero.has_signal("arrows_changed"):
		hero.arrows_changed.connect(func(_c): _refresh_all())
	if hero.has_signal("hit_stacks_changed"):
		hero.hit_stacks_changed.connect(func(_s): _refresh_all())

func _make_portrait(id: String) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.texture = _load_texture(_portrait_path(id))
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.custom_minimum_size = Vector2(96, 56)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait

func _bar_fill(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style

func _make_hero_panel(hero: Hero) -> PanelContainer:
	var panel := _bordered_panel(Color(0.62, 0.48, 0.26))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	var portrait := _make_portrait(hero.data.id)
	vb.add_child(portrait)
	var name_label := Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_label)
	var pos_label := Label.new()
	pos_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pos_label.add_theme_font_size_override("font_size", 10)
	vb.add_child(pos_label)
	var hp_bar := ProgressBar.new()
	hp_bar.max_value = maxi(1, hero.data.max_hp)
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.58, 0.16, 0.16)))
	vb.add_child(hp_bar)
	var hp_label := Label.new()
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hp_label)
	var ap_label := Label.new()
	ap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ap_label.add_theme_font_size_override("font_size", 16)
	vb.add_child(ap_label)
	var stress_bar := ProgressBar.new()
	stress_bar.max_value = maxi(1, hero.stress_cap)
	stress_bar.show_percentage = false
	stress_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.34, 0.26, 0.52)))
	vb.add_child(stress_bar)
	var extra_label := Label.new()
	extra_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(extra_label)
	_hero_panels[hero] = {"panel": panel, "portrait": portrait, "name": name_label, "pos": pos_label, "hp_bar": hp_bar, "hp": hp_label, "ap": ap_label, "stress_bar": stress_bar, "extra": extra_label}
	return panel

func _make_enemy_panel(enemy: Enemy) -> PanelContainer:
	var panel := _bordered_panel(Color(0.55, 0.22, 0.22))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	var portrait := _make_portrait(enemy.data.id)
	vb.add_child(portrait)
	var name_label := Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_label)
	var pos_label := Label.new()
	pos_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pos_label.add_theme_font_size_override("font_size", 10)
	vb.add_child(pos_label)
	var hp_bar := ProgressBar.new()
	hp_bar.max_value = maxi(1, enemy.data.max_hp)
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.58, 0.16, 0.16)))
	vb.add_child(hp_bar)
	var hp_label := Label.new()
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hp_label)
	var armor_label := Label.new()
	armor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(armor_label)
	var intent_label := Label.new()
	intent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(intent_label)
	_enemy_panels[enemy] = {"panel": panel, "portrait": portrait, "name": name_label, "pos": pos_label, "hp_bar": hp_bar, "hp": hp_label, "armor": armor_label, "intent": intent_label}
	return panel

func _start_turn() -> void:
	turn += 1
	_turn_label.text = "回合 %d" % turn
	_turn_controller.start_turn(party)
	for hero in party:
		if hero.hp <= 0:
			continue
		for _i in range(hero.data.cards_per_turn):
			if hand.size() >= 10:
				break
			var card := hero.draw_card()
			if card != null:
				hand.append(card)
	_rebuild_hand()
	_refresh_all()

func _card_text(card: CardData) -> String:
	var range_text := "∞" if card.range < 0 else str(card.range)
	var text := card.name + "\n费 %d 射程 %s" % [card.cost, range_text]
	if not card.damage.is_empty():
		text += "\n伤 %d" % int(card.damage[0].get("value", card.value))
	return text

func _update_card_info(card: CardData) -> void:
	if _card_info_title == null or _card_info_body == null:
		return
	if card == null:
		_card_info_title.text = "卡牌信息"
		_card_info_body.text = "悬停或拖动手牌，这里按 tag 显示效果说明。"
		return
	_card_info_title.text = card.name
	var range_text := "∞" if card.range < 0 else str(card.range)
	var lines: Array[String] = ["费用 %d ｜ 射程 %s" % [card.cost, range_text]]
	var descriptions := {
		"箭矢": "箭矢：命中目标后叠加 1 层；下一次箭矢伤害每层 +5% 并消耗层数。",
		"流血": "流血：每层每回合造成 2 点真实伤害，持续 2 回合。",
		"标记": "标记：目标受到的伤害 +3/层，持续 2 回合。",
		"多段": "多段：分多次结算，每段独立吃加成与减免。",
		"单段": "单段：一次性结算伤害。",
		"物理": "物理：受目标护甲减免，吃物理强度加成。",
		"魔法": "魔法：受目标抗性减免，吃法器强度加成。",
		"真实": "真实：无视护甲与抗性。",
		"抽牌": "抽牌：打出后额外抽 1 张牌。",
		"守护": "守护：获得护甲或格挡。",
	}
	for tag in card.tags:
		if descriptions.has(tag):
			lines.append("• " + str(descriptions[tag]))
	if lines.size() == 1:
		lines.append("无额外标签说明")
	_card_info_body.text = "\n".join(lines)

func _make_hand_card(card: CardData, card_size: Vector2) -> Control:
	var root := PanelContainer.new()
	root.custom_minimum_size = card_size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.14, 0.16, 0.98)
	style.border_color = Color(0.55, 0.42, 0.22)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	root.add_theme_stylebox_override("panel", style)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	root.add_child(vb)
	var top := HBoxContainer.new()
	var cost := Label.new()
	cost.text = str(card.cost)
	cost.add_theme_font_size_override("font_size", 14)
	top.add_child(cost)
	var name_label := Label.new()
	name_label.text = card.name
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	vb.add_child(top)
	var art := TextureRect.new()
	art.texture = _load_texture(CARD_ART_PATH)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.custom_minimum_size = Vector2(card_size.x - 12, 52)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(art)
	var desc := Label.new()
	var range_text := "∞" if card.range < 0 else str(card.range)
	desc.text = "射程 %s\n伤 %d" % [range_text, int(card.damage[0].get("value", card.value)) if not card.damage.is_empty() else 0]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(card_size.x - 12, 0)
	vb.add_child(desc)
	return root

func _rebuild_hand() -> void:
	_clear_children(_hand_box)
	var count := hand.size()
	if count == 0:
		return
	var width := _hand_box.size.x
	if width <= 1.0:
		width = 900.0
	var height := _hand_box.size.y
	if height <= 1.0:
		height = 150.0
	var card_size := Vector2(96, 144)
	var spacing := minf(104.0, (width - 60.0) / float(count))
	for i in range(count):
		var card := hand[i]
		var card_node := _make_hand_card(card, card_size)
		var offset := float(i) - float(count - 1) * 0.5
		var base_pos := Vector2(
			width * 0.5 + offset * spacing - card_size.x * 0.5,
			height - card_size.y - absf(offset) * 5.0
		)
		card_node.position = base_pos
		card_node.pivot_offset = Vector2(card_size.x * 0.5, card_size.y)
		card_node.rotation = deg_to_rad(hand_fan_angle * offset)
		card_node.set_meta("base_pos", base_pos)
		card_node.set_meta("card", card)
		if _finished:
			card_node.modulate = Color(0.5, 0.5, 0.5, 0.8)
			card_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_node.mouse_entered.connect(_hover_card.bind(card_node, true))
		card_node.mouse_exited.connect(_hover_card.bind(card_node, false))
		card_node.gui_input.connect(_on_card_gui_input.bind(card, card_node))
		_hand_box.add_child(card_node)
		card_node.size = card_size

func _hover_card(card_node: Control, entering: bool) -> void:
	if not is_instance_valid(card_node) or _dragging_card != null:
		return
	var base: Vector2 = card_node.get_meta("base_pos", card_node.position)
	card_node.position = base + Vector2(0, -18) if entering else base
	card_node.scale = Vector2(1.18, 1.18) if entering else Vector2.ONE
	card_node.z_index = 10 if entering else 0
	if entering:
		_update_card_info(card_node.get_meta("card") as CardData)
	else:
		_update_card_info(null)

func _on_card_gui_input(event: InputEvent, card: CardData, card_node: Control) -> void:
	if _finished or _dragging_card != null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_start_card_drag(card, card_node)
		card_node.accept_event()

func _input(event: InputEvent) -> void:
	if _dragging_card == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var mouse := get_global_mouse_position()
		if mouse.distance_to(_drag_press_position) <= 8.0:
			_play_card(_dragging_card, null)
		else:
			var target = _target_under_mouse(mouse)
			if target != null and _is_valid_target(_dragging_card, target):
				_play_card(_dragging_card, target)
			else:
				_log_line("拖拽取消：请把「%s」放到有效目标上" % _dragging_card.name)
		_cancel_card_drag()

func _process(_delta: float) -> void:
	if _dragging_card == null:
		return
	var mouse := get_global_mouse_position()
	if _drag_ghost != null:
		_drag_ghost.position = mouse - Vector2(60, 40)
	if _drag_line != null and _drag_source_button != null:
		var start := _drag_source_button.get_global_rect().position + Vector2(60, 40)
		_drag_line.points = PackedVector2Array([start, mouse])
	_update_target_highlight(mouse)

func _start_card_drag(card: CardData, card_node: Control) -> void:
	if card == null or _finished:
		return
	_dragging_card = card
	_drag_source_button = card_node
	_drag_press_position = get_global_mouse_position() if is_inside_tree() else Vector2.ZERO
	card_node.modulate = Color(0.5, 0.5, 0.5, 0.6)
	_update_card_info(card)
	_drag_line = Line2D.new()
	_drag_line.width = 4
	_drag_line.default_color = Color(0.95, 0.78, 0.35, 0.9)
	add_child(_drag_line)
	_drag_ghost = PanelContainer.new()
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.custom_minimum_size = Vector2(120, 80)
	var label := Label.new()
	label.text = _card_text(card)
	_drag_ghost.add_child(label)
	add_child(_drag_ghost)
	move_child(_drag_ghost, get_child_count() - 1)
	_drag_ghost.position = _drag_press_position - Vector2(60, 40)

func _cancel_card_drag() -> void:
	if _drag_source_button != null and is_instance_valid(_drag_source_button):
		_drag_source_button.modulate = Color.WHITE
	if _drag_ghost != null:
		_drag_ghost.free()
	if _drag_line != null:
		_drag_line.free()
	_dragging_card = null
	_drag_source_button = null
	_drag_ghost = null
	_drag_line = null
	_clear_target_highlight()
	_update_card_info(null)

func _target_under_mouse(mouse: Vector2):
	for enemy in enemies:
		var panel := _enemy_panels.get(enemy, {}).get("panel") as Control
		if panel != null and panel.get_global_rect().has_point(mouse):
			return enemy
	for hero in party:
		var panel := _hero_panels.get(hero, {}).get("panel") as Control
		if panel != null and panel.get_global_rect().has_point(mouse):
			return hero
	return null

func _is_valid_target(card: CardData, target) -> bool:
	if card == null or target == null:
		return false
	if target is Enemy:
		if not (card.target == "单体敌人" or card.target == "全体敌人" or card.target == "无"):
			return false
		if card.range < 0:
			return true
		return _distance_between(_find_owner(card), target) <= card.range
	if target is Hero:
		if card.target == "自身":
			return (target as Hero).data.id == card.owner_hero_id
		return card.target == "队友"
	return false

func _clear_target_highlight() -> void:
	for enemy in enemies:
		var panel := _enemy_panels.get(enemy, {}).get("panel") as Control
		if panel != null:
			panel.modulate = Color.WHITE
	for hero in party:
		var panel := _hero_panels.get(hero, {}).get("panel") as Control
		if panel != null:
			panel.modulate = Color.WHITE

func _update_target_highlight(mouse: Vector2) -> void:
	_clear_target_highlight()
	var target = _target_under_mouse(mouse)
	if target == null or not _is_valid_target(_dragging_card, target):
		return
	var panel: Control = null
	if target is Enemy:
		panel = _enemy_panels.get(target, {}).get("panel") as Control
	elif target is Hero:
		panel = _hero_panels.get(target, {}).get("panel") as Control
	if panel != null:
		panel.modulate = Color(1.0, 0.85, 0.35)

func _on_card_pressed(card: CardData) -> void:
	_play_card(card, null)

func _play_card(card: CardData, target) -> bool:
	if _finished:
		return false
	var hero := _find_owner(card)
	if hero == null:
		_log_line("手牌没有所属角色: " + card.name)
		return false
	if not hero.can_play_card(card):
		_log_line("无法打出「%s」：行动点或箭矢不足" % card.name)
		return false
	if target == null:
		if card.target == "自身" or card.target == "队友":
			target = hero
		else:
			target = _first_living_enemy()
	if target is Enemy and card.range >= 0:
		var distance := _distance_between(hero, target)
		if distance > card.range:
			_log_line("距离不足：%s 射程 %d，目标距离 %d" % [card.name, card.range, distance])
			return false
	hero.play_card(card)
	hand.erase(card)
	_resolve_card(hero, card, target)
	_refresh_formation()
	_rebuild_hand()
	_refresh_all()
	_check_battle_end()
	return true

func _find_owner(card: CardData) -> Hero:
	for hero in party:
		if hero.data.id == card.owner_hero_id:
			return hero
	return null

func _resolve_card(hero: Hero, card: CardData, target) -> void:
	var target_enemy := target as Enemy
	if target_enemy == null:
		target_enemy = _first_living_enemy()
	var ctx := {
		"attacker": hero,
		"card": card,
		"target": target_enemy,
		"points": hero.get_skill_points(card.id),
		"equip_bonus": 0,
		"artifact_bonus": 0,
	}
	if target_enemy != null:
		ctx["artifact_bonus"] = 3 * int(_marks.get(target_enemy, 0))
		if card.effect_id == "backstab" and target_enemy.hp * 2 < target_enemy.data.max_hp:
			ctx["equip_bonus"] = 10
	if card.effect_id == "pierce":
		ctx["ignore_armor"] = true
	match card.effect_id:
		"backstab", "long_shot", "volley", "pierce", "poison_blade":
			var victims: Array[Enemy] = []
			if card.target == "全体敌人":
				for enemy in enemies:
					if enemy.hp > 0:
						victims.append(enemy)
			elif target_enemy != null:
				victims.append(target_enemy)
			var total := 0
			var is_arrow := card.tags.has("箭矢")
			for victim in victims:
				ctx["target"] = victim
				ctx["artifact_bonus"] = 3 * int(_marks.get(victim, 0))
				ctx["equip_bonus"] = 10 if card.effect_id == "backstab" and victim.hp * 2 < victim.data.max_hp else 0
				ctx["damage_mult"] = (hero as Archer).get_arrow_damage_mult(victim.arrow_stacks) if is_arrow and hero is Archer else 1.0
				var dealt := EffectSystem.apply(card.effect_id, ctx)
				total += dealt
				if is_arrow:
					victim.arrow_stacks = 1
				if hero is Rogue:
					(hero as Rogue).on_attack_hit(victim, dealt)
			_log_line("%s 打出「%s」→ 造成 %d 伤害" % [hero.data.name, card.name, total])
		"dodge":
			_hero_bonus_armor[hero] = int(_hero_bonus_armor.get(hero, 0)) + card.value
			_log_line("%s 使用「闪避」，临时护甲 +%d" % [hero.data.name, card.value])
		"pickpocket":
			MetaState.money += card.value
			if hand.size() < 10:
				var extra := hero.draw_card()
				if extra != null:
					hand.append(extra)
			_log_line("%s 使用「扒窃」，获得 %d 金钱并抽 1 张牌" % [hero.data.name, card.value])
		"mark":
			if target_enemy != null:
				_marks[target_enemy] = int(_marks.get(target_enemy, 0)) + 1
				_log_line("%s 标记了 %s（每层受到伤害 +3）" % [hero.data.name, target_enemy.data.name])
			else:
				_log_line("标记没有有效目标")
		_:
			_log_line("效果待实现: " + card.effect_id)

func _on_end_turn() -> void:
	if _finished:
		return
	_end_turn_button.disabled = true
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		var intents: Array[Dictionary] = enemy.data.intent
		if intents.is_empty():
			continue
		var idx := int(_intent_index.get(enemy, 0))
		var intent: Dictionary = intents[idx % intents.size()]
		_intent_index[enemy] = idx + 1
		match str(intent.get("type", "")):
			"攻击":
				var target := _first_living_hero()
				if target != null:
					var armor := target.data.armor + int(_hero_bonus_armor.get(target, 0))
					var dmg := maxi(0, int(intent.get("value", 0)) - armor)
					target.take_damage(dmg)
					_log_line("%s → %s：造成 %d 点物理伤害" % [enemy.data.name, target.data.name, dmg])
			"格挡":
				var bonus := int(intent.get("value", 0))
				enemy.bonus_armor += bonus
				_log_line("%s 格挡，护甲 +%d" % [enemy.data.name, bonus])
			"混合":
				var target := _first_living_hero()
				if target != null:
					var armor := target.data.armor + int(_hero_bonus_armor.get(target, 0))
					var physical := maxi(0, int(intent.get("physical", 0)) - armor)
					var magic := maxi(0, int(intent.get("arcane", 0)) - target.data.resistance)
					target.take_damage(physical + magic)
					_log_line("%s → %s：混合伤害 %d（物理 %d + 魔法 %d）" % [enemy.data.name, target.data.name, physical + magic, physical, magic])
	_refresh_formation()
	_refresh_all()
	if _check_battle_end():
		return
	_start_turn()

func _on_restart_pressed() -> void:
	_start_battle(_parse_ids(_heroes_input.text), _parse_ids(_enemies_input.text))

func _check_battle_end() -> bool:
	if _finished:
		return true
	if _all_enemies_down():
		_finished = true
		_end_turn_button.disabled = true
		_log_line("战斗胜利！")
		_rebuild_hand()
		return true
	if _all_heroes_down():
		_finished = true
		_end_turn_button.disabled = true
		_log_line("战斗失败：全员倒下")
		_rebuild_hand()
		return true
	return false

func _all_enemies_down() -> bool:
	for enemy in enemies:
		if enemy.hp > 0:
			return false
	return true

func _all_heroes_down() -> bool:
	for hero in party:
		if hero.hp > 0:
			return false
	return true

func _first_living_enemy() -> Enemy:
	for enemy in enemies:
		if enemy.hp > 0:
			return enemy
	return null

func _first_living_hero() -> Hero:
	for hero in party:
		if hero.hp > 0:
			return hero
	return null

func _log_line(text: String) -> void:
	if _log != null:
		_log.add_text(text + "\n")

func _refresh_all() -> void:
	for hero in party:
		var panel: Dictionary = _hero_panels.get(hero, {})
		if panel.is_empty():
			continue
		(panel["name"] as Label).text = hero.data.name
		var hp_bar := panel["hp_bar"] as ProgressBar
		hp_bar.max_value = maxi(1, hero.data.max_hp)
		hp_bar.value = hero.hp
		(panel["hp"] as Label).text = "HP %d/%d" % [hero.hp, hero.data.max_hp]
		(panel["ap"] as Label).text = "AP %d/%d 甲%d" % [hero.ap, hero.ap_cap, int(_hero_bonus_armor.get(hero, 0))]
		var stress_bar := panel["stress_bar"] as ProgressBar
		stress_bar.max_value = maxi(1, hero.stress_cap)
		stress_bar.value = hero.stress
		var extra := ""
		if hero is Rogue:
			extra = "金%d" % (hero as Rogue).gold
		(panel["extra"] as Label).text = extra
	for enemy in enemies:
		var panel: Dictionary = _enemy_panels.get(enemy, {})
		if panel.is_empty():
			continue
		(panel["name"] as Label).text = enemy.data.name
		var hp_bar := panel["hp_bar"] as ProgressBar
		hp_bar.max_value = maxi(1, enemy.data.max_hp)
		hp_bar.value = enemy.hp
		(panel["hp"] as Label).text = "HP %d/%d" % [enemy.hp, enemy.data.max_hp]
		(panel["armor"] as Label).text = "甲%d %s +%d 箭%d" % [enemy.data.armor, enemy.data.armor_type, enemy.bonus_armor, enemy.arrow_stacks]
		var intent_text := "无意图"
		var intents: Array[Dictionary] = enemy.data.intent
		if not intents.is_empty():
			var idx := int(_intent_index.get(enemy, 0))
			var intent: Dictionary = intents[idx % intents.size()]
			intent_text = "意图 %s %s" % [str(intent.get("type", "?")), str(intent.get("value", intent.get("physical", "")))]
		(panel["intent"] as Label).text = intent_text
