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
const OUTPUT := "res://builds/screenshots/0.7.12-intervals"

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
	seed(712)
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
	expect(fresh.intervals.profile == Intervals.Profile.CLOSE and fresh.intervals.focus == Intervals.ALL_INTERVALS
		and fresh.intervals.clef == Notes.Clef.TREBLE, "clean install starts on Close, All, treble")
	var legacy := ConfigFile.new()
	legacy.set_value("melodies", "kind", Exercises.Kind.INTERVAL)
	legacy.set_value("melodies", "difficulty", Exercises.Difficulty.ADVANCED)
	legacy.set_value("melodies", "clef", Notes.Clef.BASS)
	legacy.set_value("harmony", "by_measure", false)
	expect(legacy.save(path) == OK, "write legacy settings")
	fresh.load_settings()
	expect(fresh.intervals.profile == Intervals.Profile.CLOSE and fresh.intervals.focus == Intervals.ALL_INTERVALS
		and fresh.intervals.clef == Notes.Clef.BASS, "legacy category defaults to Close and retains its bass clef")
	fresh.intervals.clef = Notes.Clef.TREBLE
	fresh.save()


func _check_workflow(path: String) -> void:
	var portrait := root.size
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	await _activate(_menu._exercise_buttons[Exercises.Kind.INTERVAL])
	await _settle()
	expect(_menu._interval_section.is_visible_in_tree() and _menu._interval_focus.item_count == 3
		and _menu._interval_focus.get_item_id(_menu._interval_focus.selected) == 0, "default configuration and two valid targets")
	await _capture("01-configuration")
	await _start(2)
	_choose_written_example(2)
	await _capture("02-profile-1")

	var first := _game._practice.question
	var correct := first.number - 2
	_click(_game._buttons[1 - correct])
	expect(_game._feedback.text == "Попробуйте ещё раз" and _game._practice.question == first
		and _game._feedback.get_theme_color("font_color") == _game._staff.ERROR_INK, "wrong choice is red and stays on the question")
	await create_timer(IntervalGame.RETRY_SECONDS + 0.1).timeout
	expect(_game._feedback.text.is_empty() and _game._practice.question == first
		and _attacks.is_empty(), "wrong feedback clears without autoplay or advancement")
	_clear_audio()
	_click(_game._buttons[correct])
	expect(_game._feedback.text == first.full_name() and _game._staff.note_ink(0) == Finish.SUCCESS_GREEN
		and _game._feedback.get_theme_color("font_color") == Finish.SUCCESS_GREEN, "correct response reveals full identity in green")
	_click(_game._buttons[correct])
	expect(_attacks == [first.midi_pitches()] and _single_attacks.is_empty(), "both notes are sent in one harmony call")
	await _capture("08-correct-answer")
	if _graphical:
		await create_timer(0.27).timeout
		_check_audio_pair()
	await create_timer(IntervalGame.FEEDBACK_SECONDS).timeout
	expect(_game._practice.question != first and _game._feedback.text.is_empty()
		and _attacks.size() == 1 and _audio._harmony_keys.all(func(voice: AudioStreamPlayer) -> bool: return not voice.playing),
		"advance clears feedback, releases voices and never sounds the next question early")

	await _back(portrait)
	await _select_profile(Intervals.Profile.THROUGH_FIFTH)
	await _start(4)
	await _capture("03-profile-2")
	await _back(portrait)
	await _select_profile(Intervals.Profile.THROUGH_OCTAVE)
	await _start(7)
	await _capture("04-profile-3")
	if _graphical:
		root.size = Vector2i(640, 320)
		await _settle()
		expect(root.size == Vector2i(640, 320), "small landscape fixture uses 640 × 320")
		_check_controls(7)
		await _capture("10-small-landscape")
	await _back(portrait)

	await _select_profile(Intervals.Profile.EXACT)
	await _start(7)
	_choose_written_example(3, true)
	await _capture("05-profile-4-number")
	var exact := _game._practice.question
	_click(_game._buttons[0])
	expect(_game._practice.stage == Intervals.Stage.NUMBER and _attacks.size() == 1, "wrong number stays silent")
	_click(_game._buttons[exact.number - 2])
	await _settle()
	expect(_game._practice.stage == Intervals.Stage.QUALITY and _game._practice.question == exact
		and _game._feedback.text.is_empty() and _attacks.size() == 1, "correct number advances only to quality")
	_check_controls(3)
	await _capture("06-profile-4-quality")
	var quality_index := exact.quality - Intervals.Quality.MAJOR
	_click(_game._buttons[(quality_index + 1) % 3])
	expect(_game._practice.stage == Intervals.Stage.QUALITY and _attacks.size() == 1, "wrong quality permits retry")
	_click(_game._sound)
	expect(not _audio.enabled, "gameplay sound button mutes shared audio")
	await create_timer(0.09).timeout
	_clear_audio()
	_click(_game._buttons[quality_index])
	expect(_game._feedback.text == exact.full_name() and _attacks.size() == 1, "muted correct answer still reveals the name")
	await create_timer(0.18).timeout
	if _graphical:
		for capture in _captures:
			expect(_audible_range(capture).x == -1, "muted recognition produces no mixer output")
	await _back(portrait)

	await _select_profile(Intervals.Profile.CLOSE)
	await _choose_focus(3)
	await _start(2)
	expect(_game._prompt.text == "Это терция?" and _game._buttons[0].text == "Да" and _game._buttons[1].text == "Нет",
		"targeted recognition asks a Yes/No question")
	await _capture("07-focused-third")
	await _back(portrait)
	await _select_profile(Intervals.Profile.EXACT)
	await _start(2)
	expect(_game._practice.stage == Intervals.Stage.QUALITY and _game._practice.question.number == 3,
		"changing to exact focused thirds starts directly with two quality choices")
	await _back(portrait)
	await _choose_focus(5)
	await _start(2)
	expect(_game._practice.stage == Intervals.Stage.RECOGNITION and _game._prompt.text == "Это квинта?",
		"focused perfect interval gets distractors instead of a one-answer quiz")
	await _back(portrait)
	await _select_profile(Intervals.Profile.CLOSE)
	expect(_app.preferences.intervals.focus == 0 and _menu._interval_focus.item_count == 3,
		"narrowing the profile clears an incompatible target")
	await _select_profile(Intervals.Profile.THROUGH_OCTAVE)
	await _activate(_menu._clef_buttons[Notes.Clef.BASS])
	await _start(7)
	expect(_game._staff._exercise.clef == Notes.Clef.BASS, "bass clef reaches the notation renderer")
	await _capture("09-bass")
	await _back(portrait)

	var saved := Settings.new(path)
	saved.load_settings()
	expect(saved.intervals.profile == Intervals.Profile.THROUGH_OCTAVE and saved.intervals.focus == 0
		and saved.intervals.clef == Notes.Clef.BASS and saved.arpeggios.clef == Notes.Clef.BASS
		and not saved.harmony_by_measure, "interval settings round-trip independently of legacy and Harmony settings")
	await create_timer(IntervalGame.FEEDBACK_SECONDS).timeout
	expect(_attacks.size() == 1 and _game._practice == null and _menu.visible,
		"exiting during muted feedback cancels the transition")


func _select_profile(profile: Intervals.Profile) -> void:
	await _activate(_menu._interval_profiles[profile])
	expect(_app.preferences.intervals.profile == profile, "profile changes via menu")


func _choose_focus(number: int) -> void:
	_menu._scroll.ensure_control_visible(_menu._interval_focus)
	await _settle()
	var option: OptionButton = _menu._interval_focus
	var index := option.get_item_index(number)
	option.select(index)
	option.item_selected.emit(index)
	await _settle()
	expect(_app.preferences.intervals.focus == number, "focus selection is applied")


func _choose_written_example(number: int, altered := false) -> void:
	for attempt in range(70):
		var question := _game._practice.question
		var has_sign := question.pitches.any(func(pitch: Exercises.SpelledNote) -> bool: return pitch.accidental != 0)
		if question.number == number and has_sign == altered:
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
		rect.position += (button.get_parent() as Control).position
		expect(bounds.encloses(rect) and rect.size.y * scale.y >= 44.0 and rect.size.x * scale.x >= 60.0,
			"answer is comfortably tappable inside the landscape viewport")
		for target in targets:
			expect(not target.intersects(rect), "answer buttons do not overlap")
		targets.append(rect)
	expect(targets.size() == button_count and _game._staff.staff_space() * scale.y >= 12.0,
		"expected number of choices and readable staff spacing")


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
