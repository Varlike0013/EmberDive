class_name HandZone
extends Control

const HAND_CARD_SCENE := preload("res://scenes/Battle/HandCard.tscn")
const PREVIEW_CARD_PATHS := [
	"res://data/cards/backstab.tres",
	"res://data/cards/dodge.tres",
	"res://data/cards/pickpocket.tres",
	"res://data/cards/long_shot.tres",
	"res://data/cards/volley.tres",
]

signal card_hovered(card: CardData)
signal card_unhovered()
signal card_drag_requested(card: CardData, node: Control)
signal card_detail_requested(card: CardData)

@export var card_size: Vector2 = Vector2(12*15, 17*15)
@export var fan_angle: float = 5.0
@export var card_spacing: float = 104.0
@export var arc_lift: float = 5.0

var owner_resolver: Callable = Callable()

var _cards: Array[CardData] = []
var _disabled: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_relayout)
	if is_inside_tree() and get_tree().current_scene == self:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		var preview_cards: Array[CardData] = []
		for path in PREVIEW_CARD_PATHS:
			var card := load(path) as CardData
			if card != null:
				preview_cards.append(card)
		set_cards(preview_cards)

func set_cards(cards: Array[CardData], disabled: bool = false) -> void:
	_cards = cards.duplicate()
	_disabled = disabled
	_relayout()

func clear() -> void:
	_cards.clear()
	_relayout()

func refresh_cards() -> void:
	for child in get_children():
		var card_node := child as HandCard
		if card_node != null:
			card_node.refresh_owner_state()

func _relayout() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	var count := _cards.size()
	if count == 0:
		return
	var width := size.x
	if width <= 1.0:
		width = 900.0
	var height := size.y
	if height <= 1.0:
		height = 150.0
	var spacing := minf(card_spacing, (width - 60.0) / float(count))
	for i in range(count):
		var card_node := HAND_CARD_SCENE.instantiate() as HandCard
		var owner = null
		if owner_resolver.is_valid():
			owner = owner_resolver.call(_cards[i])
		card_node.setup(_cards[i], owner)
		card_node.set_card_size(card_size)
		var offset := float(i) - float(count - 1) * 0.5
		var base_pos := Vector2(
			width * 0.5 + offset * spacing - card_size.x * 0.5,
			height - card_size.y - absf(offset) * arc_lift
		)
		card_node.set_fan_position(base_pos, fan_angle * offset)
		card_node.set_disabled(_disabled)
		card_node.hovered.connect(func(c): card_hovered.emit(c))
		card_node.unhovered.connect(func(): card_unhovered.emit())
		card_node.drag_requested.connect(func(c, n): card_drag_requested.emit(c, n))
		card_node.detail_requested.connect(func(c): card_detail_requested.emit(c))
		add_child(card_node)
