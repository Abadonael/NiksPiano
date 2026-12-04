extends Node

signal message_received(status: int, first: int, second: int, timestamp_ns: int, received_ns: int)
signal connection_changed(state: String, device_id: String, device_name: String)
signal devices_changed
signal permission_changed
signal scan_changed
signal device_disconnected(reason: String)
signal recoverable_error(reason: String)
signal quick_reconnect_changed
signal input_source_changed

const PLUGIN := "NiksBluetoothMidi"
const Settings := preload("res://scripts/settings.gd")
const Event := preload("res://scripts/musical_event.gd")
const RECONNECT_MESSAGES := {
	"manual_selection": "Не удалось опознать инструмент. Выбери его в списке MIDI.",
	"device_unavailable": "Инструмент не найден. Проверь питание и повтори.",
	"unavailable": "Bluetooth MIDI сейчас недоступен.",
	"permission_denied": "Разреши Bluetooth в панели MIDI.",
	"bluetooth_off": "Включи Bluetooth и повтори.",
	"location_off": "Включи геолокацию для поиска Bluetooth.",
	"connect_timeout": "Подключение заняло слишком много времени. Повтори попытку.",
	"device_lost": "Связь с инструментом потеряна. Повтори подключение.",
	"metadata_missing": "Android не предоставил данные инструмента. Повтори попытку.",
	"no_output": "MIDI-порт инструмента недоступен. Повтори попытку.",
}

var state := "unsupported"
var permission := ""
var scanning := false
var devices: Array[Dictionary] = []
var device_id := ""
var device_name := ""
var last_notice := ""
var quick_notice := ""
var session_id := 0
var preferences: Settings
var _next_session := 0
var _native_session := 0
var _next_reconnect := 0
var _pending_reconnect := 0
var _native: Object


func _ready() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton(PLUGIN):
		return
	var plugin := Engine.get_singleton(PLUGIN)
	if not plugin.is_supported():
		return
	_native = plugin
	state = "checking"
	_native.devices_changed.connect(_set_devices)
	_native.permission_changed.connect(_set_permission)
	_native.scan_changed.connect(_set_scanning)
	_native.connection_changed.connect(_set_connection)
	_native.reconnect_finished.connect(_finish_reconnect)
	_native.device_disconnected.connect(_set_disconnected)
	_native.recoverable_error.connect(_set_error)
	_native.midi_message.connect(_receive_from_native)
	# Android JNI plugin methods are callable without being visible to has_method().
	_native.activate_service()


func is_device_connected() -> bool:
	return state == "connected"


func is_reconnecting() -> bool:
	return _pending_reconnect != 0


func reconnect_last_device() -> void:
	if preferences == null or preferences.remembered_midi_name.is_empty() or is_reconnecting() or state == "connecting":
		return
	quick_notice = ""
	if is_device_connected() and (_native == null or _native.get_active_session() == _native_session):
		select_input_source(Event.Source.MIDI)
		quick_reconnect_changed.emit()
		return
	if _native == null:
		quick_notice = "unavailable"
		quick_reconnect_changed.emit()
		return
	_next_reconnect += 1
	_pending_reconnect = _next_reconnect
	quick_reconnect_changed.emit()
	_native.reconnect_device(preferences.remembered_midi_identity, _pending_reconnect)


func _finish_reconnect(request: int, reason: String, native_session: int) -> void:
	if request == 0 or request != _pending_reconnect:
		return
	_pending_reconnect = 0
	if reason.is_empty():
		if is_device_connected() and native_session == _native_session and _native.get_active_session() == native_session:
			select_input_source(Event.Source.MIDI)
		else:
			quick_notice = "device_lost"
	elif reason != "cancelled":
		quick_notice = reason
	quick_reconnect_changed.emit()


func select_input_source(source: Event.Source) -> void:
	if preferences.input_source != source:
		preferences.input_source = source
		preferences.save()
		input_source_changed.emit()


func monotonic_time_ns() -> int:
	return _native.get_monotonic_time_ns() if _native != null else Time.get_ticks_usec() * 1_000


func start_scan() -> void:
	if _native != null:
		last_notice = ""
		_native.start_scan()


func stop_scan() -> void:
	if is_reconnecting():
		disconnect_device()
		return
	if _native != null:
		_native.stop_scan()


func connect_device(id: String) -> void:
	if _native != null:
		last_notice = ""
		_native.connect_device(id)


func disconnect_device() -> void:
	if _native != null:
		_native.disconnect_device()
	if is_reconnecting():
		_pending_reconnect = 0
		quick_reconnect_changed.emit()


func request_permissions() -> void:
	if _native != null:
		_native.request_permissions()


func open_app_settings() -> void:
	if _native != null:
		_native.open_app_settings()


func _set_devices(snapshot: String) -> void:
	var parsed: Variant = JSON.parse_string(snapshot)
	var updated: Array[Dictionary] = []
	if parsed is Array:
		for device in parsed:
			if device is Dictionary and device.get("id") is String and not device.id.is_empty():
				updated.append(device)
	if devices == updated:
		return
	devices = updated
	devices_changed.emit()


func _set_permission(value: String) -> void:
	permission = value
	permission_changed.emit()


func _set_scanning(value: bool) -> void:
	scanning = value
	scan_changed.emit()


func _set_connection(value: String, id: String, instrument: String, native_session := 0, identity := "") -> void:
	if value == "connected":
		if session_id == 0 or id != device_id or native_session != _native_session:
			_next_session += 1
			session_id = _next_session
			_remember_device(instrument, identity)
		quick_notice = ""
	else:
		session_id = 0
	if value in ["connecting", "connected"]:
		last_notice = ""
	_native_session = native_session
	state = value
	device_id = id
	device_name = instrument
	connection_changed.emit(value, id, instrument)


func _remember_device(instrument: String, identity: String) -> void:
	if preferences == null or instrument.strip_edges().is_empty():
		return
	var name := instrument.strip_edges()
	var address := Settings.validated_midi_identity(identity)
	if preferences.remembered_midi_name != name or preferences.remembered_midi_identity != address:
		preferences.remembered_midi_name = name
		preferences.remembered_midi_identity = address
		preferences.save()


func _set_disconnected(reason: String) -> void:
	last_notice = reason
	device_disconnected.emit(reason)


func _set_error(reason: String) -> void:
	last_notice = reason
	recoverable_error.emit(reason)


func _receive_from_native(status: int, first: int, second: int, timestamp_ns: int,
		received_ns := -1, native_session := 0) -> void:
	if not is_device_connected() or native_session != _native_session:
		return
	if _native != null and native_session != _native.get_active_session():
		return
	if first < 0 or first > 127 or second < 0 or second > 127:
		return
	message_received.emit(status, first, second, timestamp_ns,
		received_ns if received_ns >= 0 else monotonic_time_ns())
