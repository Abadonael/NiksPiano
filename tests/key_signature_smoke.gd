extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Training := preload("res://scripts/key_signature_training.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Progress := preload("res://scripts/melody_progress.gd")
const Notes := preload("res://scripts/notes.gd")
const Chords := preload("res://scripts/chords.gd")
const MelodyGame := preload("res://scripts/melody_game.gd")
const Finish := preload("res://scripts/finish.gd")
const OUTPUT := "res://builds/screenshots/0.7.6-key-signatures"

const MAJORS := {
	-7: [11, "C♭ D♭ E♭ F♭ G♭ A♭ B♭ C♭"],
	-6: [6, "G♭ A♭ B♭ C♭ D♭ E♭ F G♭"],
	-5: [1, "D♭ E♭ F G♭ A♭ B♭ C D♭"],
	-4: [8, "A♭ B♭ C D♭ E♭ F G A♭"],
	-3: [3, "E♭ F G A♭ B♭ C D E♭"],
	-2: [10, "B♭ C D E♭ F G A B♭"],
	-1: [5, "F G A B♭ C D E F"],
	0: [0, "C D E F G A B C"],
	1: [7, "G A B C D E F♯ G"],
	2: [2, "D E F♯ G A B C♯ D"],
	3: [9, "A B C♯ D E F♯ G♯ A"],
	4: [4, "E F♯ G♯ A B C♯ D♯ E"],
	5: [11, "B C♯ D♯ E F♯ G♯ A♯ B"],
	6: [6, "F♯ G♯ A♯ B C♯ D♯ E♯ F♯"],
	7: [1, "C♯ D♯ E♯ F♯ G♯ A♯ B♯ C♯"],
}
const SIGN_STEPS := {
	Notes.Clef.TREBLE: {1: [8, 5, 9, 6, 3, 7, 4], -1: [4, 7, 3, 6, 2, 5, 1]},
	Notes.Clef.BASS: {1: [6, 3, 7, 4, 1, 5, 2], -1: [2, 5, 1, 4, 0, 3, -1]},
}
const SIGN_PITCHES := {1: [6, 1, 8, 3, 10, 5, 0], -1: [10, 3, 8, 1, 6, 11, 4]}
const SIGN_ANSWERS := {1: ["F♯", "C♯", "G♯", "D♯", "A♯", "E♯ = F", "B♯ = C"],
	-1: ["B♭", "E♭", "A♭", "D♭", "G♭", "C♭ = B", "F♭ = E"]}
const WHITE := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const OFFSETS := [0, 2, 4, 5, 7, 9, 11, 12]

var _app: Control
var _menu: Control
var _game: MelodyGame
var _checks := 0
var _failures := 0
var _graphical: bool
var _portrait: Vector2i
var _audio_notes: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_graphical = DisplayServer.get_name() != "headless"
	if not _graphical:
		root.size = Vector2i(320, 640)
	_portrait = root.size
	_check_order_theory()
	_check_scale_theory()
	var folder := "res://.godot/checks/key-signatures/%d" % OS.get_process_id()
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated settings fixture")
	var settings_path := folder.path_join("settings.cfg")
	_app = Main.instantiate()
	_app.preferences = Settings.new(settings_path)
	root.add_child(_app)
	_menu = _app.get_node("Menu")
	_game = _app.get_node("MelodyGame")
	_game.audio.note_started.connect(func(midi: int) -> void: _audio_notes.append(midi))
	if _graphical:
		_check(DirAccess.make_dir_recursive_absolute(OUTPUT) == OK, "screenshot directory")
	await _settle()
	if _graphical and _portrait.x <= 320:
		await _small_configuration()
	else:
		await _check_games(settings_path)
	_game.audio.set_enabled(false)
	await create_timer(0.12).timeout
	_app.queue_free()
	await _settle()
	print("Key signatures %dx%d (%s): %d checks, %d failures" % [
		_portrait.x, _portrait.y, "graphical" if _graphical else "headless", _checks, _failures])
	quit(int(_failures > 0))


func _check_order_theory() -> void:
	var score := Progress.new()
	for clef: Notes.Clef in Notes.Clef.values():
		var low := 60 if clef == Notes.Clef.TREBLE else 36
		for direction in [1, -1]:
			var staff_steps: Array = SIGN_STEPS[clef][direction]
			for prefix in range(7):
				var question := Training.order_question(direction, prefix, clef)
				var note := question.notes[0]
				var expected: int = low + SIGN_PITCHES[direction][prefix]
				_check(Exercises.is_valid(question) and question.measures.is_empty()
					and question.key_signature == direction * prefix, "order question contains exactly the requested prefix")
				_check(Exercises.signature_steps(question.key_signature, clef) == staff_steps.slice(0, prefix)
					and Exercises.signature_steps(question.key_signature + direction, clef) == staff_steps.slice(0, prefix + 1),
					"engraving uses standard clef-dependent positions before and after the answer")
				_check(note.midi == expected and Training.order_answer(note) == SIGN_ANSWERS[direction][prefix],
					"written identity and sounding key agree")
				for midi in range(low - 1, low + 25):
					score.reset(question)
					var accepted := midi == expected or midi == expected + 12
					_check(score.press(midi) == (Progress.Result.COMPLETE if accepted else Progress.Result.WRONG),
						"only the two playable instances of the correct pitch class count")
			for limit in range(1, 8):
				var session := Training.new(clef, Training.Mode.ORDER, direction * limit, 0)
				var previous := -1
				for cycle in range(5):
					var seen: Array[int] = []
					for draw in range(limit):
						var question := session.next()
						var prefix := absi(question.key_signature)
						_check(question.notes[0].accidental == direction and prefix < limit and question.clef == clef,
							"selected direction, clef and maximum persist")
						_check(limit == 1 or prefix != previous, "no repeated question at the shuffle boundary")
						seen.append(prefix)
						previous = prefix
					seen.sort()
					_check(seen == range(limit), "each shuffle cycle covers every prefix exactly once")


func _check_scale_theory() -> void:
	var score := Progress.new()
	for clef: Notes.Clef in Notes.Clef.values():
		var low := 60 if clef == Notes.Clef.TREBLE else 36
		for signature: int in MAJORS:
			var names: PackedStringArray = MAJORS[signature][1].split(" ")
			var tonic: int = low + MAJORS[signature][0]
			var session := Training.new(clef, Training.Mode.SCALE, 3, signature)
			for repetition in range(4):
				var exercise := session.next()
				var descending := repetition % 2 == 1
				_check(Exercises.is_valid(exercise) and exercise.key_signature == signature and exercise.clef == clef
					and exercise.template_id == ("descending" if descending else "ascending"), "the written key stays fixed while direction alternates")
				var letters := {}
				score.reset(exercise)
				for index in range(8):
					var degree := 7 - index if descending else index
					var expected_midi: int = tonic + OFFSETS[degree]
					var expected: String = names[degree]
					var alteration := int(expected.ends_with("♯")) - int(expected.ends_with("♭"))
					var expected_octave := floori((expected_midi - int(WHITE[expected[0]]) - alteration) / 12.0) - 1
					var note := exercise.notes[index]
					letters[note.letter] = true
					_check(note.midi == expected_midi and note.midi >= low and note.midi < low + 24
						and note.written_name() == expected + str(expected_octave) and note.accidental == alteration,
						"scale uses the expected spelling, exact written octave and correct playable MIDI interval")
					var other_octave := low + posmod(note.midi - low + 12, 24)
					_check(score.press(other_octave) == Progress.Result.WRONG and score.completed == index,
						"scale rejects the same pitch class in the other octave")
					_check(score.press(note.midi) == (Progress.Result.COMPLETE if index == 7 else Progress.Result.CORRECT),
						"scale accepts the exact MIDI note in both directions")
				_check(letters.size() == 7, "seven distinct diatonic letters")
				for measure in exercise.measures:
					var signs := Exercises.accidental_signs(measure, signature)
					_check(signs == [PackedInt32Array([3]), PackedInt32Array([3]), PackedInt32Array([3]), PackedInt32Array([3])],
						"four notes per bar and no redundant accidentals")


func _check_games(settings_path: String) -> void:
	await _open_melodies()
	var choices: Array[Button] = _menu._exercise_buttons
	_check(choices.size() == 5 and choices[Exercises.Kind.KEY_SIGNATURES].get_index() == 4,
		"Key Signatures follows the four existing exercises")
	await _capture("01-melody-selection")
	await _activate(choices[Exercises.Kind.FIRST_PHRASES])
	await _activate(_menu._start)
	var piano_rect := _game._piano.get_global_rect()
	var first := _game._progress.exercise
	_check(Exercises.is_valid(first) and first.notes.size() == 4 and first.measures.size() == 1,
		"First Phrases opens with four connected notes")
	await _back()
	await _activate(choices[Exercises.Kind.KEY_SIGNATURES])
	_check(_menu._order_settings.is_visible_in_tree() and not _menu._scale_settings.is_visible_in_tree()
		and not _menu._difficulty_section.is_visible_in_tree() and not _menu._length_section.is_visible_in_tree(),
		"order configuration shows only its settings and clef")
	await _activate(_menu._order_count_buttons[6])
	_menu._scroll.ensure_control_visible(_menu._clef_buttons[0])
	await _settle()
	await _capture("02-order-configuration")
	await _activate(_menu._start)
	_check(root.size.x > root.size.y and _game._key_training.order_limit == 7
		and _game._piano.get_global_rect() == piano_rect, "normal start opens the selected order practice with the original landscape piano")
	await _show_order(1, 1, "03-one-sharp")
	await _show_order(1, 4, "04-four-sharps")
	await _show_order(-1, 1, "05-one-flat")
	await _show_order(1, 6, "")
	_audio_notes.clear()
	_play(61)
	_check(_game._staff._signature == 6 and _game._piano._red_until.has(1), "wrong black key flashes red without revealing the sign")
	await create_timer(_game._piano.WRONG_MS / 1000.0 + 0.06).timeout
	_play(72)
	_check(_game._staff._signature == 7 and _game._signature_prompt.text == "B♯ = C"
		and _game._piano._green_until.has(12) and _audio_notes == [61, 72], "correct higher white key sounds and reveals B sharp with feedback")
	await _capture("06-seven-sharps-enharmonic")
	await create_timer(MelodyGame.SUCCESS_SECONDS + 0.1).timeout
	_check(_game._signature_prompt.text == Training.QUESTION and _game._progress.completed == 0
		and _game._key_training.order_limit == 7, "order resumes on the chosen direction and maximum after the usual pause")
	await _back()
	await _activate(_menu._order_direction_buttons[1])
	await _activate(_menu._key_training_buttons[Training.Mode.SCALE])
	_check(_menu._scale_settings.is_visible_in_tree() and not _menu._order_settings.is_visible_in_tree()
		and _menu._major_key_buttons.size() == 14, "scale offers the fourteen written sharp/flat choices plus C")
	await _start_scale(2, Notes.Clef.TREBLE, "07-d-major-treble")
	var ascending := _game._progress.exercise
	_audio_notes.clear()
	_play(74)
	_check(_game._progress.completed == 0 and _game._piano._red_until.has(14), "the other tonic octave gives red feedback")
	_play(62)
	_check(_game._staff.note_ink(0) == Finish.SUCCESS_GREEN and _game._staff.note_ink(1) == _game._staff.TARGET_INK
		and _audio_notes == [74, 62], "touch advances the scale and sends the exact sounding MIDI to audio")
	for note in ascending.notes.slice(1):
		_play(note.midi)
	await create_timer(MelodyGame.SUCCESS_SECONDS + 0.1).timeout
	var descending := _game._progress.exercise
	_check(descending.template_id == "descending" and descending.key_signature == 2 and descending.notes[0].midi == 74,
		"playing the scale starts descending D major automatically")
	for note in descending.notes:
		_play(note.midi)
	await create_timer(MelodyGame.SUCCESS_SECONDS + 0.1).timeout
	_check(_game._progress.exercise.template_id == "ascending" and _game._progress.exercise.key_signature == 2,
		"completing descending practice returns to ascending without changing key")
	await _back()
	await _start_scale(-6, Notes.Clef.TREBLE, "08-g-flat-major-treble")
	await _back()
	await _start_scale(-7, Notes.Clef.TREBLE, "09-c-flat-major-treble")
	_check(_game._progress.exercise.notes[0].written_name() == "C♭5"
		and _game._progress.exercise.notes[7].written_name() == "C♭6", "treble C flat is written C flat 5 to C flat 6")
	await _back()
	await _start_scale(-7, Notes.Clef.BASS, "10-c-flat-major-bass")
	_check(_game._progress.exercise.notes[0].written_name() == "C♭3"
		and _game._progress.exercise.notes[7].midi == 59, "bass C flat uses the lower keyboard window")
	await _back()
	var saved := Settings.new(settings_path)
	saved.load_settings()
	_check(saved.melody_kind == Exercises.Kind.KEY_SIGNATURES and saved.melody_key_training == Training.Mode.SCALE
		and saved.melody_order_limit == -7 and saved.melody_major_signature == -7 and saved.melody_clef == Notes.Clef.BASS,
		"both exercises' settings persist alongside the selected clef")


func _small_configuration() -> void:
	await _open_melodies()
	await _activate(_menu._exercise_buttons[Exercises.Kind.KEY_SIGNATURES])
	await _activate(_menu._key_training_buttons[Training.Mode.SCALE])
	await _activate(_menu._major_group_buttons[2])
	await _activate(_menu._major_key_buttons[-7])
	_menu._scroll.ensure_control_visible(_menu._clef_buttons[0])
	await _settle()
	for button: Button in _menu._key_training_buttons + _menu._major_group_buttons + [_menu._major_key_buttons[-7], _menu._clef_buttons[0]]:
		var pixels: Rect2 = root.get_final_transform() * button.get_global_rect()
		_check(pixels.size.x >= 44.0 and pixels.size.y >= 44.0 and root.get_visible_rect().end.x >= button.get_global_rect().end.x,
			"configuration choices are readable and wide enough in the small portrait window")
	_check(_app.preferences.melody_major_signature == -7 and _menu._major_key_buttons[-7].button_pressed,
		"the rare written key is selectable from the compact flat group")
	await _capture("11-small-portrait-configuration")


func _start_scale(signature: int, clef: Notes.Clef, capture: String) -> void:
	await _activate(_menu._major_group_buttons[1 if signature > 0 else 2])
	await _activate(_menu._major_key_buttons[signature])
	await _activate(_menu._clef_buttons[clef])
	await _activate(_menu._start)
	var scale := _game._progress.exercise
	_check(scale.clef == clef and scale.key_signature == signature and _game._signature_prompt.text == scale.key_name
		and _game._staff.visible_measures() == Vector2i(0, 2), "chosen clef, signature and both scale bars fit in the game")
	await _capture(capture)


func _show_order(direction: int, prefix: int, capture: String) -> void:
	_game._show_exercise(Training.order_question(direction, prefix, Notes.Clef.TREBLE))
	_check(_game._staff._signature == direction * prefix and _game._signature_prompt.text == Training.QUESTION
		and _game._staff.visible_measures() == Vector2i.ZERO and _game._staff.staff_space() > 0.0,
		"order renders the staff and its partial signature without a written answer note")
	if not capture.is_empty():
		await _capture(capture)


func _open_melodies() -> void:
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])


func _back() -> void:
	_app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	_check(root.size == _portrait and _menu.visible and _game._success.is_stopped(), "Back restores portrait and cancels pending feedback")


func _activate(button: Button) -> void:
	var scroll: ScrollContainer = _menu._home_scroll if _menu._home_scroll.visible else _menu._scroll
	if scroll.is_ancestor_of(button):
		scroll.ensure_control_visible(button)
		await _settle()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
	await _settle()


func _play(midi: int) -> void:
	var piano := _game._piano
	var offset := midi - Exercises.first_midi(_game._progress.exercise.clef)
	var octave := floori(offset / 12.0)
	var white := Chords.WHITE_PITCHES.find(posmod(offset, 12))
	var rect := piano.white_rect(octave * 7 + white) if white >= 0 else piano.black_rect(
		octave * 7 + piano.BLACK_BOUNDARIES[Chords.BLACK_PITCHES.find(posmod(offset, 12))])
	var point := piano.global_position + Vector2(rect.get_center().x, rect.size.y * (0.86 if white >= 0 else 0.5))
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = pressed
		root.push_input(touch, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(filename: String) -> void:
	if not _graphical:
		return
	var focused := root.gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	await _settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == root.size and image.save_png(OUTPUT.path_join(filename + ".png")) == OK, "screenshot " + filename)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
