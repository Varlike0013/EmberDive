extends Node

# 跨局持久数据（MVP 骨架）
var money: int = 0
var materials: Dictionary = {}
var equipment: Array[String] = []
var deepest_depth: int = 1
var inn_level: int = 1
var hero_levels: Dictionary = {"rogue": 1, "archer": 1}
var hero_stress: Dictionary = {"rogue": 0, "archer": 0}
var hero_hp: Dictionary = {"rogue": 52, "archer": 45}
var town_party: Array[String] = ["rogue", "archer"]
var unlocked_heroes: Array[String] = ["rogue", "archer"]
var hero_equipment: Dictionary = {"rogue": [], "archer": []}
var hero_loadouts: Dictionary = {}
var skill_points: Dictionary = {}

const MAX_HERO_LEVEL := 5
const MAX_SKILL_POINTS := 3

func get_skill_points(hero_id: String, card_id: String) -> int:
	var per_hero: Dictionary = skill_points.get(hero_id, {})
	return int(per_hero.get(card_id, 0))

func get_hero_level(hero_id: String) -> int:
	return clampi(int(hero_levels.get(hero_id, 1)), 1, MAX_HERO_LEVEL)

func skill_point_cap(hero_id: String) -> int:
	return mini(get_hero_level(hero_id), MAX_SKILL_POINTS)

func add_skill_point(hero_id: String, card_id: String) -> void:
	if not skill_points.has(hero_id):
		skill_points[hero_id] = {}
	var per_hero: Dictionary = skill_points[hero_id]
	var level: int = get_hero_level(hero_id)
	per_hero[card_id] = mini(int(per_hero.get(card_id, 0)) + 1, mini(level, MAX_SKILL_POINTS))

func skill_point_cost() -> Dictionary:
	return {"gold": 10, "魂屑": 1}

func can_spend_skill_point(hero_id: String, card_id: String) -> bool:
	if not is_card_unlocked(hero_id, card_id):
		return false
	if get_skill_points(hero_id, card_id) >= skill_point_cap(hero_id):
		return false
	var cost := skill_point_cost()
	if money < int(cost.get("gold", 0)):
		return false
	for material_name in cost.keys():
		if str(material_name) == "gold":
			continue
		if int(materials.get(str(material_name), 0)) < int(cost[material_name]):
			return false
	return true

func spend_skill_point(hero_id: String, card_id: String) -> bool:
	if not can_spend_skill_point(hero_id, card_id):
		return false
	var cost := skill_point_cost()
	money -= int(cost.get("gold", 0))
	for material_name in cost.keys():
		if str(material_name) == "gold":
			continue
		materials[str(material_name)] = int(materials.get(str(material_name), 0)) - int(cost[material_name])
	add_skill_point(hero_id, card_id)
	return true

func is_card_unlocked(hero_id: String, card_id: String) -> bool:
	var data := Database.heroes.get(hero_id) as HeroData
	var card := Database.get_card(card_id)
	if data == null or card == null:
		return false
	if card.owner_hero_id != hero_id:
		return false
	return int(card.unlock_level) <= get_hero_level(hero_id)

func unlocked_cards_for_hero(hero_id: String) -> Array[String]:
	var result: Array[String] = []
	var data := Database.heroes.get(hero_id) as HeroData
	if data == null:
		return result
	for card_id in data.cards:
		if is_card_unlocked(hero_id, str(card_id)):
			result.append(str(card_id))
	return result

func all_cards_for_hero(hero_id: String) -> Array[String]:
	var result: Array[String] = []
	var data := Database.heroes.get(hero_id) as HeroData
	if data == null:
		return result
	for card_id in data.cards:
		var id := str(card_id)
		if Database.get_card(id) != null:
			result.append(id)
	return result

func ensure_loadouts() -> void:
	for hero_id in Database.heroes.keys():
		var id := str(hero_id)
		if not hero_loadouts.has(id) or not (hero_loadouts[id] is Array) or (hero_loadouts[id] as Array).is_empty():
			var unlocked := unlocked_cards_for_hero(id)
			var data := Database.heroes[id] as HeroData
			var max_count := data.carry_max if data != null else 4
			var defaults: Array[String] = []
			for card_id in unlocked:
				if defaults.size() >= max_count:
					break
				defaults.append(card_id)
			hero_loadouts[id] = defaults
		else:
			var valid: Array[String] = []
			var current: Array = hero_loadouts[id]
			for raw_id in current:
				var card_id := str(raw_id)
				if is_card_unlocked(id, card_id) and not valid.has(card_id):
					valid.append(card_id)
			var data := Database.heroes[id] as HeroData
			var carry_min := data.carry_min if data != null else 2
			var carry_max := data.carry_max if data != null else 4
			if valid.size() < carry_min:
				for card_id in unlocked_cards_for_hero(id):
					if valid.size() >= carry_min:
						break
					if not valid.has(card_id):
						valid.append(card_id)
			if valid.size() > carry_max:
				valid = valid.slice(0, carry_max)
			hero_loadouts[id] = valid

func get_loadout(hero_id: String) -> Array[String]:
	ensure_loadouts()
	var result: Array[String] = []
	var raw: Variant = hero_loadouts.get(hero_id, [])
	if raw is Array:
		for card_id in raw:
			result.append(str(card_id))
	return result

func set_loadout(hero_id: String, card_ids: Array) -> bool:
	var data := Database.heroes.get(hero_id) as HeroData
	if data == null:
		return false
	var result: Array[String] = []
	for raw_id in card_ids:
		var card_id := str(raw_id)
		if is_card_unlocked(hero_id, card_id) and not result.has(card_id):
			result.append(card_id)
	if result.size() < data.carry_min or result.size() > data.carry_max:
		return false
	hero_loadouts[hero_id] = result
	return true

func toggle_loadout_card(hero_id: String, card_id: String) -> bool:
	if not is_card_unlocked(hero_id, card_id):
		return false
	var data := Database.heroes.get(hero_id) as HeroData
	if data == null:
		return false
	var current := get_loadout(hero_id)
	if current.has(card_id):
		if current.size() <= data.carry_min:
			return false
		current.remove_at(current.find(card_id))
	else:
		if current.size() >= data.carry_max:
			return false
		current.append(card_id)
	return set_loadout(hero_id, current)

func level_up_cost(hero_id: String) -> Dictionary:
	var level := get_hero_level(hero_id)
	return {"gold": 20 * level, "魂屑": level}

func level_up_cost_text(hero_id: String) -> String:
	var cost := level_up_cost(hero_id)
	return "金币 %d + 魂屑 %d" % [int(cost.get("gold", 0)), int(cost.get("魂屑", 0))]

func can_level_up_hero(hero_id: String) -> bool:
	if get_hero_level(hero_id) >= MAX_HERO_LEVEL:
		return false
	var cost := level_up_cost(hero_id)
	if money < int(cost.get("gold", 0)):
		return false
	return int(materials.get("魂屑", 0)) >= int(cost.get("魂屑", 0))

func level_up_hero(hero_id: String) -> bool:
	if not can_level_up_hero(hero_id):
		return false
	var cost := level_up_cost(hero_id)
	money -= int(cost.get("gold", 0))
	materials["魂屑"] = int(materials.get("魂屑", 0)) - int(cost.get("魂屑", 0))
	hero_levels[hero_id] = get_hero_level(hero_id) + 1
	ensure_loadouts()
	return true
