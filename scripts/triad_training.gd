extends RefCounted

const Event := preload("res://scripts/musical_event.gd")
const AnswerPolicy := preload("res://scripts/answer_policy.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const Chords := preload("res://scripts/chords.gd")
const ChordBag := preload("res://scripts/chord_bag.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")

enum Mode { KEYS, RECOGNITION, CONSTRUCTION, INVERSIONS }
enum Result { IGNORED, WRONG, ACCEPTED, COMPLETE }

const MODE_NAMES := ["Найди клавиши", "Узнай трезвучие", "Построй трезвучие", "Обращения"]
const ALL_TONES := 0b111
const BASS_ROLES := ["основной тон", "терция", "квинта"]

static var _catalog := Chords.enabled_chords(Chords.ALL_GROUPS)


class Configuration:
	var mode := Mode.KEYS
	var mixed_chords := false
	var chord_symbol := "C"
	var clef := Notes.Clef.TREBLE


class Question:
	var chord: Chords.Triad
	var pitches: Array[Exercises.SpelledNote] = []
	var position: Arpeggios.Position
	var choices: Array[String] = []
	var correct_index := -1

	func _init(triad: Chords.Triad, voicing: Array[Exercises.SpelledNote]) -> void:
		chord = triad
		pitches = voicing
		position = chord.pitches.find(posmod(pitches[0].midi, Chords.PITCH_CLASSES)) as Arpeggios.Position

	func midi_pitches() -> Array[int]:
		return [pitches[0].midi, pitches[1].midi, pitches[2].midi]

	func written_pitches() -> String:
		var names := PackedStringArray()
		for pitch in pitches:
			names.append(pitch.written_name())
		return "–".join(names)

	func feedback(mode: Mode) -> String:
		if mode == Mode.INVERSIONS:
			return "%s · %s\nВнизу — %s (%s)" % [
				Arpeggios.POSITION_NAMES[position], written_pitches(), BASS_ROLES[position], pitches[0].written_name()]
		var minor := chord.symbol.ends_with("m")
		var intervals := "Малая терция + большая терция" if minor else "Большая терция + малая терция"
		var names := Arpeggios.note_names(chord)
		if mode == Mode.CONSTRUCTION:
			return "%s\n%s" % [names, intervals]
		return "%s\n%s\n%s" % [Arpeggios.chord_name(chord), names, intervals]


var mode: Mode
var clef: Notes.Clef
var keyboard_base: int
var question: Question
var complete := false
var accepted_tones := 0
var _fixed_chord: Chords.Triad
var _pool: Array[Chords.Triad]
var _chords := ChordBag.new()
var _positions := Arpeggios.FigureBag.new()


func _init(config: Configuration, groups: int) -> void:
	mode = config.mode
	clef = config.clef
	keyboard_base = Exercises.first_midi(clef)
	_pool = Chords.enabled_chords(groups)
	_chords.use_groups(groups)
	if mode != Mode.RECOGNITION and not config.mixed_chords:
		_fixed_chord = Arpeggios.chord_by_symbol(config.chord_symbol)
	next_question()


func next_question() -> void:
	var chord := _fixed_chord if _fixed_chord != null else _chords.next()
	var position := _positions.next() as Arpeggios.Position if mode == Mode.INVERSIONS else Arpeggios.Position.ROOT
	question = build_question(chord, position, clef)
	if mode == Mode.RECOGNITION:
		question.choices = _recognition_choices(chord)
		question.correct_index = question.choices.find(symbol(chord))
	elif mode == Mode.INVERSIONS:
		question.choices.assign(Arpeggios.POSITION_NAMES.slice(0, 3))
		question.correct_index = question.position
	complete = false
	accepted_tones = 0


static func build_question(chord: Chords.Triad, position: Arpeggios.Position, notation_clef: Notes.Clef) -> Question:
	var first := Exercises.first_midi(notation_clef)
	for shift in [-Chords.PITCH_CLASSES, 0, Chords.PITCH_CLASSES]:
		var notes := Arpeggios.spelled_voicing(chord, position, first + shift)
		if notes[0].midi >= first and notes[2].midi < first + Exercises.KEYBOARD_SIZE:
			return Question.new(chord, notes)
	return null


static func symbol(chord: Chords.Triad) -> String:
	return Arpeggios.root_name(chord) + ("m" if chord.symbol.ends_with("m") else "")


func _recognition_choices(chord: Chords.Triad) -> Array[String]:
	var opposite := Arpeggios.chord_by_root(chord.root, not chord.symbol.ends_with("m"))
	var choices: Array[String] = [symbol(chord), symbol(opposite)]
	# Include another enabled question whenever possible, even for the two-chord pool.
	choices.append(symbol(_related_chord(chord, _pool, choices)))
	choices.append(symbol(_related_chord(chord, _catalog, choices)))
	choices.shuffle()
	return choices


static func _related_chord(chord: Chords.Triad, candidates: Array[Chords.Triad], excluded: Array[String]) -> Chords.Triad:
	var related: Chords.Triad
	var best := -1.0
	for candidate in candidates:
		if symbol(candidate) in excluded:
			continue
		var shared_tones := 0
		for pitch in candidate.pitches:
			shared_tones += int(pitch in chord.pitches)
		var near_root := posmod(candidate.root - chord.root, Chords.PITCH_CLASSES) in [1, 2, 10, 11]
		var score := 2.0 * shared_tones + float(near_root) + randf() * 1.5
		if score > best:
			best = score
			related = candidate
	return related


func answer(index: int) -> Result:
	if complete or index < 0 or index >= question.choices.size():
		return Result.IGNORED
	complete = index == question.correct_index
	return Result.COMPLETE if complete else Result.WRONG


func press_pitch(midi: int) -> Result:
	return press_event(Event.new(midi))


func press_event(event: Event) -> Result:
	if mode != Mode.CONSTRUCTION or complete:
		return Result.IGNORED
	var pitches := question.midi_pitches()
	for tone in range(pitches.size()):
		if not AnswerPolicy.exact_pitch(event, pitches[tone]):
			continue
		if tone == 0 or accepted_tones & (1 << tone):
			return Result.IGNORED
		accepted_tones |= 1 << tone
		complete = accepted_tones == (ALL_TONES ^ 1)
		return Result.COMPLETE if complete else Result.ACCEPTED
	return Result.WRONG


func visible_tones() -> int:
	return (1 | accepted_tones) if mode == Mode.CONSTRUCTION else ALL_TONES
