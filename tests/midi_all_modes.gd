extends SceneTree

const Main := preload("res://main.tscn")
const Event := preload("res://scripts/musical_event.gd")
const Bridge := preload("res://scripts/midi_input.gd")
const Settings := preload("res://scripts/settings.gd")
const Chords := preload("res://scripts/chords.gd")
const Triads := preload("res://scripts/triad_training.gd")
const Notes := preload("res://scripts/notes.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const KeyTraining := preload("res://scripts/key_signature_training.gd")
const Intervals := preload("res://scripts/interval_recognition.gd")
const Theory := preload("res://scripts/key_theory.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const OUTPUT := "res://builds/screenshots/0.7.18-midi-all-modes"

var _app: Control
var _prefs: Settings
var _midi: Bridge
var _native_session := 0
var _folder := ""
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	if headless:
		root.size = Vector2i(405, 720)
	var viewport := root.size
	if not headless:
		_folder = OUTPUT.path_join("%dx%d" % [viewport.x, viewport.y])
		_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "screenshot directory")
	_prefs = Settings.new("res://.godot/midi-modes-%d.cfg" % OS.get_process_id())
	_prefs.input_source = Event.Source.MIDI
	_prefs.sound_enabled = false
	_app = Main.instantiate()
	_app.preferences = _prefs
	root.add_child(_app)
	var compositions := "res://.godot/midi-compositions-%d" % OS.get_process_id()
	_check(DirAccess.make_dir_recursive_absolute(compositions) == OK, "isolated Harmony Lab library")
	_app._harmony_lab.store.directory = compositions
	_midi = root.get_node("MidiInput")
	_midi._set_connection("idle", "", "")
	await _capture("01-home")
	_app._menu._select_mode(Settings.Mode.CHORDS)
	await _check_offline_start()
	await _check_chords()
	await _check_triads()
	await _check_melodies()
	await _check_key_signatures()
	await _check_arpeggios()
	await _check_intervals()
	await _check_circle()
	await _check_free_piano()
	_check_button_modes_and_harmony()
	_app.queue_free()
	await process_frame
	print("MIDI all modes %dx%d (%s): %d checks, %d failures" % [
		viewport.x, viewport.y, "headless" if headless else "graphical", _checks, _failures])
	quit(int(_failures > 0))


func _check_offline_start() -> void:
	for choice in [
		[Settings.Mode.CHORDS, Triads.Mode.KEYS],
		[Settings.Mode.CHORDS, Triads.Mode.CONSTRUCTION],
		[Settings.Mode.MELODIES, Exercises.Kind.FIRST_PHRASES],
		[Settings.Mode.MELODIES, Exercises.Kind.INTERVAL],
		[Settings.Mode.FREE_PIANO, -1],
	]:
		if choice[0] == Settings.Mode.CHORDS:
			_prefs.chord_training.mode = choice[1] as Triads.Mode
		elif choice[0] == Settings.Mode.MELODIES:
			_prefs.melody_kind = choice[1] as Exercises.Kind
		_prefs.intervals.mode = Intervals.Mode.CONSTRUCTION
		_start(choice[0])
		_check(_app._menu.visible and _app._midi_choice.visible and not _midi.scanning,
			"keyboard exercise waits for the selected MIDI input")
		if choice[0] == Settings.Mode.FREE_PIANO:
			await _capture("02-start-recovery")
		_app._cancel_midi_start()
	_start(Settings.Mode.CIRCLE)
	var key := Theory.major_by_signature(0)
	_app._circle.practice_requested.emit(key, true)
	_check(_app._circle.visible and not _app._circle_practice.visible and _app._midi_choice.visible,
		"Circle Explorer opens offline and scale practice waits for MIDI")
	_app._midi_choice_connect.pressed.emit()
	_check(_app._midi_panel.visible and not _midi.scanning, "recovery opens the global page without discovery")
	_connect()
	_app._close_midi_panel()
	_check(_app._circle_practice.visible and _app._circle_practice._key == key
		and _app._circle_practice._scale_mode, "pending Circle practice retains its key and mode")
	_app._return_to_circle()
	_app._show_menu()


func _check_chords() -> void:
	_prefs.chord_training.mode = Triads.Mode.KEYS
	_prefs.chord_mask = Chords.ALL_GROUPS
	_start(Settings.Mode.CHORDS)
	var game = _app._chord_game
	var seen: Dictionary[String, bool] = {}
	for index in range(24):
		var chord: Chords.Triad = game._chord
		seen[chord.symbol] = true
		var bass := 24 + chord.pitches[0]
		var third := 48 + chord.pitches[1]
		var fifth := 96 + chord.pitches[2]
		_note(bass)
		_note(bass + 48)
		_note(24 + (chord.root + 1) % 12)
		_check(game._accepted == [chord.pitches[0]], "%s wrong pitch and octave double preserve root" % chord.symbol)
		# Both attacks use the same source timestamp and reach the game before a frame is drawn.
		_on(fifth)
		_on(third)
		_on(third)
		_check(game._accepted.size() == 3 and not game._success.is_stopped(),
			"%s mixed octaves and simultaneous attacks complete once" % chord.symbol)
		_off(fifth)
		_off(third)
		if index == 0:
			await _capture("03-chord-mixed-register", game._piano)
		game._success.stop()
		if index < 23:
			game._next_chord()
	_check(seen.size() == 24, "Chord exercise covered each canonical triad")
	_app._show_menu()

	_start(Settings.Mode.CHORDS)
	var current: Chords.Triad = game._chord
	_note(36 + current.pitches[2])
	var old_session := _native_session
	_disconnect()
	_check(_app._midi_choice.visible and game._accepted == [current.pitches[2]], "partial chord survives disconnect")
	await _capture("04-active-recovery", game._piano)
	_connect()
	_midi._receive_from_native(0x90, 60 + current.pitches[0], 91, 1234, -1, old_session)
	_note(60 + current.pitches[0], _midi.monotonic_time_ns() - 10_000_000)
	_check(game._chord == current and game._accepted.size() == 1, "old session and old capture cannot answer after reconnect")
	_note(60 + current.pitches[1])
	_note(84 + current.pitches[0])
	_check(not _app._midi_choice.visible and game._accepted.size() == 3, "new session finishes the same chord")
	_disconnect()
	await create_timer(0.5).timeout
	_check(game._chord == current and game._success.paused, "completion timer pauses during disconnect")
	_app._midi_choice_touch.pressed.emit()
	_check(_prefs.input_source == Event.Source.TOUCH and game._chord == current and not game._success.paused,
		"screen fallback resumes the existing question")
	await create_timer(0.5).timeout
	_check(game._chord != current and game._accepted.is_empty(), "completion advances once after recovery")
	var key: int = game._chord.root
	game._piano.key_pressed.emit(key)
	_check(game._accepted == [key], "screen piano answers after MIDI fallback")
	_app._show_menu()
	_prefs.input_source = Event.Source.MIDI
	_connect()

	_app._audio.set_enabled(true)
	_start(Settings.Mode.CHORDS)
	var next_sample: int = _app._audio._next_key
	for tone: int in game._chord.pitches:
		_note(48 + tone)
	_check(_app._audio._next_key == next_sample, "physical chord attacks do not enqueue local key samples")
	if not _folder.is_empty():
		await create_timer(1.15).timeout
		_check(_app._audio._triads.any(func(player: AudioStreamPlayer) -> bool: return player.playing),
			"chord-completion demo remains audible with sound enabled")
	var completed_chord: Chords.Triad = game._chord
	_disconnect()
	_app._audio.set_enabled(false)
	_app._audio.set_enabled(true)
	_check(game._chord == completed_chord and game._success.paused and not game._success.is_stopped(),
		"changing sound while disconnected preserves the completed chord")
	_connect()
	await create_timer(0.45).timeout
	_check(game._chord != completed_chord and game._accepted.is_empty(), "the paused chord advances after reconnect")
	_app._show_menu()
	_app._audio.set_enabled(false)


func _check_triads() -> void:
	_prefs.chord_training.mode = Triads.Mode.CONSTRUCTION
	for clef: Notes.Clef in Notes.Clef.values():
		for chord in Chords.enabled_chords(Chords.ALL_GROUPS):
			_prefs.chord_training.chord_symbol = chord.symbol
			_prefs.chord_training.clef = clef
			_start(Settings.Mode.CHORDS)
			var game = _app._triad_game
			var practice: Triads = game._practice
			var pitches := practice.question.midi_pitches()
			_note(pitches[0])
			_note(pitches[1] - 24)
			_check(practice.accepted_tones == 0 and game._piano._midi_notice.visible,
				"%s %s rejects a wrong octave and ignores the provided root" % [chord.symbol, clef])
			if clef == Notes.Clef.TREBLE and chord.symbol == "Cm":
				await _capture("05-triad-wrong-octave", game._piano)
			var first := 1 + (chord.root % 2)
			_on(pitches[first])
			_on(pitches[first])
			_note(pitches[first], -1, 1)
			_check(practice.accepted_tones == 1 << first, "held or already accepted triad tone is idempotent")
			_on(pitches[3 - first])
			_check(practice.complete and practice.visible_tones() == Triads.ALL_TONES
				and game._piano._green_keys.size() == 2 and practice.question.midi_pitches() == pitches,
				"%s %s reveals the written triad on the second exact tone" % [chord.symbol, clef])
			_off(pitches[1])
			_off(pitches[2])
			_app._show_menu()


func _check_melodies() -> void:
	_prefs.melody_kind = Exercises.Kind.FIRST_PHRASES
	for clef: Notes.Clef in Notes.Clef.values():
		_prefs.melody_clef = clef
		_start(Settings.Mode.MELODIES)
		var game = _app._melody_game
		var phrase: Exercises.Exercise = game._progress.exercise
		_check(phrase.clef == clef and phrase.attack_count == 4, "four-note phrase in the chosen clef")
		_note(phrase.notes[0].midi - 24)
		_check(game._progress.completed == 0 and game._piano._midi_notice.visible, "phrase rejects the same letter two octaves below")
		_play_phrase(phrase)
		_check(game._progress.completed == 4 and not game._success.is_stopped(), "four exact pitches complete the phrase")
		_app._show_menu()

	_start(Settings.Mode.MELODIES)
	var game = _app._melody_game
	var phrase := Exercises.Exercise.new(Exercises.Kind.FIRST_PHRASES, Exercises.Difficulty.BEGINNER, 4, Notes.Clef.TREBLE)
	var measure := Exercises.Measure.new()
	phrase.measures.append(measure)
	for pair in [[60, 0], [60, 0], [62, 1], [64, 2]]:
		phrase.add_event(measure, Exercises.QUARTER, [Exercises.SpelledNote.new(pair[0], pair[1])])
	game._show_exercise(phrase)
	_on(60)
	_on(60)
	_check(game._progress.completed == 1, "held C4 cannot satisfy a repeated pitch")
	_off(60)
	_on(60)
	_note(62)
	_on(64)
	_check(game._progress.completed == 4 and is_equal_approx(game._success.wait_time, 0.8), "fresh attack and completion timing")
	await create_timer(0.25).timeout
	_check(game._progress.exercise == phrase, "the completion feedback remains visible during its interval")
	_note(67)
	await create_timer(0.65).timeout
	_check(game._progress.exercise != phrase and game._progress.completed == 0, "automatic advancement does not import pending notes")
	game._show_exercise(phrase)
	_on(60)
	_check(game._progress.completed == 0, "held notes from the previous question require release")
	_off(60)
	_note(60)
	_off(64)
	_check(game._progress.completed == 1, "newly attacked pitch can answer the next question")
	await _capture("06-first-phrases", game._piano)
	_app._show_menu()

	_prefs.melody_kind = Exercises.Kind.PHRASE
	_start(Settings.Mode.MELODIES)
	phrase = game._progress.exercise
	_check(phrase.study == Exercises.Study.MELODIC_READING, "melodic reading uses its configured score")
	_play_phrase(phrase)
	_check(game._progress.completed == phrase.attack_count, "melodic reading routes every pitch")
	_app._show_menu()


func _check_key_signatures() -> void:
	_prefs.melody_kind = Exercises.Kind.KEY_SIGNATURES
	_prefs.melody_clef = Notes.Clef.TREBLE
	_prefs.melody_key_training = KeyTraining.Mode.ORDER
	for direction: int in [1, -1]:
		_prefs.melody_order_limit = 7 * direction
		_start(Settings.Mode.MELODIES)
		var game = _app._melody_game
		var signs := Theory.Tonality.signature_order(direction)
		for prefix in range(signs.size()):
			var question := KeyTraining.order_question(direction, prefix, Notes.Clef.TREBLE)
			game._success.stop()
			game._show_exercise(question)
			var note := question.notes[0]
			var remote := note.midi + (48 if prefix % 2 == 0 else -48)
			_note(remote - direction)
			_check(game._progress.completed == 0 and note.letter == signs[prefix],
				"sign %d/%d rejects its unaltered pitch" % [direction, prefix])
			_note(remote)
			_check(game._progress.completed == 1 and game._signature_prompt.text == KeyTraining.order_answer(note),
				"sign %d/%d accepts its altered class in a distant octave" % [direction, prefix])
		if direction == -1:
			await _capture("07-sign-order", game._piano)
		_app._show_menu()

	for mode: KeyTraining.Mode in [KeyTraining.Mode.SCALE, KeyTraining.Mode.READING]:
		_prefs.melody_key_training = mode
		_prefs.melody_major_signature = 1
		_start(Settings.Mode.MELODIES)
		var game = _app._melody_game
		var exercise: Exercises.Exercise = game._progress.exercise
		var inflected := false
		for note in exercise.notes:
			var progress: int = game._progress.completed
			_note(note.midi - 24)
			_check(game._progress.completed == progress, "key-signature scale/reading rejects octave substitution")
			if note.accidental != 0:
				inflected = true
				_note(note.midi - note.accidental)
				_check(game._progress.completed == progress, "key-signature scale/reading rejects the natural substitution")
			_note(note.midi)
		_check(inflected and game._progress.completed == exercise.attack_count, "key-signature scale/reading accepts altered written notes")
		_app._show_menu()


func _check_arpeggios() -> void:
	_prefs.melody_kind = Exercises.Kind.ARPEGGIO
	for symbol: String in ["C", "Cm"]:
		for position: Arpeggios.Position in [Arpeggios.Position.ROOT, Arpeggios.Position.FIRST, Arpeggios.Position.SECOND]:
			for movement: Arpeggios.Movement in Arpeggios.Movement.values():
				_prefs.arpeggios.chord_symbol = symbol
				_prefs.arpeggios.position = position
				_prefs.arpeggios.movement = movement
				_prefs.arpeggios.clef = Notes.Clef.TREBLE if symbol == "C" else Notes.Clef.BASS
				_start(Settings.Mode.MELODIES)
				var game = _app._melody_game
				var figure: Arpeggios.Figure = game._progress.exercise
				_check(figure.chord.symbol == symbol and figure.position == position
					and (figure.movement == movement or movement == Arpeggios.Movement.MIXED),
					"arpeggio honors its configured material, inversion and movement")
				_note(figure.notes[0].midi + 24)
				_note(figure.notes[1].midi)
				_check(game._progress.completed == 0, "arpeggio rejects wrong octave and ordering")
				_play_phrase(figure)
				_check(game._progress.completed == figure.attack_count, "exact ordered arpeggio completes")
				if symbol == "C" and position == Arpeggios.Position.FIRST and movement == Arpeggios.Movement.UP_DOWN:
					await _capture("08-arpeggio", game._piano)
				_app._show_menu()


func _check_intervals() -> void:
	_prefs.melody_kind = Exercises.Kind.INTERVAL
	_prefs.intervals.mode = Intervals.Mode.CONSTRUCTION
	for exact: bool in [true, false]:
		_prefs.intervals.exact_identification = exact
		_start(Settings.Mode.MELODIES)
		var game = _app._interval_game
		var practice: Intervals = game._practice
		var upper := practice.question.pitches[1].midi
		_note(upper - 1)
		_note(upper + 12)
		_note(0)
		_check(not practice.complete and game._feedback.text == "Попробуйте ещё раз",
			"interval rejects a wrong semitone, octave and out-of-range note")
		_note(upper)
		_check(practice.complete and game._feedback.text.contains(practice.question.full_name())
			and game._feedback.text.contains(practice.question.written_pair()), "interval reveals the exact written quality and voicing")
		if exact:
			await _capture("09-interval", game._piano)
		_app._show_menu()


func _check_circle() -> void:
	var game = _app._circle_practice
	for minor: bool in [false, true]:
		var key := Theory.major_by_signature(0).relative_minor() if minor else Theory.major_by_signature(1)
		_start(Settings.Mode.CIRCLE)
		_app._circle.practice_requested.emit(key, true)
		if not minor and not _folder.is_empty():
			_app._audio.set_enabled(true)
			game._action.pressed.emit()
			_check(game._scale.completed == 0, "the Circle demo does not advance scale progress")
			_app._audio.set_enabled(false)
		for form: Theory.ScaleForm in ([Theory.ScaleForm.NATURAL, Theory.ScaleForm.HARMONIC] if minor else [Theory.ScaleForm.NATURAL]):
			var button: Button = game._form_picker.get_child(form)
			button.button_pressed = true
			button.pressed.emit()
			var score: Exercises.Exercise = game._scale.exercise
			var seventh := score.notes[6]
			for note in score.notes:
				var previous: int = game._scale.completed
				_note(note.midi - 24)
				_check(game._scale.completed == previous, "Circle scale is exact in each register")
				if note == seventh and form == Theory.ScaleForm.HARMONIC:
					_note(note.midi - 1)
					_check(game._scale.completed == previous and note.accidental == 1,
						"harmonic minor rejects the natural seventh")
				_note(note.midi)
			_check(game._scale.completed == score.attack_count, "Circle scale completes with exact notes")
			if form == Theory.ScaleForm.HARMONIC:
				await _capture("10-circle-harmonic-minor", game._scale_piano)
		_app._return_to_circle()
		_app._circle.practice_requested.emit(key, false)
		for index in range(game._scores.size()):
			var score: Exercises.Exercise = game._scores[index]
			var notes := score.notes.duplicate()
			if index % 2 == 0:
				notes.reverse()
			_note(notes[0].midi - 24)
			_note(notes[1].midi + 1)
			_check(game._accepted.is_empty(), "Circle progression rejects wrong tones and alternate voicings")
			for note in notes:
				_on(note.midi)
			_check(game._accepted.size() == 3 and not game._success.is_stopped(),
				"Circle accepts the displayed voicing in either tone order")
			for note in notes:
				_off(note.midi)
			if minor and index == 0:
				await _capture("11-circle-progression", game._piano)
			game._success.stop()
			game._next_chord()
		_check(game._chord == null and game._action.visible, "Circle progression completes and offers replay")
		_app._return_to_circle()
		_app._show_menu()


func _check_free_piano() -> void:
	_start(Settings.Mode.FREE_PIANO)
	var game = _app._free_piano
	var piano = game._keyboard
	_app._audio.set_enabled(true)
	var offset: float = piano.offset
	_on(60)
	_on(64)
	_on(67)
	_check(_held_notes(piano) == [60, 64, 67], "Free Piano displays three simultaneous attacks")
	_check(_app._audio._free_held.is_empty() and not _app._audio._free_keys.any(
		func(player: AudioStreamPlayer) -> bool: return player.playing), "physical attacks produce no app sample")
	await _capture("12-free-piano-held-chord", game._clip)
	_on(64, 1)
	_off(64)
	_check(_held_notes(piano) == [60, 64, 67], "the same pitch held on another channel remains highlighted")
	_midi._receive_from_native(0x81, 64, 50, 1234, -1, _native_session)
	_check(_held_notes(piano) == [60, 67], "release removes only the released note")
	_midi._receive_from_native(0xB0, 64, 127, 1234, -1, _native_session)
	_on(0)
	_on(127)
	_check(_held_notes(piano) == [60, 67] and piano.offset == offset, "pedal and pitches beyond 88 keys do not alter the display")
	_disconnect()
	_check(_held_notes(piano).is_empty() and piano.offset == offset, "disconnect clears MIDI highlights and preserves the viewport")
	_connect()
	_check(_held_notes(piano).is_empty(), "reconnect does not restore held keys from an old session")
	_on(64)
	_check(_held_notes(piano) == [64], "new session receives Free Piano input")
	_disconnect()
	_app._midi_choice_touch.pressed.emit()
	_check(_prefs.input_source == Event.Source.TOUCH and piano.offset == offset, "switching back retains keyboard zoom and position")
	if _folder.is_empty():
		_app._audio.set_enabled(false)
	var point: Vector2 = piano.white_rect(piano.white_keys.find(PianoAudio.C4)).get_center()
	point.y = piano.size.y * 0.9
	piano._touch(9, point, true, false)
	_check(_held_notes(piano) == [60], "touch highlights a key after MIDI")
	if not _folder.is_empty():
		_check(_app._audio._free_held.has(9), "touch plays its app sample after MIDI")
	piano._touch(9, point, false, false)
	_check(_held_notes(piano).is_empty() and _app._audio._free_held.is_empty(), "touch release leaves no MIDI highlight")
	_app._show_menu()
	_app._audio.set_enabled(false)
	_prefs.input_source = Event.Source.MIDI


func _check_button_modes_and_harmony() -> void:
	for mode: Triads.Mode in [Triads.Mode.RECOGNITION, Triads.Mode.INVERSIONS]:
		_prefs.chord_training.mode = mode
		_start(Settings.Mode.CHORDS)
		var game = _app._triad_game
		_check(game.visible and not _app._midi_choice.visible, "triad recognition and inversions open offline")
		_connect()
		_note(game._practice.question.pitches[1].midi)
		_check(not game._practice.complete, "physical notes never answer triad choices")
		_disconnect()
		game._buttons[game._practice.question.correct_index].pressed.emit()
		_check(game._practice.complete and not _app._midi_choice.visible, "triad choices remain usable offline")
		_app._show_menu()

	_prefs.melody_kind = Exercises.Kind.INTERVAL
	_prefs.intervals.mode = Intervals.Mode.RECOGNITION
	_start(Settings.Mode.MELODIES)
	var game = _app._interval_game
	_check(game.visible and not _app._midi_choice.visible, "interval recognition opens offline")
	_connect()
	_note(game._practice.question.pitches[1].midi)
	_check(not game._practice.complete, "physical notes never answer interval choices")
	_disconnect()
	game._buttons[game._practice._correct_index].pressed.emit()
	_check(game._practice.complete, "interval recognition still accepts buttons")
	_app._show_menu()

	_connect()
	var session := _midi.session_id
	_start(Settings.Mode.HARMONY_LAB)
	var lab = _app._harmony_lab
	var page: int = lab._page
	var dirty: bool = lab._dirty
	_note(60)
	_check(lab.visible and lab._page == page and lab._dirty == dirty, "MIDI notes cannot edit Harmony Lab")
	lab.close_page()
	_check(_app._menu.visible and _midi.session_id == session, "Harmony Lab navigation preserves the global connection")


func _play_phrase(exercise: Exercises.Exercise) -> void:
	for note in exercise.notes:
		_note(note.midi)


func _start(mode: Settings.Mode) -> void:
	_prefs.mode = mode
	_app._show_game()


func _connect() -> void:
	_native_session += 1
	_midi._set_connection("connected", "all-modes-test", "Synthetic", _native_session)


func _disconnect() -> void:
	_midi._set_connection("idle", "", "")


func _on(midi: int, channel := 0, received := -1) -> void:
	_midi._receive_from_native(0x90 | channel, midi, 91, 1234, received, _native_session)


func _off(midi: int, channel := 0) -> void:
	# A velocity-zero attack follows the same release path as Note Off.
	_midi._receive_from_native(0x90 | channel, midi, 0, 1234, -1, _native_session)


func _note(midi: int, received := -1, channel := 0) -> void:
	_on(midi, channel, received)
	_off(midi, channel)


func _held_notes(piano: Control) -> Array[int]:
	var result: Array[int] = []
	for midi: int in piano._pressed_notes():
		if midi not in result:
			result.append(midi)
	result.sort()
	return result


func _capture(name: String, keyboard: Control = null) -> void:
	if _folder.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var viewport := root.get_viewport().get_visible_rect().grow(1)
	if keyboard != null:
		_check(keyboard.is_visible_in_tree() and viewport.encloses(keyboard.get_global_rect()),
			"%s keyboard stays visible and inside the landscape viewport" % name)
	if _app._midi_choice.visible:
		_check(viewport.encloses(_app._midi_choice.get_global_rect()), "recovery panel stays within the viewport")
	var frame := root.get_texture().get_image()
	_check(frame != null and not frame.is_empty() and frame.save_png(_folder.path_join(name + ".png")) == OK,
		"%s screenshot" % name)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
