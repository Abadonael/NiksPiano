extends RefCounted

const Chords := preload("res://scripts/chords.gd")
const Notes := preload("res://scripts/notes.gd")
const Theory := preload("res://scripts/key_theory.gd")

enum Kind { ARPEGGIO, PHRASE, INTERVAL, FIRST_PHRASES, KEY_SIGNATURES }
enum Study { MELODY, SCALE, TRIAD, SIGN_ORDER, KEY_READING, MELODIC_READING }
enum Difficulty { BEGINNER, INTERMEDIATE, ADVANCED }

const LENGTHS := [4, 8, 12, 16, 24]
const DEFAULT_LENGTH := 4
const FIRST_MIDI := 60
const BASS_FIRST_MIDI := 36
const KEYBOARD_SIZE := 24

# Durations are measured in eighth-note units. Each template fills one 4/4 bar.
const EIGHTH := 1
const QUARTER := 2
const HALF := 4
const WHOLE := 8
const TIME_SIGNATURE := Vector2i(4, 4)
const NO_SIGN := 3

# Diatonic offsets from a movable starting note in the five-note C–G position.
const FIRST_PHRASE_PATTERNS: Dictionary[String, Array] = {
	"ascending": [[0, 1, 2, 3]],
	"descending": [[0, -1, -2, -3]],
	"direction-change": [[0, 1, 2, 1], [0, 1, 0, -1], [0, -1, -2, -1], [0, -1, 0, 1]],
	"repeated-notes": [[0, 0, 1, 2], [0, 1, 1, 2], [0, 0, -1, -2], [0, -1, -1, -2]],
	"small-skip": [[0, 2, 1, 0], [0, -2, -1, 0], [0, 1, 3, 2], [0, -1, -3, -2]],
}
const FIRST_PHRASE_RANGE := 5
const FIRST_PHRASE_LENGTH := 4


class SpelledNote:
	var midi: int
	var letter: int
	var octave: int
	var accidental: int

	func _init(pitch: int, diatonic_letter: int) -> void:
		midi = pitch
		letter = diatonic_letter
		accidental = posmod(midi - Chords.WHITE_PITCHES[letter] + 6, 12) - 6
		octave = floori((midi - accidental) / 12.0) - 1

	func staff_step(clef := Notes.Clef.TREBLE) -> int:
		return Notes.diatonic_step(octave, letter, clef)

	func written_name() -> String:
		return "%s%d" % [Theory.Tonality.spell(letter, accidental), octave]


class Event:
	var duration: int
	var pitches: Array[SpelledNote] = []
	var attack: int

	func _init(units: int, notes: Array[SpelledNote], attack_index: int) -> void:
		duration = units
		pitches = notes
		attack = attack_index


class Measure:
	var events: Array[Event] = []


class Exercise:
	var kind: Kind
	var study := Study.MELODY
	var difficulty: Difficulty
	var selected_length: int
	var clef: Notes.Clef
	var measures: Array[Measure] = []
	var notes: Array[SpelledNote] = []
	var attack_count := 0
	var chord_symbol: String
	var key_name: String
	var tonic_letter := -1
	var natural_minor := false
	var key_signature := 0
	var time_signature := TIME_SIGNATURE
	var template_id: String

	func _init(exercise_kind: Kind, level: Difficulty, length: int, notation_clef: Notes.Clef) -> void:
		kind = exercise_kind
		difficulty = level
		selected_length = length
		clef = notation_clef

	func add_event(measure: Measure, units: int, pitches: Array[SpelledNote]) -> void:
		measure.events.append(Event.new(units, pitches, -1 if pitches.is_empty() else attack_count))
		if not pitches.is_empty():
			attack_count += 1
			notes.append_array(pitches)


var _pattern_bags: Dictionary[int, Array] = {}
var _previous_patterns: Dictionary[int, int] = {}


func next_first_phrase(clef: Notes.Clef) -> Exercise:
	var phrase := Exercise.new(Kind.FIRST_PHRASES, Difficulty.BEGINNER, FIRST_PHRASE_LENGTH, clef)
	var families := FIRST_PHRASE_PATTERNS.keys()
	_make_first_phrase(phrase, families[_draw_pattern(clef, families.size())])
	assert(is_valid(phrase))
	return phrase


static func _make_first_phrase(exercise: Exercise, family: String) -> void:
	exercise.template_id = family
	var offsets: Array = FIRST_PHRASE_PATTERNS[family].pick_random()
	var start := randi_range(-int(offsets.min()), FIRST_PHRASE_RANGE - 1 - int(offsets.max()))
	var octave := 4 if exercise.clef == Notes.Clef.TREBLE else 3
	var measure := Measure.new()
	exercise.measures.append(measure)
	for offset: int in offsets:
		var letter := start + offset
		exercise.add_event(measure, QUARTER, [SpelledNote.new(Notes.midi_for(octave, letter), letter)])


func _draw_pattern(clef: Notes.Clef, count: int) -> int:
	if not _pattern_bags.has(clef) or _pattern_bags[clef].is_empty():
		var shuffled := range(count)
		shuffled.shuffle()
		if shuffled.back() == _previous_patterns.get(clef, -1):
			shuffled.push_front(shuffled.pop_back())
		_pattern_bags[clef] = shuffled
	var pick: int = _pattern_bags[clef].pop_back()
	_previous_patterns[clef] = pick
	return pick


static func accidental_signs(measure: Measure, signature: int) -> Array[PackedInt32Array]:
	var active: Dictionary[int, int] = {}
	var signs: Array[PackedInt32Array] = []
	for event in measure.events:
		var event_signs := PackedInt32Array()
		for note in event.pitches:
			var position := note.octave * 7 + note.letter
			var implied: int = active.get(position, signature_alteration(signature, note.letter))
			event_signs.append(NO_SIGN if implied == note.accidental else note.accidental)
			active[position] = note.accidental
		signs.append(event_signs)
	return signs


static func is_valid(exercise: Exercise) -> bool:
	var first := first_midi(exercise.clef)
	if exercise.study == Study.SIGN_ORDER:
		if (exercise.kind != Kind.KEY_SIGNATURES or exercise.attack_count != 1 or exercise.notes.size() != 1
				or not exercise.measures.is_empty() or exercise.selected_length != 1 or absi(exercise.key_signature) >= 7):
			return false
		var note := exercise.notes[0]
		var direction := note.accidental
		return (absi(direction) == 1 and exercise.key_signature * direction >= 0
			and note.letter == Theory.Tonality.signature_order(direction)[absi(exercise.key_signature)]
			and note.midi == first + posmod(Chords.WHITE_PITCHES[note.letter] + direction, 12))
	var attacks := 0
	var pitches: Array[SpelledNote] = []
	var pulse_count := exercise.time_signature.x * 8.0 / exercise.time_signature.y
	for measure in exercise.measures:
		var units := 0
		for event in measure.events:
			if event.duration not in [EIGHTH, QUARTER, HALF, WHOLE]:
				return false
			units += event.duration
			if event.pitches.is_empty():
				if event.attack != -1 or event.duration not in [QUARTER, HALF]:
					return false
				continue
			if event.attack != attacks or event.pitches.size() != 1:
				return false
			attacks += 1
			for note in event.pitches:
				if note.midi < first or note.midi >= first + KEYBOARD_SIZE or absi(note.accidental) > 1:
					return false
				if note.midi != (note.octave + 1) * 12 + int(Chords.WHITE_PITCHES[note.letter]) + note.accidental:
					return false
				pitches.append(note)
		if units != pulse_count:
			return false
	if attacks != exercise.attack_count or pitches != exercise.notes or pitches.size() != exercise.selected_length or exercise.template_id.is_empty():
		return false
	match exercise.kind:
		Kind.FIRST_PHRASES:
			if (exercise.measures.size() != 1 or exercise.time_signature != TIME_SIGNATURE
					or exercise.key_signature != 0 or attacks != FIRST_PHRASE_LENGTH):
				return false
			var octave := 4 if exercise.clef == Notes.Clef.TREBLE else 3
			var offsets: Array[int] = []
			for event in exercise.measures[0].events:
				if event.duration != QUARTER or event.pitches.is_empty():
					return false
				var note := event.pitches[0]
				if note.octave != octave or note.accidental != 0 or note.letter >= FIRST_PHRASE_RANGE:
					return false
				offsets.append(note.letter - pitches[0].letter)
			return offsets in FIRST_PHRASE_PATTERNS.get(exercise.template_id, [])
		Kind.PHRASE:
			return _valid_melodic_reading(exercise)
		Kind.ARPEGGIO:
			if exercise.key_signature != 0 or exercise.time_signature != TIME_SIGNATURE or attacks not in [4, 7]:
				return false
			for measure in exercise.measures:
				if measure.events.any(func(event: Event) -> bool: return event.pitches.is_empty()):
					return false
			return true
		Kind.KEY_SIGNATURES:
			if exercise.study == Study.KEY_READING:
				return _valid_key_reading(exercise)
			if (exercise.study != Study.SCALE or attacks != 8 or exercise.measures.size() != 2
					or absi(exercise.key_signature) > 7 or exercise.template_id not in ["ascending", "descending"]):
				return false
			var key := Theory.major_by_signature(exercise.key_signature)
			if exercise.tonic_letter != key.tonic_letter or exercise.key_name != key.russian_name():
				return false
			var tonic := first + key.pitch_class(0)
			for index in range(attacks):
				var degree := index if exercise.template_id == "ascending" else 7 - index
				var note := pitches[index]
				if (note.midi != tonic + key.semitones_at(degree) or note.letter != key.letter_at(degree)
						or note.accidental != key.alteration_at(degree)):
					return false
			return true
	return false


static func _valid_melodic_reading(exercise: Exercise) -> bool:
	if (exercise.study != Study.MELODIC_READING or exercise.measures.size() not in [2, 3, 4]
			or exercise.time_signature != TIME_SIGNATURE or absi(exercise.key_signature) > 7):
		return false
	var key := Theory.major_by_signature(exercise.key_signature)
	if exercise.natural_minor:
		key = key.relative_minor()
	if exercise.tonic_letter != key.tonic_letter or exercise.key_name != key.dual_name():
		return false
	for measure in exercise.measures:
		for event in measure.events:
			if (event.duration != QUARTER or event.pitches.size() != 1
					or event.pitches[0].accidental != signature_alteration(key.signature, event.pitches[0].letter)):
				return false
	return posmod(exercise.notes.back().letter - key.tonic_letter, 7) in [0, 2, 4]


static func _valid_key_reading(exercise: Exercise) -> bool:
	if (exercise.attack_count != 8 or exercise.measures.size() != 2 or absi(exercise.key_signature) > 7
			or exercise.time_signature != TIME_SIGNATURE or exercise.natural_minor):
		return false
	var key := Theory.major_by_signature(exercise.key_signature)
	if exercise.tonic_letter != key.tonic_letter or exercise.key_name != key.russian_name():
		return false
	for measure in exercise.measures:
		for event in measure.events:
			if event.duration != QUARTER or event.pitches.size() != 1:
				return false
	var lowest := exercise.notes[0].midi
	var highest := lowest
	var previous := lowest
	for note in exercise.notes:
		if note.accidental != signature_alteration(key.signature, note.letter) or absi(note.midi - previous) > 7:
			return false
		lowest = mini(lowest, note.midi)
		highest = maxi(highest, note.midi)
		previous = note.midi
	return highest - lowest <= 12 and posmod(exercise.notes.back().letter - key.tonic_letter, 7) in [0, 2, 4]


static func first_midi(clef: Notes.Clef) -> int:
	return FIRST_MIDI if clef == Notes.Clef.TREBLE else BASS_FIRST_MIDI


static func signature_alteration(signature: int, letter: int) -> int:
	return Theory.Tonality.signature_alteration(signature, letter)


static func signature_steps(signature: int, clef: Notes.Clef) -> Array[int]:
	return Theory.signature_steps(signature, clef)
