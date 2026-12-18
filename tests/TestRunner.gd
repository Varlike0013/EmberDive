class_name TestRunner
extends RefCounted

const FULL_TEST_SCRIPT := preload("res://tests/FullGameTest.gd")
const SUITE_SCRIPTS := {
	"rules": preload("res://tests/suites/RulesTest.gd"),
	"battle": preload("res://tests/suites/BattleTest.gd"),
	"map": preload("res://tests/suites/MapTest.gd"),
	"town": preload("res://tests/suites/TownTest.gd"),
	"save": preload("res://tests/suites/SaveFlowTest.gd"),
}

func run() -> Array:
	var requested := _requested_suite()
	if requested.is_empty() or requested == "full" or requested == "all":
		print("[EmberDive] 测试套件: full")
		var full_suite = FULL_TEST_SCRIPT.new()
		return full_suite.call("execute")
	if not SUITE_SCRIPTS.has(requested):
		push_error("[TEST] 未知 suite: %s（可选：rules/battle/map/town/save/full）" % requested)
		return [0, 1]
	print("[EmberDive] 测试套件: %s" % requested)
	var suite = (SUITE_SCRIPTS[requested] as Script).new()
	return suite.call("execute")

func _requested_suite() -> String:
	var args := OS.get_cmdline_user_args()
	for index in range(args.size()):
		var arg := str(args[index])
		if arg.begins_with("--suite="):
			return arg.substr("--suite=".length())
		if arg == "--suite" and index + 1 < args.size():
			return str(args[index + 1])
	return ""
