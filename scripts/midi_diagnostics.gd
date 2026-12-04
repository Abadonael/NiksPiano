extends Control

signal closed

const Finish := preload("res://scripts/finish.gd")
const HeaderButton := preload("res://scripts/header_button.gd")
const Event := preload("res://scripts/musical_event.gd")
const Style := preload("res://scripts/workspace_style.gd")
const Settings := preload("res://scripts/settings.gd")
const MidiBridge := preload("res://scripts/midi_input.gd")
const InputService := preload("res://scripts/musical_input.gd")
const LOG_LIMIT := 40
const STATES := {
	"unsupported": "Bluetooth MIDI недоступен",
	"checking": "Проверка Bluetooth",
	"permission": "Требуется разрешение",
	"bluetooth_off": "Bluetooth выключен",
	"idle": "Не подключено",
	"connecting": "Подключение…",
	"connected": "Подключено",
	"lost": "Соединение потеряно",
	"error": "Ошибка подключения",
}
const MESSAGES := {
	"no_devices": "Устройства Bluetooth MIDI не найдены.",
	"scan_failed": "Не удалось начать поиск. Проверь Bluetooth и повтори.",
	"discovery_failed": "Android не предоставил список MIDI-устройств.",
	"location_off": "На этой версии Android включи геолокацию для поиска Bluetooth.",
	"device_missing": "Устройство исчезло из списка. Запусти поиск снова.",
	"open_failed": "Android не смог открыть MIDI-устройство. Проверь питание пианино и закрой другие MIDI-приложения.",
	"no_output": "Android не смог открыть выходной MIDI-порт устройства.",
	"connect_timeout": "Время подключения истекло. Проверь, что пианино рядом и свободно.",
	"device_lost": "Устройство отключилось. Проверь питание и расстояние до пианино.",
	"bluetooth_off": "Bluetooth отключён. Включи его и повтори подключение.",
	"background": "MIDI-сеанс завершён при уходе из приложения. Подключись снова.",
	"permission": "Разрешение Bluetooth отозвано. Восстанови его и подключись снова.",
}

var preferences: Settings

var _panel: PanelContainer
var _scroll: ScrollContainer
var _close: HeaderButton
var _source_buttons: Array[Button]
var _status: Label
var _instrument: Label
var _notice: Label
var _permission: Button
var _settings: Button
var _scan: Button
var _connect: Button
var _disconnect: Button
var _devices: ItemList
var _explicit_device_id := ""
var _connection_help: Label
var _monitor_toggle: Button
var _monitor: VBoxContainer
var _pitch: Label
var _note_data: Label
var _held_label: Label
var _sustain_label: Label
var _log: RichTextLabel
var _clear: Button
var _held: Dictionary[Vector2i, bool] = {}
var _sustain: Dictionary[int, int] = {}
var _events: Array[String] = []
var _first_timestamp := -1
@onready var _midi: MidiBridge = get_node("/root/MidiInput")


func _ready() -> void:
	name = "MidiDiagnostics"
	var shade := ColorRect.new()
	shade.color = Color("#080a0eea")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.theme = Style.new().make_theme()
	var surface := Finish.flat(Style.SURFACE, Style.LINE, 24, 2)
	surface.set_content_margin_all(24)
	_panel.add_theme_stylebox_override("panel", surface)
	add_child(_panel)

	var page := _column(_panel, 16)
	var header := _row(page)
	var title := _label(header, "MIDI-клавиатура", 36, Style.INK)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_close = HeaderButton.new()
	_close.symbol = HeaderButton.Icon.CLOSE
	header.add_child(_close)
	_close.pressed.connect(func() -> void: closed.emit())

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_scroll)
	var body := _column(_scroll, 15)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	_build_connection(body)
	body.add_child(HSeparator.new())
	_monitor_toggle = _button(body, "Диагностика", _toggle_monitor)
	_monitor_toggle.toggle_mode = true
	_monitor = _column(body, 15)
	_build_monitor(_monitor)
	_monitor.hide()

	_midi.connection_changed.connect(_connection_changed)
	_midi.permission_changed.connect(_refresh_controls)
	_midi.scan_changed.connect(_refresh_selection)
	_midi.devices_changed.connect(_refresh_devices)
	_midi.quick_reconnect_changed.connect(_refresh_controls)
	_midi.input_source_changed.connect(_refresh_source)
	_midi.recoverable_error.connect(_show_notice)
	_midi.device_disconnected.connect(_show_notice)
	var input: InputService = get_node("/root/MusicalInput")
	input.event_received.connect(_on_event)
	resized.connect(_layout)
	_layout()


func _build_connection(body: VBoxContainer) -> void:
	_label(body, "Источник ввода", 24, Style.INK)
	var sources := _row(body)
	sources.name = "InputSource"
	var group := ButtonGroup.new()
	for source: Event.Source in Event.Source.values():
		var caption := "Экран" if source == Event.Source.TOUCH else "MIDI"
		var button := _button(sources, caption, _select_source.bind(source))
		button.toggle_mode = true
		button.button_group = group
		_source_buttons.append(button)

	_status = _label(body, "", 26, Style.ICON)
	_instrument = _label(body, "", 25, Style.INK)
	_notice = _label(body, "", 23, Style.MUTED)
	_notice.hide()
	_permission = _button(body, "Разрешить поиск устройств", _midi.request_permissions)
	_settings = _button(body, "Открыть настройки Android", _midi.open_app_settings)
	_scan = _button(body, "Найти устройства", _scan_pressed)

	_devices = ItemList.new()
	_devices.custom_minimum_size.y = 132
	_devices.add_theme_font_size_override("font_size", 25)
	_devices.add_theme_constant_override("v_separation", 13)
	_devices.item_selected.connect(_device_selected)
	_devices.item_clicked.connect(func(index: int, _at: Vector2, mouse_button: int) -> void:
		if mouse_button == MOUSE_BUTTON_LEFT:
			_device_selected(index))
	body.add_child(_devices)
	var actions := _row(body)
	_connect = _button(actions, "Подключиться", _connect_pressed)
	_disconnect = _button(actions, "Отключиться", _midi.disconnect_device)
	_connection_help = _label(body, "Если пианино занято другим приложением, отключи его там перед подключением.",
		22, Style.MUTED)


func _build_monitor(body: VBoxContainer) -> void:
	_label(body, "Входящий сигнал", 30, Style.INK)
	var note := _row(body)
	_pitch = _label(note, "—", 67, Style.INK)
	_pitch.custom_minimum_size.x = 150
	_note_data = _label(note, "", 27, Style.INK)
	_note_data.size_flags_horizontal = SIZE_EXPAND_FILL
	_note_data.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_held_label = _label(body, "", 25, Style.INK)
	_sustain_label = _label(body, "", 25, Style.INK)

	body.add_child(HSeparator.new())
	var log_header := _row(body)
	var log_title := _label(log_header, "Недавние события", 29, Style.INK)
	log_title.size_flags_horizontal = SIZE_EXPAND_FILL
	log_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clear = _button(log_header, "Очистить журнал", _clear_log)
	_clear.size_flags_horizontal = SIZE_SHRINK_END
	_log = RichTextLabel.new()
	_log.custom_minimum_size.y = 190
	_log.add_theme_color_override("default_color", Style.INK)
	_log.add_theme_font_size_override("normal_font_size", 22)
	_log.selection_enabled = true
	_log.scroll_following = true
	body.add_child(_log)
	_reset_live()
	_clear_log()


func open(show_diagnostics := false) -> void:
	_reset_live()
	_clear_log()
	_refresh_source()
	_notice.visible = not _midi.last_notice.is_empty()
	if _notice.visible:
		_show_notice(_midi.last_notice)
	show()
	_layout()
	_scroll.scroll_vertical = 0
	_refresh_devices()
	_monitor_toggle.set_pressed_no_signal(show_diagnostics)
	_toggle_monitor()
	_close.grab_focus()


func close() -> void:
	_monitor_toggle.set_pressed_no_signal(false)
	_toggle_monitor()
	hide()


func _toggle_monitor() -> void:
	_monitor.visible = _monitor_toggle.button_pressed
	_layout()
	if _monitor.visible:
		_scroll.ensure_control_visible.call_deferred(_monitor_toggle)
	else:
		_reset_live()
		_clear_log()


func _select_source(source: Event.Source) -> void:
	_midi.select_input_source(source)


func _refresh_source() -> void:
	for source in _source_buttons.size():
		_source_buttons[source].set_pressed_no_signal(source == preferences.input_source)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _layout() -> void:
	var bounds := Finish.safe_bounds(self).grow(-22.0)
	var height := bounds.size.y if _monitor.visible else minf(820.0, bounds.size.y)
	_panel.size = Vector2(minf(740.0, bounds.size.x), height)
	_panel.position = bounds.get_center() - _panel.size * 0.5


func _scan_pressed() -> void:
	_notice.hide()
	if _midi.scanning:
		_midi.stop_scan()
	else:
		_midi.start_scan()


func _connect_pressed() -> void:
	var id := _selected_device_id()
	for device in _midi.devices:
		if device.id == id:
			_notice.hide()
			_midi.connect_device(id)
			return


func _refresh_devices() -> void:
	var previous := _selected_device_id()
	_devices.clear()
	for device in _midi.devices:
		var caption := "%s · %s" % [device.name, device.transport]
		if device.state == "connected" or device.state == "connecting":
			caption += " · " + STATES[device.state]
		var index := _devices.add_item(caption)
		_devices.set_item_metadata(index, device.id)
		_devices.set_item_tooltip(index, caption)
	_refresh_selection(previous)


func _selected_device_id() -> String:
	var selection := _devices.get_selected_items()
	return "" if selection.is_empty() else _devices.get_item_metadata(selection[0])


func _device_selected(index: int) -> void:
	_explicit_device_id = _devices.get_item_metadata(index)
	_refresh_controls()


func _refresh_selection(previous := "") -> void:
	if previous.is_empty():
		previous = _selected_device_id()
	var explicit := -1
	var last := -1
	var remembered := -1
	var name_match := -1
	var name_matches := 0
	for index in _midi.devices.size():
		var device := _midi.devices[index]
		if device.id == _explicit_device_id:
			explicit = index
		if device.id == previous:
			last = index
		if not preferences.remembered_midi_identity.is_empty() and device.get("identity") == preferences.remembered_midi_identity:
			remembered = index
		if not preferences.remembered_midi_name.is_empty() and device.name == preferences.remembered_midi_name:
			name_match = index
			name_matches += 1
	if explicit == -1:
		_explicit_device_id = ""
	var selected := explicit
	if selected == -1:
		if remembered >= 0:
			selected = remembered
		elif _devices.item_count == 1:
			selected = 0
		elif last >= 0 and not (name_matches > 1 and _midi.devices[last].name == preferences.remembered_midi_name):
			selected = last
		elif not _midi.scanning and name_matches == 1:
			selected = name_match
	if selected >= 0:
		_devices.select(selected)
	else:
		_devices.deselect_all()
	_refresh_controls()


func _connection_changed(state: String, _id: String, _instrument_name: String) -> void:
	if state != "connected":
		_reset_live()
	if state in ["checking", "connecting", "connected"]:
		_notice.hide()
	_refresh_controls()


func _refresh_controls() -> void:
	var state := _midi.state
	var quick := _midi.is_reconnecting()
	var can_scan := _midi.permission == "granted" and state in ["idle", "error", "lost"] and not quick
	var busy := state in ["connecting", "connected"] or quick
	_status.text = STATES.get(state, "")
	if _midi.scanning:
		_status.text = "Поиск устройств…"
	if state == "unsupported":
		_status.text += "\nДля приёма Bluetooth MIDI нужна версия для Android." if not OS.has_feature("android") else "\nПроверь поддержку Bluetooth LE и MIDI на устройстве."
	_permission.visible = state == "permission"
	_settings.visible = state == "permission" and _midi.permission == "denied"
	_scan.visible = can_scan or (_midi.scanning and not quick)
	_scan.text = "Остановить поиск" if _midi.scanning else "Найти устройства"
	_devices.visible = _scan.visible and _devices.item_count > 0
	_connect.visible = _devices.visible
	_connect.disabled = not can_scan or _devices.get_selected_items().is_empty()
	_disconnect.visible = busy
	_disconnect.text = "Отменить" if state == "connecting" or quick else "Отключиться"
	_connect.get_parent().visible = _connect.visible or _disconnect.visible
	_connection_help.visible = can_scan
	var selection := _devices.get_selected_items()
	_instrument.text = ""
	if not _midi.device_name.is_empty():
		_instrument.text = "%s · Bluetooth" % _midi.device_name
	elif not selection.is_empty():
		var id: String = _devices.get_item_metadata(selection[0])
		for device in _midi.devices:
			if device.id == id:
				_instrument.text = "%s · %s" % [device.name, device.transport]
				break
	_instrument.visible = not _instrument.text.is_empty()


func _show_notice(reason: String) -> void:
	var category := reason.get_slice(":", 0)
	_notice.text = MESSAGES.get(category, MidiBridge.RECONNECT_MESSAGES.get(category, "Ошибка Android MIDI."))
	if reason.contains(":"):
		_notice.text += " Код Android %s." % reason.get_slice(":", 1)
	_notice.show()


func _on_event(event: Event) -> void:
	if event.source != Event.Source.MIDI or not _monitor.is_visible_in_tree():
		return
	if event.kind == Event.Kind.CONTROL_CHANGE:
		if event.controller == 64:
			_show_sustain(event.control_value, event.channel, event.timestamp_ns)
		return
	var key := Vector2i(event.channel, event.midi_note)
	var pressed := event.kind == Event.Kind.NOTE_ON
	if pressed:
		_held[key] = true
	else:
		_held.erase(key)
	_show_note("Note On" if pressed else "Note Off", event.midi_note, event.velocity, event.channel, event.timestamp_ns)


func _show_note(kind: String, note: int, velocity: int, channel: int, timestamp_ns: int) -> void:
	_pitch.text = Event.pitch_name(note)
	_note_data.text = "%s · MIDI %d\nVelocity %d · Channel %d" % [kind, note, velocity, channel]
	_held_label.text = "Удерживается клавиш: %d" % _held.size()
	_append_event("%s   %s   %d   Vel %d   Ch %d" % [kind, _pitch.text, note, velocity, channel], timestamp_ns)


func _show_sustain(value: int, channel: int, timestamp_ns: int) -> void:
	_sustain[channel] = value
	var pedal := "On" if value >= 64 else "Off"
	var down := false
	for reading in _sustain.values():
		down = down or reading >= 64
	_sustain_label.text = "Sustain: %s · CC64 %d · Ch %d" % ["On" if down else "Off", value, channel]
	_append_event("CC64   Sustain %s   %d   Ch %d" % [pedal, value, channel], timestamp_ns)


func _reset_live() -> void:
	_held.clear()
	_sustain.clear()
	_pitch.text = "—"
	_note_data.text = "Ожидание MIDI"
	_held_label.text = "Удерживается клавиш: 0"
	_sustain_label.text = "Sustain: Off"


func _clear_log() -> void:
	_first_timestamp = -1
	_events.clear()
	_log.text = ""
	_clear.disabled = true


func _append_event(description: String, timestamp_ns: int) -> void:
	if _first_timestamp == -1:
		_first_timestamp = timestamp_ns
	@warning_ignore("integer_division")
	var ms := (timestamp_ns - _first_timestamp) / 1_000_000
	@warning_ignore("integer_division")
	var stamp := "%s%d.%03d" % ["-" if ms < 0 else "+", absi(ms) / 1_000, absi(ms) % 1_000]
	_events.append("%s   %s" % [stamp, description])
	if _events.size() > LOG_LIMIT:
		_events.pop_front()
	_log.text = "\n".join(_events)
	_clear.disabled = false


func _column(parent: Container, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	parent.add_child(column)
	return column


func _row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


func _label(parent: Container, caption: String, points: int, color: Color) -> Label:
	var label := Finish.label(caption, points, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"Choice"
	button.text = caption
	button.custom_minimum_size.y = 62
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
