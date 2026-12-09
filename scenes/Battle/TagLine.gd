class_name TagLine
extends PanelContainer

var _title: Label
var _info: Label

func _resolve_nodes() -> void:
	if _title == null:
		_title = get_node_or_null("MarginContainer/VBoxContainer/TagTitle") as Label
		_info = get_node_or_null("MarginContainer/VBoxContainer/TagInfo") as Label

func _ready() -> void:
	_resolve_nodes()
	_style_self()

func setup(tag: String, description: String) -> void:
	_resolve_nodes()
	_style_self()
	_title.text = tag
	_info.text = description

func title_text() -> String:
	_resolve_nodes()
	return _title.text

func info_text() -> String:
	_resolve_nodes()
	return _info.text

func _style_self() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.14, 0.15, 1.0)
	style.border_color = Color(0.55, 0.42, 0.22)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)
