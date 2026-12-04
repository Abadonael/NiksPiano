extends RefCounted

const Chords := preload("res://scripts/chords.gd")

enum Clef { TREBLE, BASS }
enum Reach { STAFF, THREE, FIVE }

const RUSSIAN := ["До", "Ре", "Ми", "Фа", "Соль", "Ля", "Си"]
const LETTERS := ["C", "D", "E", "F", "G", "A", "B"]
const KEY_COUNT := 7
const FIRST_STAFF_OCTAVE := 1
const LAST_STAFF_OCTAVE := 6
const OCTAVE_LABELS := ["Контроктава", "Большая октава", "Малая октава", "Первая октава", "Вторая октава", "Третья октава"]
const ALL_OCTAVES := (1 << (LAST_STAFF_OCTAVE + 1)) - (1 << FIRST_STAFF_OCTAVE)
const ALL_CLEFS := (1 << Clef.TREBLE) | (1 << Clef.BASS)
const CLEF_NAMES := ["Скрипичный", "Басовый"]
const CORE_OCTAVES := {
	Clef.TREBLE: (1 << 4) | (1 << 5),
	Clef.BASS: (1 << 2) | (1 << 3),
}
const REACH_LIMITS := [Vector2i(0, 8), Vector2i(-7, 15), Vector2i(-11, 19)]
const MIDDLE_C := 60


class Pitch:
	var octave: int
	var letter: int
	var clef: Clef
	var midi: int
	var step: int
	var accidental: int

	func _init(pitch_octave: int, pitch_letter: int, pitch_clef: Clef, pitch_midi: int, pitch_step: int,
			pitch_accidental := 0) -> void:
		octave = pitch_octave
		letter = pitch_letter
		clef = pitch_clef
		midi = pitch_midi
		step = pitch_step
		accidental = pitch_accidental


class StaffPool:
	var pitches: Array[Pitch] = []
	var available_octaves := 0


static func midi_for(octave: int, letter: int) -> int:
	return (octave + 1) * Chords.PITCH_CLASSES + Chords.WHITE_PITCHES[letter]


static func octave_label(octave: int) -> String:
	return OCTAVE_LABELS[octave - FIRST_STAFF_OCTAVE]


static func octave_range(octave: int) -> String:
	return "C%d–B%d" % [octave, octave]


# Diatonic pitches count white notes from C0. E4 and G2 are the bottom lines.
static func _bottom_pitch(clef: Clef) -> int:
	return 4 * KEY_COUNT + 2 if clef == Clef.TREBLE else 2 * KEY_COUNT + 4

static func diatonic_step(octave: int, letter: int, clef: Clef) -> int:
	return octave * KEY_COUNT + letter - _bottom_pitch(clef)


static func written_pitch(octave: int, letter: int, clef: Clef) -> Pitch:
	return Pitch.new(octave, letter, clef, midi_for(octave, letter), diatonic_step(octave, letter, clef))


static func sharp_spelled_pitch(midi: int, clef: Clef) -> Pitch:
	if midi < 0 or midi > 127:
		return null
	@warning_ignore("integer_division")
	var octave := midi / Chords.PITCH_CLASSES - 1
	var pitch_class := midi % Chords.PITCH_CLASSES
	var letter := Chords.WHITE_PITCHES.find(pitch_class)
	var accidental := 0
	if letter == -1:
		letter = Chords.WHITE_PITCHES.find(pitch_class - 1)
		accidental = 1
	return Pitch.new(octave, letter, clef, midi, diatonic_step(octave, letter, clef), accidental)


static func ledger_steps(step: int) -> Array[int]:
	var lines: Array[int] = []
	for line in range(-2, step - 1, -2):
		lines.append(line)
	for line in range(10, step + 1, 2):
		lines.append(line)
	return lines


static func staff_pool(octaves: int, clefs: int, reach: Reach) -> StaffPool:
	var pool := StaffPool.new()
	var limits: Vector2i = REACH_LIMITS[reach]
	for clef: Clef in Clef.values():
		if (clefs & (1 << clef)) == 0:
			continue
		for octave in range(FIRST_STAFF_OCTAVE, LAST_STAFF_OCTAVE + 1):
			var octave_bit := 1 << octave
			# The original four training ranges always include all seven natural notes.
			var core: bool = (CORE_OCTAVES[clef] & octave_bit) != 0
			for letter in range(KEY_COUNT):
				var pitch := written_pitch(octave, letter, clef)
				var within_limits := pitch.step >= limits.x and pitch.step <= limits.y
				var middle_c_exception := reach == Reach.STAFF and pitch.midi == MIDDLE_C
				if not (core or within_limits or middle_c_exception):
					continue
				pool.available_octaves |= octave_bit
				if (octaves & octave_bit) != 0:
					pool.pitches.append(pitch)
	return pool
