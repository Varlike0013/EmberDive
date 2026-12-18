class_name TestSuite
extends RefCounted

func run(_stats: Array) -> void:
	pass

func execute() -> Array:
	var stats := [0, 0]
	run(stats)
	return stats

func _mark(stats: Array, condition: bool, label: String) -> void:
	if condition:
		stats[0] = int(stats[0]) + 1
	else:
		stats[1] = int(stats[1]) + 1
		push_error("[TEST FAIL] " + label)
