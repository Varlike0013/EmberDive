class_name HeroCard
extends UnitCard

var _ap: Label

func _resolve_nodes() -> void:
	super._resolve_nodes()
	if _ap == null:
		_hp_label = get_node_or_null("CardPanel/Margin/Content/HBoxContainer/Hplayer/HpLabel") as Label
		_ap = get_node_or_null("CardPanel/Margin/Content/HBoxContainer/Aplayer/ApLabel") as Label

func setup(unit_data) -> void:
	_resolve_nodes()
	setup_common(unit_data, false)

func refresh(ctx: Dictionary) -> void:
	_resolve_nodes()
	refresh_common(ctx)
	if _ap != null:
		_ap.text = "%d" % int(ctx.get("ap", 0))
