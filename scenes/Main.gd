extends Node

func _ready() -> void:
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		var stats: Array = TestRunner.new().run()
		var passed: int = int(stats[0])
		var failed: int = int(stats[1])
		print("[EmberDive] 自测: %d 通过, %d 失败" % [passed, failed])
		get_tree().quit(0 if failed == 0 else 1)
		return
	RunManager.goto_title()
