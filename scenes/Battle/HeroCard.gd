class_name HeroCard
extends UnitCard

var _ap: Label
var _stress_bar: ProgressBar
var _extra: Label

func _resolve_nodes() -> void:
	super._resolve_nodes()
	if _ap == null:
		_ap = get_node_or_null("Margin/Content/ApLabel") as Label
		_stress_bar = get_node_or_null("Margin/Content/StressBar") as ProgressBar
		_extra = get_node_or_null("Margin/Content/Extra") as Label

func setup(unit_data) -> void:
	_resolve_nodes()
	setup_common(unit_data, false)
	_stress_bar.max_value = maxi(1, int(unit_data.data.stress_cap))
	_stress_bar.show_percentage = false
	var stress_fill := StyleBoxFlat.new()
	stress_fill.bg_color = Color(0.34, 0.26, 0.52)
	_stress_bar.add_theme_stylebox_override("fill", stress_fill)

func refresh(ctx: Dictionary) -> void:
	_resolve_nodes()
	refresh_common(ctx)
	_ap.text = "AP %d/%d 甲%d" % [int(ctx.get("ap", 0)), int(ctx.get("ap_cap", 0)), int(ctx.get("bonus_armor", 0))]
	_stress_bar.value = int(ctx.get("stress", 0))
	_extra.text = str(ctx.get("extra", ""))
