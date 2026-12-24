extends RefCounted

const Level := preload("res://dragon_adventure/level.gd")
const RELEASED: Array[int] = [0,1,4]
const LEVELS: Array[Level] = [
	preload("res://dragon_adventure/forest.tres"), preload("res://dragon_adventure/sun.tres"),
	preload("res://dragon_adventure/flower.tres"), preload("res://dragon_adventure/cloud.tres"),
	preload("res://dragon_adventure/moon.tres"), preload("res://dragon_adventure/crystal.tres"),
]

static func is_released(index: int) -> bool:
	return index in RELEASED
