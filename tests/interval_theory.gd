extends RefCounted

const Intervals := preload("res://scripts/interval_recognition.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const NATURAL_MIDI := [0, 2, 4, 5, 7, 9, 11]
const EXPECTED_NUMBERS := [[2, 3, 4, 5], [2, 3, 4, 5, 6, 7, 8], [2, 3, 4, 5, 6, 7, 8]]
const SEMITONES := {2: [1, 2], 3: [3, 4], 4: [5], 5: [7], 6: [8, 9], 7: [10, 11], 8: [12]}


func run(suite: SceneTree) -> void:
	_check_examples(suite)
	_check_selection(suite)
	var count := 0
	for clef: Notes.Clef in Notes.Clef.values():
		for profile: Intervals.Profile in Intervals.Profile.values():
			var config := Intervals.Configuration.new()
			config.select_profile(profile)
			config.clef = clef
			suite.expect(config.numbers() == EXPECTED_NUMBERS[profile], "profile includes the expected interval numbers")
			for mode: Intervals.Mode in Intervals.Mode.values():
				config.mode = mode
				var subsets: Array[Array] = [config.numbers(), [3, 5]]
				for number in config.numbers():
					subsets.append([number])
				for subset in subsets:
					config.set_selection(subset)
					count += _check_practice(suite, config)
	print("Interval theory: %d generated questions across both exercises, profiles, clefs and target subsets." % count)


func _check_selection(suite: SceneTree) -> void:
	var config := Intervals.Configuration.new()
	suite.expect(Intervals.Profile.size() == 3 and config.profile == Intervals.Profile.THROUGH_FIFTH
		and config.mode == Intervals.Mode.RECOGNITION and config.selected_numbers == [2, 3, 4, 5], "three profiles and correct defaults")
	config.set_selection([3, 5])
	config.select_profile(Intervals.Profile.EXACT)
	suite.expect(config.selected_numbers == [3, 5], "expanding the profile keeps existing targets")
	config.toggle_number(8)
	config.select_profile(Intervals.Profile.THROUGH_FIFTH)
	suite.expect(config.selected_numbers == [3, 5], "narrowing drops only unavailable targets")
	config.toggle_number(5)
	config.toggle_number(3)
	suite.expect(config.selected_numbers == [3], "last target remains checked")
	config.select_profile(Intervals.Profile.THROUGH_OCTAVE)
	config.set_selection([7, 8])
	config.select_profile(Intervals.Profile.THROUGH_FIFTH)
	suite.expect(config.selected_numbers == config.numbers(), "all allowed types are restored when no targets remain")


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


func _check_practice(suite: SceneTree, config: Intervals.Configuration) -> int:
	var practice := Intervals.new(config)
	var selected := config.selected_numbers
	var construction := config.mode == Intervals.Mode.CONSTRUCTION
	var exact := config.profile == Intervals.Profile.EXACT
	var qualities: Dictionary[int, Dictionary] = {}
	var roots := {}
	var root_octaves := {}
	var signs := {}
	var previous := ""
	const CYCLES := 48
	for cycle in range(CYCLES):
		var seen := {}
		for draw in selected.size():
			var question := practice.question
			suite.expect(question.number in selected and not seen.has(question.number), "one of every target per shuffled cycle")
			seen[question.number] = true
			if not qualities.has(question.number):
				qualities[question.number] = {}
			var counts: Dictionary = qualities[question.number]
			counts[question.quality] = counts.get(question.quality, 0) + 1
			_check_pitch_pair(suite, question, config)
			for pitch in question.pitches:
				signs[pitch.accidental] = true
			roots[question.pitches[0].letter] = true
			root_octaves[question.pitches[0].octave] = true
			suite.expect(previous != question.written_pair(), "no consecutive duplicate spellings")
			previous = question.written_pair()
			if construction:
				_check_construction(suite, practice, exact)
			else:
				_check_recognition(suite, practice, config.numbers(), exact)
			practice.next_question()
	for number: int in selected:
		var counts: Dictionary = qualities[number]
		if SEMITONES[number].size() == 1:
			suite.expect(counts == {Intervals.Quality.PERFECT: CYCLES}, "every perfect interval is covered")
		else:
			suite.expect(counts == {Intervals.Quality.MAJOR: CYCLES / 2, Intervals.Quality.MINOR: CYCLES / 2},
				"major and minor qualities are equally represented")
	if selected.size() > 1:
		suite.expect(roots.size() >= 5 and root_octaves.size() >= 2, "reference letters and octave placements vary")
		suite.expect(signs.has(-1) and signs.has(1) if exact else signs.size() == 1,
			"only the exact profile generates sharps and flats")
	return CYCLES * selected.size()


func _check_recognition(suite: SceneTree, practice: Intervals, numbers: Array[int], exact: bool) -> void:
	var question := practice.question
	var choices := practice.choices()
	var correct := question.full_name() if exact else Intervals.NUMBER_NAMES[question.number - 2] as String
	var unique := {}
	var allowed: Array[String] = []
	for number in numbers:
		if exact:
			for quality in Intervals.qualities_for(number):
				allowed.append(Intervals.Question.name_for(Vector2i(number, quality)))
		else:
			allowed.append(Intervals.NUMBER_NAMES[number - 2])
	for choice in choices:
		unique[choice] = true
		suite.expect(choice in allowed, "every answer is a valid identity in the profile")
	suite.expect(choices.size() == (4 if exact else numbers.size()) and unique.size() == choices.size()
		and choices.has(correct) and practice.prompt() == "Какой это интервал?", "unique choices and neutral wording with one correct answer")
	if exact and not Intervals.is_perfect_number(question.number):
		var alternative := Intervals.Quality.MINOR if question.quality == Intervals.Quality.MAJOR else Intervals.Quality.MAJOR
		suite.expect(Intervals.Question.name_for(Vector2i(question.number, alternative)) in choices, "alternative quality is offered")
	var index := choices.find(correct)
	suite.expect(practice.answer((index + 1) % choices.size()) == Intervals.Result.WRONG
		and practice.question == question and not practice.complete, "wrong choice keeps the question")
	suite.expect(practice.answer(index) == Intervals.Result.COMPLETE and practice.answer(index) == Intervals.Result.IGNORED,
		"correct choice completes once")


func _check_construction(suite: SceneTree, practice: Intervals, exact: bool) -> void:
	var question := practice.question
	var target := question.pitches[1].midi
	var first := practice.keyboard_base
	var wrong_octave := target + 12 if target < first + 12 else target - 12
	var quality_word: String = Intervals.PROMPT_QUALITIES[question.quality]
	suite.expect(question.pitches[0].accidental == 0 and practice.choices().is_empty()
		and practice.prompt().contains(quality_word) == exact and practice.prompt().ends_with("вверх"),
		"construction gives an ascending instruction with quality only in the exact profile")
	suite.expect(practice.press_pitch(first - 1) == Intervals.Result.IGNORED
		and practice.press_pitch(first + Exercises.KEYBOARD_SIZE) == Intervals.Result.IGNORED, "outside key range is ignored")
	suite.expect(practice.press_pitch(wrong_octave) == Intervals.Result.WRONG
		and practice.question == question and not practice.complete, "the same pitch class in another octave does not pass")
	suite.expect(practice.press_pitch(target) == Intervals.Result.COMPLETE and practice.press_pitch(target) == Intervals.Result.IGNORED,
		"one exact MIDI key completes construction once")


func _check_pitch_pair(suite: SceneTree, question: Intervals.Question, config: Intervals.Configuration) -> void:
	var steps: Array[int] = []
	var bottom := 30 if config.clef == Notes.Clef.TREBLE else 18
	var first := Exercises.first_midi(config.clef)
	for pitch in question.pitches:
		var step := pitch.octave * 7 + pitch.letter - bottom
		steps.append(step)
		suite.expect(step == pitch.staff_step(config.clef), "position is written on the correct staff")
		if config.mode == Intervals.Mode.CONSTRUCTION:
			suite.expect(pitch.midi in range(first, first + Exercises.KEYBOARD_SIZE), "both pitches fit the fixed keyboard")
		else:
			suite.expect(step in range(-2, 11) and Notes.ledger_steps(step).size() <= 1, "recognition stays within one ledger line")
		suite.expect(pitch.midi == (pitch.octave + 1) * 12 + NATURAL_MIDI[pitch.letter] + pitch.accidental
			and pitch.midi in range(21, 109) and absi(pitch.accidental) <= 1, "written spelling and MIDI agree")
		if config.profile != Intervals.Profile.EXACT:
			suite.expect(pitch.accidental == 0, "number-only profiles have natural pitches")
	var semitones := question.pitches[1].midi - question.pitches[0].midi
	var supported: Array = SEMITONES[question.number]
	var quality := Intervals.Quality.PERFECT if supported.size() == 1 else (
		Intervals.Quality.MINOR if semitones == supported[0] else Intervals.Quality.MAJOR)
	suite.expect(steps[1] - steps[0] + 1 == question.number and semitones in supported
		and question.quality == quality, "independent diatonic and chromatic distances confirm the identity")
