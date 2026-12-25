class_name BattleScene
extends Control

# 可直接在 Inspector 修改；运行时也可用界面上的输入框改 ID 后点“重开”
@export var hero_ids: PackedStringArray = PackedStringArray(["rogue", "archer"])
@export var enemy_ids: PackedStringArray = PackedStringArray(["skeleton", "stone_golem"])
@export var hand_fan_angle: float = 3.0  # 手牌扇形弧度：每张牌相对底边中点的旋转角度（度）

const BG_PATH := "res://assets/art/backgrounds/battle_bg_placeholder.png"
const HERO_CARD_SCENE := preload("res://scenes/Battle/HeroCard.tscn")
const ENEMY_CARD_SCENE := preload("res://scenes/Battle/EnemyCard.tscn")

const BUFF_TAGS := {
	"敏捷": "agile",
	"远程": "ranged",
	"爆发": "burst",
	"持续伤害": "poison",
	"重甲": "heavy_armor",
	"高护甲": "armor",
	"亡灵": "undead",
	"构造": "construct",
}

var party: Array[Hero] = []
var enemies: Array[Enemy] = []
var hand: Array[CardData] = []
var turn: int = 0

var _hero_panels: Dictionary = {}
var _enemy_panels: Dictionary = {}
var _intent_index: Dictionary = {}
var _hero_bonus_armor: Dictionary = {}
var _hero_dodge_next: Dictionary = {}
var _marks: Dictionary = {}
var _mark_bonus: Dictionary = {}
var _bleed: Dictionary = {}
var _turn_controller: TurnController = TurnController.new()
var _finished: bool = false
var _enemy_scale: float = 1.0
var _result_overlay: Control = null

var _turn_label: Label
var _heroes_input: LineEdit
var _enemies_input: LineEdit
var _hero_container: HBoxContainer
var _enemy_container: HBoxContainer
var _source_marker: Label
var _discard_zone: Control
var _hand_status_label: Label
var _hero_rows: Dictionary = {}
var _enemy_rows: Dictionary = {}
var _hand_box: HandZone
var _log: RichTextLabel
var _end_turn_button: Button
var _detail_card: HandCardInfo
var _ui_overlay: Control

var _dragging_card: CardData = null
var _drag_source_button: Control = null
var _drag_ghost: PanelContainer = null
var _drag_line: Line2D = null
var _drag_press_position: Vector2 = Vector2.ZERO

func _ready() -> void:
	_build_layout()
	if _is_managed_battle():
		var context: Dictionary = RunManager.battle_context
		var managed_enemies := _managed_enemy_ids(context)
		_enemy_scale = _enemy_scale_for_context(context)
		_start_battle(_to_array(hero_ids), managed_enemies, SaveManager.get_party_states(), _enemy_scale)
	else:
		_enemy_scale = 1.0
		_start_battle(_to_array(hero_ids), _to_array(enemy_ids))

func _build_layout() -> void:
	var bg := get_node_or_null("Background") as TextureRect
	if bg != null:
		bg.texture = _load_texture(BG_PATH)
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fill_rect(bg)

	_turn_label = get_node_or_null("TopLayer/TopMargin/TopBar/TurnLabel") as Label
	_heroes_input = get_node_or_null("TopLayer/TopMargin/TopBar/HeroIdsInput") as LineEdit
	_enemies_input = get_node_or_null("TopLayer/TopMargin/TopBar/EnemyIdsInput") as LineEdit
	if _heroes_input != null:
		_heroes_input.text = ", ".join(hero_ids)
		_heroes_input.editable = not _is_managed_battle()
	if _enemies_input != null:
		_enemies_input.text = ", ".join(enemy_ids)
		_enemies_input.editable = not _is_managed_battle()

	_end_turn_button = get_node_or_null("TopRightLayer/EndTurnButton") as Button
	if _end_turn_button != null:
		_end_turn_button.pressed.connect(_on_end_turn)
	var reload_button := get_node_or_null("TopRightLayer/TopRightButtons/ReloadButton") as Button
	if reload_button != null:
		reload_button.visible = not _is_managed_battle()
		reload_button.pressed.connect(_on_restart_pressed)
	var setting_button := get_node_or_null("TopRightLayer/TopRightButtons/SettingsButton") as Button
	if setting_button != null:
		setting_button.pressed.connect(func(): _log_line("设置面板暂未实现"))
	_discard_zone = get_node_or_null("TopRightLayer/DiscardZone") as Control
	_hand_status_label = get_node_or_null("TopRightLayer/HandStatusLabel") as Label
	if _discard_zone != null:
		_discard_zone.visible = false
		_style_discard_zone()

	_hero_container = get_node_or_null("MidLayer/BattlefieldMargin/BattlefieldContent/PlayerUnits") as HBoxContainer
	_enemy_container = get_node_or_null("MidLayer/BattlefieldMargin/BattlefieldContent/EnemyUnits") as HBoxContainer
	_source_marker = get_node_or_null("MidLayer/BattlefieldMargin/BattlefieldContent/SourceMarker") as Label
	if _source_marker != null:
		_source_marker.visible = false

	_hand_box = get_node_or_null("HandLayer/HandZone") as HandZone
	if _hand_box != null:
		_hand_box.fan_angle = hand_fan_angle
		_hand_box.owner_resolver = func(card): return _find_owner(card)
		_hand_box.card_hovered.connect(_on_hand_card_hovered)
		_hand_box.card_unhovered.connect(_on_hand_card_unhovered)
		_hand_box.card_drag_requested.connect(_on_card_drag_requested)
		_hand_box.card_detail_requested.connect(_show_card_detail)

	_log = get_node_or_null("HandLayer/BattleLog") as RichTextLabel
	if _log != null:
		_log.scroll_following = true

	_ui_overlay = get_node_or_null("UI/DetailOverlay") as Control
	_detail_card = get_node_or_null("UI/DetailOverlay/HandCardInfo") as HandCardInfo
	if _ui_overlay != null:
		_ui_overlay.visible = false

func _load_texture(path: String) -> Texture2D:
	var texture: Texture2D
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture == null:
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null:
			texture = ImageTexture.create_from_image(image)
	return texture

func _clear_rows() -> void:
	for row_dict in [_hero_rows, _enemy_rows]:
		for row_key in row_dict.keys():
			var box: HBoxContainer = row_dict[row_key]
			if box != null:
				for child in box.get_children():
					box.remove_child(child)
				box.free()
		row_dict.clear()

func dispose() -> void:
	_cancel_card_drag()
	_clear_rows()
	for panel_dict in [_hero_panels, _enemy_panels]:
		for unit in panel_dict.keys():
			var panel := (panel_dict[unit] as Dictionary).get("node") as UnitCard
			if panel != null and is_instance_valid(panel):
				panel.free()
		panel_dict.clear()

func _assign_rows(units: Array, hero_side: bool) -> void:
	units.sort_custom(func(a, b):
		if a.row != b.row:
			return a.row == "后排" if hero_side else a.row == "前排"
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

func _build_rows(units: Array, row_dict: Dictionary, panels: Dictionary, parent: Control) -> void:
	if parent == null:
		return
	for unit in units:
		if not row_dict.has(unit.row):
			var box := HBoxContainer.new()
			box.name = unit.row
			box.add_theme_constant_override("separation", 8)
			parent.add_child(box)
			row_dict[unit.row] = box
		var unit_panel := panels.get(unit, {}).get("node") as UnitCard
		if unit_panel != null:
			(row_dict[unit.row] as HBoxContainer).add_child(unit_panel)
		if unit_panel != null:
			unit_panel.set_pos_text("距中 %d" % absi(_coord(unit)))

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
	_assign_rows(hero_alive, true)
	_assign_rows(enemy_alive, false)
	_build_rows(hero_alive, _hero_rows, _hero_panels, _hero_container)
	_build_rows(enemy_alive, _enemy_rows, _enemy_panels, _enemy_container)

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

func _start_battle(hero_ids_to_use: Array[String], enemy_ids_to_use: Array[String], party_states: Array = [], enemy_scale: float = 1.0) -> void:
	_cancel_card_drag()
	_finished = false
	if _result_overlay != null and is_instance_valid(_result_overlay):
		_result_overlay.free()
	_result_overlay = null
	_enemy_scale = enemy_scale
	party.clear()
	enemies.clear()
	hand.clear()
	_clear_rows()
	for panel_dict in [_hero_panels, _enemy_panels]:
		for unit in panel_dict.keys():
			var old_panel := (panel_dict[unit] as Dictionary).get("node") as UnitCard
			if old_panel != null and is_instance_valid(old_panel):
				old_panel.free()
		panel_dict.clear()
	_intent_index.clear()
	_hero_bonus_armor.clear()
	_hero_dodge_next.clear()
	_marks.clear()
	_mark_bonus.clear()
	_bleed.clear()
	_turn_controller = TurnController.new()
	_clear_children(_hand_box)
	_log.clear()

	if not party_states.is_empty():
		for state in party_states:
			if state is Dictionary:
				var restored_hero := _hero_from_state(state)
				if restored_hero != null:
					party.append(restored_hero)
					_connect_hero(restored_hero)
					_make_hero_panel(restored_hero)
	if party.is_empty():
		for id in hero_ids_to_use:
			var data := Database.heroes.get(id) as HeroData
			if data == null:
				_log_line("未知角色: " + id)
				continue
			var hero := _create_hero(data)
			for card_id in _default_cards_for_hero(data):
				var card := Database.get_card(card_id)
				if card != null:
					hero.add_card(card)
					hero.skill_points[card_id] = MetaState.get_skill_points(data.id, card_id)
			party.append(hero)
			_connect_hero(hero)
			hero.row = "后排" if data.preferred_slot == "后排" else "前排"
			_make_hero_panel(hero)

	for id in enemy_ids_to_use:
		var base_data := Database.enemies.get(id) as EnemyData
		if base_data == null:
			_log_line("未知敌人: " + id)
			continue
		var data := _scaled_enemy_data(base_data, _enemy_scale)
		var enemy := Enemy.new(data)
		enemies.append(enemy)
		enemy.row = "后排" if data.preferred_slot == "后排" else "前排"
		_make_enemy_panel(enemy)

	_log_line("战斗开始：我方 %d 人 / 敌方 %d 人" % [party.size(), enemies.size()])
	_refresh_formation()
	_start_turn()
	_end_turn_button.disabled = false
	_refresh_all()

func _create_hero(data: HeroData) -> Hero:
	if data is RogueData:
		return Rogue.new(data)
	if data is ArcherData:
		return Archer.new(data)
	return Hero.new(data)

func _hero_from_state(state: Dictionary) -> Hero:
	var data := Database.heroes.get(str(state.get("id", ""))) as HeroData
	if data == null:
		return null
	var hero := _create_hero(data)
	hero.hp = clampi(int(state.get("hp", data.max_hp)), 0, data.max_hp)
	hero.ap = clampi(int(state.get("ap", 0)), 0, hero.ap_cap)
	hero.stress = clampi(int(state.get("stress", 0)), 0, hero.stress_cap)
	var saved_row := str(state.get("row", ""))
	if saved_row == "前排" or saved_row == "后排":
		hero.row = saved_row
	else:
		hero.row = "后排" if data.preferred_slot == "后排" else "前排"
	if hero is Rogue:
		(hero as Rogue).gold = 0
	var saved_cards: Array = state.get("cards", [])
	if saved_cards.is_empty():
		for card_id in _default_cards_for_hero(data):
			var card := Database.get_card(card_id)
			if card != null:
				hero.add_card(card)
				hero.skill_points[card_id] = MetaState.get_skill_points(data.id, card_id)
	else:
		for raw_card_id in saved_cards:
			var card_id := str(raw_card_id)
			var card := Database.get_card(card_id)
			if card != null:
				hero.add_card(card)
				hero.skill_points[card_id] = MetaState.get_skill_points(data.id, card_id)
	return hero

func _default_cards_for_hero(data: HeroData) -> Array[String]:
	var loadout := MetaState.get_loadout(data.id)
	if loadout.is_empty():
		for card_id in data.cards:
			if MetaState.is_card_unlocked(data.id, str(card_id)):
				loadout.append(str(card_id))
	return loadout

func _managed_enemy_ids(context: Dictionary) -> Array[String]:
	var node_type := str(context.get("node_type", "battle"))
	var node_floor := int(context.get("node_floor", 0))
	var ids: Array[String] = []
	if node_type == "boss":
		ids = ["ember_warden"]
	elif node_type == "elite":
		ids = ["stone_golem"]
	elif node_floor >= 6:
		ids = ["skeleton", "skeleton"]
	else:
		ids = ["skeleton"]
	return ids

func _enemy_scale_for_context(context: Dictionary) -> float:
	var node_type := str(context.get("node_type", "battle"))
	var node_floor := maxi(0, int(context.get("node_floor", 0)))
	var base := 1.0 + float(node_floor) * 0.04
	match node_type:
		"elite":
			base += 0.15
		"boss":
			base += 0.3
	return base

func _scaled_enemy_data(base_data: EnemyData, scale: float) -> EnemyData:
	if base_data == null or is_equal_approx(scale, 1.0):
		return base_data
	var scaled := base_data.duplicate(true) as EnemyData
	scaled.max_hp = maxi(1, int(round(float(base_data.max_hp) * scale)))
	scaled.physical_power = int(round(float(base_data.physical_power) * scale))
	scaled.armor = int(round(float(base_data.armor) * scale))
	scaled.resistance = int(round(float(base_data.resistance) * scale))
	var intents: Array[Dictionary] = []
	for raw_intent in base_data.intent:
		var intent: Dictionary = (raw_intent as Dictionary).duplicate(true)
		for key in ["value", "physical", "arcane", "heal"]:
			if intent.has(key):
				intent[key] = int(round(float(intent[key]) * scale))
		intents.append(intent)
	scaled.intent = intents
	return scaled

func _connect_hero(hero: Hero) -> void:
	hero.hp_changed.connect(func(_c, _m): _refresh_all())
	hero.ap_changed.connect(func(_c, _m): _refresh_all())
	hero.stress_changed.connect(func(_c, _m): _refresh_all())
	if hero.has_signal("arrows_changed"):
		hero.arrows_changed.connect(func(_c): _refresh_all())
	if hero.has_signal("hit_stacks_changed"):
		hero.hit_stacks_changed.connect(func(_s): _refresh_all())

func _make_hero_panel(hero: Hero) -> UnitCard:
	var card := HERO_CARD_SCENE.instantiate() as UnitCard
	card.call("setup", hero)
	_hero_panels[hero] = {"node": card}
	return card

func _make_enemy_panel(enemy: Enemy) -> UnitCard:
	var card := ENEMY_CARD_SCENE.instantiate() as UnitCard
	card.call("setup", enemy)
	_enemy_panels[enemy] = {"node": card}
	return card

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
	if _end_turn_button != null and not _finished:
		_end_turn_button.disabled = false
	_refresh_all()

func _rebuild_hand() -> void:
	if _hand_box == null:
		return
	_hand_box.fan_angle = hand_fan_angle
	_hand_box.set_cards(hand, _finished)
	if _hand_status_label != null:
		_hand_status_label.text = "手牌 %d/10" % hand.size()

func _on_hand_card_hovered(card: CardData) -> void:
	var owner := _find_owner(card)
	if owner != null:
		_show_source_marker(owner)

func _on_hand_card_unhovered() -> void:
	_hide_source_marker()

func _show_source_marker(hero: Hero) -> void:
	if _source_marker == null or hero == null:
		return
	var hero_card := (_hero_panels.get(hero, {}) as Dictionary).get("node") as Control
	if hero_card == null:
		return
	var marker_parent := _source_marker.get_parent() as Control
	if marker_parent == null:
		return
	var local_pos: Vector2 = marker_parent.get_global_transform_with_canvas().affine_inverse() * hero_card.get_global_rect().position
	_source_marker.position = Vector2(
		local_pos.x + hero_card.size.x * 0.5 - _source_marker.size.x * 0.5,
		local_pos.y - 34.0
	)
	_source_marker.visible = true

func _hide_source_marker() -> void:
	if _source_marker != null:
		_source_marker.visible = false

func _show_card_detail(card: CardData) -> void:
	if _detail_card == null or card == null:
		return
	_detail_card.setup(card)
	var viewport := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	var scale_factor := minf(0.75, minf(viewport.x * 0.85 / 1020.0, viewport.y * 0.85 / 840.0))
	_detail_card.set_card_size(Vector2(1020, 840) * scale_factor)
	_detail_card.set_visual_position((viewport - _detail_card.visual_size()) * 0.5)
	if _ui_overlay != null:
		_ui_overlay.visible = true
	_detail_card.visible = true

func _hide_card_detail() -> void:
	if _ui_overlay != null:
		_ui_overlay.visible = false
	if _detail_card != null:
		_detail_card.visible = false

func _on_card_drag_requested(card: CardData, card_node: Control) -> void:
	if _finished or _dragging_card != null:
		return
	_start_card_drag(card, card_node)

func _is_over_discard_zone(mouse: Vector2) -> bool:
	return _discard_zone != null and _discard_zone.get_global_rect().has_point(mouse)

func _discard_card(card: CardData) -> void:
	if card == null:
		return
	hand.erase(card)
	_log_line("丢弃了「%s」" % card.name)
	_rebuild_hand()
	_refresh_all()

func _set_discard_zone_visible(value: bool) -> void:
	if _discard_zone == null:
		return
	_discard_zone.visible = value
	if not value:
		_discard_zone.modulate = Color.WHITE

func _style_discard_zone() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.04, 0.05, 0.92)
	style.border_color = Color(0.95, 0.20, 0.20, 1.0)
	style.set_border_width_all(4)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_discard_zone.add_theme_stylebox_override("panel", style)

func _input(event: InputEvent) -> void:
	if _detail_card != null and _detail_card.visible:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_hide_card_detail()
			return
		if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
			_hide_card_detail()
			return
	if _dragging_card == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var mouse := get_global_mouse_position()
		if _is_over_discard_zone(mouse):
			_discard_card(_dragging_card)
		elif mouse.distance_to(_drag_press_position) <= 8.0:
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
	var over_discard := _is_over_discard_zone(mouse)
	_set_discard_zone_visible(over_discard)
	if over_discard and _discard_zone != null:
		_discard_zone.modulate = Color(1.25, 0.9, 0.9)

func _start_card_drag(card: CardData, card_node: Control) -> void:
	if card == null or _finished:
		return
	_dragging_card = card
	_drag_source_button = card_node
	_drag_press_position = get_global_mouse_position() if is_inside_tree() else Vector2.ZERO
	card_node.modulate = Color(0.5, 0.5, 0.5, 0.6)
	_drag_line = Line2D.new()
	_drag_line.width = 4
	_drag_line.default_color = Color(0.95, 0.78, 0.35, 0.9)
	add_child(_drag_line)
	_drag_ghost = PanelContainer.new()
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.custom_minimum_size = Vector2(120, 80)
	var label := Label.new()
	label.text = (card_node as HandCard).display_text()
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
	_set_discard_zone_visible(false)
	_clear_target_highlight()

func _target_under_mouse(mouse: Vector2):
	for enemy in enemies:
		var panel := _enemy_panels.get(enemy, {}).get("node") as UnitCard
		if panel != null and panel.get_global_rect().has_point(mouse):
			return enemy
	for hero in party:
		var panel := _hero_panels.get(hero, {}).get("node") as UnitCard
		if panel != null and panel.get_global_rect().has_point(mouse):
			return hero
	return null

func _position_allows_card(hero: Hero, card: CardData) -> bool:
	if hero == null or card == null:
		return false
	match card.position:
		"前排":
			return hero.row == "前排"
		"后排":
			return hero.row == "后排"
		"1号位":
			return hero.slot == 1
	return true

func _is_valid_target(card: CardData, target) -> bool:
	if card == null or target == null:
		return false
	if target is Enemy:
		if (target as Enemy).hp <= 0:
			return false
		var owner_hero := _find_owner(card)
		if owner_hero == null or not _position_allows_card(owner_hero, card):
			return false
		if not (card.target == "单体敌人" or card.target == "全体敌人" or card.target == "无"):
			return false
		if card.range < 0:
			return true
		return _distance_between(owner_hero, target) <= card.range
	if target is Hero:
		if (target as Hero).hp <= 0:
			return false
		if card.target == "自身":
			return (target as Hero).data.id == card.owner_hero_id
		return card.target == "队友"
	return false

func _clear_target_highlight() -> void:
	for enemy in enemies:
		var panel := _enemy_panels.get(enemy, {}).get("node") as UnitCard
		if panel != null:
			panel.modulate = Color.WHITE
	for hero in party:
		var panel := _hero_panels.get(hero, {}).get("node") as UnitCard
		if panel != null:
			panel.modulate = Color.WHITE

func _update_target_highlight(mouse: Vector2) -> void:
	_clear_target_highlight()
	var target = _target_under_mouse(mouse)
	if target == null or not _is_valid_target(_dragging_card, target):
		return
	var panel: Control = null
	if target is Enemy:
		panel = _enemy_panels.get(target, {}).get("node") as UnitCard
	elif target is Hero:
		panel = _hero_panels.get(target, {}).get("node") as UnitCard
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
	if hero.hp <= 0:
		_log_line("角色已倒下，无法打出「%s」" % card.name)
		return false
	if not _position_allows_card(hero, card):
		_log_line("位置不符：%s 需要「%s」站位" % [card.name, card.position])
		return false
	if not hero.can_play_card(card):
		_log_line("无法打出「%s」：行动点不足" % card.name)
		return false
	if target == null:
		if card.target == "自身" or card.target == "队友":
			target = hero
		elif card.target == "无":
			target = null
		else:
			target = _first_living_enemy()
	if card.target == "单体敌人" or card.target == "全体敌人":
		if not (target is Enemy) or (target as Enemy).hp <= 0:
			target = _first_living_enemy()
		if target == null:
			_log_line("没有有效目标：%s" % card.name)
			return false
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

func _mark_bonus_for(enemy: Enemy) -> int:
	var layers := int(_marks.get(enemy, 0))
	if layers <= 0:
		return 0
	return layers * int(_mark_bonus.get(enemy, 5))

func _party_battle_gold() -> int:
	var total := 0
	for hero in party:
		if hero is Rogue:
			total += maxi(0, int((hero as Rogue).gold))
	return total

func _gain_battle_gold(hero: Hero, amount: int) -> void:
	if amount <= 0:
		return
	if hero is Rogue:
		(hero as Rogue).gold += amount

func _resolve_card(hero: Hero, card: CardData, target) -> void:
	var points := hero.get_skill_points(card.id)
	var target_enemy := target as Enemy
	if card.effect_id in ["backstab", "long_shot", "volley", "pierce", "poison_blade"]:
		if target_enemy == null or target_enemy.hp <= 0:
			target_enemy = _first_living_enemy()
	match card.effect_id:
		"backstab", "long_shot", "volley", "pierce":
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
				var mark_bonus := _mark_bonus_for(victim)
				var condition_bonus := 10 if card.effect_id == "backstab" and victim.hp * 2 < victim.data.max_hp else 0
				var damage_mult := (hero as Archer).get_arrow_damage_mult(victim.arrow_stacks) if is_arrow and hero is Archer else 1.0
				var dealt := 0
				if card.effect_id == "volley":
					var segment_count := card.damage.size() + points
					var first_segment: Dictionary = card.damage[0] if not card.damage.is_empty() else {"type": "物理", "value": card.value}
					var segment_type := str(first_segment.get("type", "物理"))
					var segment_value := int(first_segment.get("value", card.value))
					for _segment_index in range(segment_count):
						dealt += EffectSystem.resolve_single_segment(hero, segment_type, segment_value, victim, mark_bonus + condition_bonus, damage_mult, false)
				else:
					dealt = EffectSystem.resolve_damage(hero, card, victim, points, condition_bonus, mark_bonus, damage_mult, card.effect_id == "pierce")
				total += dealt
				if is_arrow:
					victim.arrow_stacks = 1
				if hero is Rogue:
					(hero as Rogue).on_attack_hit(victim, dealt)
			if victims.is_empty():
				_log_line("%s 的「%s」没有有效目标" % [hero.data.name, card.name])
			else:
				_log_line("%s 打出「%s」→ 造成 %d 伤害" % [hero.data.name, card.name, total])
		"poison_blade":
			if target_enemy != null:
				var stacks := int(card.value) + points * card.mastery_per_point
				var bleed_state: Dictionary = _bleed.get(target_enemy, {})
				var current_stacks := int(bleed_state.get("stacks", 0))
				_bleed[target_enemy] = {"stacks": current_stacks + stacks, "turns": 2}
				_log_line("%s 使用「毒刃」：%s 获得 %d 层流血" % [hero.data.name, target_enemy.data.name, current_stacks + stacks])
			else:
				_log_line("毒刃没有有效目标")
		"dodge":
			var armor_gain := int(card.value) + points * card.mastery_per_point + int(hero.data.armor)
			_hero_bonus_armor[hero] = int(_hero_bonus_armor.get(hero, 0)) + armor_gain
			_hero_dodge_next[hero] = true
			_log_line("%s 使用「闪避」：护甲 +%d，下次受击完全闪避" % [hero.data.name, armor_gain])
		"pickpocket":
			var gain := int(card.value) + points * card.mastery_per_point
			_gain_battle_gold(hero, gain)
			if hand.size() < 10:
				var extra := hero.draw_card()
				if extra != null:
					hand.append(extra)
			_log_line("%s 使用「扒窃」，获得 %d 金钱并抽 1 张牌" % [hero.data.name, gain])
		"mark":
			if target_enemy != null:
				_marks[target_enemy] = int(_marks.get(target_enemy, 0)) + 1
				_mark_bonus[target_enemy] = int(card.value) + points * card.mastery_per_point
				_log_line("%s 标记了 %s（每层受到伤害 +%d）" % [hero.data.name, target_enemy.data.name, int(_mark_bonus[target_enemy])])
			else:
				_log_line("标记没有有效目标")
		_:
			_log_line("效果待实现: " + card.effect_id)

func _tick_bleed() -> bool:
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		var state: Dictionary = _bleed.get(enemy, {})
		if state.is_empty():
			continue
		var stacks := int(state.get("stacks", 0))
		if stacks <= 0:
			continue
		enemy.take_damage(stacks)
		_log_line("%s 受到 %d 点流血真实伤害" % [enemy.data.name, stacks])
		var turns := int(state.get("turns", 0)) - 1
		if turns <= 0:
			_bleed.erase(enemy)
		else:
			state["turns"] = turns
			_bleed[enemy] = state
	_refresh_formation()
	_refresh_all()
	return _check_battle_end()

func _target_fully_dodges(target: Hero) -> bool:
	if target == null:
		return false
	if bool(_hero_dodge_next.get(target, false)):
		_hero_dodge_next[target] = false
		_log_line("%s 完全闪避了本次受击" % target.data.name)
		return true
	return false

func _apply_enemy_knockback(_enemy: Enemy) -> void:
	var front_hero: Hero = null
	var back_hero: Hero = null
	for hero in party:
		if hero.hp <= 0:
			continue
		if hero.row == "前排" and front_hero == null:
			front_hero = hero
		elif hero.row == "后排" and back_hero == null:
			back_hero = hero
	if front_hero != null and back_hero != null:
		front_hero.row = "后排"
		back_hero.row = "前排"
		_log_line("击退：%s 与 %s 交换站位" % [front_hero.data.name, back_hero.data.name])
	elif front_hero != null or back_hero != null:
		var only_hero := front_hero if front_hero != null else back_hero
		only_hero.row = "后排" if only_hero.row == "前排" else "前排"
		_log_line("击退：%s 被推离原位" % only_hero.data.name)

func _on_end_turn() -> void:
	if _finished:
		return
	_end_turn_button.disabled = true
	if _tick_bleed():
		return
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
					if not _target_fully_dodges(target):
						var armor := target.data.armor + int(_hero_bonus_armor.get(target, 0))
						var dmg := maxi(0, int(intent.get("value", 0)) - armor)
						target.take_damage(dmg)
						_log_line("%s → %s：造成 %d 点物理伤害" % [enemy.data.name, target.data.name, dmg])
			"格挡", "护甲", "增益":
				var bonus := int(intent.get("value", 0))
				enemy.bonus_armor += bonus
				_log_line("%s 格挡，护甲 +%d" % [enemy.data.name, bonus])
			"治疗", "回复":
				var heal_value := int(intent.get("heal", intent.get("value", 0)))
				var before_hp := enemy.hp
				enemy.hp = mini(enemy.data.max_hp, enemy.hp + heal_value)
				_log_line("%s 恢复 %d 点生命（%d/%d）" % [enemy.data.name, enemy.hp - before_hp, enemy.hp, enemy.data.max_hp])
			"击退":
				_apply_enemy_knockback(enemy)
			"混合":
				var target := _first_living_hero()
				if target != null and not _target_fully_dodges(target):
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

func _show_battle_result(victory: bool) -> void:
	if _result_overlay != null and is_instance_valid(_result_overlay):
		return
	var panel := PanelContainer.new()
	panel.name = "BattleResultOverlay"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = Vector2(600.0, 320.0)
	panel.size = Vector2(400.0, 120.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.08, 0.96)
	style.border_color = Color(0.82, 0.60, 0.28) if victory else Color(0.72, 0.24, 0.24)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.name = "ResultLabel"
	label.text = "战斗胜利" if victory else "战斗失败"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 42)
	panel.add_child(label)
	add_child(panel)
	_result_overlay = panel

func _check_battle_end() -> bool:
	if _finished:
		return true
	if _all_enemies_down():
		_finished = true
		_end_turn_button.disabled = true
		_log_line("战斗胜利！")
		_show_battle_result(true)
		_rebuild_hand()
		if _is_managed_battle():
			call_deferred("_finish_managed_battle", true)
		return true
	if _all_heroes_down():
		_finished = true
		_end_turn_button.disabled = true
		_log_line("战斗失败：全员倒下")
		_show_battle_result(false)
		_rebuild_hand()
		if _is_managed_battle():
			call_deferred("_finish_managed_battle", false)
		return true
	return false

func _is_managed_battle() -> bool:
	return SaveManager.active_slot >= 1 and RunManager.phase == RunManager.Phase.BATTLE

func _finish_managed_battle(victory: bool) -> void:
	if not _is_managed_battle():
		return
	RunManager.finish_battle(victory, SaveManager.serialize_party(party), SaveManager.get_run_gold() + _party_battle_gold())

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

func _append_buff(buffs: Array[Dictionary], buff_id: String, stacks: int) -> void:
	if buff_id.is_empty() or stacks <= 0:
		return
	for buff in buffs:
		if str(buff.get("id", "")) == buff_id:
			buff["stacks"] = int(buff.get("stacks", 0)) + stacks
			return
	buffs.append({"id": buff_id, "stacks": stacks})

func _tag_buffs(tags: Array[String]) -> Array[Dictionary]:
	var buffs: Array[Dictionary] = []
	for tag in tags:
		if BUFF_TAGS.has(tag):
			_append_buff(buffs, str(BUFF_TAGS[tag]), 1)
	return buffs

func _refresh_all() -> void:
	for hero in party:
		var card := _hero_panels.get(hero, {}).get("node") as UnitCard
		if card == null:
			continue
		var hero_buffs: Array[Dictionary] = _tag_buffs(hero.data.tags)
		var bonus_armor := int(_hero_bonus_armor.get(hero, 0))
		_append_buff(hero_buffs, "armor", bonus_armor)
		if hero is Rogue:
			_append_buff(hero_buffs, "gold", (hero as Rogue).gold)
		card.refresh({
			"name": hero.data.name,
			"hp": hero.hp,
			"max_hp": hero.data.max_hp,
			"ap": hero.ap,
			"ap_cap": hero.ap_cap,
			"bonus_armor": bonus_armor,
			"armor": hero.data.armor + bonus_armor,
			"armor_type": hero.data.armor_type,
			"stress": hero.stress,
			"stress_cap": hero.stress_cap,
			"buffs": hero_buffs,
		})
	for enemy in enemies:
		var card := _enemy_panels.get(enemy, {}).get("node") as UnitCard
		if card == null:
			continue
		var intent_text := "无意图"
		var intents: Array[Dictionary] = enemy.data.intent
		if not intents.is_empty():
			var idx := int(_intent_index.get(enemy, 0))
			var intent: Dictionary = intents[idx % intents.size()]
			var intent_value: Variant = intent.get("value", intent.get("physical", intent.get("heal", "")))
			intent_text = "意图 %s %s" % [str(intent.get("type", "?")), str(intent_value)]
		var enemy_buffs: Array[Dictionary] = _tag_buffs(enemy.data.tags)
		_append_buff(enemy_buffs, "armor", enemy.bonus_armor)
		_append_buff(enemy_buffs, "arrow", enemy.arrow_stacks)
		_append_buff(enemy_buffs, "mark", int(_marks.get(enemy, 0)))
		var enemy_bleed: Dictionary = _bleed.get(enemy, {})
		_append_buff(enemy_buffs, "poison", int(enemy_bleed.get("stacks", 0)))
		card.refresh({
			"name": enemy.data.name,
			"hp": enemy.hp,
			"max_hp": enemy.data.max_hp,
			"armor": enemy.data.armor + enemy.bonus_armor,
			"intent_text": intent_text,
			"buffs": enemy_buffs,
		})
	if _hand_box != null:
		_hand_box.refresh_cards()
