extends RefCounted

const Level := preload("res://dragon_adventure/level.gd")
const Chords := preload("res://scripts/chords.gd")
const MAX_MAGIC := 10
const STAR_STREAK := 3

enum Result { IGNORED, WRONG, CORRECT, STAR }

var target: int
var magic := 0
var stars := 0
var streak := 0
var consecutive_errors := 0
var _had_error := false
var _bag: Array[int] = []
var _level: Level


func _init(level: Level, progress := {}) -> void:
	_level = level
	magic = clampi(int(progress.get("magic", 0)), 0, MAX_MAGIC)
	stars = maxi(0, int(progress.get("stars", 0)))
	streak = clampi(int(progress.get("streak", 0)), 0, STAR_STREAK - 1)
	_had_error = bool(progress.get("unclean", false))
	target = int(progress.get("target", -1))
	if target not in level.notes:
		_next_note()
		return
	for note: int in progress.get("bag", []):
		if note in level.notes and note != target and note not in _bag:
			_bag.append(note)


func progress() -> Dictionary:
	return {
		"stars": stars, "magic": magic, "streak": streak, "unclean": _had_error,
		"target": target, "bag": _bag.duplicate(),
	}


func submit(pitch: int) -> Result:
	if pitch < 0 or pitch > 127 or pitch % 12 not in Chords.WHITE_PITCHES:
		return Result.IGNORED
	if pitch >= _level.keyboard_c and pitch < _level.keyboard_c + _level.keyboard_octaves * 12 and pitch not in _level.notes:
		return Result.IGNORED
	if pitch != target:
		magic = maxi(0, magic - 3)
		streak = 0
		_had_error = true
		consecutive_errors = mini(consecutive_errors + 1, 3)
		return Result.WRONG

	consecutive_errors = 0
	magic = mini(MAX_MAGIC, magic + 1)
	_next_note()
	if _had_error:
		_had_error = false
		return Result.CORRECT
	streak += 1
	if streak < STAR_STREAK:
		return Result.CORRECT
	streak = 0
	stars += 1
	return Result.STAR


func _next_note() -> void:
	if _bag.is_empty():
		_bag = _level.notes.duplicate()
		_bag.shuffle()
		if _bag.size() > 1 and _bag.back() == target:
			var last := _bag.size() - 1
			var swap := randi_range(0, last - 1)
			_bag[last] = _bag[swap]
			_bag[swap] = target
	target = _bag.pop_back()
