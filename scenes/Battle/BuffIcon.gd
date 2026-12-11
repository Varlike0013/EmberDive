class_name BuffIcon
extends Control

signal hovered(info: Dictionary)

var buff_id: String = ""
var stacks: int = 0

var _glyph: Label
var _stack: Label
var _detail_panel: PanelContainer
var _detail_label: Label

func _ready() -> void:
	_resolve_nodes()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_style_self()

func _resolve_nodes() -> void:
	if _glyph == null:
		_glyph = get_node_or_null("IconPanel/IconMargin/Glyph") as Label
		if _glyph == null:
			_glyph = get_node_or_null("IconPanel/IconMargin/IconRow/Glyph") as Label
		_stack = get_node_or_null("Stack") as Label
		if _stack == null:
			_stack = get_node_or_null("IconPanel/IconMargin/IconRow/Stack") as Label
		_detail_panel = get_node_or_null("DetailPanel") as PanelContainer
		_detail_label = get_node_or_null("DetailPanel/DetailMargin/DetailLabel") as Label

func setup(id: String, stack_count: int, glyph: String, description: String) -> void:
	_resolve_nodes()
	_style_self()
	buff_id = id
	stacks = maxi(0, stack_count)
	if _glyph != null:
		_glyph.text = glyph
	if _stack != null:
		_stack.text = "×%d" % stacks
	if _detail_label != null:
		_detail_label.text = description
	tooltip_text = "%s ×%d\n%s" % [glyph, stacks, description]
	if _detail_panel != null:
		_detail_panel.visible = false

func detail_text() -> String:
	_resolve_nodes()
	return _detail_label.text if _detail_label != null else ""

func is_detail_visible() -> bool:
	return _detail_panel != null and _detail_panel.visible

func _on_mouse_entered() -> void:
	if _detail_panel != null:
		_detail_panel.visible = true
	hovered.emit({"id": buff_id, "stacks": stacks})

func _on_mouse_exited() -> void:
	if _detail_panel != null:
		_detail_panel.visible = false

func _style_self() -> void:
	var icon_style := StyleBoxFlat.new()
	icon_style.bg_color = Color(0.16, 0.13, 0.12, 0.95)
	icon_style.border_color = Color(0.82, 0.60, 0.28)
	icon_style.set_border_width_all(2)
	icon_style.set_corner_radius_all(6)
	var icon_panel := get_node_or_null("IconPanel") as PanelContainer
	if icon_panel != null:
		icon_panel.add_theme_stylebox_override("panel", icon_style)
	var detail_style := StyleBoxFlat.new()
	detail_style.bg_color = Color(0.08, 0.07, 0.08, 0.98)
	detail_style.border_color = Color(0.82, 0.60, 0.28)
	detail_style.set_border_width_all(2)
	detail_style.set_corner_radius_all(4)
	if _detail_panel is PanelContainer:
		(_detail_panel as PanelContainer).add_theme_stylebox_override("panel", detail_style)
