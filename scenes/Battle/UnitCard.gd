class_name UnitCard
extends PanelContainer

var unit = null
var is_enemy: bool = false

var _portrait: TextureRect
var _name: Label
var _pos: Label
var _hp_bar: ProgressBar
var _hp_label: Label

func _resolve_nodes() -> void:
	if _portrait == null:
		_portrait = get_node_or_null("Margin/Content/Portrait") as TextureRect
		_name = get_node_or_null("Margin/Content/Name") as Label
		_pos = get_node_or_null("Margin/Content/Pos") as Label
		_hp_bar = get_node_or_null("Margin/Content/HpBar") as ProgressBar
		_hp_label = get_node_or_null("Margin/Content/HpLabel") as Label

func _ready() -> void:
	_resolve_nodes()
	size = custom_minimum_size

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
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.58, 0.16, 0.16)
	_hp_bar.add_theme_stylebox_override("fill", fill)

func refresh_common(ctx: Dictionary) -> void:
	_resolve_nodes()
	_name.text = str(ctx.get("name", ""))
	if ctx.has("pos"):
		_pos.text = str(ctx.get("pos", ""))
	_hp_bar.value = int(ctx.get("hp", 0))
	_hp_label.text = "HP %d/%d" % [int(ctx.get("hp", 0)), int(ctx.get("max_hp", 1))]

func set_pos_text(text: String) -> void:
	_resolve_nodes()
	_pos.text = text

func get_pos_text() -> String:
	_resolve_nodes()
	return _pos.text

func portrait_texture() -> Texture2D:
	_resolve_nodes()
	return _portrait.texture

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
	add_theme_stylebox_override("panel", style)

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
