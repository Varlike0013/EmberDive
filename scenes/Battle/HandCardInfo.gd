class_name HandCardInfo
extends PanelContainer

signal hovered(card: CardData)
signal unhovered()
signal drag_requested(card: CardData, node: Control)

const CARD_ART_PATH := "res://assets/art/cards/card_art_placeholder.png"
const PREVIEW_CARD_PATH := "res://data/cards/long_shot.tres"
const DESIGN_SIZE := Vector2(1020, 840)
const TAG_ROWS_PATH := "CardDesign/TagRegion/TagMargin/ScrollContainer/VBoxContainer"
const TAG_LINE_SCENE := preload("res://scenes/Battle/TagLine.tscn")
const TAG_INFO_DB_SCRIPT := preload("res://scripts/TagInfoDB.gd")

var card: CardData = null
var base_pos: Vector2 = Vector2.ZERO
var disabled: bool = false
var _base_scale: Vector2 = Vector2.ONE

var _cost_label: Label
var _name_label: Label
var _type_label: Label
var _tags_label: Label
var _art: TextureRect
var _desc: Label
var _tag_rows: VBoxContainer
var _tag_db = null

func _resolve_nodes() -> void:
	if _cost_label == null:
		_cost_label = get_node("CardDesign/CostRegion/Cost") as Label
		_name_label = get_node("CardDesign/NameRegion/Name") as Label
		_type_label = get_node("CardDesign/TypeRegion/TypeRow/Type") as Label
		_tags_label = get_node("CardDesign/TypeRegion/TypeRow/Tags") as Label
		_art = get_node("CardDesign/ArtRegion/Art") as TextureRect
		_desc = get_node("CardDesign/DescriptionRegion/MarginContainer/Desc") as Label
		_tag_rows = get_node_or_null(TAG_ROWS_PATH) as VBoxContainer

func _ready() -> void:
	_resolve_nodes()
	_base_scale = scale
	_style_regions()
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	gui_input.connect(_on_gui_input)
	_set_children_mouse_ignore()
	if is_inside_tree() and get_tree().current_scene == self:
		setup(load(PREVIEW_CARD_PATH) as CardData)
		set_card_size(Vector2(816, 672))
		position = (get_viewport_rect().size - visual_size()) * 0.5

func setup(new_card: CardData) -> void:
	_resolve_nodes()
	_style_regions()
	card = new_card
	if card == null:
		return
	_cost_label.text = str(card.cost)
	_name_label.text = card.name
	_type_label.text = card.type
	_tags_label.text = " ".join(card.tags)
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.texture = _load_texture(CARD_ART_PATH)
	var range_text := "∞" if card.range < 0 else str(card.range)
	var damage := int(card.damage[0].get("value", card.value)) if not card.damage.is_empty() else 0
	_desc.text = "射程 %s  伤害 %d\n%s" % [range_text, damage, _tags_label.text]
	_rebuild_tag_lines(card)

func set_card_size(new_size: Vector2) -> void:
	var scale_factor := minf(new_size.x / DESIGN_SIZE.x, new_size.y / DESIGN_SIZE.y)
	_base_scale = Vector2(scale_factor, scale_factor)
	scale = _base_scale
	pivot_offset = Vector2(size.x * 0.5, size.y)

func visual_size() -> Vector2:
	return size * _base_scale

func set_visual_position(pos: Vector2) -> void:
	base_pos = pos
	position = _position_for_visual(pos)

func set_fan_position(pos: Vector2, angle_deg: float) -> void:
	set_visual_position(pos)
	pivot_offset = Vector2(size.x * 0.5, size.y)
	rotation = deg_to_rad(angle_deg)

func set_disabled(value: bool) -> void:
	disabled = value
	modulate = Color(0.5, 0.5, 0.5, 0.8) if value else Color.WHITE
	mouse_filter = Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP

func display_text() -> String:
	if card == null:
		return ""
	var range_text := "∞" if card.range < 0 else str(card.range)
	var text := card.name + "\n费 %d 射程 %s" % [card.cost, range_text]
	if not card.damage.is_empty():
		text += "\n伤 %d" % int(card.damage[0].get("value", card.value))
	return text

func tag_details_text() -> String:
	if card == null:
		return ""
	return _tag_details(card)

func tag_line_count() -> int:
	if _tag_rows == null:
		return 0
	var count := 0
	for child in _tag_rows.get_children():
		if child.has_method("setup") and child.visible:
			count += 1
	return count

func _rebuild_tag_lines(target_card: CardData) -> void:
	if _tag_rows == null:
		return
	for child in _tag_rows.get_children():
		_tag_rows.remove_child(child)
		child.free()
	for tag in target_card.tags:
		var row := TAG_LINE_SCENE.instantiate() as Control
		row.name = "TagLine_" + str(tag)
		row.call("setup", str(tag), _tag_description(str(tag)))
		_tag_rows.add_child(row)

func _tag_details(target_card: CardData) -> String:
	var lines: Array[String] = []
	for tag in target_card.tags:
		lines.append("%s：%s" % [str(tag), _tag_description(str(tag))])
	if lines.is_empty():
		lines.append("无标签说明")
	return "\n".join(lines)

func _tag_description(tag: String) -> String:
	if _tag_db == null:
		_tag_db = TAG_INFO_DB_SCRIPT.new()
	return _tag_db.describe(tag)

func _position_for_visual(pos: Vector2) -> Vector2:
	var compensation := Vector2(size.x * 0.5 * (1.0 - _base_scale.x), size.y * (1.0 - _base_scale.y))
	return pos - compensation

func _set_children_mouse_ignore() -> void:
	for child in find_children("*", "Control", true, false):
		var control := child as Control
		if control != null:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style_regions() -> void:
	var root_style := StyleBoxFlat.new()
	root_style.bg_color = Color(0, 0, 0, 0)
	add_theme_stylebox_override("panel", root_style)
	_style_panel("CardDesign/BackgroundRegion", Color(0.10, 0.09, 0.10, 1.0), Color(0.62, 0.48, 0.26), 8, 0)
	_style_panel("CardDesign/ArtRegion", Color(0.18, 0.15, 0.13, 1.0), Color(0.55, 0.42, 0.22), 3, 4)
	_style_panel("CardDesign/CostRegion", Color(0.23, 0.18, 0.12, 1.0), Color(0.85, 0.68, 0.32), 4, 4)
	_style_panel("CardDesign/DescriptionRegion", Color(0.14, 0.13, 0.14, 1.0), Color(0.55, 0.42, 0.22), 2, 10)
	_style_panel("CardDesign/NameRegion", Color(0.12, 0.10, 0.10, 1.0), Color(0.55, 0.42, 0.22), 2, 4)
	_style_panel("CardDesign/TypeRegion", Color(0.12, 0.10, 0.10, 1.0), Color(0.55, 0.42, 0.22), 2, 4)
	_style_panel("CardDesign/TagRegion", Color(0.10, 0.10, 0.11, 1.0), Color(0.55, 0.42, 0.22), 4, 6)
	_cost_label.add_theme_font_size_override("font_size", 50)
	_name_label.add_theme_font_size_override("font_size", 41)
	_desc.add_theme_font_size_override("font_size", 25)
	_type_label.add_theme_font_size_override("font_size", 25)
	_tags_label.add_theme_font_size_override("font_size", 20)

func _style_panel(path: String, bg: Color, border: Color, border_width: int, margin: int) -> void:
	var panel := get_node_or_null(path) as PanelContainer
	if panel == null:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	panel.add_theme_stylebox_override("panel", style)

func _load_texture(path: String) -> Texture2D:
	var texture: Texture2D
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture == null:
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null:
			texture = ImageTexture.create_from_image(image)
	return texture

func _on_mouse_entered() -> void:
	if disabled:
		return
	hovered.emit(card)

func _on_mouse_exited() -> void:
	if disabled:
		return
	unhovered.emit()

func _on_gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		drag_requested.emit(card, self)
		accept_event()
