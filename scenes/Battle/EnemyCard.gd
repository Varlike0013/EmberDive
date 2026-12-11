class_name EnemyCard
extends UnitCard

var _armor: Label

func _resolve_nodes() -> void:
	super._resolve_nodes()
	if _armor == null:
		_hp_label = get_node_or_null("CardPanel/Margin/Content/HBoxContainer/Hplayer/HpLabel") as Label
		_armor = get_node_or_null("CardPanel/Margin/Content/HBoxContainer/Aplayer/ApLabel") as Label

func setup(unit_data) -> void:
	_resolve_nodes()
	setup_common(unit_data, true)

func refresh(ctx: Dictionary) -> void:
	_resolve_nodes()
	refresh_common(ctx)
	if _armor != null:
		_armor.text = "甲%d" % int(ctx.get("armor", 0))
