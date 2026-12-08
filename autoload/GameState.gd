extends Node

# 局内临时数据（MVP 骨架）
var party: Array = []
var hand: Array[CardData] = []
var blessings: Array[String] = []
var curses: Array[String] = []
var artifacts: Array[String] = []
var depth: int = 1
var turn: int = 0

func clear_run_state() -> void:
	party.clear()
	hand.clear()
	blessings.clear()
	curses.clear()
	artifacts.clear()
	turn = 0
