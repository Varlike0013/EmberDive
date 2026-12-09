class_name MapData
extends RefCounted

const TYPE_BATTLE := "battle"
const TYPE_ELITE := "elite"
const TYPE_EVENT := "event"
const TYPE_SHOP := "shop"
const TYPE_REST := "rest"
const TYPE_BOSS := "boss"

var floors: int = 15
var nodes: Array[Dictionary] = []

func add_node(node: Dictionary) -> int:
	var id: int = int(node.get("id", nodes.size()))
	node["id"] = id
	while nodes.size() <= id:
		nodes.append({})
	nodes[id] = node
	return id

func get_node(node_id: int) -> Dictionary:
	if node_id < 0 or node_id >= nodes.size():
		return {}
	return nodes[node_id]

func nodes_on_floor(floor_index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for node in nodes:
		if int(node.get("floor", -1)) == floor_index:
			result.append(node)
	return result

func next_ids(node_id: int) -> Array[int]:
	var result: Array[int] = []
	var node := get_node(node_id)
	for next_id in node.get("next", []):
		result.append(int(next_id))
	return result

func all_reachable_from(start_id: int) -> Dictionary:
	var visited: Dictionary = {}
	if start_id < 0 or start_id >= nodes.size():
		return visited
	var queue: Array[int] = [start_id]
	visited[start_id] = true
	while not queue.is_empty():
		var current: int = queue.pop_front()
		for next_id in next_ids(current):
			if not visited.has(next_id):
				visited[next_id] = true
				queue.append(next_id)
	return visited

func type_count(node_type: String) -> int:
	var count := 0
	for node in nodes:
		if str(node.get("type", "")) == node_type:
			count += 1
	return count
