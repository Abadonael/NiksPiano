extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Reading := preload("res://scripts/melodic_reading.gd")
const Theory := preload("res://tests/melodic_reading_theory.gd")
const Keys := preload("res://scripts/key_theory.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Chords := preload("res://scripts/chords.gd")
const Finish := preload("res://scripts/finish.gd")
const OUTPUT := "res://builds/screenshots/0.7.9-melodies-ui"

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
	expect(not _menu._difficulty_section.is_visible_in_tree() and not _menu._arpeggio_section.is_visible_in_tree()
		and _menu._melodic_section.is_visible_in_tree() and _menu._melodic_key_toggle.is_visible_in_tree()
		and not _menu._melodic_details.is_visible_in_tree() and not _menu._melodic_key_options.is_visible_in_tree(),
		"profile and key are visible while both disclosures begin collapsed")
	_expect_key("C major · До мажор", "Без знаков")
	_check_configuration_layout()
	_check_collapsed_viewport()
	await _capture("01-collapsed")

	await _activate(_menu._melodic_key_toggle)
	expect(_menu._melodic_key_options.is_visible_in_tree() and not _menu._melodic_details.is_visible_in_tree(),
		"opening the key selector leaves advanced settings collapsed")
	await _activate(_menu._melodic_key_toggle)
	expect(not _menu._melodic_key_options.is_visible_in_tree(), "tapping the key row again closes it")
	await _activate(_menu._melodic_key_toggle)
	await _activate(_menu._melodic_sign_buttons[1])
	_expect_key("C major · До мажор", "Без знаков")
	_check_configuration_layout()
	_check_in_viewport(_menu._melodic_key_toggle)
	_check_in_viewport(_menu._melodic_key_buttons[7])
	await _capture("02-key-selector")
	await _activate(_menu._melodic_key_buttons[2])
	_expect_key("D major · Ре мажор", "2 диеза: F♯, C♯")
	expect(not _menu._melodic_key_options.is_visible_in_tree(), "selecting D major closes the key controls")
	for profile: Reading.Profile in Reading.Profile.values():
		await _activate(_menu._melodic_profile_buttons[profile])
		expect(config.profile == profile and int(config.leap) == profile and config.ledger == profile and config.signature == 2,
			"selecting profile %d applies both defaults and retains D major" % profile)
		_expect_key("D major · Ре мажор", "2 диеза: F♯, C♯")
		await _capture("04-d-major-profile-%d" % (profile + 1), _menu._clef_buttons[0])

	await _activate(_menu._melodic_expand)
	expect(_menu._melodic_details.is_visible_in_tree() and not _menu._melodic_key_options.is_visible_in_tree()
		and not _menu._melodic_details.is_ancestor_of(_menu._melodic_key_toggle)
		and not _menu._melodic_details.is_ancestor_of(_menu._melodic_key_options),
		"only the two advanced constraints expand")
	_check_configuration_layout()
	_check_in_viewport(_menu._melodic_expand)
	_check_in_viewport(_menu._melodic_ledger_buttons[0])
	await _capture("03-advanced", _menu._clef_buttons[0])
	await _activate(_menu._melodic_leap_buttons[Reading.Leap.THIRD])
	await _activate(_menu._melodic_ledger_buttons[0])
	await _activate(_menu._melodic_profile_buttons[Reading.Profile.COMPLEX])
	expect(config.profile == Reading.Profile.COMPLEX and config.leap == Reading.Leap.THIRD and config.ledger == 0,
		"reselecting the current profile retains explicit overrides")
	await _activate(_menu._melodic_key_toggle)
	expect(_menu._melodic_details.is_visible_in_tree() and _menu._melodic_key_options.is_visible_in_tree(),
		"independent sections can both be expanded")
	_check_configuration_layout()
	await _capture("06-both-open", _menu._melodic_key_toggle)
	await _capture("07-both-open-scrolled", _menu._clef_buttons[0])
	await _activate(_menu._melodic_key_buttons[1])
	_expect_key("G major · Соль мажор", "1 диез: F♯")
	expect(config.signature == 1 and config.leap == Reading.Leap.THIRD and config.ledger == 0,
		"changing D major to G major retains the advanced preset's overrides")
	expect(_menu._melodic_details.is_visible_in_tree() and not _menu._melodic_key_options.is_visible_in_tree(),
		"completing key selection only collapses the key selector")
	await _activate(_menu._melodic_expand)
	await _activate(_menu._start)
	var exercise: Exercises.Exercise = _game._progress.exercise
	var keyboard: Rect2 = _game._piano.get_global_rect()
	if exercise == null:
		expect(false, "Start opened Melodic Reading")
		return
	expect(root.size == Vector2i(_portrait.y, _portrait.x) and not _menu.visible and _game.visible,
		"real game opens in landscape")
	for attempt in range(120):
		if _has_repeat(exercise) and exercise.notes.any(func(note: Exercises.SpelledNote) -> bool: return note.letter == 3):
			break
		_game._next_exercise()
		exercise = _game._progress.exercise
	expect(_has_repeat(exercise) and exercise.notes.any(func(note: Exercises.SpelledNote) -> bool: return note.letter == 3),
		"a G-major phrase with repeated attacks and F sharp is available")
	await _complete(exercise, true)
	for phrase_index in range(2, 4):
		await create_timer(0.94).timeout
		var next: Exercises.Exercise = _game._progress.exercise
		expect(next != exercise and _game._progress.completed == 0 and _game._staff._signature == 1
			and _game._signature_prompt.text == "G major · Соль мажор" and _game._piano.get_global_rect() == keyboard,
			"automatic advancement preserves the written key, geometry and keyboard")
		Theory.new().check_phrase(self, next, config)
		if phrase_index == 2:
			await _complete(next, false)
		exercise = next
	await _back()
	_expect_key("G major · Соль мажор", "1 диез: F♯")
	expect(config.leap == Reading.Leap.THIRD and config.ledger == 0, "gameplay returns with the configured overrides")
	await _activate(_menu._back)
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	_expect_key("G major · Соль мажор", "1 диез: F♯")
	_check_collapsed_viewport()

	await _activate(_menu._melodic_key_toggle)
	await _activate(_menu._melodic_mode_buttons[1])
	_expect_key("E minor · Ми минор", "1 диез: F♯")
	await _activate(_menu._melodic_sign_buttons[0])
	_expect_key("A minor · Ля минор", "Без знаков")
	expect(not _menu._melodic_key_options.is_visible_in_tree(), "selecting the no-signature key closes the picker")
	await _activate(_menu._clef_buttons[Notes.Clef.BASS])
	await _capture("05-a-natural-minor", _menu._clef_buttons[0])
	var saved := Settings.new(path)
	saved.load_settings()
	expect(saved.melodic_reading.profile == Reading.Profile.COMPLEX and saved.melodic_reading.leap == Reading.Leap.THIRD
		and saved.melodic_reading.ledger == 0 and saved.melodic_reading.signature == 0 and saved.melodic_reading.minor
		and saved.melodic_reading.clef == Notes.Clef.BASS and saved.melody_clef == Notes.Clef.TREBLE,
		"all dedicated reading settings persist separately from other Melodies preferences")
	await _activate(_menu._start)
	Theory.new().check_phrase(self, _game._progress.exercise, config)
	expect(_game._signature_prompt.text == "A minor · Ля минор", "game displays the natural minor key")
	await _back()

	await _activate(_menu._melodic_profile_buttons[Reading.Profile.LEAPS])
	await _activate(_menu._melodic_profile_buttons[Reading.Profile.COMPLEX])
	expect(config.leap == Reading.Leap.TENTH and config.ledger == 3 and config.minor,
		"changing profiles reapplies defaults and retains the fixed key")
	await _activate(_menu._melodic_key_toggle)
	await _activate(_menu._melodic_mode_buttons[0])
	await _activate(_menu._melodic_sign_buttons[0])
	await _activate(_menu._start)
	for attempt in range(120):
		exercise = _game._progress.exercise
		if exercise.attack_count == 16 and _largest_leap(exercise) >= 8 and _largest_ledger(exercise) >= 2:
			break
		_game._next_exercise()
	expect(exercise.attack_count == 16 and _largest_leap(exercise) >= 8 and _largest_ledger(exercise) >= 2,
		"complex bass material includes compound leaps and ledger lines")
	await _complete(exercise, false)
	await _back()

	if not _graphical:
		await _check_all_keys()
	config.clef = -1 as Notes.Clef
	_menu._refresh()
	expect(_menu._start.disabled and _menu._melodic_status.is_visible_in_tree(), "impossible configuration disables Start and explains it")
	await _activate(_menu._start)
	expect(_menu.visible and not _game.visible and _game._progress.exercise == null, "invalid Start never enters gameplay")


func _expect_key(title: String, signature: String) -> void:
	expect(_menu._melodic_key_name.text == title and _menu._melodic_signature.text == signature,
		"key row shows %s with %s" % [title, signature])


func _check_all_keys() -> void:
	var config: Reading.Configuration = _app.preferences.melodic_reading
	var descriptions := {
		0: "Без знаков",
		1: "1 диез: F♯",
		2: "2 диеза: F♯, C♯",
		6: "6 диезов: F♯, C♯, G♯, D♯, A♯, E♯",
		-1: "1 бемоль: B♭",
		-2: "2 бемоля: B♭, E♭",
		-6: "6 бемолей: B♭, E♭, A♭, D♭, G♭, C♭",
	}
	for minor in [false, true]:
		for signature in range(-7, 8):
			await _activate(_menu._melodic_key_toggle)
			await _activate(_menu._melodic_mode_buttons[int(minor)])
			await _activate(_menu._melodic_sign_buttons[[0, 1, -1].find(signi(signature))])
			if signature != 0:
				await _activate(_menu._melodic_key_buttons[signature])
			var key := Keys.major_by_signature(signature)
			if minor:
				key = key.relative_minor()
			expect(config.signature == signature and config.minor == minor
				and not _menu._melodic_key_options.is_visible_in_tree() and _menu._melodic_key_name.text == key.dual_name(),
				"key can be selected and retains its canonical spelling: " + key.dual_name())
			if descriptions.has(signature):
				_expect_key(key.dual_name(), descriptions[signature])
			var signs := key.signature_names()
			if not signs.is_empty():
				expect(_menu._melodic_signature.text.ends_with(", ".join(signs)), "accidentals are spelled in signature order")


func _check_configuration_layout() -> void:
	var scroll: Rect2 = _menu._scroll.get_global_rect()
	var controls: Array[Control] = [
		_menu._melodic_profile_buttons[0].get_parent().get_parent().get_child(0),
		_menu._melodic_profile_buttons[0].get_parent(),
		_menu._melodic_profile_buttons[2].get_parent(),
		_menu._melodic_key_toggle.get_parent().get_child(0),
		_menu._melodic_key_toggle,
		_menu._melodic_key_options,
		_menu._melodic_expand,
		_menu._melodic_details,
		_menu._clef_buttons[0].get_parent().get_parent(),
	]
	var previous_bottom := -INF
	for control in controls:
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		expect(rect.position.y >= previous_bottom - 1.0, "configuration sections follow each other without overlap")
		expect(rect.position.x >= scroll.position.x - 1.0 and rect.end.x <= scroll.end.x + 1.0,
			"configuration section fits horizontally")
		previous_bottom = rect.end.y
	var key_row: Rect2 = _menu._melodic_key_toggle.get_global_rect()
	var title: Rect2 = _menu._melodic_key_name.get_global_rect()
	var signature: Rect2 = _menu._melodic_signature.get_global_rect()
	expect(key_row.grow(1.0).encloses(title) and key_row.grow(1.0).encloses(signature) and title.end.y <= signature.position.y,
		"both lines of the selected key fit inside the touch target")


func _check_collapsed_viewport() -> void:
	for button: Button in [
		_menu._melodic_profile_buttons[0], _menu._melodic_key_toggle, _menu._melodic_expand, _menu._clef_buttons[0],
	]:
		_check_in_viewport(button)
	expect(_menu._start.is_visible_in_tree() and not _menu._start.disabled, "Start stays available below the scroll area")


func _check_in_viewport(button: Button) -> void:
	var scroll: Rect2 = _menu._scroll.get_global_rect()
	expect(scroll.grow(1.0).encloses(button.get_global_rect()), "control %s fits in the viewport" % [
		button.text if not button.text.is_empty() else button.accessibility_name])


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
