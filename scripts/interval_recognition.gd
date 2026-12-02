extends RefCounted

const Notes := preload("res://scripts/notes.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")

enum Profile { CLOSE, THROUGH_FIFTH, THROUGH_OCTAVE, EXACT }
enum Quality { INVALID, MAJOR, MINOR, PERFECT }
enum Stage { NUMBER, QUALITY, RECOGNITION, COMPLETE }
enum Result { IGNORED, WRONG, QUALITY_REQUIRED, COMPLETE }

const PROFILE_NAMES := ["Близкие", "До квинты", "До октавы", "Точное определение"]
const PROFILE_DETAILS := ["Секунды и терции", "Секунды, терции, кварты и квинты", "Секунды — октавы",
	"Секунды — октавы · номер и вид интервала"]
const MAX_NUMBERS := [3, 5, 8, 8]
const NUMBER_NAMES := ["Секунда", "Терция", "Кварта", "Квинта", "Секста", "Септима", "Октава"]
const FOCUS_NAMES := ["Секунды", "Терции", "Кварты", "Квинты", "Сексты", "Септимы", "Октавы"]
const QUALITY_NAMES := ["", "Большая", "Малая", "Чистая"]
const MAJOR_OR_PERFECT_SEMITONES := [2, 4, 5, 7, 9, 11, 12]
const STAFF_MIN := -2
const STAFF_MAX := 10
const ALL_INTERVALS := 0


class Configuration:
	var profile := Profile.CLOSE
	var focus := ALL_INTERVALS
	var clef := Notes.Clef.TREBLE

	func select_profile(value: Profile) -> void:
		profile = value
		if focus != ALL_INTERVALS and focus not in numbers():
			focus = ALL_INTERVALS

	func numbers() -> Array[int]:
		var values: Array[int] = []
		values.assign(range(2, MAX_NUMBERS[profile] + 1))
		return values


class Question:
	var pitches: Array[Exercises.SpelledNote]
	var number: int
	var quality: Quality

	func _init(lower: Exercises.SpelledNote, upper: Exercises.SpelledNote, identity: Vector2i) -> void:
		pitches = [lower, upper]
		number = identity.x
		quality = identity.y as Quality

	func full_name() -> String:
		return "%s %s" % [QUALITY_NAMES[quality], NUMBER_NAMES[number - 2].to_lower()]

	func midi_pitches() -> Array[int]:
		return [pitches[0].midi, pitches[1].midi]


class ShuffleBag:
	var _source: Array
	var _remaining: Array = []
	var _previous: Variant

	func _init(source: Array) -> void:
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
var stage: Stage
var clef: Notes.Clef
var _profile: Profile
var _focus: int
var _numbers: Array[int]
var _number_bag: ShuffleBag
var _recognition_bag: ShuffleBag
var _qualities: Dictionary[int, ShuffleBag] = {}
var _examples: Dictionary[Vector2i, Examples] = {}
var _first_stage: Stage


func _init(config: Configuration) -> void:
	clef = config.clef
	_profile = config.profile
	_numbers = config.numbers()
	_focus = config.focus if config.focus in _numbers else ALL_INTERVALS
	var numbers_to_draw := _numbers.duplicate()
	if _focus != ALL_INTERVALS:
		if _profile == Profile.EXACT and not is_perfect_number(_focus):
			_first_stage = Stage.QUALITY
		else:
			_first_stage = Stage.RECOGNITION
			_recognition_bag = ShuffleBag.new([true, false])
			numbers_to_draw.erase(_focus)
	_number_bag = ShuffleBag.new(numbers_to_draw)
	_build_examples()
	next_question()


static func is_perfect_number(number: int) -> bool:
	return number in [4, 5, 8]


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


func _build_examples() -> void:
	var natural: Dictionary[Vector2i, Array] = {}
	var altered: Dictionary[Vector2i, Array] = {}
	for number in _numbers:
		var qualities := [Quality.PERFECT] if is_perfect_number(number) else [Quality.MAJOR, Quality.MINOR]
		_qualities[number] = ShuffleBag.new(qualities)
		for quality: Quality in qualities:
			var identity := Vector2i(number, quality)
			natural[identity] = []
			altered[identity] = []
	# C4–A5 in treble and E2–C4 in bass. The endpoints need one ledger line.
	var bottom_letter := 4 * Notes.KEY_COUNT + 2 if clef == Notes.Clef.TREBLE else 2 * Notes.KEY_COUNT + 4
	for number in _numbers:
		var offset := number - 1
		for lower_step in range(STAFF_MIN, STAFF_MAX - offset + 1):
			var position := bottom_letter + lower_step
			_add_example(position, position + offset, 0, 0, natural)
			if _profile == Profile.EXACT:
				for sign in [-1, 1]:
					_add_example(position, position + offset, sign, 0, altered)
					_add_example(position, position + offset, 0, sign, altered)
	for identity in natural:
		assert(not natural[identity].is_empty())
		_examples[identity] = Examples.new(natural[identity], altered[identity])


static func _add_example(lower_position: int, upper_position: int, lower_sign: int, upper_sign: int,
		pools: Dictionary[Vector2i, Array]) -> void:
	var lower := _spell(lower_position, lower_sign)
	var upper := _spell(upper_position, upper_sign)
	var identity := classify(lower, upper)
	if identity != Vector2i.ZERO:
		pools[identity].append(Question.new(lower, upper, identity))


static func _spell(position: int, accidental: int) -> Exercises.SpelledNote:
	var octave := floori(float(position) / Notes.KEY_COUNT)
	var letter := posmod(position, Notes.KEY_COUNT)
	return Exercises.SpelledNote.new(Notes.midi_for(octave, letter) + accidental, letter)


func next_question() -> void:
	stage = _first_stage
	var number := _focus
	if stage == Stage.NUMBER or (stage == Stage.RECOGNITION and not _recognition_bag.draw()):
		number = _number_bag.draw()
	var quality: int = _qualities[number].draw()
	question = _examples[Vector2i(number, quality)].draw()


func prompt() -> String:
	match stage:
		Stage.QUALITY: return "Какого вида интервал?"
		Stage.RECOGNITION: return "Это %s?" % NUMBER_NAMES[_focus - 2].to_lower()
		_: return "Какой это интервал?"


func choices() -> Array[String]:
	var labels: Array[String] = []
	match stage:
		Stage.NUMBER:
			for number in _numbers:
				labels.append(NUMBER_NAMES[number - 2])
		Stage.QUALITY:
			labels.assign(QUALITY_NAMES.slice(Quality.MAJOR, Quality.PERFECT + 1 if _focus == ALL_INTERVALS else Quality.PERFECT))
		Stage.RECOGNITION:
			labels = ["Да", "Нет"]
	return labels


func answer(index: int) -> Result:
	if index < 0 or index >= choices().size():
		return Result.IGNORED
	match stage:
		Stage.NUMBER:
			if _numbers[index] != question.number:
				return Result.WRONG
			if _profile == Profile.EXACT:
				stage = Stage.QUALITY
				return Result.QUALITY_REQUIRED
		Stage.QUALITY:
			if index + Quality.MAJOR != question.quality:
				return Result.WRONG
		Stage.RECOGNITION:
			if (index == 0) != (question.number == _focus):
				return Result.WRONG
	stage = Stage.COMPLETE
	return Result.COMPLETE
