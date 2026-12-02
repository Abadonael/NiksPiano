extends RefCounted

const Exercises := preload("res://scripts/melody_exercises.gd")
const Reading := preload("res://scripts/melodic_reading.gd")
const Notes := preload("res://scripts/notes.gd")

const WHITE := [0, 2, 4, 5, 7, 9, 11]
const SHARPS := [3, 0, 4, 1, 5, 2, 6]
const FLATS := [6, 2, 5, 1, 4, 0, 3]
const MAJOR_TONICS := [0, 4, 1, 5, 2, 6, 3, 0, 4, 1, 5, 2, 6, 3, 0]
const SCALE_MAJOR := [0, 2, 4, 5, 7, 9, 11]
const SCALE_MINOR := [0, 2, 3, 5, 7, 8, 10]
const FAMILIES := ["ascending", "descending", "neighbor", "repetition", "variation", "third-and-return",
	"reversal", "cadence", "sequence-up", "sequence-down"]


func run(suite: SceneTree) -> void:
	var rng := RandomNumberGenerator.new()
	var configurations := 0
	for clef: Notes.Clef in Notes.Clef.values():
		for profile: Reading.Profile in Reading.Profile.values():
			var config := Reading.Configuration.new()
			config.select_profile(profile)
			config.clef = clef
			suite.expect(int(config.leap) == profile and config.ledger == profile, "documented profile defaults")
			rng.seed = 789
			_check_profile(suite, Reading.new(config, rng), config)
			for signature in range(-7, 8):
				config.signature = signature
				for minor: bool in [false, true]:
					config.minor = minor
					for leap: Reading.Leap in Reading.Leap.values():
						config.leap = leap
						for budget in range(4):
							config.ledger = budget
							rng.seed = 24571 + configurations
							var session := Reading.new(config, rng)
							suite.expect(session.can_start(), "playable configuration %d" % configurations)
							for draw in range(3):
								var phrase := session.next()
								if phrase != null:
									check_phrase(suite, phrase, config)
							configurations += 1
	_check_fixed_key(suite, 1, false)
	_check_fixed_key(suite, 0, true)
	var impossible := Reading.Configuration.new()
	impossible.clef = -1 as Notes.Clef
	var no_session := Reading.new(impossible, rng)
	suite.expect(not no_session.can_start() and no_session.next() == null and no_session.next() == null,
		"unusable configuration returns immediately without emitting a question")
	print("Melodic Reading theory: %d seeded configurations, three consecutive phrases each, plus profile/key checks." % configurations)


func _check_profile(suite: SceneTree, session: Reading, config: Reading.Configuration) -> void:
	var counts := {8: 0, 12: 0, 16: 0}
	var families := {}
	var endings := {}
	var largest_leap := 0
	var largest_span := 0
	var last_shape: Array[int] = []
	var has_sequence := false
	var has_variation := false
	for draw in range(120):
		var phrase := session.next()
		if phrase == null:
			suite.expect(false, "every default profile has playable material")
			return
		var steps := check_phrase(suite, phrase, config)
		counts[phrase.attack_count] += 1
		families[phrase.template_id] = true
		endings[posmod(steps[-1], 7)] = true
		var shape: Array[int] = []
		for index in range(steps.size()):
			shape.append(phrase.notes[index].midi)
			if index > 0:
				largest_leap = maxi(largest_leap, absi(steps[index] - steps[index - 1]))
		largest_span = maxi(largest_span, shape.max() - shape.min())
		suite.expect(shape != last_shape, "successive phrases are distinct")
		last_shape = shape
		if (phrase.template_id.begins_with("sequence") or phrase.template_id == "variation") and steps.size() >= 12:
			var first := steps.slice(0, 4)
			var development := steps.slice(4, 8)
			if phrase.template_id == "variation":
				has_variation = first.slice(0, 3) == development.slice(0, 3) and first[3] != development[3]
			else:
				var shift := 1 if phrase.template_id == "sequence-up" else -1
				has_sequence = true
				for note in range(4):
					suite.expect(development[note] - first[note] == shift, "entire motif sequences one diatonic step")
	suite.expect(counts == {8: 40, 12: 40, 16: 40}, "identical length distribution across profiles and clefs")
	suite.expect(families.size() >= 8 and endings.size() >= 2, "distinct openings, contours and stable endings")
	suite.expect(largest_leap == [2, 4, 7, 9][config.profile] and largest_span == [7, 12, 18, 23][config.profile],
		"default geometry reaches the profile's published leap and span where playable")
	if config.profile == Reading.Profile.STEPS:
		suite.expect(FAMILIES.all(func(family: String) -> bool: return families.has(family)) and has_variation and has_sequence,
			"all authored core reading families occur, including developed sequences and motif variation")


func _check_fixed_key(suite: SceneTree, signature: int, minor: bool) -> void:
	var config := Reading.Configuration.new()
	config.signature = signature
	config.minor = minor
	var rng := RandomNumberGenerator.new()
	rng.seed = 50112
	var session := Reading.new(config, rng)
	var characteristic_note := false
	for draw in range(60):
		var phrase := session.next()
		check_phrase(suite, phrase, config)
		for note in phrase.notes:
			characteristic_note = characteristic_note or (note.letter == (4 if minor else 3)
				and note.accidental == (0 if minor else 1))
	suite.expect(characteristic_note, "steps use F sharp in G major and the unraised seventh in A minor")


func check_phrase(suite: SceneTree, phrase: Exercises.Exercise, config: Reading.Configuration) -> PackedInt32Array:
	var sample := "%s/%s/%s/%s/%s/%s %s" % [config.clef, config.profile, config.leap, config.ledger,
		config.signature, config.minor, phrase.template_id]
	var tonic_letter := posmod(MAJOR_TONICS[config.signature + 7] + (5 if config.minor else 0), 7)
	var order := SHARPS if config.signature > 0 else FLATS
	var altered := order.slice(0, absi(config.signature))
	var sign := signi(config.signature)
	var tonic_pitch := int(WHITE[tonic_letter]) + (sign if tonic_letter in altered else 0)
	var scale := SCALE_MINOR if config.minor else SCALE_MAJOR
	var first := 60 if config.clef == Notes.Clef.TREBLE else 36
	var staff_bottom := 30 if config.clef == Notes.Clef.TREBLE else 18
	var size := phrase.attack_count
	suite.expect(phrase.kind == Exercises.Kind.PHRASE and phrase.study == Exercises.Study.MELODIC_READING
		and phrase.clef == config.clef and phrase.tonic_letter == tonic_letter and phrase.key_signature == config.signature
		and phrase.natural_minor == config.minor and phrase.time_signature == Vector2i(4, 4), "fixed context " + sample)
	suite.expect(size in [8, 12, 16] and phrase.notes.size() == size and phrase.measures.size() * 4 == size,
		"complete four-beat bars " + sample)
	var written: Array[int] = []
	var midis: Array[int] = []
	var attack := 0
	for measure in phrase.measures:
		var accidentals := Exercises.accidental_signs(measure, config.signature)
		suite.expect(measure.events.size() == 4 and accidentals.all(
			func(value: PackedInt32Array) -> bool: return value == PackedInt32Array([3])),
			"no redundant accidentals in a diatonic bar " + sample)
		for event in measure.events:
			var note := phrase.notes[attack]
			var pitch := note.octave * 7 + note.letter
			var staff_step := pitch - staff_bottom
			var ledger_count := floori(maxi(-staff_step, staff_step - 8) * 0.5)
			var adjustment := sign if note.letter in altered else 0
			suite.expect(event.duration == 2 and event.attack == attack and event.pitches == [note], "ordered quarter notes " + sample)
			suite.expect(note.accidental == adjustment and note.midi == (note.octave + 1) * 12 + int(WHITE[note.letter]) + adjustment
				and posmod(note.midi - tonic_pitch, 12) in scale, "written and sounding pitch agree " + sample)
			suite.expect(note.midi in range(first, first + 24) and ledger_count <= config.ledger, "keyboard and ledger bounds " + sample)
			if not written.is_empty():
				suite.expect(absi(pitch - written[-1]) <= [2, 4, 7, 9][config.leap], "consecutive written leap " + sample)
			written.append(pitch)
			midis.append(note.midi)
			attack += 1
	if config.profile <= Reading.Profile.MOTIFS:
		suite.expect(written.max() - written.min() <= [4, 7][config.profile], "diatonic ambitus " + sample)
	suite.expect(midis.max() - midis.min() <= [8, 12, 18, 23][config.profile], "sounding ambitus " + sample)
	suite.expect(posmod(written[-1] - tonic_letter, 7) in [0, 2, 4], "stable ending " + sample)
	_check_authored_form(suite, phrase, written, sample)
	return PackedInt32Array(written)


func _check_authored_form(suite: SceneTree, phrase: Exercises.Exercise, written: Array[int], sample: String) -> void:
	for form: Array in Reading.TEMPLATES:
		if form[0] != phrase.template_id:
			continue
		var tonic := written[0] - int(form[2][0])
		var expected := PackedInt32Array(form[2])
		for bar in range(1, phrase.measures.size() - 1):
			var development: Variant = form[bar + 2]
			if development is Array:
				expected.append_array(PackedInt32Array(development))
			else:
				var shift := 1 if development == &"up" else -1
				for degree: int in form[2]:
					expected.append(degree + shift)
		expected.append_array(PackedInt32Array(form[-1]))
		var actual := PackedInt32Array()
		for pitch in written:
			actual.append(pitch - tonic)
		suite.expect(actual == expected and posmod(tonic, 7) == phrase.tonic_letter, "approved template in original relative register " + sample)
		return
	suite.expect(false, "exercise identifies an authored template " + sample)
