class_name MapScene
extends Control

signal node_selected(node: Dictionary)

const MapDataScript := preload("res://scenes/Map/MapData.gd")
const MapGeneratorScript := preload("res://scenes/Map/MapGenerator.gd")

const TYPE_GLYPHS := {
	"battle": "战",
	"elite": "精",
	"event": "事",
	"shop": "商",
	"rest": "休",
	"boss": "王",
}
const TYPE_COLORS := {
	"battle": Color(0.62, 0.36, 0.30),
	"elite": Color(0.66, 0.22, 0.32),
	"event": Color(0.36, 0.42, 0.62),
	"shop": Color(0.72, 0.60, 0.24),
	"rest": Color(0.32, 0.60, 0.44),
	"boss": Color(0.78, 0.26, 0.20),
}

@export var seed_value: int = 0
@export var floors: int = 15
@export var floor_spacing: float = 110.0
@export var map_margin_x: float = 90.0
@export var map_margin_y: float = 90.0

var map_data = null
var current_node_id: int = -1
var path: Array[int] = []
var completed_nodes: Array[int] = []

var _edge_layer: Control
var _node_layer: Control
var _edge_lines: Dictionary = {}
var _node_buttons: Dictionary = {}
var _managed: bool = false

func _ready() -> void:
	_build_layers()
	var regenerate := get_node_or_null("Regenerate") as Button
	if regenerate != null:
		regenerate.pressed.connect(func(): generate_map(0))
	var retreat_button := get_node_or_null("RetreatButton") as Button
	if retreat_button != null:
		retreat_button.pressed.connect(_on_retreat_pressed)
	resized.connect(_on_resized)
	_managed = SaveManager.active_slot >= 1
	if regenerate != null:
		regenerate.visible = not _managed
	if retreat_button != null:
		retreat_button.visible = _managed
	if _managed:
		_restore_from_save()
	else:
		generate_map(seed_value)

func _restore_from_save() -> void:
	var state: Dictionary = SaveManager.get_run_state()
	var saved_seed := int(state.get("seed", 0))
	if saved_seed <= 0:
		generate_map(0)
		return
	seed_value = saved_seed
	floors = int(state.get("floors", floors))
	map_data = MapGeneratorScript.generate(seed_value, floors)
	current_node_id = int(state.get("current_node_id", -1))
	path.clear()
	for node_id in state.get("path", []):
		path.append(int(node_id))
	completed_nodes.clear()
	for node_id in state.get("completed_nodes", []):
		completed_nodes.append(int(node_id))
	_update_content_size()
	_rebuild_view()
	_update_interaction()
	_update_info()
	_save_progress("")

func _on_retreat_pressed() -> void:
	if not _managed:
		return
	RunManager.retreat_to_town()

func _save_progress(pending_node_type: String = "") -> void:
	if not _managed or map_data == null:
		return
	var current_floor := -1
	if current_node_id >= 0:
		current_floor = int(map_data.get_node(current_node_id).get("floor", -1))
	SaveManager.save_map_progress(seed_value, floors, current_node_id, current_floor, path, pending_node_type)

func _build_layers() -> void:
	var content := _map_content()
	if content == null:
		return
	_edge_layer = content.get_node_or_null("EdgeLayer") as Control
	if _edge_layer == null:
		_edge_layer = Control.new()
		_edge_layer.name = "EdgeLayer"
		_edge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(_edge_layer)
		content.move_child(_edge_layer, 0)
	_node_layer = content.get_node_or_null("NodeLayer") as Control
	if _node_layer == null:
		_node_layer = Control.new()
		_node_layer.name = "NodeLayer"
		_node_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(_node_layer)
		content.move_child(_node_layer, 1)

func _map_content() -> Control:
	return get_node_or_null("MapScroll/MapContent") as Control

func _update_content_size() -> void:
	var content := _map_content()
	if content == null:
		return
	var total_height := map_margin_y * 2.0 + floor_spacing * float(maxi(1, floors - 1))
	var content_size := Vector2(maxf(size.x, 600.0), total_height)
	content.custom_minimum_size = content_size
	content.size = content_size

func generate_map(new_seed: int = 0) -> void:
	seed_value = new_seed
	if seed_value == 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		seed_value = rng.randi_range(1, 2000000000)
	map_data = MapGeneratorScript.generate(seed_value, floors)
	current_node_id = -1
	path.clear()
	completed_nodes.clear()
	_update_content_size()
	_rebuild_view()
	_update_info()
	if _managed:
		_save_progress()

func reachable_ids() -> Array[int]:
	if map_data == null:
		return []
	if current_node_id < 0:
		var starts: Array[int] = []
		for node in map_data.nodes_on_floor(0):
			starts.append(int(node.get("id", -1)))
		return starts
	return map_data.next_ids(current_node_id)

func select_node(node_id: int) -> bool:
	if map_data == null or node_id < 0:
		return false
	if not reachable_ids().has(node_id):
		return false
	current_node_id = node_id
	if not path.has(node_id):
		path.append(node_id)
	_update_interaction()
	_update_info()
	var selected_node: Dictionary = map_data.get_node(node_id)
	var node_type := str(selected_node.get("type", ""))
	if _managed:
		node_selected.emit(selected_node)
		if node_type in ["battle", "elite", "boss"]:
			RunManager.enter_map_battle(node_type, node_id, int(selected_node.get("floor", 0)), path.duplicate(), completed_nodes.duplicate())
		else:
			if not completed_nodes.has(node_id):
				completed_nodes.append(node_id)
			SaveManager.commit_node_progress(node_id, int(selected_node.get("floor", 0)), path, completed_nodes)
			_update_info()
		return true
	node_selected.emit(selected_node)
	return true

func _rebuild_view() -> void:
	if _edge_layer == null or _node_layer == null:
		return
	_clear_children(_edge_layer)
	_clear_children(_node_layer)
	_edge_lines.clear()
	_node_buttons.clear()
	if map_data == null:
		return
	for node in map_data.nodes:
		var from_id: int = int(node.get("id", -1))
		for next_id in node.get("next", []):
			var line := Line2D.new()
			line.width = 3.0
			line.add_point(_node_position(from_id))
			line.add_point(_node_position(int(next_id)))
			_edge_layer.add_child(line)
			_edge_lines["%d->%d" % [from_id, int(next_id)]] = line
	for node in map_data.nodes:
		var node_id: int = int(node.get("id", -1))
		var button := Button.new()
		button.name = "MapNode_%d" % node_id
		button.text = str(TYPE_GLYPHS.get(str(node.get("type", "")), "?"))
		button.custom_minimum_size = Vector2(52, 52)
		button.position = _node_position(node_id) - Vector2(26, 26)
		button.tooltip_text = "%s 层 %d" % [str(node.get("type", "")), int(node.get("floor", 0)) + 1]
		_style_button(button, str(node.get("type", "")))
		button.pressed.connect(func(): select_node(node_id))
		_node_layer.add_child(button)
		_node_buttons[node_id] = button
	_update_interaction()
	_update_edge_colors()

func _node_position(node_id: int) -> Vector2:
	var node: Dictionary = map_data.get_node(node_id)
	var content := _map_content()
	var view_size := content.size if content != null else size
	var usable_x := maxf(view_size.x - map_margin_x * 2.0, 200.0)
	var usable_y := maxf(view_size.y - map_margin_y * 2.0, 200.0)
	return Vector2(
		map_margin_x + float(node.get("x", 0.5)) * usable_x,
		view_size.y - map_margin_y - float(node.get("y", 0.0)) * usable_y
	)

func _style_button(button: Button, node_type: String) -> void:
	var base := TYPE_COLORS.get(node_type, Color(0.4, 0.4, 0.4)) as Color
	var normal := StyleBoxFlat.new()
	normal.bg_color = base
	normal.border_color = base.lightened(0.25)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(26)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base.lightened(0.18)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base.darkened(0.2)
	button.add_theme_stylebox_override("pressed", pressed)

func _update_interaction() -> void:
	var reachable: Dictionary = {}
	for node_id in reachable_ids():
		reachable[node_id] = true
	for node_id in _node_buttons.keys():
		var button := _node_buttons[node_id] as Button
		if button == null:
			continue
		button.disabled = not reachable.has(node_id)
		button.modulate = Color.WHITE if reachable.has(node_id) else Color(0.45, 0.45, 0.45, 0.75)

func _update_edge_colors() -> void:
	var used_edges: Dictionary = {}
	for i in range(maxi(0, path.size() - 1)):
		used_edges["%d->%d" % [path[i], path[i + 1]]] = true
	for edge_key in _edge_lines.keys():
		var line := _edge_lines[edge_key] as Line2D
		if line == null:
			continue
		line.default_color = Color(1.0, 0.82, 0.32) if used_edges.has(edge_key) else Color(0.34, 0.34, 0.40, 0.85)

func _update_info() -> void:
	var info := get_node_or_null("Info") as Label
	if info == null:
		return
	if map_data == null:
		info.text = "地图未生成"
		return
	var node_count: int = map_data.nodes.size()
	var path_text := "起点" if path.is_empty() else " → ".join(_path_labels())
	var extra := ""
	if _managed:
		extra = "  金币 %d  已完成 %d" % [SaveManager.get_run_gold(), completed_nodes.size()]
	info.text = "节点 %d  层数 %d  当前路径：%s%s" % [node_count, map_data.floors, path_text, extra]

func _path_labels() -> Array[String]:
	var labels: Array[String] = []
	for node_id in path:
		var node: Dictionary = map_data.get_node(node_id)
		labels.append("%s%d" % [str(TYPE_GLYPHS.get(str(node.get("type", "")), "?")), int(node.get("floor", 0)) + 1])
	return labels

func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()

func _on_resized() -> void:
	if map_data != null:
		_update_content_size()
		_rebuild_view()
