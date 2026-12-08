class_name Rogue
extends Hero

signal gold_gained(amount: int)

var gold: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func on_attack_hit(target, physical_damage: int) -> void:
	var rogue_data := data as RogueData
	if rogue_data == null:
		return
	if rng.randf() < rogue_data.gold_chance:
		gold += rogue_data.gold_amount
		gold_gained.emit(rogue_data.gold_amount)
	if target != null and target.data.armor_type == "重甲":
		var bonus := int(round(float(physical_damage) * rogue_data.heavy_armor_bonus))
		if bonus > 0:
			target.take_damage(bonus)
