extends Node

signal note_on(note: int, velocity: int, channel: int, timestamp_ns: int)
signal note_off(note: int, release_velocity: int, channel: int, timestamp_ns: int)
signal control_change(controller: int, value: int, channel: int, timestamp_ns: int)
signal connection_changed(state: String, device_id: String, device_name: String)
signal devices_changed
signal permission_changed
signal scan_changed
signal device_disconnected(reason: String)
signal recoverable_error(reason: String)

const PLUGIN := "NiksBluetoothMidi"

var state := "unsupported"
var permission := ""
var scanning := false
var devices: Array[Dictionary] = []
var device_id := ""
var device_name := ""
var _native: Object
var _open := false


func _ready() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton(PLUGIN):
		return
	_native = Engine.get_singleton(PLUGIN)
	_native.devices_changed.connect(_set_devices)
	_native.permission_changed.connect(_set_permission)
	_native.scan_changed.connect(_set_scanning)
	_native.connection_changed.connect(_set_connection)
	_native.device_disconnected.connect(_set_disconnected)
	_native.recoverable_error.connect(_set_error)
	_native.midi_message.connect(_receive_from_native)


func open_diagnostics() -> void:
	_open = true
	if _native == null or not _native.is_supported():
		_set_connection("unsupported", "", "")
		return
	_set_connection("checking", "", "")
	_native.open_diagnostics()


func close_diagnostics() -> void:
	_open = false
	if _native != null:
		_native.close_diagnostics()
	devices.clear()
	scanning = false
	permission = ""
	device_id = ""
	device_name = ""
	state = "unsupported"


func start_scan() -> void:
	if _open and _native != null:
		_native.start_scan()


func stop_scan() -> void:
	if _open and _native != null:
		_native.stop_scan()


func connect_device(id: String) -> void:
	if _open and _native != null:
		_native.connect_device(id)


func disconnect_device() -> void:
	if _open and _native != null:
		_native.disconnect_device()


func request_permissions() -> void:
	if _open and _native != null:
		_native.request_permissions()


func open_app_settings() -> void:
	if _open and _native != null:
		_native.open_app_settings()


func _set_devices(snapshot: String) -> void:
	if not _open:
		return
	var parsed: Variant = JSON.parse_string(snapshot)
	devices.assign(parsed if parsed is Array else [])
	devices_changed.emit()


func _set_permission(value: String) -> void:
	if _open:
		permission = value
		permission_changed.emit()


func _set_scanning(value: bool) -> void:
	if _open:
		scanning = value
		scan_changed.emit()


func _set_connection(value: String, id: String, instrument: String) -> void:
	if _open:
		state = value
		device_id = id
		device_name = instrument
		connection_changed.emit(value, id, instrument)


func _set_disconnected(reason: String) -> void:
	if _open:
		device_disconnected.emit(reason)


func _set_error(reason: String) -> void:
	if _open:
		recoverable_error.emit(reason)


func _receive_from_native(status: int, first: int, second: int, timestamp_ns: int) -> void:
	if not _open or state != "connected":
		return
	var channel := (status & 0x0F) + 1
	match status & 0xF0:
		0x80:
			note_off.emit(first, second, channel, timestamp_ns)
		0x90:
			note_on.emit(first, second, channel, timestamp_ns)
		0xB0:
			control_change.emit(first, second, channel, timestamp_ns)
