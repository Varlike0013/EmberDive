class_name TagInfoDB
extends RefCounted

const LOCALE_DIR := "res://data/i18n/"
const VALUES_PATH := "res://data/tags_values.json"

var locale: String = "zh_CN"
var _templates: Dictionary = {}
var _buff_templates: Dictionary = {}
var _values: Dictionary = {}

func _init(initial_locale: String = "zh_CN") -> void:
	load_locale(initial_locale)

func load_locale(new_locale: String) -> void:
	locale = new_locale
	var language_data: Variant = _read_json(LOCALE_DIR + locale + ".json")
	if language_data is Dictionary and language_data.has("tags") and language_data["tags"] is Dictionary:
		_templates = (language_data["tags"] as Dictionary).duplicate()
	else:
		_templates.clear()
	if language_data is Dictionary and language_data.has("buffs") and language_data["buffs"] is Dictionary:
		_buff_templates = (language_data["buffs"] as Dictionary).duplicate()
	else:
		_buff_templates.clear()
	var value_data: Variant = _read_json(VALUES_PATH)
	if value_data is Dictionary:
		_values = (value_data as Dictionary).duplicate()
	else:
		_values.clear()

func set_locale(new_locale: String) -> void:
	load_locale(new_locale)

func describe(tag: String) -> String:
	if _templates.is_empty():
		load_locale(locale)
	if not _templates.has(tag):
		return "暂无说明"
	var template_text := str(_templates[tag])
	var args: Array = []
	if _values.has(tag) and _values[tag] is Array:
		args = _values[tag] as Array
	if args.is_empty():
		return template_text
	var normalized: Array = []
	for value in args:
		if value is float and is_equal_approx(value, floorf(value)):
			normalized.append(int(value))
		else:
			normalized.append(value)
	return template_text % normalized

func describe_buff(buff_id: String, stacks: int) -> String:
	if _buff_templates.is_empty():
		load_locale(locale)
	if not _buff_templates.has(buff_id):
		return "暂无说明"
	return str(_buff_templates[buff_id]) % stacks

func template_of(tag: String) -> String:
	if _templates.is_empty():
		load_locale(locale)
	return str(_templates.get(tag, ""))

func values_of(tag: String) -> Array:
	if _values.is_empty():
		load_locale(locale)
	return _values.get(tag, []) as Array

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("TagInfoDB: JSON 不存在 " + path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("TagInfoDB: 无法读取 " + path)
		return null
	var json := JSON.new()
	var error := json.parse(file.get_as_text())
	if error != OK:
		push_warning("TagInfoDB: JSON 解析失败 " + path + " line " + str(json.get_error_line()))
		return null
	return json.get_data()
