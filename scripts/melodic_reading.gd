extends RefCounted

const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Theory := preload("res://scripts/key_theory.gd")

enum Profile { STEPS, MOTIFS, LEAPS, COMPLEX }
enum Leap { THIRD, FIFTH, OCTAVE, TENTH }

const PROFILE_NAMES := ["Ступени", "Мотивы", "Скачки", "Сложное чтение"]
const LEAP_NAMES := ["Терция", "Квинта", "Октава", "Децима"]
const LEAP_STEPS := [2, 4, 7, 9]
const SPAN_NAMES := ["квинта", "октава", "18 полутонов", "23 полутона"]
const SPAN_STEPS := [4, 7]
const SPAN_SEMITONES := [Exercises.KEYBOARD_SIZE - 1, 12, 18, 23]
const BAR_COUNTS := [2, 3, 4]

# Each entry contains an opening, two optional development bars, and an ending.
# Degrees are zero-based from the tonic and may cross an octave boundary.
# StringName marks a development bar that sequences the opening up/down a step.
const TEMPLATES := [
	["ascending", Profile.STEPS, [0, 1, 2, 3], [2, 1, 2, 3], [4, 3, 2, 3], [4, 3, 4, 4]],
	["descending", Profile.STEPS, [4, 3, 2, 1], [0, 1, 2, 1], [0, 1, 2, 2], [2, 1, 1, 0]],
	["neighbor", Profile.STEPS, [1, 2, 1, 0], [1, 2, 3, 2], [1, 0, -1, 0], [-1, 0, 1, 0]],
	["lower-neighbor", Profile.STEPS, [0, -1, 0, 1], [0, -1, 0, 1], [2, 1, 0, 1], [2, 3, 1, 2]],
	["repetition", Profile.STEPS, [0, 0, 1, 2], [0, 0, 1, 2], [2, 2, 3, 4], [3, 2, 1, 0]],
	["variation", Profile.STEPS, [2, 1, 2, 3], [2, 1, 2, 4], [3, 2, 1, 2], [3, 1, 2, 2]],
	["third-and-return", Profile.STEPS, [0, 2, 1, 0], [1, 3, 2, 1], [2, 4, 3, 2], [1, 2, 1, 0]],
	["reversal", Profile.STEPS, [4, 3, 2, 3], [4, 3, 4, 2], [3, 4, 3, 2], [3, 2, 3, 4]],
	["cadence", Profile.STEPS, [2, 3, 2, 1], [0, 1, 0, 1], [2, 3, 2, 1], [0, -1, 0, 0]],
	["sequence-up", Profile.STEPS, [0, 1, 1, 2], &"up", [2, 3, 3, 4], [3, 2, 1, 0]],
	["sequence-down", Profile.STEPS, [4, 2, 3, 2], &"down", [2, 0, 1, 0], [1, 2, 1, 0]],
	["fourth-and-return", Profile.MOTIFS, [0, 3, 2, 1], [1, 4, 3, 2], [2, 5, 4, 3], [2, 1, 0, 0]],
	["fifth-and-return", Profile.MOTIFS, [0, 4, 3, 2], [0, 4, 3, 2], [3, 7, 6, 5], [4, 3, 2, 2]],
	["octave-arch", Profile.MOTIFS, [-1, 3, 4, 5], [6, 5, 4, 3], [2, 1, 2, 3], [4, 2, 1, 0]],
	["answering-fourths", Profile.MOTIFS, [4, 1, 2, 3], [5, 2, 3, 4], [2, -1, 0, 1], [2, 3, 1, 0]],
	["widened-variation", Profile.MOTIFS, [2, 4, 3, 2], [2, 5, 4, 2], [2, 6, 5, 4], [3, 4, 3, 4]],
	["sixth-and-return", Profile.LEAPS, [0, 5, 4, 3], [2, 7, 6, 5], [4, 9, 8, 7], [5, 6, 5, 4]],
	["seventh-and-return", Profile.LEAPS, [1, 7, 6, 5], [0, 6, 5, 4], [3, 9, 8, 7], [4, 3, 1, 2]],
	["octave-and-return", Profile.LEAPS, [0, 7, 6, 5], [4, 9, 8, 7], [0, 7, 6, 5], [4, 2, 1, 0]],
	["falling-octave", Profile.LEAPS, [7, 0, 1, 2], [9, 2, 3, 4], [8, 1, 2, 3], [4, 3, 2, 2]],
	["register-echo", Profile.LEAPS, [0, 1, 2, 2], [7, 8, 9, 9], [7, 6, 5, 4], [7, 6, 5, 4]],
	["wide-octave-arch", Profile.LEAPS, [3, 10, 11, 12], [13, 12, 11, 10], [11, 10, 9, 8], [9, 8, 7, 7]],
	["ninth-and-return", Profile.COMPLEX, [0, 8, 7, 6], [1, 9, 8, 7], [2, 10, 9, 8], [7, 5, 6, 7]],
	["tenth-and-return", Profile.COMPLEX, [0, 9, 8, 7], [0, 9, 8, 7], [5, 6, 7, 8], [7, 6, 8, 9]],
	["falling-tenth", Profile.COMPLEX, [9, 0, 1, 2], [9, 0, 1, 2], [10, 1, 2, 3], [4, 2, 1, 0]],
	["wide-arch", Profile.COMPLEX, [0, 9, 10, 11], [12, 13, 12, 11], [10, 9, 8, 7], [8, 7, 8, 7]],
	["two-register-variation", Profile.COMPLEX, [2, 1, 2, 3], [9, 8, 9, 10], [11, 12, 13, 11], [12, 11, 10, 9]],
]


class Configuration:
	var profile := Profile.STEPS
	var leap := Leap.THIRD
	var ledger := 0
	var signature := 0
	var minor := false
	var clef := Notes.Clef.TREBLE

	func select_profile(value: Profile) -> void:
		profile = value
		leap = value as Leap
		ledger = value

	func key() -> Theory.Tonality:
		var major := Theory.major_by_signature(signature)
		return major.relative_minor() if minor else major


class Placement:
	var template: int
	var tonic: int
	var degrees: PackedInt32Array

	func _init(template_index: int, tonic_midi: int, phrase_degrees: PackedInt32Array) -> void:
		template = template_index
		tonic = tonic_midi
		degrees = phrase_degrees


var _key: Theory.Tonality
var _clef: Notes.Clef
var _catalog: Dictionary[int, Dictionary] = {}
var _preferred: Dictionary[int, Array] = {}
var _rng := RandomNumberGenerator.new()
var _length_bag: Array[int] = []
var _template_bags: Dictionary[Vector2i, Array] = {}
var _previous: Placement
var _previous_length := 0
var _draw := 0


func _init(config: Configuration, rng: RandomNumberGenerator = null) -> void:
	if rng != null:
		_rng = rng
	else:
		_rng.randomize()
	_clef = config.clef
	if (config.profile not in Profile.values() or config.leap not in Leap.values()
			or config.ledger not in range(4) or absi(config.signature) > 7 or _clef not in Notes.Clef.values()):
		return
	_key = config.key()
	for bars: int in BAR_COUNTS:
		var by_template: Dictionary[int, Array] = {}
		var preferred: Array[int] = []
		var preferred_tier := -1
		for index in range(TEMPLATES.size()):
			var tier: int = TEMPLATES[index][1]
			if tier > maxi(config.profile, config.leap):
				continue
			var degrees := template_degrees(index, bars)
			var placements := _placements(index, degrees, config)
			if placements.is_empty():
				continue
			by_template[index] = placements
			if tier > preferred_tier:
				preferred.clear()
				preferred_tier = tier
			if tier == preferred_tier:
				preferred.append(index)
		if not by_template.is_empty():
			_catalog[bars] = by_template
			_preferred[bars] = preferred


func can_start() -> bool:
	return not _catalog.is_empty()


func next() -> Exercises.Exercise:
	if not can_start():
		return null
	if _length_bag.is_empty():
		_length_bag = _catalog.keys()
		_shuffle(_length_bag)
		if _length_bag.size() > 1 and _length_bag.back() == _previous_length:
			_length_bag.push_front(_length_bag.pop_back())
	var bars: int = _length_bag.pop_back()
	_previous_length = bars
	var choices := _catalog[bars]
	var focused := _draw % 3 != 2 and _preferred[bars].size() < choices.size()
	_draw += 1
	var group := Vector2i(bars, int(focused))
	if not _template_bags.has(group) or _template_bags[group].is_empty():
		var bag: Array = _preferred[bars].duplicate() if focused else choices.keys()
		_shuffle(bag)
		_template_bags[group] = bag
	var bag := _template_bags[group]
	if bag.size() > 1 and _previous != null and bag.back() == _previous.template:
		bag.push_front(bag.pop_back())
	var index: int = bag.pop_back()
	if _previous != null and bars * 4 == _previous.degrees.size() and index == _previous.template and choices.size() > 1:
		var alternatives := choices.keys()
		alternatives.erase(index)
		index = alternatives[_rng.randi_range(0, alternatives.size() - 1)]
	var placements: Array = choices[index]
	var slot := _rng.randi_range(0, placements.size() - 1)
	if placements.size() > 1 and placements[slot] == _previous:
		slot = (slot + 1) % placements.size()
	_previous = placements[slot]
	return _exercise(_previous)


func _shuffle(bag: Array) -> void:
	for index in range(bag.size() - 1, 0, -1):
		var other := _rng.randi_range(0, index)
		var value: int = bag[index]
		bag[index] = bag[other]
		bag[other] = value


static func template_degrees(index: int, bars: int) -> PackedInt32Array:
	var form: Array = TEMPLATES[index]
	var degrees := PackedInt32Array(form[2])
	for bar in range(3, bars + 1):
		if form[bar] is StringName:
			var shift := 1 if form[bar] == &"up" else -1
			for degree: int in form[2]:
				degrees.append(degree + shift)
		else:
			degrees.append_array(PackedInt32Array(form[bar]))
	degrees.append_array(PackedInt32Array(form[5]))
	return degrees


func _placements(index: int, degrees: PackedInt32Array, config: Configuration) -> Array[Placement]:
	var placements: Array[Placement] = []
	var lowest := degrees[0]
	var highest := lowest
	var previous := lowest
	for degree in degrees:
		if absi(degree - previous) > LEAP_STEPS[config.leap]:
			return placements
		lowest = mini(lowest, degree)
		highest = maxi(highest, degree)
		previous = degree
	var bottom := _key.semitones_at(lowest)
	var top := _key.semitones_at(highest)
	if ((config.profile < SPAN_STEPS.size() and highest - lowest > SPAN_STEPS[config.profile])
			or top - bottom > SPAN_SEMITONES[config.profile]):
		return placements
	var first := Exercises.first_midi(_clef)
	var lowest_tonic := first - bottom
	var start := lowest_tonic + posmod(_key.pitch_class(0) - lowest_tonic, 12)
	for tonic in range(start, first + Exercises.KEYBOARD_SIZE - top, 12):
		var low_note := _note(tonic, lowest)
		var high_note := _note(tonic, highest)
		# Written pitches are monotonic in degree, so the two extremes bound all ledger usage.
		if (Notes.ledger_steps(low_note.staff_step(_clef)).size() <= config.ledger
				and Notes.ledger_steps(high_note.staff_step(_clef)).size() <= config.ledger):
			placements.append(Placement.new(index, tonic, degrees))
	return placements


func _note(tonic: int, degree: int) -> Exercises.SpelledNote:
	return Exercises.SpelledNote.new(tonic + _key.semitones_at(degree), _key.letter_at(degree))


func _exercise(placement: Placement) -> Exercises.Exercise:
	var exercise := Exercises.Exercise.new(Exercises.Kind.PHRASE, Exercises.Difficulty.BEGINNER,
		placement.degrees.size(), _clef)
	exercise.study = Exercises.Study.MELODIC_READING
	exercise.key_name = _key.dual_name()
	exercise.tonic_letter = _key.tonic_letter
	exercise.key_signature = _key.signature
	exercise.natural_minor = _key.minor
	exercise.template_id = TEMPLATES[placement.template][0]
	for start in range(0, placement.degrees.size(), 4):
		var measure := Exercises.Measure.new()
		exercise.measures.append(measure)
		for beat in range(4):
			exercise.add_event(measure, Exercises.QUARTER, [_note(placement.tonic, placement.degrees[start + beat])])
	assert(Exercises.is_valid(exercise))
	return exercise
