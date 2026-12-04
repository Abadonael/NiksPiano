extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")

var _failures := 0
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var app := Main.instantiate()
	app.preferences = Settings.new("res://.godot/midi-test-settings.cfg")
	root.add_child(app)
	await process_frame
	var menu: Control = app.get_node("Menu")
	var screen: Control = app.get_node("MidiDiagnostics")
	var info: Control = menu.get_node("Credits")
	var input := root.get_node("MidiInput")
	menu._midi_entry.pressed.emit()
	await process_frame
	_check(screen.visible and not info.visible, "workspace opens the global MIDI panel")
	_check(input.state == "unsupported" and screen._status.text.contains("Android"),
		"desktop opens with an honest unsupported state")
	_check(screen._pitch.text == "—" and screen._events.is_empty(), "opening has no fabricated events")
	_check(screen._panel.get_rect().end.x <= screen.size.x, "panel fits the viewport")
	screen._monitor_toggle.button_pressed = true
	screen._monitor_toggle.pressed.emit()

	# Feed the Godot bridge with synthetic callbacks. This test never opens native hardware.
	input._set_permission("required")
	input._set_connection("permission", "", "")
	_check(screen._permission.visible and not screen._settings.visible, "permission action offered")
	input._set_permission("denied")
	_check(screen._permission.visible and screen._settings.visible, "retry and system settings offered")
	input._set_permission("granted")
	input._set_connection("idle", "", "")
	input._set_scanning(true)
	_check(screen._scan.text == "Остановить поиск", "active scan can be stopped")
	input._set_scanning(false)
	input._set_error("no_devices")
	_check(screen._notice.visible and screen._notice.text.contains("не найдены"), "empty results are explained")
	input._set_devices('[{"id":"test","name":"Synthetic","transport":"Bluetooth","state":"available"}]')
	_check(not screen._connect.disabled and screen._instrument.text == "Synthetic · Bluetooth",
		"detected instrument can be selected")
	input._set_connection("error", "", "")
	input._set_error("connect_timeout")
	_check(screen._status.text == "Ошибка подключения" and screen._notice.text.contains("истекло"),
		"connection failure displays its cause")
	input._set_connection("connecting", "test", "Synthetic")
	_check(screen._connect.disabled and screen._disconnect.text == "Отменить", "duplicate connection prevented")
	input._receive_from_native(0x90, 62, 84, 1000000000)
	_check(screen._events.is_empty(), "pre-connect bytes are ignored")
	input._set_connection("connected", "test", "Synthetic")
	input._receive_from_native(0x90, 60, 100, 1000000000)
	input._receive_from_native(0x90, 64, 87, 1000000000)
	input._receive_from_native(0x90, 67, 93, 1000000000)
	_check(screen._held.size() == 3 and screen._events.size() == 3, "a chord produces three events")
	input._receive_from_native(0x92, 62, 84, 1104000000)
	_check(screen._pitch.text == "D4" and screen._note_data.text == "Note On · MIDI 62\nVelocity 84 · Channel 3"
		and screen._events.back().begins_with("+0.104"), "D4 pitch, velocity, channel and relative timing")
	input._receive_from_native(0xB2, 64, 127, 1200000000)
	input._receive_from_native(0x82, 62, 25, 1220000000)
	_check(screen._sustain_label.text == "Sustain: On · CC64 127 · Ch 3"
		and not screen._held.has(Vector2i(3, 62)) and screen._note_data.text.contains("Velocity 25"),
		"Note Off releases the key while sustain remains active")
	input._receive_from_native(0xB2, 64, 0, 1300000000)
	_check(screen._sustain_label.text.contains("Off"), "pedal up")
	input._receive_from_native(0x91, 60, 42, 1310000000)
	input._receive_from_native(0x80, 60, 0, 1320000000)
	_check(screen._held.has(Vector2i(2, 60)), "same pitch on another channel remains held")
	for i in range(50):
		input._receive_from_native(0x90, 61, i + 1, 2000000000 + i * 1000000)
	_check(screen._pitch.text == "C♯4" and screen._events.size() == 40
		and screen._events.back().contains("Vel 50"), "bounded event log retains the latest event")
	input._set_connection("lost", "", "")
	input._set_disconnected("device_lost")
	input._receive_from_native(0x90, 62, 84, 3000000000)
	_check(screen._held.is_empty() and screen._pitch.text == "—" and screen._events.size() == 40,
		"disconnect clears live state, retains history and ignores late bytes")
	input._set_connection("connected", "test", "Synthetic")
	input._receive_from_native(0x90, 62, 84, 3100000000)
	_check(screen._held.size() == 1 and screen._events.back().contains("D4"), "new session can receive notes")
	screen._clear.pressed.emit()
	_check(screen._events.is_empty() and screen._clear.disabled, "clear log action")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var session: int = input.session_id
	_check(not screen.visible and menu.visible and input.state == "connected",
		"Android Back returns to the workspace and keeps the connection")
	menu._midi_entry.pressed.emit()
	_check(screen.visible and input.session_id == session and screen._status.text == "Подключено",
		"reopening uses the same connection")
	app._close_midi_panel()
	info.open()
	var about_link: Button = info.find_child("MidiDiagnosticsLink", true, false)
	about_link.pressed.emit()
	_check(screen.visible and screen._monitor.visible and input.session_id == session,
		"About opens diagnostics directly using the same connection")
	app._close_midi_panel()
	_check(info.visible and input.session_id == session and input.is_device_connected(),
		"closing diagnostics returns to About without disconnecting the instrument")
	print("MIDI diagnostics: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)
