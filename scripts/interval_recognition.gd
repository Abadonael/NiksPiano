extends RefCounted

const Event := preload("res://scripts/musical_event.gd")
const AnswerPolicy := preload("res://scripts/answer_policy.gd")
const Notes := preload("res://scripts/notes.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")

enum Mode { RECOGNITION, CONSTRUCTION }
enum Quality { INVALID, MAJOR, MINOR, PERFECT }
enum Result { IGNORED, WRONG, COMPLETE }

const MODE_NAMES := ["Узнай интервал", "Построй интервал"]
const NUMBERS: Array[int] = [2, 3, 4, 5, 6, 7, 8]
const DEFAULT_NUMBERS: Array[int] = [2, 3, 4, 5]
const NUMBER_NAMES := ["Секунда", "Терция", "Кварта", "Квинта", "Секста", "Септима", "Октава"]
const TARGET_NAMES := ["Секунды", "Терции", "Кварты", "Квинты", "Сексты", "Септимы", "Октавы"]
const PROMPT_NUMBERS := ["секунду", "терцию", "кварту", "квинту", "сексту", "септиму", "октаву"]
const QUALITY_NAMES := ["", "Большая", "Малая", "Чистая"]
const PROMPT_QUALITIES := ["", "большую", "малую", "чистую"]
const MAJOR_OR_PERFECT_SEMITONES := [2, 4, 5, 7, 9, 11, 12]
const STAFF_MIN := -2
const STAFF_MAX := 10


class Configuration:
	var mode := Mode.RECOGNITION
	var exact_identification := false
	var selected_numbers: Array[int] = DEFAULT_NUMBERS.duplicate()
	var clef := Notes.Clef.TREBLE

	func set_selection(selection: Array) -> void:
		var retained: Array[int] = []
		for number in NUMBERS:
			if selection.has(number):
				retained.append(number)
		selected_numbers = DEFAULT_NUMBERS.duplicate() if retained.is_empty() else retained

	func toggle_number(number: int) -> void:
		if number not in NUMBERS:
			return
		if number not in selected_numbers:
			selected_numbers.append(number)
			selected_numbers.sort()
		elif selected_numbers.size() > 1:
			selected_numbers.erase(number)


class Question:
	var pitches: Array[Exercises.SpelledNote]
	var number: int
	var quality: Quality

	func _init(lower: Exercises.SpelledNote, upper: Exercises.SpelledNote, identity: Vector2i) -> void:
		pitches = [lower, upper]
		number = identity.x
		quality = identity.y as Quality

	func full_name() -> String:
		return name_for(Vector2i(number, quality))

	static func name_for(identity: Vector2i) -> String:
		return "%s %s" % [QUALITY_NAMES[identity.y], NUMBER_NAMES[identity.x - 2].to_lower()]

	func written_pair() -> String:
		return "%s–%s" % [pitches[0].written_name(), pitches[1].written_name()]

	func midi_pitches() -> Array[int]:
		return [pitches[0].midi, pitches[1].midi]


class ShuffleBag:
	var _source: Array
	var _remaining: Array = []
	var _previous: Variant

	func _init(source: Array) -> void:
		assert(not source.is_empty())
		_source = source

	func draw() -> Variant:
		if _remaining.is_empty():
			_remaining = _source.duplicate()
			_remaining.shuffle()
			if _remaining.size() > 1 and _remaining.back() == _previous:
				_remaining.push_front(_remaining.pop_back())
		_previous = _remaining.pop_back()
		return _previous


class Examples:
	var _natural: ShuffleBag
	var _altered: ShuffleBag
	var _draws := 0

	func _init(natural: Array, altered: Array) -> void:
		_natural = ShuffleBag.new(natural)
		if not altered.is_empty():
			_altered = ShuffleBag.new(altered)

	func draw() -> Question:
		_draws += 1
		return _altered.draw() if _altered != null and _draws % 3 == 0 else _natural.draw()


var question: Question
var complete: bool
var clef: Notes.Clef
var mode: Mode
var keyboard_base: int
var exact_identification: bool
var _number_bag: ShuffleBag
var _qualities: Dictionary[int, ShuffleBag] = {}
var _examples: Dictionary[Vector2i, Examples] = {}
var _identities: Array[Vector2i] = []
var _choices: Array[String] = []
var _correct_index: int


func _init(config: Configuration) -> void:
	clef = config.clef
	mode = config.mode
	keyboard_base = Exercises.first_midi(clef)
	exact_identification = config.exact_identification
	for number in NUMBERS:
		for quality in qualities_for(number):
			_identities.append(Vector2i(number, quality))
	_number_bag = ShuffleBag.new(config.selected_numbers.duplicate())
	_build_examples(config.selected_numbers)
	next_question()


static func is_perfect_number(number: int) -> bool:
	return number in [4, 5, 8]


static func qualities_for(number: int) -> Array[Quality]:
	if is_perfect_number(number):
		return [Quality.PERFECT]
	return [Quality.MAJOR, Quality.MINOR]


static func classify(lower: Exercises.SpelledNote, upper: Exercises.SpelledNote) -> Vector2i:
	var number := (upper.octave - lower.octave) * Notes.KEY_COUNT + upper.letter - lower.letter + 1
	if number < 2 or number > 8:
		return Vector2i.ZERO
	var delta := upper.midi - lower.midi - int(MAJOR_OR_PERFECT_SEMITONES[number - 2])
	if is_perfect_number(number):
		return Vector2i(number, Quality.PERFECT) if delta == 0 else Vector2i.ZERO
	if delta == 0:
		return Vector2i(number, Quality.MAJOR)
	return Vector2i(number, Quality.MINOR) if delta == -1 else Vector2i.ZERO


func _build_examples(selected: Array[int]) -> void:
	var natural: Dictionary[Vector2i, Array] = {}
	var altered: Dictionary[Vector2i, Array] = {}
	for number in selected:
		var qualities := qualities_for(number)
		_qualities[number] = ShuffleBag.new(qualities)
		for quality in qualities:
			var identity := Vector2i(number, quality)
			natural[identity] = []
			altered[identity] = []
	# Use the approved staff span for recognition and the fixed two-octave keyboard for construction.
	var construction := mode == Mode.CONSTRUCTION
	var bottom_letter := 4 * Notes.KEY_COUNT + 2 if clef == Notes.Clef.TREBLE else 2 * Notes.KEY_COUNT + 4
	var first := (floori(keyboard_base / 12.0) - 1) * Notes.KEY_COUNT if construction else bottom_letter + STAFF_MIN
	var last := first + 2 * Notes.KEY_COUNT - 1 if construction else bottom_letter + STAFF_MAX
	for number in selected:
		var offset := number - 1
		for position in range(first, last - offset + 1):
			_add_example(position, position + offset, 0, 0, natural)
			if exact_identification:
				for sign in [-1, 1]:
					_add_example(position, position + offset, 0, sign, altered)
					if not construction:
						_add_example(position, position + offset, sign, 0, altered)
	for identity in natural:
		_examples[identity] = Examples.new(natural[identity], altered[identity])


func _add_example(lower_position: int, upper_position: int, lower_sign: int, upper_sign: int,
		pools: Dictionary[Vector2i, Array]) -> void:
	var lower := _spell(lower_position, lower_sign)
	var upper := _spell(upper_position, upper_sign)
	if mode == Mode.CONSTRUCTION and (lower.midi < keyboard_base or upper.midi >= keyboard_base + Exercises.KEYBOARD_SIZE):
		return
	var identity := classify(lower, upper)
	if identity != Vector2i.ZERO:
		pools[identity].append(Question.new(lower, upper, identity))


static func _spell(position: int, accidental: int) -> Exercises.SpelledNote:
	var octave := floori(float(position) / Notes.KEY_COUNT)
	var letter := posmod(position, Notes.KEY_COUNT)
	return Exercises.SpelledNote.new(Notes.midi_for(octave, letter) + accidental, letter)


func next_question() -> void:
	complete = false
	var number: int = _number_bag.draw()
	var quality: int = _qualities[number].draw()
	var identity := Vector2i(number, quality)
	question = _examples[identity].draw()
	_choices.clear()
	if mode == Mode.RECOGNITION:
		_build_choices(identity)


func _build_choices(identity: Vector2i) -> void:
	if not exact_identification:
		_choices.assign(NUMBER_NAMES)
		_correct_index = identity.x - 2
		return

	var choices: Array[Vector2i] = [identity]
	var nearby: Array[Vector2i] = []
	var other: Array[Vector2i] = []
	for candidate in _identities:
		if candidate == identity:
			continue
		if candidate.x == identity.x:
			choices.append(candidate)
		elif absi(candidate.x - identity.x) <= 1:
			nearby.append(candidate)
		else:
			other.append(candidate)
	nearby.shuffle()
	other.shuffle()
	nearby.append_array(other)
	choices.append_array(nearby.slice(0, 4 - choices.size()))
	choices.shuffle()
	_correct_index = choices.find(identity)
	for choice in choices:
		_choices.append(Question.name_for(choice))


func prompt() -> String:
	if mode == Mode.RECOGNITION:
		return "Какой это интервал?"
	var number: String = PROMPT_NUMBERS[question.number - 2]
	var specification := "%s %s" % [PROMPT_QUALITIES[question.quality], number] if exact_identification else number
	return "Построй %s вверх" % specification


func choices() -> Array[String]:
	return _choices


func answer(index: int) -> Result:
	if complete or mode != Mode.RECOGNITION or index not in range(_choices.size()):
		return Result.IGNORED
	return _check_answer(index == _correct_index)


func press_pitch(midi: int) -> Result:
	return press_event(Event.new(midi))


func press_event(event: Event) -> Result:
	if complete or mode != Mode.CONSTRUCTION:
		return Result.IGNORED
	if event.source == Event.Source.TOUCH and (event.midi_note < keyboard_base
			or event.midi_note >= keyboard_base + Exercises.KEYBOARD_SIZE):
		return Result.IGNORED
	return _check_answer(AnswerPolicy.exact_pitch(event, question.pitches[1].midi))


func _check_answer(correct: bool) -> Result:
	complete = correct
	return Result.COMPLETE if correct else Result.WRONG
