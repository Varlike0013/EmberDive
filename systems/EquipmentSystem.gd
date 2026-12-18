class_name EquipmentSystem
extends RefCounted

static func can_craft(data: EquipmentData) -> bool:
	if data == null:
		return false
	if MetaState.money < data.cost_gold:
		return false
	for material_name in data.cost_materials.keys():
		if int(MetaState.materials.get(material_name, 0)) < int(data.cost_materials[material_name]):
			return false
	return true

static func craft(data: EquipmentData) -> bool:
	if not can_craft(data):
		return false
	MetaState.money -= data.cost_gold
	for material_name in data.cost_materials.keys():
		MetaState.materials[material_name] = int(MetaState.materials.get(material_name, 0)) - int(data.cost_materials[material_name])
	MetaState.equipment.append(data.id)
	return true

static func equipped_for(hero_id: String) -> Array[String]:
	var result: Array[String] = []
	var raw: Variant = MetaState.hero_equipment.get(hero_id, [])
	if raw is Array:
		for item in raw:
			result.append(str(item))
	return result

static func equip_slots_for(hero_id: String) -> int:
	var data := Database.heroes.get(hero_id) as HeroData
	return data.equip_slots if data != null else 2

static func has_free_slot(hero_id: String) -> bool:
	return equipped_for(hero_id).size() < equip_slots_for(hero_id)

static func equip_from_inventory(hero_id: String, equipment_id: String) -> bool:
	var index := MetaState.equipment.find(equipment_id)
	if index < 0:
		return false
	if not has_free_slot(hero_id):
		return false
	MetaState.equipment.remove_at(index)
	var current: Array[String] = equipped_for(hero_id)
	current.append(equipment_id)
	MetaState.hero_equipment[hero_id] = current
	return true

static func unequip(hero_id: String, equipment_id: String) -> bool:
	var current: Array[String] = equipped_for(hero_id)
	var index := current.find(equipment_id)
	if index < 0:
		return false
	current.remove_at(index)
	MetaState.hero_equipment[hero_id] = current
	MetaState.equipment.append(equipment_id)
	return true

static func recipe_cost_text(data: EquipmentData) -> String:
	if data == null:
		return "无配方"
	var parts: Array[String] = []
	if data.cost_gold > 0:
		parts.append("金币 %d" % data.cost_gold)
	for material_name in data.cost_materials.keys():
		parts.append("%s %d" % [str(material_name), int(data.cost_materials[material_name])])
	return " + ".join(parts) if not parts.is_empty() else "免费"
