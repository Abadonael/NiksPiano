extends RefCounted

const Arpeggios := preload("res://scripts/arpeggios.gd")
const Chords := preload("res://scripts/chords.gd")
const Notes := preload("res://scripts/notes.gd")
const Triads := preload("res://scripts/triad_training.gd")

const SPELLINGS := {
	"C": "C E G", "Db": "D♭ F A♭", "D": "D F♯ A", "Eb": "E♭ G B♭",
	"E": "E G♯ B", "F": "F A C", "F#": "F♯ A♯ C♯", "G": "G B D",
	"Ab": "A♭ C E♭", "A": "A C♯ E", "Bb": "B♭ D F", "B": "B D♯ F♯",
	"Cm": "C E♭ G", "C#m": "C♯ E G♯", "Dm": "D F A", "Ebm": "E♭ G♭ B♭",
	"Em": "E G B", "Fm": "F A♭ C", "F#m": "F♯ A C♯", "Gm": "G B♭ D",
	"G#m": "G♯ B D♯", "Am": "A C E", "Bbm": "B♭ D♭ F", "Bm": "B D F♯",
}


func run(suite: SceneTree) -> void:
	for clef: Notes.Clef in Notes.Clef.values():
		_check_voicings(suite, clef)
		_check_recognition(suite, clef)
		_check_mixed(suite, clef, Triads.Mode.CONSTRUCTION)
		_check_mixed(suite, clef, Triads.Mode.INVERSIONS)


func _check_voicings(suite: SceneTree, clef: Notes.Clef) -> void:
	var base := 60 if clef == Notes.Clef.TREBLE else 36
	var config := Triads.Configuration.new()
	config.clef = clef
	for chord in Chords.enabled_chords(Chords.ALL_GROUPS):
		config.chord_symbol = chord.symbol
		config.mode = Triads.Mode.INVERSIONS
		var practice := Triads.new(config, 0b1000)
		var third := 3 if chord.symbol.ends_with("m") else 4
		var spelling: PackedStringArray = SPELLINGS[chord.symbol].split(" ")
		var previous := -1
		for _cycle in range(3):
			var seen: Array[int] = []
			for _draw in range(3):
				var question := practice.question
				var position := question.position
				var context := "%s, position %d, clef %d" % [chord.symbol, position, clef]
				var expected := [0, third, 7]
				for _rotation in range(position):
					expected.append(expected.pop_front() + 12)
				var actual := question.midi_pitches()
				suite.expect(question.chord.symbol == chord.symbol and position != previous and position not in seen,
					context + ": fixed chord and fair position rotation")
				suite.expect(actual.size() == 3 and actual[0] >= base and actual[2] < base + 24
					and actual[0] < actual[1] and actual[1] < actual[2], context + ": ascending playable voicing")
				for index in range(3):
					var pitch := question.pitches[index]
					var name := spelling[(position + index) % 3]
					suite.expect(posmod(actual[index], 12) == posmod(chord.root + expected[index], 12)
						and actual[index] - actual[0] == expected[index] - expected[0],
						context + ": exact chord tone and spacing")
					suite.expect(pitch.written_name() == name + str(pitch.octave)
						and Notes.midi_for(pitch.octave, pitch.letter) + pitch.accidental == actual[index],
						context + ": written pitch and sounding octave match")
				suite.expect(question.choices == Arpeggios.POSITION_NAMES.slice(0, 3)
					and question.correct_index == position
					and question.feedback(Triads.Mode.INVERSIONS).contains(question.written_pitches()),
					context + ": the answers and feedback describe the actual position")
				suite.expect(Arpeggios.chord_name(question.chord).begins_with(
					spelling[0] + (" minor" if third == 3 else " major")), context + ": display name")
				suite.expect(practice.answer((position + 1) % 3) == Triads.Result.WRONG
					and practice.question == question and not practice.complete, context + ": retry keeps voicing")
				suite.expect(practice.answer(position) == Triads.Result.COMPLETE, context + ": actual bass gives correct answer")
				seen.append(position)
				previous = position
				practice.next_question()
		config.mode = Triads.Mode.CONSTRUCTION
		practice = Triads.new(config, 0b1000)
		var root_midi := base + chord.root
		var expected_triad: Array[int] = [root_midi, root_midi + third, root_midi + 7]
		suite.expect(practice.question.midi_pitches() == expected_triad and practice.visible_tones() == 1,
			chord.symbol + ": construction starts at the written root in each clef")
		var first_tone := 1 if clef == Notes.Clef.BASS else 2
		var first_pitch: int = expected_triad[first_tone]
		var other_octave := first_pitch + (12 if first_pitch < base + 12 else -12)
		suite.expect(practice.press_pitch(root_midi) == Triads.Result.IGNORED
			and practice.press_pitch(other_octave) == Triads.Result.WRONG and practice.accepted_tones == 0,
			chord.symbol + ": root and wrong-octave pitch do not advance")
		suite.expect(practice.press_pitch(first_pitch) == Triads.Result.ACCEPTED
			and practice.press_pitch(first_pitch) == Triads.Result.IGNORED
			and practice.visible_tones() == (1 | (1 << first_tone)), chord.symbol + ": reveal a missing note once")
		suite.expect(practice.press_pitch(expected_triad[3 - first_tone]) == Triads.Result.COMPLETE
			and practice.visible_tones() == Triads.ALL_TONES and practice.question.midi_pitches() == expected_triad,
			chord.symbol + ": finish with the exact written triad")
		for _next in range(30):
			practice.next_question()
			suite.expect(practice.question.chord.symbol == chord.symbol and practice.accepted_tones == 0,
				chord.symbol + ": construction keeps the chosen chord across questions")


func _check_recognition(suite: SceneTree, clef: Notes.Clef) -> void:
	var config := Triads.Configuration.new()
	config.mode = Triads.Mode.RECOGNITION
	config.clef = clef
	for mask in range(1, Chords.ALL_GROUPS + 1):
		var pool := _symbols(mask)
		var practice := Triads.new(config, mask)
		var previous := -1
		for _cycle in range(3):
			var remaining := pool.duplicate()
			for _draw in range(pool.size()):
				var question := practice.question
				var chord := question.chord
				var symbol := Triads.symbol(chord)
				suite.expect(symbol in remaining and chord.root != previous, "balanced recognition pool")
				remaining.erase(symbol)
				previous = chord.root
				var choices := question.choices
				var opposite := Arpeggios.chord_by_root(chord.root, not chord.symbol.ends_with("m"))
				var eligible := 0
				for choice in choices:
					suite.expect(choices.count(choice) == 1, "recognition choices are distinct")
					eligible += int(choice in pool)
				suite.expect(choices.size() == 4 and choices[question.correct_index] == symbol
					and Triads.symbol(opposite) in choices and eligible >= 2, "four plausible recognition choices")
				var base := 60 if clef == Notes.Clef.TREBLE else 36
				var third := 3 if chord.symbol.ends_with("m") else 4
				var names: PackedStringArray = SPELLINGS[chord.symbol].split(" ")
				var caption := question.feedback(Triads.Mode.RECOGNITION)
				suite.expect(question.position == Arpeggios.Position.ROOT
					and question.midi_pitches() == [base + chord.root, base + chord.root + third, base + chord.root + 7]
					and caption.contains(" – ".join(names))
					and caption.ends_with("Большая терция + малая терция" if third == 4 else "Малая терция + большая терция"),
					"recognition displays the root-position spelling and explains its two adjacent thirds")
				suite.expect(practice.answer((question.correct_index + 1) % 4) == Triads.Result.WRONG
					and practice.question == question and not practice.complete, "wrong choice keeps recognition question")
				suite.expect(practice.answer(question.correct_index) == Triads.Result.COMPLETE,
					"the sole correct recognition answer completes the question")
				practice.next_question()


func _check_mixed(suite: SceneTree, clef: Notes.Clef, mode: Triads.Mode) -> void:
	var config := Triads.Configuration.new()
	config.mode = mode
	config.clef = clef
	config.mixed_chords = true
	for mask in range(1, Chords.ALL_GROUPS + 1):
		var pool := _symbols(mask)
		var practice := Triads.new(config, mask)
		var positions: Array[int] = []
		var previous_root := -1
		var previous_position := -1
		for _cycle in range(3):
			var remaining := pool.duplicate()
			for _draw in range(pool.size()):
				var question := practice.question
				var symbol := Triads.symbol(question.chord)
				suite.expect(symbol in remaining and question.chord.root != previous_root, "mixed chord coverage")
				remaining.erase(symbol)
				previous_root = question.chord.root
				if mode == Triads.Mode.INVERSIONS:
					suite.expect(question.position != previous_position and question.position not in positions,
						"mixed inversions cover all three positions in each bag without repeating")
					previous_position = question.position
					positions.append(question.position)
					if positions.size() == 3:
						positions.clear()
				practice.next_question()


static func _symbols(mask: int) -> Array[String]:
	var symbols: Array[String] = []
	for chord in Chords.enabled_chords(mask):
		symbols.append(Triads.symbol(chord))
	return symbols
