extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Notes := preload("res://scripts/notes.gd")
const Staff := preload("res://scripts/staff.gd")
const Finish := preload("res://scripts/finish.gd")
const Event := preload("res://scripts/musical_event.gd")
const Bridge := preload("res://scripts/midi_input.gd")
const Game := preload("res://scripts/game.gd")
const Triads := preload("res://scripts/triad_training.gd")
const OUTPUT := "res://builds/screenshots/0.7.17-midi-ui-polish"

var _app: Control
var _menu: Control
var _game: Game
var _staff: Staff
var _midi: Bridge
var _prefs: Settings
var _headless: bool
var _folder: String
var _checks := 0
var _failures := 0
var _session := 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		root.size = Vector2i(405, 720)
	var size := root.size
	_folder = OUTPUT.path_join("%dx%d" % [size.x, size.y])
	if not _headless:
		_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "screenshot directory")
	_prefs = Settings.new("res://.godot/midi-ui-%d.cfg" % OS.get_process_id())
	_app = Main.instantiate()
	_app.preferences = _prefs
	root.add_child(_app)
	_menu = _app._menu
	_game = _app._game
	_staff = _game._staff
	_midi = root.get_node("MidiInput")
	await _settle()
	_check_pitch_spelling()
	_check_ink_boundaries()
	await _check_home_and_start()
	await _check_staff()
	await _check_recovery()
	await _check_names()
	_app.queue_free()
	await _settle()
	print("MIDI UI %dx%d (%s): %d checks, %d failures" % [
		size.x, size.y, "headless" if _headless else "graphical", _checks, _failures])
	quit(int(_failures > 0))


func _check_pitch_spelling() -> void:
	for clef: Notes.Clef in Notes.Clef.values():
		var middle_c_step := -2 if clef == Notes.Clef.TREBLE else 10
		_check(Notes.diatonic_step(4, 0, clef) == middle_c_step, "independent middle C step")
		_check(Notes.diatonic_step(3, 0, clef) == middle_c_step - 7
			and Notes.diatonic_step(5, 0, clef) == middle_c_step + 7, "each octave adds seven staff steps")
		for midi in [48, 60, 72]:
			var pitch := Notes.sharp_spelled_pitch(midi, clef)
			_check(pitch.midi == midi and pitch.octave == (3 if midi == 48 else (4 if midi == 60 else 5))
				and pitch.letter == 0 and pitch.accidental == 0, "C keeps its absolute register in both clefs")
		for pair in [[61, 0], [63, 1], [66, 3], [68, 4], [70, 5]]:
			var pitch := Notes.sharp_spelled_pitch(pair[0], clef)
			_check(pitch.midi == pair[0] and pitch.octave == 4 and pitch.letter == pair[1]
				and pitch.step == middle_c_step + pair[1] and pitch.accidental == 1, "chromatic sharp spelling")


func _check_ink_boundaries() -> void:
	var staff := Staff.new()
	_app.add_child(staff)
	staff.size = Vector2(720.0, 650.0)
	staff.fit_notation(340.0, Notes.REACH_LIMITS[Notes.Reach.FIVE])
	staff.show_note(Notes.written_pitch(4, 2, Notes.Clef.TREBLE))
	for pair in [[64, 0], [60, 1], [53, 3], [95, 5], [98, 6]]:
		staff.show_midi_mistake(pair[0])
		_check(Notes.ledger_steps(staff.midi_mistake.step).size() == pair[1]
			and staff.midi_mistake_visible() == (pair[1] <= 5), "ledger limit at MIDI %d" % pair[0])
	staff.show_midi_mistake(57)
	var head := staff._glyph_bounds(staff._head_origin(staff._midi_mistake_x(), -4), Staff.HEAD_BOUNDS)
	staff._below = (head.end.y + Staff.INK_PADDING + 0.25 - staff._bottom) / staff._space
	_check(staff.midi_mistake_visible(), "complete notehead just inside the notation area")
	staff._below -= 0.5 / staff._space
	_check(not staff.midi_mistake_visible(), "notehead ink at the lower edge uses fallback")
	staff.show_midi_mistake(69)
	staff._bottom = (1.5 + Staff.STEM_LENGTH) * staff._space + Staff.INK_PADDING - 0.25
	_check(staff._head_origin(staff._midi_mistake_x(), 3).y > staff._space
		and not staff.midi_mistake_visible(), "a clipped stem hides the whole note")
	staff._bottom += 0.5
	_check(staff.midi_mistake_visible(), "stem just inside is drawable")
	staff._bottom = (8.5 - Staff.SHARP_BOUNDS.position.y) * staff._space + Staff.INK_PADDING - 0.25
	staff.show_midi_mistake(93)
	_check(staff.midi_mistake_visible(), "natural glyph fits at the upper edge")
	staff.show_midi_mistake(94)
	_check(not staff.midi_mistake_visible(), "an otherwise visible note falls back if its sharp is clipped")
	staff._bottom += 0.5
	_check(staff.midi_mistake_visible(), "sharp just inside is drawable")
	staff.size.x = 320.0
	_check(not staff.midi_mistake_visible(), "insufficient horizontal space leaves the target fixed")
	staff.free()


func _check_home_and_start() -> void:
	var entry: Button = _menu._midi_entry
	var row := entry.get_parent()
	_check(row is HBoxContainer and row.get_parent().name == "Instruments" and row.get_index() == 2
		and entry.get_index() == 0 and row.get_child_count() == 2 and row.get_child(1) == _menu._midi_reconnect,
		"one MIDI row with the manager and reconnect action follows Free Piano in Instruments")
	_check(_menu._frame.get_node_or_null("MidiKeyboard") == null
		and _menu.find_children("MidiKeyboard", "", true, false).size() == 1, "no top status or second MIDI row")
	await _capture("01-home-top")
	await _show_tools()
	_check(_menu._midi_detail.text == "Подключить инструмент", "disconnected card invites connection")
	await _capture("01-home-disconnected")
	_connect()
	_check(_menu._midi_detail.text == "FP-30X · Подключено", "connected card uses the actual name")
	await _capture("02-home-connected")
	_midi._set_permission("granted")
	_midi._set_connection("idle", "", "")
	_midi._set_devices('[{"id":"test","name":"FP-30X","transport":"Bluetooth","state":"available"}]')
	entry.pressed.emit()
	var panel: Control = _app._midi_panel
	_check(panel.visible and panel._scan.visible and panel._connect.visible and not _midi.scanning,
		"global connection opens with explicit discovery and connection actions")
	panel._source_buttons[Event.Source.MIDI].button_pressed = true
	panel._source_buttons[Event.Source.MIDI].pressed.emit()
	_check(panel._source_buttons[Event.Source.MIDI].button_pressed
		and not panel._source_buttons[Event.Source.TOUCH].button_pressed, "the selector shows one preferred source")
	await _capture("03-global-connection")
	_app._close_midi_panel()
	_check(not _app._midi_choice.visible, "disconnect outside practice has no recovery prompt")
	_menu._select_mode(Settings.Mode.STAFF)
	_prefs.staff_reach = Notes.Reach.FIVE
	_menu._refresh()
	_check(_menu.find_child("InputSource", true, false) == null and not _menu._start.disabled,
		"Staff settings contain no MIDI controls and offer Start")
	await _capture("04-staff-settings")
	_menu._start.pressed.emit()
	_check(_app._midi_choice_label.text == "MIDI-клавиатура не подключена" and not _game.visible,
		"starting disconnected offers a choice before gameplay")
	await _settle()
	_check(_app._midi_choice.size.y <= 160.0, "the first disconnected-start prompt stays compact")
	await _capture("04-start-disconnected")
	var musical_settings := _prefs.staff_configuration()
	_app._midi_choice_touch.pressed.emit()
	_check(_game.visible and _game._piano.visible and _prefs.input_source == Event.Source.TOUCH
		and _prefs.staff_configuration() == musical_settings, "touch fallback starts with all musical settings intact")
	_app._show_menu()
	_menu._select_mode(Settings.Mode.CHORDS)
	_prefs.chord_training.mode = Triads.Mode.RECOGNITION
	_prefs.input_source = Event.Source.MIDI
	_menu._start.pressed.emit()
	_check(_app._triad_game.visible and not _app._midi_choice.visible, "button-based triad recognition starts while MIDI is disconnected")
	_app._show_menu()


func _check_staff() -> void:
	_connect()
	_menu._select_mode(Settings.Mode.STAFF)
	_prefs.staff_reach = Notes.Reach.FIVE
	_menu._start.pressed.emit()
	await _settle()
	_question(Notes.written_pitch(4, 2, Notes.Clef.TREBLE))
	var target_position := Vector2(_staff._target_x(), _staff._step_y(0))
	var staff_space := _staff._space
	var octave_position := _game._octave.position
	_check(not _game._piano.visible and not _app._midi_choice.visible and _game._midi_feedback.text.is_empty()
		and _game.find_child("MidiStatus", true, false) == null, "healthy MIDI gameplay has no technical content")
	_play(62)
	var frame := await _capture("06-staff-wrong-nearby")
	_check_rendered_error(frame, 62)
	_check(_staff.target_ink == Staff.INK and _staff._space == staff_space
		and Vector2(_staff._target_x(), _staff._step_y(0)) == target_position
		and _game._octave.position == octave_position, "wrong note leaves the target, scale and octave label fixed")
	if frame != null:
		_check(_has_color(frame, _staff._note_bounds(_staff._target_x(), 0), Staff.INK), "expected E4 appears white")
	_play(64)
	_check(_staff.midi_mistake == null and _staff.target_ink == Finish.SUCCESS_GREEN and not _game._feedback.is_stopped()
		and _game._midi_feedback.text.is_empty(), "correct MIDI answer turns green and clears wrong feedback")
	_game._feedback.paused = true
	frame = await _capture("05-staff-correct")
	if frame != null:
		_check(_has_color(frame, _staff._note_bounds(_staff._target_x(), 0), Finish.SUCCESS_GREEN),
			"correct E4 appears green")
	_game._feedback.paused = false
	await _game._feedback.timeout
	_check(_staff.midi_mistake == null and _staff.target_ink == Staff.INK
		and _game._octave.position == octave_position, "automatic transition clears feedback and keeps layout fixed")
	_question(Notes.written_pitch(4, 0, Notes.Clef.TREBLE))
	_play(72)
	_check_rendered_error(await _capture("07-staff-wrong-octave"), 72)
	_play(61)
	_check_rendered_error(await _capture("08-staff-wrong-black-key"), 61)
	_play(95)
	_check_rendered_error(await _capture("09-staff-five-ledgers"), 95)
	_play(108)
	frame = await _capture("10-staff-text-fallback")
	_check(not _staff.midi_mistake_visible() and _game._midi_feedback.text == "C8 — неверная октава, нужна C4",
		"out-of-range pitch has a concise fallback with both absolute pitches")
	if frame != null:
		var notation := Rect2(0, 0, _staff.size.x, _staff.notation_bottom())
		_check(not _has_color(frame, notation, Staff.ERROR_INK), "fallback has no clipped red ink")
	_check(is_equal_approx(_game._octave.position.y, _staff.position.y + _staff.notation_bottom() + 10.0),
		"octave caption follows the fixed notation area")
	_app._show_menu()
	_prefs.staff_octaves |= 1 << 3
	_menu._refresh()
	_menu._start.pressed.emit()
	_question(Notes.written_pitch(4, 0, Notes.Clef.TREBLE))
	_play(48)
	_check_rendered_error(await _frame(), 48)
	for clef: Notes.Clef in Notes.Clef.values():
		_question(Notes.written_pitch(4, 1, clef))
		_play(63)
		_check_rendered_error(await _frame(), 63)
		_question(Notes.written_pitch(4, 0, clef))
		_play(60)
		_check(_staff.target.clef == clef and _staff.target.midi == 60 and _staff.midi_mistake == null
			and _staff.target_ink == Finish.SUCCESS_GREEN, "MIDI 60 is correct C4 in either clef")
		_game._feedback.stop()
	_play(61)
	_app._show_menu()
	_menu._start.pressed.emit()
	_check(_staff.midi_mistake == null and _game._midi_feedback.text.is_empty(), "new exercise clears the previous wrong note")


func _check_recovery() -> void:
	_question(Notes.written_pitch(4, 0, Notes.Clef.TREBLE))
	var question := _game._question
	var remaining := _game._bag._questions.duplicate()
	_play(62)
	_disconnect()
	await _capture("13-connection-lost")
	_check(_app._midi_choice.visible and _app._midi_choice_connect.text == "Подключить"
		and _app._midi_choice_touch.text == "Играть на экране" and _game._feedback.paused
		and _game._question == question and _game._bag._questions == remaining,
		"loss pauses input and preserves the unanswered question and bag")
	_app._midi_choice_connect.pressed.emit()
	_session += 1
	_connect()
	_check(_game._feedback.paused and _app._midi_panel.visible, "questions stay paused behind the global connection screen")
	_app._close_midi_panel()
	_check(not _app._midi_choice.visible and not _game._feedback.paused
		and _game._question == question and _game._bag._questions == remaining,
		"reconnection resumes the same unanswered question")
	await _capture("14-reconnected")
	_play(60)
	_disconnect()
	await create_timer(Game.FEEDBACK_SECONDS + 0.05).timeout
	_check(_game._question == question and _game._bag._questions == remaining
		and not _game._feedback.is_stopped() and _game._feedback.paused,
		"loss during success feedback pauses the pending transition")
	_session += 1
	_connect()
	await _game._feedback.timeout
	_check(not _app._midi_choice.visible and not _game._feedback.paused and _game._question != question
		and _game._bag._questions.size() == remaining.size() - 1, "reconnection resumes the pending transition exactly once")
	question = _game._question
	remaining = _game._bag._questions.duplicate()
	_disconnect()
	_app._midi_choice_touch.pressed.emit()
	_check(_game._question == question and _game._bag._questions == remaining and _game._piano.visible
		and _prefs.input_source == Event.Source.TOUCH and not _app._midi_choice.visible,
		"touch recovery preserves progress, displays the piano and changes the global choice")
	var saved := Settings.new(_prefs._path)
	saved.load_settings()
	_check(saved.input_source == Event.Source.TOUCH, "touch recovery saves the global choice")
	await _capture("11-staff-touchscreen")
	_check(_game._octave.get_rect().end.y < _game._piano.position.y
		and _game._octave.position.y > _staff.position.y + _staff.notation_bottom(),
		"touchscreen octave lies below notation and above the keyboard")
	var wrong := (question.letter + 1) % Notes.KEY_COUNT
	_game._piano.key_pressed.emit(wrong)
	_check(_staff.mistake == wrong and _staff.midi_mistake == null
		and _game._piano.highlighted_key == wrong and _game._feedback.is_stopped(), "touch feedback still uses white-key indices")
	_game._piano.key_pressed.emit(question.letter)
	_check(_staff.target_ink == Finish.SUCCESS_GREEN and not _game._feedback.is_stopped(), "touch answer resumes the same question")
	_app._show_menu()


func _check_names() -> void:
	_connect()
	var local_notes: Array[int] = []
	_app._audio.note_started.connect(func(midi: int) -> void: local_notes.append(midi))
	_menu._select_mode(Settings.Mode.NAMES)
	_app._open_midi_panel()
	_app._midi_panel._source_buttons[Event.Source.MIDI].pressed.emit()
	_app._close_midi_panel()
	_menu._start.pressed.emit()
	_question(Notes.written_pitch(4, 0, Notes.Clef.TREBLE))
	await _capture("12-note-names-midi")
	_check(not _staff.visible and not _game._piano.visible and _game._note_name.text == "До"
		and _game._midi_feedback.text.is_empty() and not _app._midi_choice.visible,
		"Note Names retains its natural-note prompt with no staff, keyboard or status")
	_play(61)
	_check(_game._feedback.is_stopped() and _game._midi_feedback.text.contains("C♯4"), "Note Names rejects a black key")
	_play(62)
	_check(_game._feedback.is_stopped() and _game._midi_feedback.text.contains("D4"), "Note Names rejects a different natural note")
	_play(48)
	_check(not _game._feedback.is_stopped() and _game._midi_feedback.text.is_empty()
		and _game._note_name.get_theme_color("font_color") == Finish.SUCCESS_GREEN,
		"Note Names accepts the same natural note an octave below")
	_check(local_notes.is_empty(), "physical Note On never starts a duplicate local sample")
	_disconnect()
	_check(_app._midi_choice.visible and _game._feedback.paused, "Note Names shares the recovery flow")


func _question(pitch: Notes.Pitch) -> void:
	_game._bag._questions.push_front(pitch)
	_game._next_note()


func _play(midi: int) -> void:
	_midi._receive_from_native(0x90, midi, 80, 1234567, -1, _session)
	_midi._receive_from_native(0x80, midi, 0, 1234567, -1, _session)


func _connect() -> void:
	_midi._set_connection("connected", "test", "FP-30X", _session)


func _disconnect() -> void:
	_midi._set_connection("lost", "", "")
	_midi._set_disconnected("device_lost")
	_midi._set_connection("idle", "", "")


func _show_tools() -> void:
	_menu._home_scroll.scroll_vertical = int(_menu._home_scroll.get_v_scroll_bar().max_value)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _frame() -> Image:
	if _headless:
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _capture(name: String) -> Image:
	var frame := await _frame()
	if frame != null:
		_check(frame.get_size() == root.size and frame.save_png(_folder.path_join(name + ".png")) == OK, "saved " + name)
	return frame


func _check_rendered_error(frame: Image, midi: int) -> void:
	var pitch := _staff.midi_mistake
	_check(pitch != null and pitch.midi == midi and _staff.midi_mistake_visible()
		and _game._midi_feedback.text.is_empty(), "MIDI %d draws its actual note without redundant text" % midi)
	if frame == null or pitch == null:
		return
	var x := _staff._midi_mistake_x()
	var notehead := _staff._glyph_bounds(_staff._head_origin(x, pitch.step), Staff.HEAD_BOUNDS)
	notehead = notehead.grow_individual(-notehead.size.x * 0.20, 0.0, -notehead.size.x * 0.20, 0.0)
	_check(_has_color(frame, notehead, Staff.ERROR_INK), "wrong note has a red notehead")
	_check(_has_color(frame, _staff._stem(x, pitch.step).grow(1.0), Staff.ERROR_INK), "wrong note has a red stem")
	if pitch.accidental != 0:
		var sharp := _staff._glyph_bounds(_staff._sharp_origin(x, pitch.step), Staff.SHARP_BOUNDS)
		_check(_has_color(frame, sharp, Staff.ERROR_INK), "a Bravura sharp is visible in red")
	for step in Notes.ledger_steps(pitch.step):
		var ledger := _staff._ledger(x, step)
		ledger.size.x = _staff._space * 0.25
		_check(_has_color(frame, ledger.grow(1.0), Staff.ERROR_INK), "required ledger line is visible in red")


func _has_color(frame: Image, local: Rect2, color: Color) -> bool:
	var transform := root.get_final_transform()
	var pixels := Rect2i(transform * (local.position + _staff.global_position),
		transform.basis_xform(local.size).ceil()).intersection(Rect2i(Vector2i.ZERO, frame.get_size()))
	for y in range(pixels.position.y, pixels.end.y):
		for x in range(pixels.position.x, pixels.end.x):
			var pixel := frame.get_pixel(x, y)
			if color == Staff.ERROR_INK:
				# At narrow resolutions a one-pixel ledger may be antialiased along both rows.
				if pixel.r > 0.42 and pixel.r - pixel.g > 0.24 and absf(pixel.g - pixel.b) < 0.12:
					return true
				continue
			if absf(pixel.r - color.r) < 0.08 and absf(pixel.g - color.g) < 0.08 and absf(pixel.b - color.b) < 0.08:
				return true
	return false


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)
