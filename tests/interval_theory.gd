extends RefCounted

const Intervals := preload("res://scripts/interval_recognition.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const NATURAL_MIDI := [0, 2, 4, 5, 7, 9, 11]
const EXPECTED_NUMBERS := [[2, 3], [2, 3, 4, 5], [2, 3, 4, 5, 6, 7, 8], [2, 3, 4, 5, 6, 7, 8]]
const SEMITONES := {2: [1, 2], 3: [3, 4], 4: [5], 5: [7], 6: [8, 9], 7: [10, 11], 8: [12]}


func run(suite: SceneTree) -> void:
	_check_examples(suite)
	var count := 0
	for clef: Notes.Clef in Notes.Clef.values():
		for profile: Intervals.Profile in Intervals.Profile.values():
			var config := Intervals.Configuration.new()
			config.profile = profile
			config.clef = clef
			count += _check_all(suite, config)
			for focus: int in EXPECTED_NUMBERS[profile]:
				config.focus = focus
				count += _check_focus(suite, config)
	print("Interval theory: %d generated questions across four profiles, all focuses and both clefs." % count)


func _check_examples(suite: SceneTree) -> void:
	var cases := [
		[60, 0, 62, 1, 2, "Большая секунда"], [64, 2, 65, 3, 2, "Малая секунда"],
		[60, 0, 64, 2, 3, "Большая терция"], [69, 5, 72, 0, 3, "Малая терция"],
		[60, 0, 65, 3, 4, "Чистая кварта"], [60, 0, 67, 4, 5, "Чистая квинта"],
		[60, 0, 68, 5, 6, "Малая секста"], [60, 0, 69, 5, 6, "Большая секста"],
		[60, 0, 70, 6, 7, "Малая септима"], [60, 0, 71, 6, 7, "Большая септима"],
		[60, 0, 72, 0, 8, "Чистая октава"], [60, 0, 63, 2, 3, "Малая терция"],
		[62, 1, 66, 3, 3, "Большая терция"], [59, 0, 63, 2, 3, "Большая терция"],
		[47, 6, 51, 1, 3, "Большая терция"], [65, 3, 71, 6, 0, ""], [59, 6, 65, 3, 0, ""],
		[60, 0, 63, 1, 0, ""], [62, 1, 66, 4, 0, ""], [60, 0, 66, 3, 0, ""],
		[60, 0, 66, 4, 0, ""], [60, 0, 60, 0, 0, ""], [60, 0, 74, 1, 0, ""],
		[64, 2, 60, 0, 0, ""],
	]
	for example: Array in cases:
		var lower := Exercises.SpelledNote.new(example[0], example[1])
		var upper := Exercises.SpelledNote.new(example[2], example[3])
		var identity := Intervals.classify(lower, upper)
		var name := "" if identity == Vector2i.ZERO else Intervals.Question.new(lower, upper, identity).full_name()
		suite.expect(identity.x == example[4] and name == example[5],
			"classifier: %s–%s gives %s" % [lower.written_name(), upper.written_name(), example[5]])
	suite.expect(Exercises.SpelledNote.new(59, 0).written_name() == "C♭4"
		and Exercises.SpelledNote.new(60, 6).written_name() == "B♯3", "octave follows written spelling")


func _check_all(suite: SceneTree, config: Intervals.Configuration) -> int:
	var practice := Intervals.new(config)
	var numbers: Array = EXPECTED_NUMBERS[config.profile]
	var qualities: Dictionary[int, Dictionary] = {}
	var roots: Dictionary[int, bool] = {}
	var signs: Dictionary[int, bool] = {}
	var previous: Intervals.Question
	for cycle in range(24):
		var seen := {}
		for draw in numbers.size():
			var question := practice.question
			suite.expect(practice.stage == Intervals.Stage.NUMBER and practice.choices().size() == numbers.size(),
				"full profile presents exactly the eligible numbers")
			suite.expect(question.number in numbers and not seen.has(question.number), "one of every number per shuffled cycle")
			seen[question.number] = true
			if not qualities.has(question.number):
				qualities[question.number] = {}
			var counts: Dictionary = qualities[question.number]
			counts[question.quality] = counts.get(question.quality, 0) + 1
			_check_pitch_pair(suite, question, config)
			for pitch in question.pitches:
				signs[pitch.accidental] = true
			roots[question.pitches[0].letter] = true
			_check_no_repeat(suite, question, previous)
			previous = question
			var number_index := question.number - 2
			suite.expect(practice.answer((number_index + 1) % numbers.size()) == Intervals.Result.WRONG
				and practice.stage == Intervals.Stage.NUMBER and practice.question == question, "wrong number keeps first stage")
			if config.profile == Intervals.Profile.EXACT:
				suite.expect(practice.answer(number_index) == Intervals.Result.QUALITY_REQUIRED
					and practice.question == question and practice.choices() == ["Большая", "Малая", "Чистая"],
					"every exact interval has the same three quality choices")
				var quality_index := question.quality - Intervals.Quality.MAJOR
				suite.expect(practice.answer((quality_index + 1) % 3) == Intervals.Result.WRONG
					and practice.stage == Intervals.Stage.QUALITY, "wrong quality keeps second stage")
				suite.expect(practice.answer(quality_index) == Intervals.Result.COMPLETE, "correct number and quality complete")
			else:
				suite.expect(practice.answer(number_index) == Intervals.Result.COMPLETE, "correct number completes")
			practice.next_question()
	for number: int in numbers:
		var counts: Dictionary = qualities[number]
		if SEMITONES[number].size() == 1:
			suite.expect(counts == {Intervals.Quality.PERFECT: 24}, "every perfect interval is covered")
		else:
			suite.expect(counts == {Intervals.Quality.MAJOR: 12, Intervals.Quality.MINOR: 12},
				"major and minor qualities are equally represented")
	suite.expect(roots.size() >= 5, "roots vary across the staff")
	suite.expect(signs.has(-1) and signs.has(1) if config.profile == Intervals.Profile.EXACT else signs.size() == 1,
		"only the exact profile introduces both sharps and flats")
	return 24 * numbers.size()


func _check_focus(suite: SceneTree, config: Intervals.Configuration) -> int:
	var practice := Intervals.new(config)
	var quality_only: bool = config.profile == Intervals.Profile.EXACT and SEMITONES[config.focus].size() == 2
	var case_counts: Dictionary[int, int] = {}
	var distractors := {}
	var previous: Intervals.Question
	for draw in range(48):
		var question := practice.question
		_check_pitch_pair(suite, question, config)
		_check_no_repeat(suite, question, previous)
		previous = question
		var expected := 0
		if quality_only:
			suite.expect(question.number == config.focus and practice.choices() == ["Большая", "Малая"],
				"focus on a two-quality interval gives meaningful quality choices")
			expected = int(question.quality == Intervals.Quality.MINOR)
		else:
			expected = int(question.number != config.focus)
			suite.expect(practice.choices() == ["Да", "Нет"], "focus offers Yes and No")
			if expected == 1:
				distractors[question.number] = true
		case_counts[expected] = case_counts.get(expected, 0) + 1
		suite.expect(practice.answer(1 - expected) == Intervals.Result.WRONG and practice.question == question,
			"wrong answer keeps the written question")
		suite.expect(practice.answer(expected) == Intervals.Result.COMPLETE and practice.answer(expected) == Intervals.Result.IGNORED,
			"correct answer completes once")
		practice.next_question()
	suite.expect(case_counts == {0: 24, 1: 24}, "focused training balances the two valid answers")
	if not quality_only:
		suite.expect(distractors.size() == EXPECTED_NUMBERS[config.profile].size() - 1, "all other numbers appear as distractors")
	return 48


func _check_pitch_pair(suite: SceneTree, question: Intervals.Question, config: Intervals.Configuration) -> void:
	var steps: Array[int] = []
	var bottom := 30 if config.clef == Notes.Clef.TREBLE else 18
	for pitch in question.pitches:
		var step := pitch.octave * 7 + pitch.letter - bottom
		steps.append(step)
		suite.expect(step == pitch.staff_step(config.clef) and step in range(-2, 11) and Notes.ledger_steps(step).size() <= 1,
			"position is written on the correct staff within one ledger line")
		suite.expect(pitch.midi == (pitch.octave + 1) * 12 + NATURAL_MIDI[pitch.letter] + pitch.accidental
			and pitch.midi in range(21, 109) and absi(pitch.accidental) <= 1, "spelling and playable MIDI agree")
		if config.profile != Intervals.Profile.EXACT:
			suite.expect(pitch.accidental == 0, "number-only profiles have natural pitches")
	var semitones := question.pitches[1].midi - question.pitches[0].midi
	var supported: Array = SEMITONES[question.number]
	var quality := Intervals.Quality.PERFECT if supported.size() == 1 else (
		Intervals.Quality.MINOR if semitones == supported[0] else Intervals.Quality.MAJOR)
	suite.expect(steps[1] - steps[0] + 1 == question.number and semitones in supported
		and question.quality == quality, "diatonic and chromatic distances independently confirm the identity")


func _check_no_repeat(suite: SceneTree, current: Intervals.Question, previous: Intervals.Question) -> void:
	if previous != null:
		suite.expect(current.midi_pitches() != previous.midi_pitches()
			or current.pitches[0].letter != previous.pitches[0].letter
			or current.pitches[1].letter != previous.pitches[1].letter, "no immediate identical written pair")
