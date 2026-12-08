class_name Archer
extends Hero

# 箭矢不再是出牌资源：命中会在目标身上叠层，下一次箭矢伤害按层数提升并消耗层数。
func get_arrow_damage_mult(stacks: int) -> float:
	var per_stack := 0.05
	if data is ArcherData:
		per_stack = (data as ArcherData).hit_damage_per_stack
	return 1.0 + float(stacks) * per_stack
