class_name EnemyCard
extends UnitCard

var _armor: Label
var _intent: Label

func _resolve_nodes() -> void:
	super._resolve_nodes()
	if _armor == null:
		_armor = get_node_or_null("Margin/Content/ArmorLabel") as Label
		_intent = get_node_or_null("Margin/Content/IntentLabel") as Label

func setup(unit_data) -> void:
	_resolve_nodes()
	setup_common(unit_data, true)

func refresh(ctx: Dictionary) -> void:
	_resolve_nodes()
	refresh_common(ctx)
	_armor.text = str(ctx.get("armor_text", ""))
	_intent.text = str(ctx.get("intent_text", ""))
