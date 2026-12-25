class_name EffectSystem
extends RefCounted

static func compute_base(card: CardData, points: int) -> int:
	return card.value + points * card.mastery_per_point

static func resolve_single_segment(attacker, segment_type: String, segment_value: int, target, flat_bonus: int = 0, damage_mult: float = 1.0, ignore_armor: bool = false) -> int:
	var damage := segment_value + flat_bonus
	match segment_type:
		"物理":
			damage += int(attacker.data.physical_power)
			if not ignore_armor:
				damage -= int(target.data.armor) + int(target.bonus_armor)
		"魔法":
			damage += int(attacker.data.arcane_power) - int(target.data.resistance)
		"真实":
			pass
	damage = maxi(0, int(round(float(damage) * damage_mult)))
	if target != null:
		target.take_damage(damage)
	return damage

static func resolve_damage(attacker, card: CardData, target, points: int = 0, equip_bonus: int = 0, artifact_bonus: int = 0, damage_mult: float = 1.0, ignore_armor: bool = false) -> int:
	var total := 0
	var bonus_from_points := points * card.mastery_per_point
	for segment in card.damage:
		var segment_value := int(segment.get("value", card.value))
		var flat_bonus := bonus_from_points + equip_bonus + artifact_bonus
		total += resolve_single_segment(attacker, str(segment.get("type", "物理")), segment_value, target, flat_bonus, damage_mult, ignore_armor)
	return total

static func apply(effect_id: String, ctx: Dictionary) -> int:
	if effect_id == "":
		return 0
	var card := ctx.get("card") as CardData
	if card == null:
		return 0
	return resolve_damage(
		ctx.get("attacker"),
		card,
		ctx.get("target"),
		int(ctx.get("points", 0)),
		int(ctx.get("equip_bonus", 0)),
		int(ctx.get("artifact_bonus", 0)),
		float(ctx.get("damage_mult", 1.0)),
		bool(ctx.get("ignore_armor", false))
	)
