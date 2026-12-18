extends Control

var _new_game_button: Button
var _continue_button: Button
var _settings_button: Button
var _exit_button: Button
var _status_label: Label
var _slot_panel: Control
var _slot_buttons: Array[Button] = []
var _slot_back_button: Button
var _settings_panel: Control
var _volume_slider: HSlider
var _fullscreen_check: CheckBox
var _settings_back_button: Button
var _settings: Dictionary = {}

func _ready() -> void:
	_new_game_button = get_node_or_null("Menu/NewGameButton") as Button
	_continue_button = get_node_or_null("Menu/ContinueButton") as Button
	_settings_button = get_node_or_null("Menu/SettingsButton") as Button
	_exit_button = get_node_or_null("Menu/ExitButton") as Button
	_status_label = get_node_or_null("StatusLabel") as Label
	_slot_panel = get_node_or_null("SlotPanel") as Control
	_slot_back_button = get_node_or_null("SlotPanel/SlotMargin/SlotVBox/SlotBackButton") as Button
	_settings_panel = get_node_or_null("SettingsPanel") as Control
	_volume_slider = get_node_or_null("SettingsPanel/SettingsMargin/SettingsVBox/VolumeSlider") as HSlider
	_fullscreen_check = get_node_or_null("SettingsPanel/SettingsMargin/SettingsVBox/FullscreenCheck") as CheckBox
	_settings_back_button = get_node_or_null("SettingsPanel/SettingsMargin/SettingsVBox/SettingsBackButton") as Button

	_slot_buttons.clear()
	for index in range(1, SaveManager.MAX_SLOTS + 1):
		var slot_button := get_node_or_null("SlotPanel/SlotMargin/SlotVBox/SlotList/SlotButton%d" % index) as Button
		if slot_button != null:
			slot_button.pressed.connect(_on_slot_selected.bind(index))
			_slot_buttons.append(slot_button)

	if _new_game_button != null:
		_new_game_button.pressed.connect(_on_new_game_pressed)
	if _continue_button != null:
		_continue_button.pressed.connect(_on_continue_pressed)
	if _settings_button != null:
		_settings_button.pressed.connect(_on_settings_pressed)
	if _exit_button != null:
		_exit_button.pressed.connect(_on_exit_pressed)
	if _slot_back_button != null:
		_slot_back_button.pressed.connect(_close_panels)
	if _settings_back_button != null:
		_settings_back_button.pressed.connect(_close_panels)
	if _volume_slider != null:
		_volume_slider.value_changed.connect(_on_volume_changed)
	if _fullscreen_check != null:
		_fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	_settings = SaveManager.load_settings()
	SaveManager.apply_settings(_settings)
	_sync_settings_ui()
	_close_panels()
	_refresh_continue_state()

func _on_new_game_pressed() -> void:
	var slot := SaveManager.create_new_game()
	if slot < 0:
		_set_status("存档槽已满（最多 %d 个），请继续已有存档。" % SaveManager.MAX_SLOTS)
		return
	RunManager.goto_town()

func _on_continue_pressed() -> void:
	_refresh_slot_buttons()
	if _slot_panel != null:
		_slot_panel.visible = true
	if _settings_panel != null:
		_settings_panel.visible = false
	if not SaveManager.has_any_save():
		_set_status("暂无存档，请先开始新游戏。")

func _on_settings_pressed() -> void:
	if _slot_panel != null:
		_slot_panel.visible = false
	if _settings_panel != null:
		_settings_panel.visible = true

func _on_exit_pressed() -> void:
	get_tree().quit()

func _on_slot_selected(slot: int) -> void:
	if not SaveManager.load_slot(slot):
		_set_status("读取存档 %d 失败。" % slot)
		return
	if SaveManager.current_status() == "in_run":
		RunManager.goto_map()
	else:
		RunManager.goto_town()

func _refresh_continue_state() -> void:
	if _continue_button != null:
		_continue_button.disabled = not SaveManager.has_any_save()

func _refresh_slot_buttons() -> void:
	for index in range(_slot_buttons.size()):
		var slot := index + 1
		var summary := SaveManager.slot_summary(slot)
		var button := _slot_buttons[index]
		button.text = str(summary.get("label", "存档 %d" % slot))
		button.disabled = not bool(summary.get("exists", false))
	_refresh_continue_state()

func _close_panels() -> void:
	if _slot_panel != null:
		_slot_panel.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false

func _sync_settings_ui() -> void:
	if _volume_slider != null:
		_volume_slider.set_value_no_signal(float(_settings.get("volume", 0.8)) * 100.0)
	if _fullscreen_check != null:
		_fullscreen_check.set_pressed_no_signal(bool(_settings.get("fullscreen", false)))

func _on_volume_changed(value: float) -> void:
	_settings["volume"] = value / 100.0
	SaveManager.apply_settings(_settings)
	SaveManager.save_settings(_settings)

func _on_fullscreen_toggled(pressed: bool) -> void:
	_settings["fullscreen"] = pressed
	SaveManager.apply_settings(_settings)
	SaveManager.save_settings(_settings)

func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text
