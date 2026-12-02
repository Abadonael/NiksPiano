extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Reading := preload("res://scripts/melodic_reading.gd")
const Theory := preload("res://tests/melodic_reading_theory.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Chords := preload("res://scripts/chords.gd")
const Finish := preload("res://scripts/finish.gd")
const OUTPUT := "res://builds/screenshots/0.7.8-melodic-reading"

var _app: Control
var _menu: Control
var _game: Control
var _portrait: Vector2i
var _graphical: bool
var _checks := 0
var _failures := 0
var _audio: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_graphical = DisplayServer.get_name() != "headless"
	if not _graphical:
		root.size = Vector2i(320, 640)
		Theory.new().run(self)
	_portrait = root.size
	var folder := "res://.godot/checks/melodic-reading/%d" % OS.get_process_id()
	expect(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated settings fixture")
	var path := folder.path_join("settings.cfg")
	if _graphical:
		expect(DirAccess.make_dir_recursive_absolute(OUTPUT) == OK, "screenshot directory")
	_check_migration(folder.path_join("legacy.cfg"))
	_app = Main.instantiate()
	_app.preferences = Settings.new(path)
	root.add_child(_app)
	_menu = _app.get_node("Menu")
	_game = _app.get_node("MelodyGame")
	_game.audio.note_started.connect(func(midi: int) -> void: _audio.append(midi))
	await _settle()
	await _check_workflow(path)
	_game.audio.set_enabled(false)
	await create_timer(0.13).timeout
	_app.queue_free()
	await _settle()
	print("Melodic Reading %dx%d (%s): %d checks, %d failures" % [_portrait.x, _portrait.y,
		"graphical" if _graphical else "headless", _checks, _failures])
	quit(int(_failures > 0))


func _check_workflow(path: String) -> void:
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	await _activate(_menu._exercise_buttons[Exercises.Kind.PHRASE])
	var config: Reading.Configuration = _app.preferences.melodic_reading
	expect(not _menu._difficulty_section.is_visible_in_tree() and not _menu._length_section.is_visible_in_tree()
		and _menu._melodic_section.is_visible_in_tree() and not _menu._melodic_details.is_visible_in_tree(),
		"only the reading profile and summary appear initially")
	expect(_menu._melodic_summary.text.begins_with("C major · До мажор"), "C major is the default")
	for profile: Reading.Profile in Reading.Profile.values():
		await _activate(_menu._melodic_profile_buttons[profile])
		expect(config.profile == profile and int(config.leap) == profile and config.ledger == profile,
			"selecting profile %d applies both documented defaults" % profile)
		await _capture("config-%d" % (profile + 1), _menu._melodic_expand)

	await _activate(_menu._melodic_expand)
	await _capture("customization", _menu._melodic_ledger_buttons[0])
	await _activate(_menu._melodic_leap_buttons[Reading.Leap.THIRD])
	await _activate(_menu._melodic_ledger_buttons[0])
	await _activate(_menu._melodic_profile_buttons[Reading.Profile.COMPLEX])
	expect(config.profile == Reading.Profile.COMPLEX and config.leap == Reading.Leap.THIRD and config.ledger == 0,
		"reselecting the current profile retains explicit overrides")
	await _activate(_menu._start)
	var c_phrase: Exercises.Exercise = _game._progress.exercise
	var keyboard: Rect2 = _game._piano.get_global_rect()
	if c_phrase == null:
		expect(false, "Start opened Melodic Reading")
		return
	expect(root.size == Vector2i(_portrait.y, _portrait.x) and not _menu.visible and _game.visible,
		"real game opens in landscape")
	Theory.new().check_phrase(self, c_phrase, config)
	await _capture("c-major-third-no-ledgers")
	await _back()

	await _activate(_menu._melodic_sign_buttons[1])
	expect(config.signature == 0, "opening the sharp-key group leaves the current key selected")
	await _activate(_menu._melodic_key_buttons[1])
	await _capture("fixed-key-selector", _menu._melodic_key_buttons[1])
	expect(config.signature == 1 and config.leap == Reading.Leap.THIRD and config.ledger == 0,
		"changing to G major retains the advanced preset's overrides")
	await _activate(_menu._start)
	var exercise: Exercises.Exercise = _game._progress.exercise
	for attempt in range(120):
		if _has_repeat(exercise) and exercise.notes.any(func(note: Exercises.SpelledNote) -> bool: return note.letter == 3):
			break
		_game._next_exercise()
		exercise = _game._progress.exercise
	expect(_has_repeat(exercise) and exercise.notes.any(func(note: Exercises.SpelledNote) -> bool: return note.letter == 3),
		"a G-major phrase with repeated attacks and F sharp is available")
	await _capture("g-major-fixed-1")
	await _complete(exercise, true)
	for phrase_index in range(2, 4):
		await create_timer(0.94).timeout
		var next: Exercises.Exercise = _game._progress.exercise
		expect(next != exercise and _game._progress.completed == 0 and _game._staff._signature == 1
			and _game._signature_prompt.text == "G major · Соль мажор" and _game._piano.get_global_rect() == keyboard,
			"automatic advancement preserves the written key, geometry and keyboard")
		Theory.new().check_phrase(self, next, config)
		await _capture("g-major-fixed-%d" % phrase_index)
		if phrase_index == 2:
			await _complete(next, false)
		exercise = next
	await _back()

	await _activate(_menu._melodic_mode_buttons[1])
	await _activate(_menu._melodic_sign_buttons[0])
	await _activate(_menu._clef_buttons[Notes.Clef.BASS])
	var saved := Settings.new(path)
	saved.load_settings()
	expect(saved.melodic_reading.profile == Reading.Profile.COMPLEX and saved.melodic_reading.leap == Reading.Leap.THIRD
		and saved.melodic_reading.ledger == 0 and saved.melodic_reading.signature == 0 and saved.melodic_reading.minor
		and saved.melodic_reading.clef == Notes.Clef.BASS and saved.melody_clef == Notes.Clef.TREBLE,
		"all dedicated reading settings persist separately from other Melodies preferences")
	await _activate(_menu._start)
	Theory.new().check_phrase(self, _game._progress.exercise, config)
	expect(_game._signature_prompt.text == "A minor · Ля минор", "game displays the natural minor key")
	await _capture("a-natural-minor-bass")
	await _back()

	await _activate(_menu._melodic_profile_buttons[Reading.Profile.LEAPS])
	await _activate(_menu._melodic_profile_buttons[Reading.Profile.COMPLEX])
	expect(config.leap == Reading.Leap.TENTH and config.ledger == 3 and config.minor,
		"changing profiles reapplies defaults and retains the fixed key")
	await _activate(_menu._melodic_mode_buttons[0])
	await _activate(_menu._start)
	for attempt in range(120):
		exercise = _game._progress.exercise
		if exercise.attack_count == 16 and _largest_leap(exercise) >= 8 and _largest_ledger(exercise) >= 2:
			break
		_game._next_exercise()
	expect(exercise.attack_count == 16 and _largest_leap(exercise) >= 8 and _largest_ledger(exercise) >= 2,
		"complex bass material includes compound leaps and ledger lines")
	await _capture("c-major-leaps-and-ledgers-bass")
	await _complete(exercise, false)
	await _capture("c-major-leaps-final-page")
	await _back()

	config.clef = -1 as Notes.Clef
	_menu._refresh()
	expect(_menu._start.disabled and _menu._melodic_status.is_visible_in_tree(), "impossible configuration disables Start and explains it")
	await _activate(_menu._start)
	expect(_menu.visible and not _game.visible and _game._progress.exercise == null, "invalid Start never enters gameplay")


func _check_migration(path: String) -> void:
	var old := ConfigFile.new()
	old.set_value("melodies", "kind", Exercises.Kind.PHRASE)
	old.set_value("melodies", "difficulty", Exercises.Difficulty.ADVANCED)
	old.set_value("melodies", "length", 24)
	old.set_value("melodies", "clef", Notes.Clef.BASS)
	old.set_value("melodies", "major_signature", -6)
	old.set_value("harmony", "by_measure", false)
	expect(old.save(path) == OK, "legacy fixture saves")
	var loaded := Settings.new(path)
	loaded.load_settings()
	expect(loaded.melodic_reading.profile == Reading.Profile.STEPS and loaded.melodic_reading.leap == Reading.Leap.THIRD
		and loaded.melodic_reading.ledger == 0 and loaded.melodic_reading.signature == 0
		and loaded.melodic_reading.clef == Notes.Clef.BASS, "legacy settings seed the clef and use current teaching defaults")
	loaded.melodic_reading.signature = 5
	loaded.melodic_reading.clef = Notes.Clef.TREBLE
	loaded.save()
	loaded.load_settings()
	expect(loaded.melody_clef == Notes.Clef.BASS and loaded.melody_difficulty == Exercises.Difficulty.ADVANCED
		and loaded.melody_length == 24 and loaded.melody_major_signature == -6 and not loaded.harmony_by_measure,
		"legacy exercise, key-signature and Harmony Lab settings survive migration")
	old.load(path)
	old.set_value("melodic_reading", "version", 2)
	old.set_value("melodic_reading", "future_field", "keep")
	old.save(path)
	loaded.load_settings()
	loaded.save()
	old.load(path)
	expect(old.get_value("melodic_reading", "version") == 2 and old.get_value("melodic_reading", "future_field") == "keep"
		and old.get_value("melodic_reading", "signature") == 5, "an unknown settings version is preserved")


func _complete(exercise: Exercises.Exercise, test_input: bool) -> void:
	var paged := false
	var first_page: Vector2i = _game._staff.visible_measures()
	var repeated := false
	if test_input:
		var correct := exercise.notes[0].midi
		var wrong := correct + (1 if correct < 83 else -1)
		_touch(wrong, true)
		_touch(wrong, false)
		expect(_game._progress.completed == 0 and _game._piano._red_until.has(wrong - 60) and _audio.back() == wrong,
			"wrong touch sounds and shows red without advancing")
	for index in range(exercise.attack_count):
		var page: Vector2i = _game._staff.visible_measures()
		expect(index >> 2 in range(page.x, page.y) and _game._staff._signature == exercise.key_signature,
			"current attack stays visible with the fixed signature on every staff page")
		paged = paged or page.x > first_page.x
		var midi := exercise.notes[index].midi
		_touch(midi, true)
		if test_input and not repeated and index + 1 < exercise.attack_count and midi == exercise.notes[index + 1].midi:
			_touch(midi, true)
			expect(_game._progress.completed == index + 1 and _game._staff.note_ink(index) == Finish.SUCCESS_GREEN
				and _game._staff.note_ink(index + 1) == _game._staff.TARGET_INK,
				"held repeated note needs a fresh press, with completed green and current amber")
			repeated = true
		_touch(midi, false)
	expect(_game._progress.completed == exercise.attack_count and not _game._success.is_stopped(), "last press schedules automatic advancement")
	if exercise.attack_count == 16:
		expect(paged, "a long phrase turns its page while preserving the exercise")
	if test_input:
		expect(repeated, "actual touch input exercised consecutive identical notes")
	await _settle()


func _has_repeat(exercise: Exercises.Exercise) -> bool:
	for index in range(1, exercise.attack_count):
		if exercise.notes[index].midi == exercise.notes[index - 1].midi:
			return true
	return false


func _largest_leap(exercise: Exercises.Exercise) -> int:
	var largest := 0
	for index in range(1, exercise.attack_count):
		largest = maxi(largest, absi(exercise.notes[index].staff_step(exercise.clef) - exercise.notes[index - 1].staff_step(exercise.clef)))
	return largest


func _largest_ledger(exercise: Exercises.Exercise) -> int:
	var largest := 0
	for note in exercise.notes:
		largest = maxi(largest, Notes.ledger_steps(note.staff_step(exercise.clef)).size())
	return largest


func _back() -> void:
	await _activate(_game._menu)
	expect(root.size == _portrait and _menu.visible and _game._success.is_stopped(), "Back restores portrait and stops advancement")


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


func _touch(midi: int, pressed: bool) -> void:
	var offset := midi - Exercises.first_midi(_game._progress.exercise.clef)
	var octave := floori(offset / 12.0)
	var white := Chords.WHITE_PITCHES.find(posmod(offset, 12))
	var rect: Rect2 = _game._piano.white_rect(octave * 7 + white) if white >= 0 else _game._piano.black_rect(
		octave * 7 + _game._piano.BLACK_BOUNDARIES[Chords.BLACK_PITCHES.find(posmod(offset, 12))])
	var touch := InputEventScreenTouch.new()
	touch.position = _game._piano.global_position + Vector2(rect.get_center().x, rect.size.y * (0.86 if white >= 0 else 0.5))
	touch.pressed = pressed
	root.push_input(touch, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(label: String, scroll_to: Control = null) -> void:
	if not _graphical:
		return
	if scroll_to != null:
		_menu._scroll.ensure_control_visible(scroll_to)
	var focus := root.gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	await _settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var filename := "%dx%d-%s.png" % [_portrait.x, _portrait.y, label]
	expect(image.get_size() == root.size and image.save_png(OUTPUT.path_join(filename)) == OK, "screenshot " + filename)


func expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
