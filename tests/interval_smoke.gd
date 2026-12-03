extends SceneTree

const Main := preload("res://main.tscn")
const Intervals := preload("res://scripts/interval_recognition.gd")
const Preview := preload("res://scripts/interval_preview.gd")
const Theory := preload("res://tests/interval_theory.gd")
const IntervalGame := preload("res://scripts/interval_game.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Settings := preload("res://scripts/settings.gd")
const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const OUTPUT := "res://builds/screenshots/0.7.14-interval-menu"

var _app: Control
var _menu: Control
var _game: IntervalGame
var _audio: PianoAudio
var _graphical: bool
var _portrait_size: Vector2i
var _attacks: Array[Array] = []
var _single_attacks: Array[int] = []
var _captures: Array[AudioEffectCapture] = []
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(713)
	_graphical = DisplayServer.get_name() != "headless"
	if not _graphical:
		root.size = Vector2i(320, 640)
		Theory.new().run(self)
	_portrait_size = root.size
	var folder := "res://.godot/checks/intervals/%d" % OS.get_process_id()
	expect(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated settings fixture")
	if _graphical:
		expect(DirAccess.make_dir_recursive_absolute(OUTPUT) == OK, "screenshot directory")
	var path := folder.path_join("settings.cfg")
	_check_legacy(path)

	_app = Main.instantiate()
	_app.preferences = Settings.new(path)
	root.add_child(_app)
	_menu = _app.get_node("Menu")
	_game = _app.get_node("IntervalGame")
	_audio = _game.audio
	_audio.harmony_started.connect(func(midi: Array[int]) -> void: _attacks.append(midi))
	_audio.note_started.connect(func(midi: int) -> void: _single_attacks.append(midi))
	if _graphical:
		_monitor_audio()
	await _settle()
	await _check_workflow(path)
	_app.queue_free()
	await _settle()
	await _check_restart(path)
	for capture in _captures:
		AudioServer.remove_bus(AudioServer.bus_count - 1)
	print("Intervals %s: %d checks, %d failures." % ["graphical" if _graphical else "headless", _checks, _failures])
	quit(int(_failures > 0))


func _check_legacy(path: String) -> void:
	var fresh := Settings.new(path)
	fresh.load_settings()
	expect(not fresh.intervals.exact_identification and fresh.intervals.selected_numbers == [2, 3, 4, 5]
		and fresh.intervals.mode == Intervals.Mode.RECOGNITION and fresh.intervals.clef == Notes.Clef.TREBLE,
		"clean install starts on recognition, seconds through fifths, number identification and treble")
	var legacy := ConfigFile.new()
	legacy.set_value("melodies", "kind", Exercises.Kind.INTERVAL)
	legacy.set_value("melodies", "difficulty", Exercises.Difficulty.ADVANCED)
	legacy.set_value("melodies", "clef", Notes.Clef.BASS)
	legacy.set_value("harmony", "by_measure", false)
	for old_profile in range(4):
		legacy.set_value("interval_recognition", "profile", old_profile)
		legacy.set_value("interval_recognition", "focus", 3 if old_profile < 2 else 8)
		expect(legacy.save(path) == OK, "write legacy settings")
		fresh.load_settings()
		expect(fresh.intervals.exact_identification == (old_profile == 3)
			and fresh.intervals.selected_numbers == ([3] if old_profile < 2 else [8])
			and fresh.intervals.clef == Notes.Clef.BASS and not fresh.harmony_by_measure, "0.7.12 focus migrates")
	legacy.set_value("interval_recognition", "profile", 1)
	legacy.set_value("interval_recognition", "focus", 8)
	expect(legacy.save(path) == OK, "write invalid legacy focus fixture")
	fresh.load_settings()
	expect(fresh.intervals.selected_numbers == [2, 3, 4, 5], "invalid focus falls back to all supported numbers")
	const SECTION := "interval_recognition"
	const SELECTIONS := [[2, 3, 4, 5], [2, 8], [3, 5]]
	legacy.set_value(SECTION, "version", 1)
	legacy.set_value(SECTION, "mode", Intervals.Mode.CONSTRUCTION)
	legacy.set_value(SECTION, "clef", Notes.Clef.BASS)
	for profile in range(3):
		legacy.set_value(SECTION, "profile", profile)
		legacy.set_value(SECTION, "selected_numbers", SELECTIONS[profile])
		expect(legacy.save(path) == OK, "write 0.7.13 settings")
		fresh.load_settings()
		expect(fresh.intervals.exact_identification == (profile == 2) and fresh.intervals.selected_numbers == SELECTIONS[profile]
			and fresh.intervals.mode == Intervals.Mode.CONSTRUCTION and fresh.intervals.clef == Notes.Clef.BASS
			and fresh.melody_difficulty == Exercises.Difficulty.ADVANCED and not fresh.harmony_by_measure,
			"0.7.13 migration preserves checklist, mode, clef and other settings")
		fresh.save()
		var migrated := ConfigFile.new()
		expect(migrated.load(path) == OK and migrated.get_value(SECTION, "version", 0) == 2
			and migrated.get_value(SECTION, "exact_identification", null) == (profile == 2)
			and not migrated.has_section_key(SECTION, "profile") and not migrated.has_section_key(SECTION, "focus"),
			"schema 2 saves exact identification and removes obsolete keys")
		fresh.load_settings()
		expect(fresh.intervals.exact_identification == (profile == 2) and fresh.intervals.selected_numbers == SELECTIONS[profile],
			"migrated settings survive reload")
	fresh.intervals.clef = Notes.Clef.TREBLE
	fresh.intervals.mode = Intervals.Mode.RECOGNITION
	fresh.intervals.exact_identification = false
	fresh.intervals.set_selection([2, 3, 4, 5])
	fresh.save()


func _check_workflow(path: String) -> void:
	var portrait := root.size
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	await _activate(_menu._exercise_buttons[Exercises.Kind.INTERVAL])
	expect(_menu._interval_section.is_visible_in_tree() and not _menu._melody_choices.visible,
		"opens the dedicated interval settings from Melodies")
	_check_menu_and_previews(Notes.Clef.TREBLE)
	await _capture("01-default-treble-exact-off")
	await _activate(_menu._interval_targets[0], Vector2(0.84, 0.5))
	await _toggle_targets([4])
	expect(_app.preferences.intervals.selected_numbers == [3, 5], "two independent targets selected")
	await _start(7)
	_choose_written_example(3)
	expect(_game._practice.choices() == ["Секунда", "Терция", "Кварта", "Квинта", "Секста", "Септима", "Октава"]
		and _game._prompt.text == "Какой это интервал?", "thirds and fifths still offer all seven neutral answers")
	await _check_recognition_feedback()
	await _back(portrait)

	await _activate(_menu._interval_all_targets)
	expect(_app.preferences.intervals.selected_numbers == [2, 3, 4, 5, 6, 7, 8]
		and not _app.preferences.intervals.exact_identification, "All selects the seven interval numbers and leaves exact off")
	await _capture("02-all-treble-exact-off")
	await _start(7)
	_choose_written_example(8)
	if _graphical:
		root.size = Vector2i(640, 320)
		await _settle()
		_check_controls(7)
	await _back(portrait)

	await _toggle_targets([2, 4, 6, 7, 8])
	await _activate(_menu._interval_exact)
	expect(_app.preferences.intervals.exact_identification and _app.preferences.intervals.selected_numbers == [3, 5],
		"exact identification keeps both interval numbers selected")
	await _capture("03-thirds-and-fifths-exact-on")
	await _start(4)
	_choose_written_example(3, true)
	var exact := _game._practice.question
	var index := _game._practice.choices().find(exact.full_name())
	expect("Большая терция" in _game._practice.choices() and "Малая терция" in _game._practice.choices(),
		"exact recognition offers both third qualities in the same question")
	_click(_game._buttons[index])
	expect(_game._practice.complete and _game._feedback.text == exact.full_name() and _attacks.size() == 2,
		"one exact choice triggers full feedback and playback")
	await _back(portrait)

	await _activate(_menu._interval_all_targets)
	expect(_app.preferences.intervals.exact_identification and _app.preferences.intervals.selected_numbers.size() == 7,
		"All leaves exact on")
	await _toggle_targets([2, 4, 5, 6, 7, 8, 3])
	expect(_app.preferences.intervals.selected_numbers == [3] and _menu._interval_targets[1].button_pressed
		and _menu._interval_exact.button_pressed, "the last target remains selected and exact remains on")
	await _activate(_menu._interval_exact)
	await _capture("04-only-thirds-exact-off")
	await _start(7)
	expect(_game._practice.question.number == 3 and _game._prompt.text == "Какой это интервал?", "focused thirds keep a neutral prompt")
	await _back(portrait)

	await _activate(_menu._interval_modes[Intervals.Mode.CONSTRUCTION])
	expect(_app.preferences.intervals.selected_numbers == [3] and not _app.preferences.intervals.exact_identification,
		"switching exercises preserves interval numbers and exact identification")
	await _start(0)
	_choose_written_example(3)
	await _check_construction_feedback()
	await create_timer(IntervalGame.FEEDBACK_SECONDS + 0.10).timeout
	expect(_notation_pitches().size() == 1 and _game._feedback.text.is_empty() and _attacks.size() == 3,
		"next construction resets notation and remains silent")
	await _back(portrait)

	await _activate(_menu._interval_exact)
	await _start(0)
	_choose_written_example(3, true, true)
	var chromatic := _game._practice.question
	_click(_game._sound)
	expect(not _audio.enabled, "toolbar mutes the shared audio")
	await create_timer(0.09).timeout
	_clear_audio()
	_press_piano(chromatic.pitches[1].midi)
	expect(_notation_pitches().size() == 2 and _game._feedback.text.ends_with(chromatic.written_pair()) and _attacks.size() == 3,
		"black key gives written exact feedback while muted")
	var signs: PackedInt32Array = _game._staff._signs[0][0]
	expect(signs[1] == chromatic.pitches[1].accidental, "target accidental appears on the staff")
	await create_timer(0.12).timeout
	if _graphical:
		for capture in _captures:
			expect(_audible_range(capture).x == -1, "muted construction produces no mixer output")
		root.size = Vector2i(640, 320)
		await _settle()
		_check_controls(0)
	await _back(portrait)

	await _activate(_menu._clef_buttons[Notes.Clef.BASS])
	_check_menu_and_previews(Notes.Clef.BASS)
	await _capture("05-bass-only-thirds-exact-on")
	await _start(0)
	expect(_game._staff._exercise.clef == Notes.Clef.BASS and _game._practice.keyboard_base == 36,
		"bass clef reaches the staff and selects the corresponding fixed keyboard octave range")
	await _back(portrait)

	var saved := Settings.new(path)
	saved.load_settings()
	expect(saved.intervals.exact_identification and saved.intervals.selected_numbers == [3]
		and saved.intervals.mode == Intervals.Mode.CONSTRUCTION and saved.intervals.clef == Notes.Clef.BASS
		and saved.arpeggios.clef == Notes.Clef.BASS and saved.melody_clef == Notes.Clef.BASS
		and saved.melody_difficulty == Exercises.Difficulty.ADVANCED and not saved.harmony_by_measure,
		"mode, exact identification, clef and selection round-trip independently of other exercises")
	await create_timer(IntervalGame.FEEDBACK_SECONDS).timeout
	expect(_attacks.size() == 3 and _game._practice == null and _menu.visible, "leaving during feedback cancels the transition")


func _check_menu_and_previews(clef: Notes.Clef) -> void:
	var scroll: ScrollContainer = _menu._scroll
	var grid := _menu._interval_exact.get_parent() as GridContainer
	var cells := grid.get_children()
	var scale := root.get_final_transform().get_scale()
	expect(grid.columns == 2 and cells.size() == 8 and cells[6] == _menu._interval_targets[6]
		and cells[7] == _menu._interval_exact, "exact identification occupies the rightmost cell in the octave row")
	var right_edge := scroll.get_global_rect().end.x
	var first := cells[0] as CheckBox
	for index in range(cells.size()):
		var cell := cells[index] as CheckBox
		var rect := cell.get_global_rect()
		var label := cell.get_child(0).get_child(0) as Label
		expect(cell.is_visible_in_tree() and absf(rect.size.x - first.size.x) <= 1.0 and rect.size.y == first.size.y
			and rect.end.x <= right_edge + 0.1 and rect.size.y * scale.y >= 44.0,
			"checkbox card %d fits the viewport at a consistent tappable size (%s)" % [index + 1, rect])
		expect(label.get_visible_line_count() == label.get_line_count() and (index == 7 or label.get_line_count() == 1),
			"the label for card %d fits and keeps each interval name together" % (index + 1))
		if index % 2 == 1:
			var left := (cells[index - 1] as CheckBox).get_global_rect()
			expect(is_equal_approx(left.position.y, rect.position.y) and left.end.x < rect.position.x,
				"each row has a left and right card")
	expect(Finish.safe_bounds(_menu).encloses(_menu._start.get_global_rect()) and _menu._start.visible
		and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"Start stays accessible and horizontal scrolling is disabled")
	const LETTERS := [1, 2, 3, 4, 5, 6, 0]
	const OFFSETS := [2, 4, 5, 7, 9, 11, 12]
	var base_midi := 60 if clef == Notes.Clef.TREBLE else 48
	var base_octave := 4 if clef == Notes.Clef.TREBLE else 3
	# C4 is a ledger line below E4. C3 is the second space above G2.
	var lower_step := -2 if clef == Notes.Clef.TREBLE else 3
	var baseline := -1.0
	for index in range(7):
		var preview: Preview = _menu._interval_previews[index]
		expect(preview.lower.clef == clef and preview.upper.clef == clef
			and preview.lower.midi == base_midi and preview.lower.octave == base_octave and preview.lower.letter == 0
			and preview.upper.midi == base_midi + OFFSETS[index] and preview.upper.letter == LETTERS[index]
			and preview.upper.octave == base_octave + int(index == 6), "each written and MIDI pitch matches the C-natural example")
		var space := preview.staff_space()
		var low := preview.note_center(preview.lower)
		var high := preview.note_center(preview.upper)
		expect(preview.lower.step == lower_step and preview.upper.step == lower_step + index + 1
			and is_equal_approx(low.y, preview.staff_bottom() - lower_step * space * 0.5)
			and is_equal_approx(low.y - high.y, (index + 1) * space * 0.5),
			"the noteheads occupy the correct staff positions for the numbered interval")
		var expected_ledgers: Array = [-2] if clef == Notes.Clef.TREBLE else []
		expect(Notes.ledger_steps(preview.lower.step) == expected_ledgers and
			Notes.ledger_steps(preview.upper.step) == ([10] if clef == Notes.Clef.BASS and index == 6 else []),
			"treble C4 and bass octave C4 have the correct ledger lines")
		if index == 0:
			baseline = low.y
		expect(is_equal_approx(low.y, baseline), "all lower C noteheads share one baseline")
		expect(high.x - low.x > 1.18 * space if index == 0 else is_equal_approx(low.x, high.x),
			"the second is displaced sideways and all other intervals are aligned")
		var inset := Rect2(Vector2.ZERO, preview.size).grow(-0.65 * space)
		expect(inset.has_point(low) and inset.has_point(high) and space * scale.y >= 4.0,
			"both glyph centers fit inside the readable preview with room for their noteheads")


func _check_restart(path: String) -> void:
	_app = Main.instantiate()
	_app.preferences = Settings.new(path)
	root.add_child(_app)
	_menu = _app.get_node("Menu")
	await _settle()
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	expect(_menu._melody_choices.visible and not _menu._interval_section.visible,
		"restarting opens the regular Melodies exercise list before choosing intervals")
	await _activate(_menu._exercise_buttons[Exercises.Kind.INTERVAL])
	expect(_menu._interval_modes[Intervals.Mode.CONSTRUCTION].button_pressed and _menu._interval_exact.button_pressed
		and _menu._interval_targets[1].button_pressed and _menu._clef_buttons[Notes.Clef.BASS].button_pressed,
		"restarting recreates the saved controls through the normal menu")
	_click(_menu._back)
	await _settle()
	expect(_menu._melody_choices.visible and not _menu._interval_section.visible,
		"Back from interval settings returns to the Melodies exercise list")
	_app.queue_free()
	await _settle()


func _check_recognition_feedback() -> void:
	var first := _game._practice.question
	var correct := first.number - 2
	_click(_game._buttons[(correct + 1) % 7])
	expect(_game._feedback.text == "Попробуйте ещё раз" and _game._practice.question == first
		and _game._feedback.get_theme_color("font_color") == _game._staff.ERROR_INK, "wrong choice is red and stays on the question")
	await create_timer(IntervalGame.RETRY_SECONDS + 0.1).timeout
	expect(_game._feedback.text.is_empty() and _game._practice.question == first
		and _attacks.is_empty(), "wrong feedback clears silently")
	_clear_audio()
	_click(_game._buttons[correct])
	expect(_game._feedback.text == first.full_name() and _game._staff.note_ink(0) == Finish.SUCCESS_GREEN,
		"correct response reveals full identity in green")
	_click(_game._buttons[correct])
	expect(_attacks == [first.midi_pitches()] and _single_attacks.is_empty(), "both notes are sent in one harmony call")
	if _graphical:
		await create_timer(0.27).timeout
		_check_audio_pair()
	await create_timer(IntervalGame.FEEDBACK_SECONDS).timeout
	expect(_game._practice.question != first and _game._feedback.text.is_empty() and _attacks.size() == 1
		and _audio._harmony_keys.all(func(voice: AudioStreamPlayer) -> bool: return not voice.playing),
		"next question clears feedback and releases the harmony voices")


func _check_construction_feedback() -> void:
	var question := _game._practice.question
	var target := question.pitches[1].midi
	var first := _game._practice.keyboard_base
	var wrong_octave := target + 12 if target < first + 12 else target - 12
	expect(_notation_pitches() == [question.pitches[0]] and _game._piano._green_keys.is_empty()
		and _game._piano._green_until.is_empty() and not _game._prompt.text.contains(question.pitches[1].written_name()),
		"only the reference is rendered and no target key is highlighted")
	_press_piano(wrong_octave)
	expect(_notation_pitches().size() == 1 and _game._practice.question == question
		and _game._feedback.get_theme_color("font_color") == _game._staff.ERROR_INK
		and _game._staff.note_ink(0) == _game._staff.INK and _attacks.size() == 2,
		"wrong octave produces red feedback without revealing target or playing the interval")
	_clear_audio()
	_press_piano(target)
	expect(_notation_pitches() == question.pitches and _game._staff.note_ink(0) == Finish.SUCCESS_GREEN
		and _game._feedback.text == "%s · %s" % [question.full_name(), question.written_pair()],
		"one correct key reveals both written pitches and the full interval")
	expect(_attacks.size() == 3 and _attacks.back() == question.midi_pitches() and _single_attacks.is_empty(),
		"construction plays both pitches together on the same harmony call")
	if _graphical:
		await create_timer(0.25).timeout
		_check_audio_pair()


func _notation_pitches() -> Array[Exercises.SpelledNote]:
	return _game._staff._exercise.measures[0].events[0].pitches


func _press_piano(midi: int) -> void:
	var key := midi - _game._practice.keyboard_base
	var pitch_class := key % 12
	var octave := floori(key / 12.0)
	var whites := [0, 2, 4, 5, 7, 9, 11]
	var blacks := [1, 3, 6, 8, 10]
	var index := whites.find(pitch_class)
	var piano := _game._piano
	var location: Vector2
	if index != -1:
		var rect := piano.white_rect(octave * 7 + index)
		location = Vector2(rect.get_center().x, rect.size.y * 0.84)
	else:
		location = piano.black_rect(octave * 7 + piano.BLACK_BOUNDARIES[blacks.find(pitch_class)]).get_center()
	expect(piano.key_at(location) == key, "fixture points at the exact requested piano key")
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 1
		event.pressed = pressed
		event.position = piano.position + location
		root.push_input(event, true)


func _toggle_targets(numbers: Array[int]) -> void:
	for number in numbers:
		await _activate(_menu._interval_targets[number - 2])


func _choose_written_example(number: int, altered := false, black_target := false) -> void:
	for attempt in range(90):
		var question := _game._practice.question
		var has_sign := question.pitches.any(func(pitch: Exercises.SpelledNote) -> bool: return pitch.accidental != 0)
		if question.number == number and has_sign == altered and (
				not black_target or question.pitches[1].midi % 12 in [1, 3, 6, 8, 10]):
			return
		_game._advance()
	expect(false, "screenshot fixture found the requested spelling")


func _start(button_count: int) -> void:
	_click(_menu._start)
	await _settle()
	expect(_game.visible and not _app._melody_game.visible and root.size.x > root.size.y
		and _game._staff.visible_measures() == Vector2i(0, 1) and _game._feedback.text.is_empty(),
		"notation opens in a dedicated landscape screen with no visible answer")
	_check_controls(button_count)


func _back(portrait: Vector2i) -> void:
	_click(_game._menu)
	await _settle()
	expect(_menu.visible and not _game.visible and _game._practice == null and root.size == portrait,
		"Back restores configuration and portrait mode")


func _check_controls(button_count: int) -> void:
	var scale := root.get_final_transform().get_scale()
	var bounds := Finish.safe_bounds(_game)
	var targets: Array[Rect2] = []
	for button in _game._buttons:
		if not button.visible:
			continue
		var rect := button.get_rect()
		expect(bounds.encloses(rect) and rect.size.y * scale.y >= 43.8 and rect.size.x * scale.x >= 60.0,
			"answer is comfortably tappable inside the landscape viewport")
		var font_width := button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, button.get_theme_font_size("font_size")).x
		expect(font_width + 16 <= rect.size.x, "answer fits without truncation")
		for target in targets:
			expect(not target.intersects(rect), "answer buttons do not overlap")
		targets.append(rect)
	var piano := _game._piano
	expect(targets.size() == button_count and piano.visible == (button_count == 0), "only relevant answer controls are visible")
	if piano.visible:
		expect(bounds.encloses(piano.get_rect()) and piano.size.y >= bounds.size.y * 0.65
			and piano.size.x >= bounds.size.x * 0.98 and piano.white_rect(0).size.x * scale.x >= 40.0,
			"construction retains the two-octave keyboard's full-width keys and depth")
		expect(not piano.get_rect().intersects(_game._staff.get_rect())
			and not piano.get_rect().intersects(_game._feedback.get_rect())
			and not _game._staff.get_rect().intersects(_game._prompt.get_rect())
			and not _game._feedback.get_rect().intersects(_game._prompt.get_rect()), "notation, labels and piano do not overlap")
		expect(_game._staff.staff_space() * scale.y >= 8.0, "construction staff is readable")
	else:
		expect(_game._staff.staff_space() * scale.y >= 12.0, "recognition staff is readable")


func _monitor_audio() -> void:
	for index in range(2):
		var voice := _audio._new_harmony_voice()
		_audio._harmony_keys.append(voice)
		AudioServer.add_bus()
		var bus_index := AudioServer.bus_count - 1
		var bus_name := "IntervalTest%d" % index
		AudioServer.set_bus_name(bus_index, bus_name)
		voice.bus = StringName(bus_name)
		var capture := AudioEffectCapture.new()
		AudioServer.add_bus_effect(bus_index, capture)
		_captures.append(capture)


func _clear_audio() -> void:
	AudioServer.lock()
	for capture in _captures:
		capture.clear_buffer()
	AudioServer.unlock()


func _audible_range(capture: AudioEffectCapture) -> Vector2i:
	var samples := capture.get_buffer(capture.get_frames_available())
	var audible := Vector2i(-1, -1)
	for index in range(samples.size()):
		if maxf(absf(samples[index].x), absf(samples[index].y)) > 0.00001:
			if audible.x == -1:
				audible.x = index
			audible.y = index
	return audible


func _check_audio_pair() -> void:
	var first := _audible_range(_captures[0])
	var second := _audible_range(_captures[1])
	var spread := absf(float(first.x - second.x)) / AudioServer.get_mix_rate()
	expect(first.x >= 0 and second.x >= 0 and min(first.y, second.y) > max(first.x, second.x)
		and spread <= 0.012, "both mixer tracks have overlapping audio and simultaneous attacks")
	print("Interval audio onset spread: %.2f ms." % (spread * 1000.0))


func _click(control: Control, fraction := Vector2(0.5, 0.5)) -> void:
	var rect := control.get_global_rect()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = rect.position + rect.size * fraction
		root.push_input(event, true)


func _activate(control: Control, fraction := Vector2(0.5, 0.5)) -> void:
	var scroll: ScrollContainer = _menu._home_scroll if _menu._home_scroll.visible else _menu._scroll
	scroll.ensure_control_visible(control)
	await _settle()
	_click(control, fraction)
	await _settle()


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(name: String) -> void:
	if not _graphical:
		return
	await _settle()
	await RenderingServer.frame_post_draw
	var filename := OUTPUT.path_join("%dx%d-%s.png" % [_portrait_size.x, _portrait_size.y, name])
	expect(root.get_texture().get_image().save_png(filename) == OK, "capture " + name)


func expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
