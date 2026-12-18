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
var skill_points: Dictionary = {}

func get_skill_points(hero_id: String, card_id: String) -> int:
	var per_hero: Dictionary = skill_points.get(hero_id, {})
	return int(per_hero.get(card_id, 0))

func add_skill_point(hero_id: String, card_id: String) -> void:
	if not skill_points.has(hero_id):
		skill_points[hero_id] = {}
	var per_hero: Dictionary = skill_points[hero_id]
	var level: int = int(hero_levels.get(hero_id, 1))
	per_hero[card_id] = mini(int(per_hero.get(card_id, 0)) + 1, mini(level, 3))
