class_name MapTest
extends TestSuite

func run(stats: Array) -> void:
	var map_generator := load("res://scenes/Map/MapGenerator.gd") as Script
	var generated_map = map_generator.call("generate", 12345, 15)
	_mark(stats, generated_map != null and generated_map.nodes.size() > 30, "随机地图生成多层节点")
	var boss_nodes: Array[Dictionary] = generated_map.nodes_on_floor(14)
	_mark(stats, boss_nodes.size() == 1 and str(boss_nodes[0].get("type", "")) == "boss", "地图终点为唯一首领节点")
	var edges_valid := true
	for node in generated_map.nodes:
		for next_id in node.get("next", []):
			var next_node: Dictionary = generated_map.get_node(int(next_id))
			if int(next_node.get("floor", -1)) != int(node.get("floor", -1)) + 1:
				edges_valid = false
	_mark(stats, edges_valid, "地图连线只连接相邻层")
	var all_reachable: Dictionary = {}
	for node in generated_map.nodes_on_floor(0):
		var reachable: Dictionary = generated_map.call("all_reachable_from", int(node.get("id", -1)))
		for node_id in reachable.keys():
			all_reachable[node_id] = true
	_mark(stats, all_reachable.size() == generated_map.nodes.size(), "地图所有节点均可从起点到达")
	var same_map = map_generator.call("generate", 12345, 15)
	_mark(stats, _map_signature(generated_map) == _map_signature(same_map), "相同种子生成相同地图")
	var map_scene := load("res://scenes/Map/MapScene.tscn") as PackedScene
	var standalone_map := map_scene.instantiate() as Control
	standalone_map.call("_ready")
	var scene_map = standalone_map.get("map_data")
	var node_buttons: Dictionary = standalone_map.get("_node_buttons")
	_mark(stats, scene_map != null and node_buttons.size() == scene_map.nodes.size(), "地图场景生成全部节点按钮")
	var start_node_id: int = int((scene_map.nodes_on_floor(0) as Array[Dictionary])[0].get("id", -1))
	_mark(stats, bool(standalone_map.call("select_node", start_node_id)), "地图起点可选择")
	_mark(stats, (standalone_map.get("path") as Array).size() == 1, "地图路径可推进")
	var map_scroll := standalone_map.get_node_or_null("MapScroll") as ScrollContainer
	var map_content := standalone_map.get_node_or_null("MapScroll/MapContent") as Control
	_mark(stats, map_scroll != null and map_content != null and map_content.custom_minimum_size.y > 900.0, "地图加入垂直滚动条")
	var floor0_node: Dictionary = (scene_map.nodes_on_floor(0) as Array[Dictionary])[0]
	var floor1_node: Dictionary = (scene_map.nodes_on_floor(1) as Array[Dictionary])[0]
	var pos0: Vector2 = standalone_map.call("_node_position", int(floor0_node.get("id", -1)))
	var pos1: Vector2 = standalone_map.call("_node_position", int(floor1_node.get("id", -1)))
	_mark(stats, is_equal_approx(absf(pos0.y - pos1.y), float(standalone_map.get("floor_spacing"))), "地图相邻层间距固定")
	standalone_map.free()

func _map_signature(data) -> String:
	var parts: Array[String] = []
	for node in data.nodes:
		parts.append("%d:%s:%s" % [int(node.get("id", -1)), str(node.get("type", "")), str(node.get("next", []))])
	return "|".join(parts)
