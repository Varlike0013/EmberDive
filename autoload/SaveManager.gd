extends Node

const MAX_SLOTS := 3
const DEFAULT_SAVE_DIR := "user://saves"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_VERSION := 2
const VICTORY_REWARD := 30
const DEFEAT_REWARD := 5
const DEFAULT_HERO_IDS := ["rogue", "archer"]
const STARTER_MONEY := 20
const STARTER_MATERIALS := {
	"铁锈": 4,
	"魂屑": 2,
	"符文碎片": 1,
	"兽骨": 2,
	"星砂": 0,
}

var save_dir: String = DEFAULT_SAVE_DIR
var active_slot: int = -1
var _data: Dictionary = {}

func reset_state_for_tests(directory: String) -> void:
	save_dir = directory
	active_slot = -1
	_data = {}
	_ensure_dir()

func restore_default_state() -> void:
	save_dir = DEFAULT_SAVE_DIR
	active_slot = -1
	_data = {}

func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_dir, slot]

func slot_exists(slot: int) -> bool:
	if slot < 1 or slot > MAX_SLOTS:
		return false
	return FileAccess.file_exists(slot_path(slot))

func has_any_save() -> bool:
	for slot in range(1, MAX_SLOTS + 1):
		if slot_exists(slot):
			return true
	return false

func first_empty_slot() -> int:
	for slot in range(1, MAX_SLOTS + 1):
		if not slot_exists(slot):
			return slot
	return -1

func create_new_game() -> int:
	var slot := first_empty_slot()
	if slot < 0:
		return -1
	active_slot = slot
	_reset_meta()
	_data = {
		"version": SAVE_VERSION,
		"slot": slot,
		"status": "town",
		"created_at": Time.get_unix_time_from_system(),
		"updated_at": Time.get_unix_time_from_system(),
		"run": _empty_run(),
		"meta": _snapshot_meta(),
		"last_result": "",
		"last_reward": 0,
		"last_result_text": "",
	}
	write_slot()
	return slot

func load_slot(slot: int) -> bool:
	if not slot_exists(slot):
		return false
	var file := FileAccess.open(slot_path(slot), FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	if int(data.get("slot", slot)) != slot:
		return false
	active_slot = slot
	_data = data
	if not (_data.get("run", {}) is Dictionary):
		_data["run"] = _empty_run()
	var loaded_run: Dictionary = _data["run"]
	if not loaded_run.has("completed_nodes"):
		loaded_run["completed_nodes"] = []
	if not loaded_run.has("gold"):
		loaded_run["gold"] = 0
	if not loaded_run.has("party"):
		loaded_run["party"] = _default_party_states() if str(_data.get("status", "")) == "in_run" else []
	_data["run"] = loaded_run
	_apply_meta(_data.get("meta", {}))
	return true

func write_slot() -> bool:
	if active_slot < 1:
		return false
	_ensure_dir()
	_data["version"] = SAVE_VERSION
	_data["slot"] = active_slot
	_data["updated_at"] = Time.get_unix_time_from_system()
	_data["meta"] = _snapshot_meta()
	var file := FileAccess.open(slot_path(active_slot), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(_data, "\t"))
	return true

func current_status() -> String:
	if active_slot < 1:
		return ""
	return str(_data.get("status", ""))

func start_map_from_town() -> bool:
	if active_slot < 1:
		return false
	var run: Dictionary = _data.get("run", {})
	_data["status"] = "in_run"
	_data["run"] = {
		"seed": _random_seed(),
		"floors": 15,
		"current_node_id": -1,
		"current_floor": -1,
		"path": [],
		"depth": maxi(1, int(run.get("depth", 1))),
		"pending_node_type": "",
		"completed_nodes": [],
		"gold": 0,
		"party": _default_party_states(),
	}
	_data["last_result_text"] = ""
	write_slot()
	return true

func get_run_state() -> Dictionary:
	if active_slot < 1:
		return {}
	var run: Variant = _data.get("run", {})
	return (run as Dictionary).duplicate(true) if run is Dictionary else {}

func save_map_progress(seed_value: int, floors: int, current_node_id: int, current_floor: int, path: Array, pending_node_type: String = "") -> void:
	if active_slot < 1:
		return
	var old_run: Dictionary = _data.get("run", {})
	var run: Dictionary = old_run.duplicate(true)
	run["seed"] = seed_value
	run["floors"] = floors
	run["current_node_id"] = current_node_id
	run["current_floor"] = current_floor
	run["path"] = path.duplicate()
	run["depth"] = maxi(1, int(old_run.get("depth", 1)))
	run["pending_node_type"] = pending_node_type
	if not run.has("completed_nodes"):
		run["completed_nodes"] = []
	if not run.has("gold"):
		run["gold"] = 0
	if not run.has("party"):
		run["party"] = []
	_data["status"] = "in_run"
	_data["run"] = run
	write_slot()

func get_run_gold() -> int:
	if active_slot < 1:
		return 0
	return int((_data.get("run", {}) as Dictionary).get("gold", 0))

func get_party_states() -> Array:
	if active_slot < 1:
		return []
	var run: Dictionary = _data.get("run", {})
	var party_states: Variant = run.get("party", [])
	return (party_states as Array).duplicate(true) if party_states is Array else []

func get_completed_nodes() -> Array:
	if active_slot < 1:
		return []
	var run: Dictionary = _data.get("run", {})
	var completed: Variant = run.get("completed_nodes", [])
	return (completed as Array).duplicate() if completed is Array else []

func serialize_party(party: Array) -> Array:
	var states: Array = []
	for hero in party:
		if hero == null or hero.data == null:
			continue
		var card_ids: Array[String] = []
		for card in hero.card_pool:
			if card != null:
				card_ids.append(str(card.id))
		var entry := {
			"id": str(hero.data.id),
			"hp": maxi(0, int(hero.hp)),
			"max_hp": int(hero.data.max_hp),
			"ap": int(hero.ap),
			"stress": int(hero.stress),
			"row": str(hero.row),
			"cards": card_ids,
		}
		if hero is Rogue:
			entry["gold"] = int((hero as Rogue).gold)
		states.append(entry)
	return states

func commit_battle_victory(party_states: Array, run_gold: int, node_id: int, node_floor: int, path: Array, completed_nodes: Array) -> void:
	if active_slot < 1:
		return
	var old_run: Dictionary = _data.get("run", {})
	var run: Dictionary = old_run.duplicate(true)
	run["party"] = party_states.duplicate(true)
	run["gold"] = maxi(0, int(run_gold))
	run["current_node_id"] = node_id
	run["current_floor"] = node_floor
	run["path"] = path.duplicate()
	run["completed_nodes"] = _normalize_completed_nodes(completed_nodes, node_id)
	run["pending_node_type"] = ""
	_data["status"] = "in_run"
	_data["run"] = run
	write_slot()

func commit_node_progress(node_id: int, node_floor: int, path: Array, completed_nodes: Array) -> void:
	if active_slot < 1:
		return
	var old_run: Dictionary = _data.get("run", {})
	var run: Dictionary = old_run.duplicate(true)
	run["current_node_id"] = node_id
	run["current_floor"] = node_floor
	run["path"] = path.duplicate()
	run["completed_nodes"] = _normalize_completed_nodes(completed_nodes, node_id)
	run["pending_node_type"] = ""
	_data["status"] = "in_run"
	_data["run"] = run
	write_slot()

func _normalize_completed_nodes(completed_nodes: Array, extra_node_id: int = -1) -> Array:
	var result: Array[int] = []
	for raw in completed_nodes:
		var node_id := int(raw)
		if node_id >= 0 and not result.has(node_id):
			result.append(node_id)
	if extra_node_id >= 0 and not result.has(extra_node_id):
		result.append(extra_node_id)
	return result

func apply_reward_card(party_states: Array, card_id: String) -> Array:
	var result: Array = party_states.duplicate(true)
	if card_id.is_empty():
		return result
	var card := Database.get_card(card_id)
	if card == null:
		return result
	for entry in result:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == card.owner_hero_id:
			var cards: Array = (entry as Dictionary).get("cards", [])
			cards.append(card_id)
			(entry as Dictionary)["cards"] = cards
			break
	return result

func reward_card_options(party_states: Array, count: int = 3) -> Array[String]:
	var owner_ids: Dictionary = {}
	for entry in party_states:
		if entry is Dictionary:
			owner_ids[str((entry as Dictionary).get("id", ""))] = true
	var candidates: Array[String] = []
	for card_key in Database.cards.keys():
		var card := Database.cards[card_key] as CardData
		if card != null and owner_ids.has(card.owner_hero_id) and int(card.unlock_level) <= MetaState.get_hero_level(card.owner_hero_id):
			candidates.append(str(card.id))
	candidates.sort()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for index in range(candidates.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var temp := candidates[index]
		candidates[index] = candidates[swap_index]
		candidates[swap_index] = temp
	return candidates.slice(0, mini(count, candidates.size()))

func retreat_run() -> int:
	if active_slot < 1:
		return 0
	var gold := get_run_gold()
	_sync_party_to_meta(get_party_states())
	MetaState.money += gold
	_data["status"] = "town"
	_data["last_result"] = "retreat"
	_data["last_reward"] = gold
	_data["last_result_text"] = "已从地图撤离，带出金币 %d。" % gold
	_data["run"] = _empty_run()
	write_slot()
	return gold

func set_pending_node_type(node_type: String) -> void:
	if active_slot < 1:
		return
	var run: Dictionary = _data.get("run", {})
	run["pending_node_type"] = node_type
	_data["run"] = run
	write_slot()

func get_pending_node_type() -> String:
	if active_slot < 1:
		return ""
	return str((_data.get("run", {}) as Dictionary).get("pending_node_type", ""))

func save_town_state() -> void:
	if active_slot < 1:
		return
	_data["status"] = "town"
	write_slot()

func finish_run(victory: bool) -> int:
	if active_slot < 1:
		return 0
	var run_gold := get_run_gold()
	_sync_party_to_meta(get_party_states())
	var reward := (VICTORY_REWARD if victory else DEFEAT_REWARD) + run_gold
	MetaState.money += reward
	_data["status"] = "town"
	_data["last_result"] = "victory" if victory else "defeat"
	_data["last_reward"] = reward
	_data["last_result_text"] = ("深潜成功，结算奖励 %d 金币。" if victory else "深潜失败，结算奖励 %d 金币。") % reward
	_data["run"] = _empty_run()
	write_slot()
	return reward

func consume_notice() -> String:
	var text := str(_data.get("last_result_text", ""))
	if not text.is_empty():
		_data["last_result_text"] = ""
		write_slot()
	return text

func slot_summary(slot: int) -> Dictionary:
	if not slot_exists(slot):
		return {"exists": false, "label": "存档 %d：空" % slot}
	var file := FileAccess.open(slot_path(slot), FileAccess.READ)
	if file == null:
		return {"exists": false, "label": "存档 %d：无法读取" % slot}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return {"exists": false, "label": "存档 %d：损坏" % slot}
	var data: Dictionary = parsed
	var status := str(data.get("status", "town"))
	var run: Dictionary = data.get("run", {})
	var state_text := "城镇休整"
	if status == "in_run":
		var floor_number := int(run.get("current_floor", -1)) + 1
		state_text = "地图第 %d 层" % maxi(1, floor_number)
	elif status == "ended":
		state_text = "对局已结束"
	var updated := int(float(data.get("updated_at", 0)))
	var time_text := Time.get_datetime_string_from_unix_time(updated, true) if updated > 0 else "未知时间"
	return {
		"exists": true,
		"status": status,
		"label": "存档 %d：%s\n更新时间：%s" % [slot, state_text, time_text],
	}

func load_settings() -> Dictionary:
	var config := ConfigFile.new()
	var volume := 0.8
	var fullscreen := false
	if config.load(SETTINGS_PATH) == OK:
		volume = float(config.get_value("audio", "master", 0.8))
		fullscreen = bool(config.get_value("display", "fullscreen", false))
	volume = clampf(volume, 0.0, 1.0)
	return {"volume": volume, "fullscreen": fullscreen}

func save_settings(settings: Dictionary) -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", clampf(float(settings.get("volume", 0.8)), 0.0, 1.0))
	config.set_value("display", "fullscreen", bool(settings.get("fullscreen", false)))
	config.save(SETTINGS_PATH)

func apply_settings(settings: Dictionary) -> void:
	var volume := clampf(float(settings.get("volume", 0.8)), 0.0, 1.0)
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(master_bus, volume <= 0.001)
	var fullscreen := bool(settings.get("fullscreen", false))
	if DisplayServer.get_name() == "headless":
		return
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)

func _empty_run() -> Dictionary:
	return {
		"seed": 0,
		"floors": 15,
		"current_node_id": -1,
		"current_floor": -1,
		"path": [],
		"depth": 1,
		"pending_node_type": "",
		"completed_nodes": [],
		"gold": 0,
		"party": [],
	}

func _default_party_states(hero_ids_override: Array = []) -> Array:
	var selected: Array[String] = []
	if not hero_ids_override.is_empty():
		for raw_id in hero_ids_override:
			var id := str(raw_id)
			if not id.is_empty() and not selected.has(id):
				selected.append(id)
	else:
		for raw_id in MetaState.town_party:
			var id := str(raw_id)
			if not id.is_empty() and not selected.has(id):
				selected.append(id)
	if selected.is_empty():
		for id in DEFAULT_HERO_IDS:
			selected.append(str(id))
	var states: Array = []
	for hero_id in selected:
		var data := Database.heroes.get(hero_id) as HeroData
		if data == null:
			continue
		var card_ids: Array[String] = []
		for card_id in MetaState.get_loadout(hero_id):
			card_ids.append(str(card_id))
		var hp := clampi(int(MetaState.hero_hp.get(hero_id, data.max_hp)), 1, data.max_hp)
		var stress := clampi(int(MetaState.hero_stress.get(hero_id, 0)), 0, data.stress_cap)
		var entry := {
			"id": str(data.id),
			"hp": hp,
			"max_hp": data.max_hp,
			"ap": 0,
			"stress": stress,
			"row": "后排" if data.preferred_slot == "后排" else "前排",
			"cards": card_ids,
		}
		if data is RogueData:
			entry["gold"] = 0
		states.append(entry)
	return states

func _sync_party_to_meta(party_states: Array) -> void:
	for entry in party_states:
		if not (entry is Dictionary):
			continue
		var hero_id := str((entry as Dictionary).get("id", ""))
		if hero_id.is_empty():
			continue
		var data := Database.heroes.get(hero_id) as HeroData
		if data == null:
			continue
		MetaState.hero_hp[hero_id] = clampi(int((entry as Dictionary).get("hp", data.max_hp)), 0, data.max_hp)
		MetaState.hero_stress[hero_id] = clampi(int((entry as Dictionary).get("stress", 0)), 0, data.stress_cap)

func _random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, 2000000000)

func _snapshot_meta() -> Dictionary:
	return {
		"money": MetaState.money,
		"materials": MetaState.materials.duplicate(true),
		"equipment": MetaState.equipment.duplicate(),
		"deepest_depth": MetaState.deepest_depth,
		"inn_level": MetaState.inn_level,
		"hero_levels": MetaState.hero_levels.duplicate(true),
		"hero_stress": MetaState.hero_stress.duplicate(true),
		"hero_hp": MetaState.hero_hp.duplicate(true),
		"town_party": MetaState.town_party.duplicate(),
		"unlocked_heroes": MetaState.unlocked_heroes.duplicate(),
		"hero_equipment": MetaState.hero_equipment.duplicate(true),
		"hero_loadouts": MetaState.hero_loadouts.duplicate(true),
		"skill_points": MetaState.skill_points.duplicate(true),
	}

func _apply_meta(meta: Variant) -> void:
	if not (meta is Dictionary):
		return
	var data: Dictionary = meta
	MetaState.money = int(data.get("money", 0))
	MetaState.materials = (data.get("materials", {}) as Dictionary).duplicate(true) if data.get("materials", {}) is Dictionary else {}
	MetaState.equipment.clear()
	for item in data.get("equipment", []):
		MetaState.equipment.append(str(item))
	MetaState.deepest_depth = int(data.get("deepest_depth", 1))
	MetaState.inn_level = int(data.get("inn_level", 1))
	MetaState.hero_levels = (data.get("hero_levels", {"rogue": 1, "archer": 1}) as Dictionary).duplicate(true) if data.get("hero_levels", {}) is Dictionary else {"rogue": 1, "archer": 1}
	MetaState.hero_stress = (data.get("hero_stress", {"rogue": 0, "archer": 0}) as Dictionary).duplicate(true) if data.get("hero_stress", {}) is Dictionary else {"rogue": 0, "archer": 0}
	MetaState.hero_hp = _default_meta_hp()
	if data.get("hero_hp", {}) is Dictionary:
		for hero_id in (data["hero_hp"] as Dictionary).keys():
			MetaState.hero_hp[str(hero_id)] = int((data["hero_hp"] as Dictionary)[hero_id])
	MetaState.unlocked_heroes.clear()
	var unlocked_raw: Variant = data.get("unlocked_heroes", DEFAULT_HERO_IDS)
	if unlocked_raw is Array:
		for raw_id in unlocked_raw:
			var hero_id := str(raw_id)
			if not hero_id.is_empty() and not MetaState.unlocked_heroes.has(hero_id):
				MetaState.unlocked_heroes.append(hero_id)
	if MetaState.unlocked_heroes.is_empty():
		for hero_id in DEFAULT_HERO_IDS:
			MetaState.unlocked_heroes.append(str(hero_id))
	MetaState.town_party.clear()
	var party_raw: Variant = data.get("town_party", MetaState.unlocked_heroes)
	if party_raw is Array:
		for raw_id in party_raw:
			var hero_id := str(raw_id)
			if MetaState.unlocked_heroes.has(hero_id) and not MetaState.town_party.has(hero_id):
				MetaState.town_party.append(hero_id)
	if MetaState.town_party.is_empty():
		for hero_id in MetaState.unlocked_heroes:
			MetaState.town_party.append(hero_id)
			if MetaState.town_party.size() >= 4:
				break
	MetaState.hero_equipment = {"rogue": [], "archer": []}
	var equip_raw: Variant = data.get("hero_equipment", {})
	if equip_raw is Dictionary:
		for hero_id in (equip_raw as Dictionary).keys():
			var slots: Array[String] = []
			var slotted: Variant = (equip_raw as Dictionary)[hero_id]
			if slotted is Array:
				for item in slotted:
					slots.append(str(item))
			MetaState.hero_equipment[str(hero_id)] = slots
	MetaState.hero_loadouts = (data.get("hero_loadouts", {}) as Dictionary).duplicate(true) if data.get("hero_loadouts", {}) is Dictionary else {}
	MetaState.ensure_loadouts()
	MetaState.skill_points = (data.get("skill_points", {}) as Dictionary).duplicate(true) if data.get("skill_points", {}) is Dictionary else {}

func _default_meta_hp() -> Dictionary:
	var result: Dictionary = {}
	for hero_id in Database.heroes.keys():
		var data := Database.heroes[hero_id] as HeroData
		if data != null:
			result[str(hero_id)] = int(data.max_hp)
	return result

func _reset_meta() -> void:
	MetaState.money = STARTER_MONEY
	MetaState.materials = STARTER_MATERIALS.duplicate(true)
	MetaState.equipment.clear()
	MetaState.deepest_depth = 1
	MetaState.inn_level = 1
	MetaState.hero_levels = {"rogue": 1, "archer": 1}
	MetaState.hero_stress = {"rogue": 0, "archer": 0}
	MetaState.hero_hp = _default_meta_hp()
	MetaState.town_party.clear()
	MetaState.unlocked_heroes.clear()
	for hero_id in DEFAULT_HERO_IDS:
		MetaState.unlocked_heroes.append(str(hero_id))
		MetaState.town_party.append(str(hero_id))
	MetaState.hero_equipment = {"rogue": [], "archer": []}
	MetaState.hero_loadouts = {}
	MetaState.ensure_loadouts()
	MetaState.skill_points = {}

func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		DirAccess.make_dir_recursive_absolute(save_dir)
