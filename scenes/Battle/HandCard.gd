class_name HandCard
extends PanelContainer

signal hovered(card: CardData)
signal unhovered()
signal drag_requested(card: CardData, node: Control)
signal detail_requested(card: CardData)

const CARD_ART_PATH := "res://assets/art/cards/card_art_placeholder.png"
const NATIVE_SIZE := Vector2(180, 255)

var card: CardData = null
var card_owner: Hero = null
var base_pos: Vector2 = Vector2.ZERO
var disabled: bool = false

var _cost_label: Label
var _name_label: Label
var _type_label: Label
var _art: TextureRect
var _desc: Label

func _resolve_nodes() -> void:
	if _cost_label == null:
		_cost_label = get_node("CardDesign/CostRegion/Cost") as Label
		_name_label = get_node("CardDesign/NameRegion/Name") as Label
		_type_label = get_node("CardDesign/TypeRegion/Type") as Label
		_art = get_node("CardDesign/ArtRegion/Art") as TextureRect
		_desc = get_node("CardDesign/DescriptionRegion/Desc") as Label

func _ready() -> void:
	_resolve_nodes()
	size = custom_minimum_size
	_style_regions()
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	gui_input.connect(_on_gui_input)
	_set_children_mouse_ignore()

func setup(new_card: CardData, new_owner: Hero = null) -> void:
	_resolve_nodes()
	_style_regions()
	card = new_card
	card_owner = new_owner
	if card == null:
		return
	_cost_label.text = str(card.cost)
	_name_label.text = card.name
	_type_label.text = card.type
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.texture = _load_texture(CARD_ART_PATH)
	var range_text := "∞" if card.range < 0 else str(card.range)
	var damage := int(card.damage[0].get("value", card.value)) if not card.damage.is_empty() else 0
	_desc.text = "射程%s\n伤%d" % [range_text, damage]
	refresh_owner_state()

func owner_ap() -> int:
	return card_owner.ap if card_owner != null else 0

func owner_attack() -> int:
	return card_owner.data.physical_power if card_owner != null and card_owner.data != null else 0

func cost_is_insufficient() -> bool:
	return card != null and card_owner != null and card_owner.ap < card.cost

func refresh_owner_state() -> void:
	_resolve_nodes()
	_cost_label.modulate = Color(1.0, 0.28, 0.25) if cost_is_insufficient() else Color.WHITE

func set_card_size(new_size: Vector2) -> void:
	var scale_factor := minf(new_size.x / NATIVE_SIZE.x, new_size.y / NATIVE_SIZE.y)
	scale = Vector2(scale_factor, scale_factor)
	pivot_offset = Vector2(size.x * 0.5, size.y)

func visual_size() -> Vector2:
	return size * scale

func set_fan_position(pos: Vector2, angle_deg: float) -> void:
	base_pos = pos
	position = pos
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
	return card.name + "\n费 %d 射程 %s" % [card.cost, range_text]

func _set_children_mouse_ignore() -> void:
	for child in find_children("*", "Control", true, false):
		var control := child as Control
		if control != null:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style_regions() -> void:
	var root_style := StyleBoxFlat.new()
	root_style.bg_color = Color(0, 0, 0, 0)
	add_theme_stylebox_override("panel", root_style)
	_style_panel("CardDesign/BackgroundRegion", Color(0.11, 0.10, 0.11, 1.0), Color(0.72, 0.56, 0.28), 2, 0)
	_style_panel("CardDesign/CostRegion", Color(0.28, 0.20, 0.10, 1.0), Color(0.95, 0.76, 0.36), 2, 0)
	_style_panel("CardDesign/NameRegion", Color(0.13, 0.11, 0.11, 1.0), Color(0.55, 0.42, 0.22), 1, 0)
	_style_panel("CardDesign/ArtRegion", Color(0.18, 0.15, 0.13, 1.0), Color(0.55, 0.42, 0.22), 1, 0)
	_style_panel("CardDesign/DescriptionRegion", Color(0.14, 0.13, 0.14, 1.0), Color(0.55, 0.42, 0.22), 1, 3)
	_style_panel("CardDesign/TypeRegion", Color(0.13, 0.11, 0.11, 1.0), Color(0.55, 0.42, 0.22), 1, 0)

func _style_panel(path: String, bg: Color, border: Color, border_width: int, margin: int) -> void:
	var panel := get_node_or_null(path) as PanelContainer
	if panel == null:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(3)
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
	position = base_pos + Vector2(0, -8)
	scale = Vector2(1.12, 1.12)
	z_index = 10
	hovered.emit(card)

func _on_mouse_exited() -> void:
	if disabled:
		return
	position = base_pos
	scale = Vector2.ONE
	z_index = 0
	unhovered.emit()

func _on_gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		detail_requested.emit(card)
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		drag_requested.emit(card, self)
		accept_event()
