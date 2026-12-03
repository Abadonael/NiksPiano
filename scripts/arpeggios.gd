extends RefCounted

const Chords := preload("res://scripts/chords.gd")
const ChordBag := preload("res://scripts/chord_bag.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Theory := preload("res://scripts/key_theory.gd")

enum Position { ROOT, FIRST, SECOND, ALL }
enum Movement { UP, DOWN, UP_DOWN, MIXED }

const POSITION_NAMES := ["Основной вид", "1-е обращение", "2-е обращение", "Все"]
const MOVEMENT_NAMES := ["Вверх", "Вниз", "Вверх-вниз", "Смешанное"]
const CHORD_MODES := ["Один выбранный", "Смешанные"]

static var _catalog := Chords.enabled_chords(Chords.ALL_GROUPS)


class Configuration:
	var chord_symbol := "C"
	var position := Position.ROOT
	var movement := Movement.UP_DOWN
	var mixed_chords := false
	var clef := Notes.Clef.TREBLE

	func copy() -> Configuration:
		var config := Configuration.new()
		config.chord_symbol = chord_symbol
		config.position = position
		config.movement = movement
		config.mixed_chords = mixed_chords
		config.clef = clef
		return config


class Figure extends Exercises.Exercise:
	var chord: Chords.Triad
	var position: Position
	var movement: Movement

	func _init(triad: Chords.Triad, inversion: Position, direction: Movement, notation_clef: Notes.Clef) -> void:
		super(Exercises.Kind.ARPEGGIO, Exercises.Difficulty.BEGINNER, 7 if direction == Movement.UP_DOWN else 4, notation_clef)
		chord = triad
		chord_symbol = chord.symbol
		position = inversion
		movement = direction
		template_id = "arpeggio-%d-%d" % [position, movement]


class FigureBag:
	var _remaining: Array[int] = []
	var _previous := -1

	func next() -> int:
		if _remaining.is_empty():
			_remaining.assign([0, 1, 2])
			_remaining.shuffle()
			if _remaining.back() == _previous:
				_remaining.push_front(_remaining.pop_back())
		_previous = _remaining.pop_back()
		return _previous


var _config: Configuration
var _chords := ChordBag.new()
var _positions := FigureBag.new()
var _movements := FigureBag.new()


func _init(config: Configuration) -> void:
	_config = config.copy()
	_chords.use_groups(Chords.ALL_GROUPS)


func next() -> Figure:
	var chord := _chords.next() if _config.mixed_chords else chord_by_symbol(_config.chord_symbol)
	var position := _positions.next() as Position if _config.position == Position.ALL else _config.position
	var movement := _movements.next() as Movement if _config.movement == Movement.MIXED else _config.movement
	return build_figure(chord, position, movement, _config.clef)


static func chord_by_symbol(symbol: String) -> Chords.Triad:
	for chord in _catalog:
		if chord.symbol == symbol:
			return chord
	return null


static func chord_by_root(root: int, minor: bool) -> Chords.Triad:
	for chord in _catalog:
		if chord.root == root and chord.symbol.ends_with("m") == minor:
			return chord
	return null


static func chord_name(chord: Chords.Triad) -> String:
	var letter := _letter_at(chord, 0)
	var root_note := Exercises.SpelledNote.new(chord.root, letter)
	var minor := chord.symbol.ends_with("m")
	var suffix: String = ["-бемоль", "", "-диез"][root_note.accidental + 1]
	return "%s %s · %s%s %s" % [root_name(chord), "minor" if minor else "major",
		Theory.RUSSIAN_LETTERS[letter], suffix, "минор" if minor else "мажор"]


static func root_name(chord: Chords.Triad) -> String:
	return chord.symbol.trim_suffix("m").replace("#", "♯").replace("b", "♭")


static func note_names(chord: Chords.Triad, position := Position.ROOT) -> String:
	var names := PackedStringArray()
	for offset in range(3):
		var tone := (position + offset) % 3
		var note := Exercises.SpelledNote.new(chord.pitches[tone], _letter_at(chord, tone))
		names.append(Theory.Tonality.spell(note.letter, note.accidental))
	return " – ".join(names)


static func build_figure(chord: Chords.Triad, position: Position, movement: Movement, clef: Notes.Clef) -> Figure:
	if chord == null or position not in [Position.ROOT, Position.FIRST, Position.SECOND] \
			or movement not in [Movement.UP, Movement.DOWN, Movement.UP_DOWN]:
		return null
	var first := Exercises.first_midi(clef)
	var end := first + Exercises.KEYBOARD_SIZE
	# Shift the entire voicing by an octave and accept only a placement that fits.
	for shift in range(-Chords.PITCH_CLASSES, Exercises.KEYBOARD_SIZE, Chords.PITCH_CLASSES):
		var tones := spelled_voicing(chord, position, first + shift)
		var bass := tones[0]
		if bass.midi < first or bass.midi + Chords.PITCH_CLASSES >= end:
			continue
		tones.append(Exercises.SpelledNote.new(bass.midi + Chords.PITCH_CLASSES, bass.letter))
		if movement == Movement.DOWN:
			tones.reverse()
		var figure := Figure.new(chord, position, movement, clef)
		var measure := Exercises.Measure.new()
		figure.measures.append(measure)
		for note in tones:
			figure.add_event(measure, Exercises.QUARTER, [note])
		if movement == Movement.UP_DOWN:
			var return_bar := Exercises.Measure.new()
			figure.measures.append(return_bar)
			figure.add_event(return_bar, Exercises.QUARTER, [tones[2]])
			figure.add_event(return_bar, Exercises.QUARTER, [tones[1]])
			figure.add_event(return_bar, Exercises.HALF, [tones[0]])
		assert(Exercises.is_valid(figure))
		return figure
	return null


static func spelled_voicing(chord: Chords.Triad, position: Position, first_octave_c: int) -> Array[Exercises.SpelledNote]:
	var pitches := chord.root_position(first_octave_c)
	for _tone in range(position):
		pitches.append(pitches.pop_front() + Chords.PITCH_CLASSES)
	var tones: Array[Exercises.SpelledNote] = []
	for index in range(pitches.size()):
		tones.append(Exercises.SpelledNote.new(pitches[index], _letter_at(chord, (position + index) % 3)))
	return tones


static func _letter_at(chord: Chords.Triad, tone: int) -> int:
	return (Notes.LETTERS.find(chord.symbol[0]) + 2 * tone) % 7
