class_name UnitCard
extends Control

const BUFF_ICON_SCENE := preload("res://scenes/Battle/BuffIcon.tscn")
const TAG_INFO_DB_SCRIPT := preload("res://scripts/TagInfoDB.gd")

const BUFF_GLYPHS := {
	"armor": "甲",
	"arrow": "箭",
	"mark": "标",
	"gold": "金",
	"agile": "敏",
	"ranged": "远",
	"burst": "爆",
	"poison": "毒",
	"heavy_armor": "重",
	"undead": "灵",
	"construct": "构",
}

var unit = null
var is_enemy: bool = false

var _portrait: TextureRect
var _name: Label
var _pos: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _buff_layer: Control

func _resolve_nodes() -> void:
	if _portrait == null:
		_portrait = get_node_or_null("CardPanel/Margin/Content/Portrait") as TextureRect
		_name = get_node_or_null("CardPanel/Margin/Content/Name") as Label
		_pos = get_node_or_null("CardPanel/Margin/Content/Pos") as Label
		_hp_bar = get_node_or_null("CardPanel/Margin/Content/HpBar") as ProgressBar
		_hp_label = get_node_or_null("CardPanel/Margin/Content/HpLabel") as Label
		_buff_layer = get_node_or_null("BuffLayer") as Control

func _ready() -> void:
	_resolve_nodes()
	size = custom_minimum_size
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN

func setup_common(unit_data, enemy: bool) -> void:
	_resolve_nodes()
	unit = unit_data
	is_enemy = enemy
	var id: String = str(unit_data.data.id)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture = _load_texture(_portrait_path(id))
	_apply_style(Color(0.55, 0.22, 0.22) if enemy else Color(0.62, 0.48, 0.26))
	_hp_bar.max_value = maxi(1, int(unit_data.data.max_hp))
	_hp_bar.show_percentage = false
	if _hp_bar != null:
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.58, 0.16, 0.16)
		_hp_bar.add_theme_stylebox_override("fill", fill)
	_style_stat_panels()

func refresh_common(ctx: Dictionary) -> void:
	_resolve_nodes()
	if ctx.has("buffs") and ctx["buffs"] is Array:
		set_buffs(ctx["buffs"])
	if _name != null:
		_name.text = str(ctx.get("name", ""))
	if ctx.has("pos") and _pos != null:
		_pos.text = str(ctx.get("pos", ""))
	if _hp_bar != null:
		_hp_bar.value = int(ctx.get("hp", 0))
	if _hp_label != null:
		_hp_label.text = "%d" % int(ctx.get("hp", 0))

func set_buffs(buffs: Array) -> void:
	_resolve_nodes()
	if _buff_layer == null:
		return
	for child in _buff_layer.get_children():
		_buff_layer.remove_child(child)
		child.free()
	var tag_db = null
	var index := 0
	for entry in buffs:
		if not entry is Dictionary:
			continue
		var data: Dictionary = entry
		var buff_id := str(data.get("id", ""))
		var stacks := int(data.get("stacks", 0))
		if buff_id.is_empty() or stacks <= 0:
			continue
		var description := str(data.get("description", ""))
		if description.is_empty():
			if tag_db == null:
				tag_db = TAG_INFO_DB_SCRIPT.new()
			description = tag_db.describe_buff(buff_id, stacks)
		var icon := BUFF_ICON_SCENE.instantiate() as Control
		if not (_buff_layer is Container):
			icon.position = Vector2(float(index) * 34.0, 0.0)
		icon.call("setup", buff_id, stacks, str(BUFF_GLYPHS.get(buff_id, "?")), description)
		_buff_layer.add_child(icon)
		index += 1

func buff_icon_count() -> int:
	_resolve_nodes()
	return _buff_layer.get_child_count() if _buff_layer != null else 0

func set_pos_text(text: String) -> void:
	_resolve_nodes()
	_pos.text = text

func get_pos_text() -> String:
	_resolve_nodes()
	return _pos.text

func portrait_texture() -> Texture2D:
	_resolve_nodes()
	return _portrait.texture

func _style_stat_panels() -> void:
	for path in ["CardPanel/Margin/Content/HBoxContainer/Hplayer", "CardPanel/Margin/Content/HBoxContainer/Aplayer"]:
		var panel := get_node_or_null(path) as PanelContainer
		if panel == null:
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.13, 0.11, 0.11, 0.95)
		style.border_color = Color(0.72, 0.54, 0.28)
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		style.content_margin_left = 4
		style.content_margin_right = 4
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		panel.add_theme_stylebox_override("panel", style)

func _apply_style(border_color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.09, 0.10, 0.95)
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	var card_panel := get_node_or_null("CardPanel") as PanelContainer
	if card_panel != null:
		card_panel.add_theme_stylebox_override("panel", style)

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
