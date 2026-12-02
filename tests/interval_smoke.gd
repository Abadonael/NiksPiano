extends SceneTree

const Main := preload("res://main.tscn")
const Intervals := preload("res://scripts/interval_recognition.gd")
const Theory := preload("res://tests/interval_theory.gd")
const IntervalGame := preload("res://scripts/interval_game.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Settings := preload("res://scripts/settings.gd")
const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const OUTPUT := "res://builds/screenshots/0.7.13-intervals"

var _app: Control
var _menu: Control
var _game: IntervalGame
var _audio: PianoAudio
var _graphical: bool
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
	for capture in _captures:
		AudioServer.remove_bus(AudioServer.bus_count - 1)
	print("Intervals %s: %d checks, %d failures." % ["graphical" if _graphical else "headless", _checks, _failures])
	quit(int(_failures > 0))


func _check_legacy(path: String) -> void:
	var fresh := Settings.new(path)
	fresh.load_settings()
	expect(fresh.intervals.profile == Intervals.Profile.THROUGH_FIFTH and fresh.intervals.selected_numbers == [2, 3, 4, 5]
		and fresh.intervals.mode == Intervals.Mode.RECOGNITION and fresh.intervals.clef == Notes.Clef.TREBLE,
		"clean install starts on recognition, through fifth, all targets and treble")
	var legacy := ConfigFile.new()
	legacy.set_value("melodies", "kind", Exercises.Kind.INTERVAL)
	legacy.set_value("melodies", "difficulty", Exercises.Difficulty.ADVANCED)
	legacy.set_value("melodies", "clef", Notes.Clef.BASS)
	legacy.set_value("harmony", "by_measure", false)
	const PROFILES := [Intervals.Profile.THROUGH_FIFTH, Intervals.Profile.THROUGH_FIFTH,
		Intervals.Profile.THROUGH_OCTAVE, Intervals.Profile.EXACT]
	for old_profile in range(PROFILES.size()):
		legacy.set_value("interval_recognition", "profile", old_profile)
		legacy.set_value("interval_recognition", "focus", 3 if old_profile < 2 else 8)
		expect(legacy.save(path) == OK, "write legacy settings")
		fresh.load_settings()
		expect(fresh.intervals.profile == PROFILES[old_profile] and fresh.intervals.selected_numbers == ([3] if old_profile < 2 else [8])
			and fresh.intervals.clef == Notes.Clef.BASS and not fresh.harmony_by_measure, "each old profile and valid focus migrate")
	legacy.set_value("interval_recognition", "profile", 1)
	legacy.set_value("interval_recognition", "focus", 8)
	expect(legacy.save(path) == OK, "write invalid legacy focus fixture")
	fresh.load_settings()
	expect(fresh.intervals.selected_numbers == [2, 3, 4, 5], "invalid focus falls back to all supported numbers")
	fresh.intervals.clef = Notes.Clef.TREBLE
	fresh.save()


func _check_workflow(path: String) -> void:
	var portrait := root.size
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	await _activate(_menu._exercise_buttons[Exercises.Kind.INTERVAL])
	expect(_menu._interval_section.is_visible_in_tree() and _menu._interval_targets[3].visible
		and not _menu._interval_targets[4].visible, "portrait configuration shows only profile targets")
	await _capture("01-configuration")
	await _toggle_targets([2, 4])
	expect(_app.preferences.intervals.selected_numbers == [3, 5], "two independent targets selected")
	await _capture("02-multiple-targets")
	await _start(4)
	_choose_written_example(3)
	expect(_game._practice.choices() == ["Секунда", "Терция", "Кварта", "Квинта"]
		and _game._prompt.text == "Какой это интервал?", "thirds and fifths still offer all four neutral answers")
	await _capture("03-recognition-fifth")
	await _check_recognition_feedback()
	await _back(portrait)

	await _select_profile(Intervals.Profile.THROUGH_OCTAVE)
	expect(_app.preferences.intervals.selected_numbers == [3, 5], "profile change retains selected numbers")
	await _activate(_menu._interval_all_targets)
	expect(_app.preferences.intervals.selected_numbers == [2, 3, 4, 5, 6, 7, 8], "All selects the entire profile")
	await _start(7)
	_choose_written_example(7)
	await _capture("04-recognition-octave")
	if _graphical:
		root.size = Vector2i(640, 320)
		await _settle()
		_check_controls(7)
		await _capture("10a-small-recognition")
	await _back(portrait)

	await _select_profile(Intervals.Profile.EXACT)
	await _start(4)
	_choose_written_example(3, true)
	var exact := _game._practice.question
	var index := _game._practice.choices().find(exact.full_name())
	expect("Большая терция" in _game._practice.choices() and "Малая терция" in _game._practice.choices(),
		"exact recognition offers both third qualities in the same question")
	await _capture("05-recognition-exact")
	_click(_game._buttons[index])
	expect(_game._practice.complete and _game._feedback.text == exact.full_name() and _attacks.size() == 2,
		"one exact choice triggers full feedback and playback")
	await _back(portrait)

	await _select_profile(Intervals.Profile.THROUGH_FIFTH)
	await _toggle_targets([2, 4, 5, 3])
	expect(_app.preferences.intervals.selected_numbers == [3], "last target cannot be deselected")
	await _start(4)
	expect(_game._practice.question.number == 3 and _game._prompt.text == "Какой это интервал?", "focused thirds keep a neutral prompt")
	await _capture("06-recognition-thirds")
	await _back(portrait)

	await _activate(_menu._interval_modes[Intervals.Mode.CONSTRUCTION])
	await _start(0)
	_choose_written_example(3)
	await _capture("07-construction-before")
	await _check_construction_feedback()
	await _capture("08-construction-correct")
	await create_timer(IntervalGame.FEEDBACK_SECONDS + 0.10).timeout
	expect(_notation_pitches().size() == 1 and _game._feedback.text.is_empty() and _attacks.size() == 3,
		"next construction resets notation and remains silent")
	await _back(portrait)

	await _select_profile(Intervals.Profile.EXACT)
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
	await _capture("09-construction-accidental")
	await create_timer(0.12).timeout
	if _graphical:
		for capture in _captures:
			expect(_audible_range(capture).x == -1, "muted construction produces no mixer output")
		root.size = Vector2i(640, 320)
		await _settle()
		_check_controls(0)
		await _capture("10b-small-construction")
	await _back(portrait)

	await _activate(_menu._clef_buttons[Notes.Clef.BASS])
	await _start(0)
	expect(_game._staff._exercise.clef == Notes.Clef.BASS and _game._practice.keyboard_base == 36,
		"bass clef reaches the staff and selects the corresponding fixed keyboard octave range")
	await _back(portrait)

	var saved := Settings.new(path)
	saved.load_settings()
	expect(saved.intervals.profile == Intervals.Profile.EXACT and saved.intervals.selected_numbers == [3]
		and saved.intervals.mode == Intervals.Mode.CONSTRUCTION and saved.intervals.clef == Notes.Clef.BASS
		and saved.arpeggios.clef == Notes.Clef.BASS and saved.melody_clef == Notes.Clef.BASS
		and saved.melody_difficulty == Exercises.Difficulty.ADVANCED and not saved.harmony_by_measure,
		"mode, profile, clef and selection round-trip independently of other exercises")
	await create_timer(IntervalGame.FEEDBACK_SECONDS).timeout
	expect(_attacks.size() == 3 and _game._practice == null and _menu.visible, "leaving during feedback cancels the transition")


func _check_recognition_feedback() -> void:
	var first := _game._practice.question
	var correct := first.number - 2
	_click(_game._buttons[(correct + 1) % 4])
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


func _select_profile(profile: Intervals.Profile) -> void:
	await _activate(_menu._interval_profiles[profile])
	expect(_app.preferences.intervals.profile == profile, "profile changes via menu")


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


func _click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = control.get_global_rect().get_center()
		root.push_input(event, true)


func _activate(control: Control) -> void:
	var scroll: ScrollContainer = _menu._home_scroll if _menu._home_scroll.visible else _menu._scroll
	scroll.ensure_control_visible(control)
	await _settle()
	_click(control)
	await _settle()


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(name: String) -> void:
	if not _graphical:
		return
	await _settle()
	await RenderingServer.frame_post_draw
	var filename := OUTPUT.path_join(name + ".png")
	expect(root.get_texture().get_image().save_png(filename) == OK, "capture " + name)


func expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
