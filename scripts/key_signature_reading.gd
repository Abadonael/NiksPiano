extends RefCounted

const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Theory := preload("res://scripts/key_theory.gd")

enum Approach { REINFORCEMENT, ORDINARY }

const ATTACKS := 8
const NO_FOCUS := -1

# Zero is the tonic and -1 is the leading tone below it. Each row is a whole
# two-bar phrase, with its own contour and a closing tonic, third, or fifth.
const ORDINARY_PHRASES := [
	[0, 1, 2, 1, 0, 1, 2, 0],
	[4, 3, 2, 3, 4, 2, 1, 0],
	[0, 2, 3, 4, 3, 2, 1, 0],
	[2, 2, 3, 4, 3, 4, 3, 2],
	[4, 5, 4, 3, 2, 3, 1, 0],
	[2, 1, 0, 1, 2, 3, 4, 2],
	[0, 2, 1, 0, 1, 3, 2, 0],
	[4, 4, 5, 6, 5, 4, 3, 4],
	[2, 3, 2, 1, 0, -1, 0, 0],
	[0, 1, 2, 3, 2, 4, 3, 2],
	[2, 4, 3, 2, 1, 2, 1, 0],
	[4, 2, 3, 4, 5, 4, 2, 0],
	[5, 4, 3, 4, 2, 3, 2, 0],
	[0, 1, 0, -1, 0, 2, 1, 0],
	[6, 5, 4, 5, 4, 3, 2, 4],
]

# Each group revisits one degree as part of a motif, neighbor figure or cadence.
const FOCUS_PHRASES := [
	[[0, 1, 0, 2, 1, 0, 1, 0], [0, 2, 0, 1, 0, -1, 0, 0], [2, 0, 1, 0, 2, 0, 1, 0]],
	[[0, 1, 2, 1, 3, 2, 1, 0], [1, 2, 1, 0, 1, 1, 2, 0], [2, 1, 3, 2, 1, 0, 1, 0]],
	[[2, 3, 2, 1, 2, 4, 3, 2], [0, 2, 2, 3, 2, 1, 2, 0], [4, 2, 3, 2, 4, 2, 1, 0]],
	[[2, 3, 4, 3, 2, 3, 1, 0], [3, 3, 4, 2, 3, 4, 3, 2], [4, 3, 2, 3, 4, 3, 2, 2]],
	[[4, 3, 4, 2, 4, 5, 4, 2], [2, 4, 4, 3, 4, 3, 2, 0], [5, 4, 2, 4, 3, 4, 3, 4]],
	[[4, 5, 4, 5, 3, 5, 4, 4], [5, 5, 4, 3, 4, 5, 4, 2], [2, 4, 5, 4, 5, 5, 3, 4]],
	[[-1, 0, 1, -1, 0, -1, 0, 2], [0, -1, 0, 2, 0, -1, -1, 0], [4, 5, 6, 5, 6, 6, 5, 4]],
]

var _clef: Notes.Clef
var _key: Theory.Tonality
var _focuses: Array[int] = []
var _focus_bag: Array[int] = []
var _previous_focus := NO_FOCUS
var _pattern_bags: Dictionary[int, Array] = {}
var _previous_patterns: Dictionary[int, int] = {}


func _init(clef: Notes.Clef, key: Theory.Tonality, approach: Approach) -> void:
	_clef = clef
	_key = key
	if approach == Approach.REINFORCEMENT:
		for degree in range(7):
			if key.alteration_at(degree) != 0:
				_focuses.append(degree)


func next() -> Exercises.Exercise:
	var focus := _next_focus()
	var patterns: Array = ORDINARY_PHRASES if focus == NO_FOCUS else FOCUS_PHRASES[focus]
	var pick := _next_pattern(focus, patterns.size())
	var degrees: Array = patterns[pick]
	var tonic := _tonic_for(degrees)
	var phrase := Exercises.Exercise.new(Exercises.Kind.KEY_SIGNATURES, Exercises.Difficulty.BEGINNER, ATTACKS, _clef)
	phrase.study = Exercises.Study.KEY_READING
	phrase.key_signature = _key.signature
	phrase.tonic_letter = _key.tonic_letter
	phrase.key_name = _key.russian_name()
	phrase.template_id = "ordinary-%d" % pick if focus == NO_FOCUS else "focus-%d-%d" % [focus, pick]
	for index in range(ATTACKS):
		if index % 4 == 0:
			phrase.measures.append(Exercises.Measure.new())
		var degree: int = degrees[index]
		var note := Exercises.SpelledNote.new(tonic + _key.semitones_at(degree), _key.letter_at(degree))
		phrase.add_event(phrase.measures.back(), Exercises.QUARTER, [note])
	assert(Exercises.is_valid(phrase))
	return phrase


func _next_focus() -> int:
	# Without alterations (including C major reinforcement), use the ordinary bag.
	if _focuses.is_empty():
		return NO_FOCUS
	if _focus_bag.is_empty():
		_focus_bag.assign(_focuses)
		_shuffle(_focus_bag, _previous_focus)
	_previous_focus = _focus_bag.pop_back()
	return _previous_focus


func _next_pattern(focus: int, count: int) -> int:
	var bag: Array = _pattern_bags.get(focus, [])
	if bag.is_empty():
		bag = range(count)
		_shuffle(bag, _previous_patterns.get(focus, -1))
		_pattern_bags[focus] = bag
	var pick: int = bag.pop_back()
	_previous_patterns[focus] = pick
	return pick


static func _shuffle(bag: Array, previous: int) -> void:
	bag.shuffle()
	if bag.size() > 1 and bag.back() == previous:
		bag.push_front(bag.pop_back())


func _tonic_for(degrees: Array) -> int:
	var low := Exercises.first_midi(_clef)
	var high := low + Exercises.KEYBOARD_SIZE - 1
	var lowest_offset := _key.semitones_at(degrees.min())
	var highest_offset := _key.semitones_at(degrees.max())
	var best_tonic := -1
	var best_cost := INF
	# Place the whole phrase by octaves. Prefer positions close to the staff,
	# strongly weighting the farthest note outside it.
	for tonic in range(low + _key.pitch_class(0) - 12, high + 1, 12):
		if tonic + lowest_offset < low or tonic + highest_offset > high:
			continue
		var cost := _staff_cost(degrees, tonic)
		if cost < best_cost:
			best_cost = cost
			best_tonic = tonic
	assert(best_tonic >= 0)
	return best_tonic


func _staff_cost(degrees: Array, tonic: int) -> float:
	var farthest := 0
	var distance := 0
	for degree: int in degrees:
		var note := Exercises.SpelledNote.new(tonic + _key.semitones_at(degree), _key.letter_at(degree))
		var from_middle := absi(note.staff_step(_clef) - 4)
		farthest = maxi(farthest, from_middle)
		distance += from_middle
	return float(maxi(0, farthest - 4) * 100 + distance)
