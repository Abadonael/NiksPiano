extends RefCounted

const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Theory := preload("res://scripts/key_theory.gd")
const Chords := preload("res://scripts/chords.gd")
const KeyReading := preload("res://scripts/key_signature_reading.gd")

enum Mode { ORDER, SCALE, READING }

const QUESTION := "Какой следующий знак?"

var clef: Notes.Clef
var mode: Mode
var order_limit: int
var major_signature: int
var _prefixes: Array[int] = []
var _previous_prefix := -1
var _descending := false
var _reading: KeyReading


func _init(notation_clef: Notes.Clef, study_mode: Mode, limit: int, signature: int,
		approach := KeyReading.Approach.REINFORCEMENT) -> void:
	clef = notation_clef
	mode = study_mode
	order_limit = limit
	major_signature = signature
	if mode == Mode.READING:
		_reading = KeyReading.new(clef, Theory.major_by_signature(signature), approach)


func next() -> Exercises.Exercise:
	if mode == Mode.READING:
		return _reading.next()
	if mode == Mode.ORDER:
		if _prefixes.is_empty():
			_prefixes.assign(range(absi(order_limit)))
			_prefixes.shuffle()
			if _prefixes.back() == _previous_prefix:
				_prefixes.push_front(_prefixes.pop_back())
		_previous_prefix = _prefixes.pop_back()
		return order_question(signi(order_limit), _previous_prefix, clef)
	var exercise := major_scale(major_signature, clef, _descending)
	_descending = not _descending
	return exercise


static func order_question(direction: int, prefix: int, notation_clef: Notes.Clef) -> Exercises.Exercise:
	var exercise := Exercises.Exercise.new(Exercises.Kind.KEY_SIGNATURES, Exercises.Difficulty.BEGINNER, 1, notation_clef)
	exercise.study = Exercises.Study.SIGN_ORDER
	exercise.key_signature = prefix * direction
	var letter: int = Theory.Tonality.signature_order(direction)[prefix]
	var low := Exercises.first_midi(notation_clef)
	var pitch_class := posmod(Chords.WHITE_PITCHES[letter] + direction, 12)
	exercise.notes.append(Exercises.SpelledNote.new(low + pitch_class, letter))
	exercise.attack_count = 1
	return exercise


static func order_answer(note: Exercises.SpelledNote) -> String:
	var written := Theory.Tonality.spell(note.letter, note.accidental)
	var white_letter := Chords.WHITE_PITCHES.find(posmod(note.midi, 12))
	return "%s = %s" % [written, Notes.LETTERS[white_letter]] if white_letter >= 0 else written


static func major_scale(signature: int, notation_clef: Notes.Clef, descending: bool) -> Exercises.Exercise:
	var key := Theory.major_by_signature(signature)
	var exercise := Exercises.Exercise.new(Exercises.Kind.KEY_SIGNATURES, Exercises.Difficulty.BEGINNER, 8, notation_clef)
	exercise.study = Exercises.Study.SCALE
	exercise.key_signature = key.signature
	exercise.tonic_letter = key.tonic_letter
	exercise.key_name = key.russian_name()
	exercise.template_id = "descending" if descending else "ascending"
	# The tonic in the lower sounding octave leaves room for the entire written scale.
	var tonic := Exercises.first_midi(notation_clef) + key.pitch_class(0)
	for index in range(8):
		if index % 4 == 0:
			exercise.measures.append(Exercises.Measure.new())
		var degree := 7 - index if descending else index
		var note := Exercises.SpelledNote.new(tonic + key.semitones_at(degree), key.letter_at(degree))
		exercise.add_event(exercise.measures.back(), Exercises.QUARTER, [note])
	return exercise
