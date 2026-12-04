extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Bridge := preload("res://scripts/midi_input.gd")
const Event := preload("res://scripts/musical_event.gd")
const IDENTITY := "12:34:56:78:9A:BC"
const OTHER_IDENTITY := "12:34:56:78:9A:BD"
const INSTRUMENT := "FP-30X"
const OUTPUT := "res://builds/screenshots/0.7.18-rc.2"


class FakeNative extends RefCounted:
	var requests: Array[int] = []
	var identities: Array[String] = []
	var selections: Array[String] = []
	var cancellations := 0
	var active_session := 0

	func reconnect_device(identity: String, request: int) -> void:
		requests.append(request)
		identities.append(identity)

	func connect_device(id: String) -> void:
		selections.append(id)

	func disconnect_device() -> void:
		cancellations += 1
		active_session = 0

	func get_active_session() -> int:
		return active_session


var _checks := 0
var _failures := 0
var _app: Control
var _menu: Control
var _panel: Control
var _midi: Bridge
var _prefs: Settings
var _native := FakeNative.new()
var _path := "res://.godot/midi-reconnect-%d.cfg" % OS.get_process_id()
var _folder: String
var _headless := DisplayServer.get_name() == "headless"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _headless:
		root.size = Vector2i(320, 640)
	_folder = OUTPUT.path_join("%dx%d" % [root.size.x, root.size.y])
	if not _headless:
		_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "screenshot folder")
	var legacy := ConfigFile.new()
	legacy.set_value("menu", "input_source", Event.Source.TOUCH)
	legacy.set_value("menu", "sound_enabled", false)
	legacy.set_value("menu", "letter_names", true)
	_check(legacy.save(_path) == OK, "legacy settings fixture")
	_prefs = Settings.new(_path)
	_app = Main.instantiate()
	_app.preferences = _prefs
	root.add_child(_app)
	_menu = _app._menu
	_panel = _app._midi_panel
	_midi = root.get_node("MidiInput")
	_midi._native = _native
	_midi._set_permission("granted")
	_midi._set_connection("idle", "", "")
	await _show_tools()
	_check(_prefs.letter_names and not _prefs.sound_enabled and _prefs.remembered_midi_name.is_empty(), "old settings migrate")
	_check(not _midi.scanning and not _menu._midi_reconnect.visible and _menu._midi_detail.text == "Подключить инструмент",
		"first home state has no scan or reconnect action")
	await _capture("01-home-no-remembered-device")

	_midi._set_connection("connecting", "midi-1", "Other instrument")
	_midi._set_connection("error", "", "")
	_midi._set_error("metadata_missing")
	_check(_loaded().remembered_midi_name.is_empty(), "failed open cannot become remembered")
	_connect(1, "midi-2")
	_midi.disconnect_device()
	_midi._set_connection("idle", "", "")
	var restored := _loaded()
	_check(restored.remembered_midi_name == INSTRUMENT and restored.remembered_midi_identity == IDENTITY
		and restored.input_source == Event.Source.TOUCH, "restart restores the address and name after explicit disconnect")
	_check(Settings.validated_midi_identity("midi-2").is_empty(), "temporary IDs are rejected as persistent addresses")
	var malformed := ConfigFile.new()
	malformed.set_value("midi", "transport", 3)
	malformed.set_value("midi", "name", INSTRUMENT)
	malformed.set_value("midi", "identity", "midi-2")
	var malformed_path := _path + ".malformed.cfg"
	malformed.save(malformed_path)
	var malformed_settings := Settings.new(malformed_path)
	malformed_settings.load_settings()
	_check(malformed_settings.remembered_midi_name.is_empty() and malformed_settings.remembered_midi_identity.is_empty(),
		"malformed saved device does not become a reconnect target")
	_check(_menu._midi_reconnect.visible and not _menu._midi_reconnect.disabled
		and _menu._midi_detail.text == "%s · Не подключено" % INSTRUMENT, "remembered home state")
	await _settle()
	_check(_menu._midi_reconnect.size.x * root.get_final_transform().basis_xform(Vector2.RIGHT).length() >= 47.9,
		"reconnect target is at least 48 px at narrow viewport width")
	_check(_menu._midi_entry.get_global_rect().end.x <= _menu._midi_reconnect.get_global_rect().position.x
		and _menu._midi_reconnect.get_global_rect().end.x <= _menu.size.x, "card and action fit on one row")
	await _capture("02-home-remembered-disconnected")

	_menu._midi_reconnect.pressed.emit()
	for i in 4:
		_midi.reconnect_last_device()
	_check(_native.requests.size() == 1 and _native.identities == [IDENTITY] and not _panel.visible,
		"rapid taps start one shared native operation using the persistent address without opening the manager")
	_midi._set_connection("connecting", "", "")
	_check(_menu._midi_reconnect.disabled and _menu._midi_detail.text == "Подключение…", "reconnecting home state")
	await _capture("03-home-reconnecting")

	var first := _native.requests.back() as int
	_connect(2, "midi-3")
	_midi._finish_reconnect(first, "", 2)
	_check(_prefs.input_source == Event.Source.MIDI and _loaded().input_source == Event.Source.MIDI
		and _menu._midi_detail.text == "%s · Подключено" % INSTRUMENT and _menu._midi_reconnect.disabled,
		"quick success selects and saves MIDI only after a live native session")
	await _capture("04-home-connected")
	_midi.select_input_source(Event.Source.TOUCH)
	_check(not _menu._midi_reconnect.disabled, "connected action is available when screen input is selected")
	_menu._midi_reconnect.pressed.emit()
	_check(_prefs.input_source == Event.Source.MIDI and _native.requests.size() == 1,
		"already connected switches source without reopening")
	_midi.select_input_source(Event.Source.TOUCH)
	_midi.disconnect_device()
	_midi._set_connection("idle", "", "")

	_midi.reconnect_last_device()
	var timed_out := _native.requests.back() as int
	_midi._set_connection("error", "", "")
	_midi._finish_reconnect(timed_out, "connect_timeout", 0)
	_midi._finish_reconnect(timed_out, "", 2)
	_check(_prefs.input_source == Event.Source.TOUCH and _menu._midi_notice.visible
		and not _menu._midi_reconnect.disabled, "timeout is recoverable and a late success cannot switch the source")
	await _show_tools()
	await _capture("07-home-reconnect-failed")
	_midi.reconnect_last_device()
	var cancelled := _native.requests.back() as int
	_midi.disconnect_device()
	_midi.reconnect_last_device()
	var current := _native.requests.back() as int
	_midi._finish_reconnect(cancelled, "", 2)
	_check(cancelled != current and _midi.is_reconnecting() and _prefs.input_source == Event.Source.TOUCH,
		"cancelled callback cannot finish a newer reconnect")

	_midi._set_connection("idle", "", "")
	_midi._finish_reconnect(current, "manual_selection", 0)
	_check(_native.selections.is_empty() and _menu._midi_notice.text.contains("Выбери")
		and _loaded().remembered_midi_identity == IDENTITY, "identity mismatch offers manual selection and retains the memory")
	await _check_selector()

	_app._close_midi_panel()
	_menu._select_mode(Settings.Mode.STAFF)
	_menu._start.pressed.emit()
	await _settle()
	_check(_app._game.visible and _app._game._piano.visible and _prefs.input_source == Event.Source.TOUCH,
		"touchscreen practice is available after unsuccessful reconnect")
	await _capture("09-touchscreen-practice")
	_midi._native = null
	_app.queue_free()
	await _settle()
	print("MIDI reconnect %dx%d: %d checks, %d failures" % [root.size.x, root.size.y, _checks, _failures])
	quit(int(_failures > 0))


func _check_selector() -> void:
	_menu._midi_entry.pressed.emit()
	_midi._set_scanning(true)
	var impostor_a := _device("midi-4", INSTRUMENT, OTHER_IDENTITY)
	var impostor_b := _device("midi-5", INSTRUMENT, "12:34:56:78:9A:BE")
	var remembered := _device("midi-6", INSTRUMENT, IDENTITY)
	_midi._set_devices(JSON.stringify([impostor_a]))
	_check(_panel._selected_device_id() == "midi-4" and not _panel._connect.disabled and _native.selections.is_empty(),
		"one result is selected while scanning and requires explicit Connect")
	await _capture("05-scan-single-result")
	_midi._set_devices(JSON.stringify([impostor_a, impostor_b]))
	_check(_panel._selected_device_id().is_empty() and _panel._connect.disabled, "ambiguous same-name candidates require selection")
	_midi._set_devices(JSON.stringify([impostor_a, impostor_b, remembered]))
	_check(_panel._selected_device_id() == "midi-6", "reliable identity wins over same-name candidates")
	_panel._devices.select(1)
	_panel._devices.item_selected.emit(1)
	_midi._set_devices(JSON.stringify([remembered, impostor_b, impostor_a]))
	_check(_panel._selected_device_id() == "midi-5", "explicit selection survives reordered results")
	var updates := [0]
	_midi.devices_changed.connect(func() -> void: updates[0] += 1)
	_midi._set_devices(JSON.stringify([remembered, impostor_b, impostor_a]))
	_check(updates[0] == 0 and _panel._devices.item_count == 3, "duplicate advertisement leaves the list untouched")
	_panel._connect.pressed.emit()
	_check(_native.selections == ["midi-5"], "Connect uses the current candidate ID")
	await _capture("06-scan-multiple-results")
	_midi._set_devices(JSON.stringify([remembered, impostor_a]))
	_check(_panel._selected_device_id() == "midi-6" and _panel._explicit_device_id.is_empty(),
		"disappearing selection is invalidated")
	_midi._set_devices(JSON.stringify([impostor_a, impostor_b]))
	_midi._set_scanning(false)
	_check(_panel._selected_device_id().is_empty(), "ambiguous names stay unselected when scanning ends")
	_midi._set_devices(JSON.stringify([impostor_a, _device("midi-7", "Другой инструмент", "")]))
	_check(_panel._selected_device_id() == "midi-4" and _native.selections.size() == 1,
		"unique name without an identity match is only a manual suggestion")
	_panel._monitor_toggle.button_pressed = true
	_panel._monitor_toggle.pressed.emit()
	await _capture("08-diagnostics")


func _device(id: String, instrument: String, identity: String) -> Dictionary:
	return {"id": id, "name": instrument, "identity": identity, "transport": "Bluetooth", "state": "available"}


func _connect(session: int, id: String) -> void:
	_native.active_session = session
	_midi._set_connection("connected", id, INSTRUMENT, session, IDENTITY)


func _loaded() -> Settings:
	var loaded := Settings.new(_path)
	loaded.load_settings()
	return loaded


func _show_tools() -> void:
	await _settle()
	_menu._home_scroll.scroll_vertical = int(_menu._home_scroll.get_v_scroll_bar().max_value)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _capture(name: String) -> void:
	if _headless:
		return
	await _settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == root.size and image.save_png(_folder.path_join(name + ".png")) == OK, name)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)
