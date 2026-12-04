extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Notes := preload("res://scripts/notes.gd")
const Event := preload("res://scripts/musical_event.gd")
const Policy := preload("res://scripts/answer_policy.gd")
const InputBridge := preload("res://scripts/midi_input.gd")
const InputService := preload("res://scripts/musical_input.gd")

var _failures := 0
var _checks := 0
var _midi: InputBridge
var _input: InputService
var _events: Array[Event] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_midi = root.get_node("MidiInput")
	_input = root.get_node("MusicalInput")
	_input.event_received.connect(func(event: Event) -> void: _events.append(event))
	_check_normalization_and_policies()
	await _check_gameplay()
	print("Musical input: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_normalization_and_policies() -> void:
	_input.touch_white_key(1)
	var touch := _events.back() as Event
	_check(touch.source == Event.Source.TOUCH and touch.kind == Event.Kind.NOTE_ON
		and touch.midi_note == Event.ABSENT and touch.pitch_class == 2 and touch.letter == 1,
		"the second white key is octave-free D")
	_input.touch_pitch(61, Event.Kind.NOTE_OFF)
	var absolute := _events.back() as Event
	_check(absolute.midi_note == 61 and absolute.pitch_class == 1 and absolute.letter == Event.ABSENT
		and absolute.kind == Event.Kind.NOTE_OFF, "octave-aware touch keeps its actual pitch and event kind")
	_midi._set_connection("connected", "test", "Synthetic", 1)
	_send(0x92, 60, 90)
	var c4 := _events.back() as Event
	_send(0x92, 60, 0)
	var release := _events.back() as Event
	_send(0xB2, 64, 127)
	var pedal := _events.back() as Event
	_check(c4.midi_note == 60 and c4.pitch_class == 0 and c4.letter == 0 and c4.velocity == 90
		and c4.channel == 3 and c4.device_id == "test" and c4.session_id > 0
		and c4.timestamp_ns == 1234567, "MIDI note preserves pitch, velocity, channel, session and timestamp")
	_check(release.kind == Event.Kind.NOTE_OFF and release.velocity == 0,
		"zero-velocity Note On is normalized as Note Off")
	_check(pedal.kind == Event.Kind.CONTROL_CHANGE and pedal.controller == 64 and pedal.control_value == 127
		and pedal.midi_note == Event.ABSENT and pedal.pitch_class == Event.ABSENT, "pedal has no note pitch")
	var voicing: Array[Event] = [_pitch(36), _pitch(63), _pitch(91), _pitch(72)]
	_check(Policy.natural_note(c4, 0) and Policy.natural_note(_pitch(48), 0)
		and Policy.natural_note(_pitch(72), 0) and not Policy.natural_note(_pitch(61), 0)
		and not Policy.natural_note(_pitch(59), 0), "natural note matches by letter in any octave")
	_check(Policy.exact_pitch(c4, 60) and not Policy.exact_pitch(_pitch(48), 60)
		and not Policy.exact_pitch(_pitch(72), 60) and not Policy.exact_pitch(touch, 62),
		"the exact-pitch policy requires the octave")
	_check(Policy.pitch_class_set(voicing, [0, 3, 7]) and not Policy.pitch_class_set(voicing, [0, 4, 7]),
		"pitch-class sets accept octave doubling")
	_check(Policy.ordered_pitches(voicing, [36, 63, 91, 72])
		and not Policy.ordered_pitches(voicing, [72, 91, 63, 36])
		and Policy.unordered_pitches(voicing, [72, 91, 63, 36])
		and not Policy.unordered_pitches(voicing, [72, 91, 63, 72]),
		"exact-pitch comparisons enforce order or the expected count of each pitch")
	_midi._set_connection("idle", "", "")


func _check_gameplay() -> void:
	var app := Main.instantiate()
	var prefs := Settings.new("res://.godot/musical-input-%d.cfg" % OS.get_process_id())
	prefs.sound_enabled = false
	app.preferences = prefs
	root.add_child(app)
	await process_frame
	var menu: Control = app._menu
	var game: Control = app._game
	menu._select_mode(Settings.Mode.STAFF)
	_check(prefs.input_source == Event.Source.TOUCH and menu.find_child("InputSource", true, false) == null,
		"staff settings default to touchscreen without a second source selector")
	app._open_midi_panel()
	app._midi_panel._source_buttons[Event.Source.MIDI].pressed.emit()
	app._close_midi_panel()
	prefs.staff_clefs = 1 << Notes.Clef.BASS
	prefs.staff_octaves = 1 << 4
	menu._refresh()
	menu._start.pressed.emit()
	_check(not menu._start.disabled and not game.visible and app._midi_choice.visible,
		"MIDI start offers recovery when an instrument is unavailable")
	app._midi_choice_connect.pressed.emit()
	_check(app._midi_panel.visible and not _midi.scanning, "start opens the existing panel without starting a scan")
	_midi._set_connection("connected", "test", "Synthetic", 1)
	_check(not menu._start.disabled, "a connected instrument enables MIDI start")
	var reloaded := Settings.new(prefs._path)
	reloaded.load_settings()
	_check(reloaded.input_source == Event.Source.MIDI, "input preference survives reload")
	_send(0x90, 60)
	app._close_midi_panel()
	_check(game.visible and not game._piano.visible and game._question.midi == 60,
		"MIDI staff opens on the exact C4 question")
	_input.touch_white_key(0)
	_send(0x90, 60)
	_check(game._feedback.is_stopped(), "touch and a key held before entering cannot answer MIDI staff")
	_send(0x80, 60)
	_send(0x90, 48)
	_send(0x90, 72)
	_send(0x90, 61)
	_check(game._feedback.is_stopped() and game._staff.midi_mistake.midi == 61
		and game._staff.midi_mistake.accidental == 1 and game._staff.midi_mistake_visible()
		and game._midi_feedback.text.is_empty(),
		"Staff rejects both octave errors and an accidental")
	_send(0xB0, 64, 127)
	_send(0x80, 48)
	_check(game._feedback.is_stopped(), "sustain and Note Off cannot answer")
	_send(0x90, 60)
	_check(not game._feedback.is_stopped() and game._staff.midi_mistake == null
		and game._staff.target_ink == preload("res://scripts/finish.gd").SUCCESS_GREEN,
		"Staff accepts the correct note alongside other held keys")
	var feedback_time := _midi.monotonic_time_ns()
	_send(0x80, 60)
	_send(0x90, 60)
	await game._feedback.timeout
	_send(0x90, 60)
	_check(game._feedback.is_stopped(), "an attack during feedback remains held for the next question")
	_send(0x80, 60)
	_midi._receive_from_native(0x90, 60, 80, 1234567, feedback_time, 1)
	_check(game._feedback.is_stopped(), "a late callback captured during feedback cannot answer")
	_send(0x90, 60, 0)
	app._open_midi_panel(true)
	_send(0x90, 60)
	_check(game._feedback.is_stopped(), "the connection panel suspends the exercise")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_send(0x90, 60)
	_check(game._feedback.is_stopped() and game.visible and _midi.is_device_connected(),
		"closing the panel preserves the exercise and the held-note state")
	_midi._set_connection("lost", "", "")
	_midi._set_disconnected("background")
	_midi._set_connection("idle", "", "")
	var question: Notes.Pitch = game._question
	_check(app._midi_choice.visible and game._feedback.paused
		and app._midi_choice_label.text == "Связь с MIDI-клавиатурой потеряна",
		"background loss visibly requests reconnection even after returning to idle")
	_midi._set_connection("connected", "test", "Synthetic", 2)
	_send(0x90, 60, 80, 1)
	_check(game._feedback.is_stopped(), "callbacks from the old MIDI session are ignored")
	_send(0x90, 60, 80, 2)
	_check(not game._feedback.is_stopped() and game._question == question and not app._midi_choice.visible,
		"reconnecting preserves the question, clears held notes and permits a fresh answer")
	app._show_menu()
	menu._select_mode(Settings.Mode.NAMES)
	menu._start.pressed.emit()
	var expected: int = game._question.midi
	_send(0x90, expected - 12, 0, 2)
	_send(0x90, expected - 12, 80, 2)
	_check(not game._feedback.is_stopped(), "Note Names accepts the same natural note an octave below")
	app._show_menu()
	app._open_midi_panel()
	app._midi_panel._source_buttons[Event.Source.TOUCH].pressed.emit()
	app._close_midi_panel()
	menu._start.pressed.emit()
	expected = game._question.midi
	_send(0x91, expected, 80, 2)
	_check(game._piano.visible and game._feedback.is_stopped(), "touchscreen mode ignores the connected instrument")
	game._piano.key_pressed.emit(game._question.letter)
	_check(not game._feedback.is_stopped() and game._piano.correct, "touchscreen answers use the original keyboard")
	app._show_menu()
	menu._select_mode(Settings.Mode.CHORDS)
	_check(menu.find_child("InputSource", true, false) == null and _midi.is_device_connected(),
		"other modes retain the connection across navigation")
	menu._select_mode(Settings.Mode.MELODIES)
	menu._start.pressed.emit()
	await process_frame
	var keyboard: Control = app._melody_game._piano
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = keyboard.white_rect(0).get_center()
	keyboard._gui_input(press)
	var melody_touch := _events.back() as Event
	_check(melody_touch.source == Event.Source.TOUCH and melody_touch.midi_note == keyboard.midi_base,
		"the melody keyboard publishes its actual octave")
	app._show_menu()
	menu._select_mode(Settings.Mode.FREE_PIANO)
	var free_keyboard: Control = app._free_piano._keyboard
	free_keyboard.note_pressed.emit(21, 0)
	var piano_touch := _events.back() as Event
	_check(piano_touch.source == Event.Source.TOUCH and piano_touch.midi_note == 21,
		"the Free Piano keyboard publishes the absolute pitch already used for audio")
	app._show_menu()
	await process_frame


func _send(status: int, note: int, value := 80, session := 1) -> void:
	_midi._receive_from_native(status, note, value, 1234567, -1, session)


static func _pitch(note: int) -> Event:
	var event := Event.new()
	event.set_pitch(note)
	return event


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)
