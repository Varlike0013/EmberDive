class_name MapGenerator
extends RefCounted

const MIN_FLOORS := 3
const START_FLOOR_BONUS := 3

static func generate(seed_value: int = 0, floors: int = 15) -> MapData:
	var rng := RandomNumberGenerator.new()
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	var data := MapData.new()
	data.floors = maxi(MIN_FLOORS, floors)
	var previous_ids: Array[int] = []
	for floor_index in range(data.floors):
		var count: int = _floor_node_count(floor_index, data.floors, rng)
		var row_ids: Array[int] = []
		for lane in range(count):
			var id: int = data.nodes.size()
			var x: float = float(lane + 1) / float(count + 1)
			if count > 1:
				x += rng.randf_range(-0.05, 0.05)
			var node := {
				"id": id,
				"floor": floor_index,
				"lane": lane,
				"type": _pick_type(floor_index, data.floors, rng),
				"x": clampf(x, 0.08, 0.92),
				"y": float(floor_index) / float(maxi(1, data.floors - 1)),
				"next": []
			}
			data.add_node(node)
			row_ids.append(id)
		if not previous_ids.is_empty():
			_connect_rows(data, previous_ids, row_ids, rng)
		previous_ids = row_ids
	return data

static func _floor_node_count(floor_index: int, floors: int, rng: RandomNumberGenerator) -> int:
	if floor_index == 0:
		return 3
	if floor_index == floors - 1:
		return 1
	if floor_index == floors - 2:
		return 2
	return rng.randi_range(2, 4)

static func _pick_type(floor_index: int, floors: int, rng: RandomNumberGenerator) -> String:
	if floor_index == floors - 1:
		return MapData.TYPE_BOSS
	if floor_index == floors - 2:
		return MapData.TYPE_REST
	if floor_index == 0:
		return MapData.TYPE_BATTLE
	if floor_index == 1:
		return MapData.TYPE_BATTLE if rng.randf() < 0.75 else MapData.TYPE_EVENT
	var roll := rng.randf()
	if floor_index >= 3 and roll < 0.08:
		return MapData.TYPE_ELITE
	if roll < 0.58:
		return MapData.TYPE_BATTLE
	if roll < 0.76:
		return MapData.TYPE_EVENT
	if roll < 0.87:
		return MapData.TYPE_REST
	if roll < 0.96:
		return MapData.TYPE_SHOP
	return MapData.TYPE_ELITE

static func _connect_rows(data: MapData, from_ids: Array[int], to_ids: Array[int], rng: RandomNumberGenerator) -> void:
	var covered: Array[int] = []
	for from_id in from_ids:
		var from_x := float(data.get_node(from_id).get("x", 0.5))
		var primary: int = _nearest_id(data, to_ids, from_x)
		_ensure_edge(data, from_id, primary)
		covered.append(primary)
		if to_ids.size() > 1 and rng.randf() < 0.35:
			var secondary: int = _nearest_id(data, to_ids, from_x, primary)
			if secondary != -1:
				_ensure_edge(data, from_id, secondary)
				covered.append(secondary)
	for to_id in to_ids:
		if covered.has(to_id):
			continue
		var to_x := float(data.get_node(to_id).get("x", 0.5))
		var source: int = _nearest_id(data, from_ids, to_x)
		if source != -1:
			_ensure_edge(data, source, to_id)

static func _ensure_edge(data: MapData, from_id: int, to_id: int) -> void:
	if from_id < 0 or to_id < 0:
		return
	var edges: Array = data.nodes[from_id].get("next", [])
	if not edges.has(to_id):
		edges.append(to_id)
		data.nodes[from_id]["next"] = edges

static func _nearest_id(data: MapData, candidates: Array[int], x: float, skip_id: int = -1) -> int:
	var best: int = -1
	var best_distance: float = INF
	for candidate in candidates:
		if candidate == skip_id:
			continue
		var distance: float = absf(float(data.get_node(candidate).get("x", 0.5)) - x)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best
