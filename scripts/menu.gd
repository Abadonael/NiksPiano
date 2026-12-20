extends Control

signal start_requested
signal midi_requested
signal midi_diagnostics_requested
signal dragon_adventure_requested

const Finish := preload("res://scripts/finish.gd")
const Style := preload("res://scripts/workspace_style.gd")
const Notes := preload("res://scripts/notes.gd")
const Chords := preload("res://scripts/chords.gd")
const Triads := preload("res://scripts/triad_training.gd")
const Settings := preload("res://scripts/settings.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const Credits := preload("res://scripts/credits.gd")
const MidiBridge := preload("res://scripts/midi_input.gd")
const Event := preload("res://scripts/musical_event.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Intervals := preload("res://scripts/interval_recognition.gd")
const IntervalPreview := preload("res://scripts/interval_preview.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const MelodicReading := preload("res://scripts/melodic_reading.gd")
const KeyTraining := preload("res://scripts/key_signature_training.gd")
const KeyReading := preload("res://scripts/key_signature_reading.gd")
const Theory := preload("res://scripts/key_theory.gd")
const OctaveMap := preload("res://scripts/octave_map.gd")

const MODE_TITLES := [
	"По нотному стану", "По названию", "Аккорды", "Свободная клавиатура",
	"Мелодии", "Квинтовый круг", "Гармоническая лаборатория",
]
const MODE_DETAILS := [
	"Чтение нот", "Названия и клавиши", "Трезвучия", "88 клавиш · глиссандо",
	"Фразы и арпеджио", "Тональности и гармония", "Аккордовые последовательности",
]
const MODE_ICONS := ["staff", "names", "chords", "piano", "note", "circle", "layers"]
const PRACTICE := [Settings.Mode.STAFF, Settings.Mode.NAMES, Settings.Mode.CHORDS, Settings.Mode.MELODIES]
const MELODY_CHOICES := [
	[Exercises.Kind.FIRST_PHRASES, "Первые фразы", "Четыре связанные ноты: движение вверх, вниз и возвращение", "note"],
	[Exercises.Kind.PHRASE, "Чтение мелодий", "Движение мелодии, мотивы и скачки", "staff"],
	[Exercises.Kind.ARPEGGIO, "Арпеджио", "Последовательное исполнение звуков аккорда", "arpeggio"],
	[Exercises.Kind.INTERVAL, "Гармонические интервалы", "Определи интервал по нотам или построй его на клавиатуре", "interval"],
	[Exercises.Kind.KEY_SIGNATURES, "Знаки при ключе", "Порядок знаков, гаммы и чтение в тональности", "circle"],
]
const STAFF_OCTAVE_PRESETS := [
	Settings.DEFAULT_STAFF_OCTAVES,
	1 << 3,
	Settings.DEFAULT_STAFF_OCTAVES | (1 << 3),
]

var preferences: Settings
var audio: PianoAudio

var _style := Style.new()
var _frame: VBoxContainer
var _toolbar: HBoxContainer
var _title: Label
var _brand_mark: Panel
var _headline: Label
var _info: Button
var _sound: Button
var _back: Button
var _credits: Credits
var _midi_entry: Button
var _midi_detail: Label
var _midi_reconnect: Button
var _midi_notice: Label
var _home_scroll: ScrollContainer
var _scroll: ScrollContainer
var _settings_pages: Dictionary[Settings.Mode, VBoxContainer]
var _mode_buttons: Array[Button]
var _octave_map: OctaveMap
var _staff_clef_buttons: Array[Button]
var _staff_reach_buttons: Array[Button]
var _staff_start_styles: Dictionary[StringName, StyleBoxFlat]
var _header_rule: HSeparator
var _naming_buttons: Array[Button]
var _chord_buttons: Array[Button]
var _chord_exercises: Array[Button]
var _chord_material_section: VBoxContainer
var _chord_material: Array[Button]
var _chord_picker: VBoxContainer
var _chord_picker_toggle: Button
var _chord_picker_options: VBoxContainer
var _chord_quality: Array[Button]
var _chord_roots: Array[Button]
var _chord_clef_section: VBoxContainer
var _chord_clefs: Array[Button]
var _chord_group_heading: Label
var _exercise_buttons: Array[Button]
var _clef_buttons: Array[Button]
var _melody_choices: VBoxContainer
var _melody_clef_section: VBoxContainer
var _interval_settings_open := false
var _interval_section: VBoxContainer
var _interval_modes: Array[Button]
var _interval_targets: Array[CheckBox]
var _interval_previews: Array[IntervalPreview]
var _interval_exact: CheckBox
var _interval_all_targets: Button
var _arpeggio_section: VBoxContainer
var _arpeggio_toggle: Button
var _arpeggio_chord_name: Label
var _arpeggio_notes: Label
var _arpeggio_arrow: Label
var _arpeggio_picker: VBoxContainer
var _arpeggio_quality: Array[Button]
var _arpeggio_roots: Array[Button]
var _arpeggio_positions: Array[Button]
var _arpeggio_movements: Array[Button]
var _arpeggio_chord_modes: Array[Button]
var _melodic_section: VBoxContainer
var _melodic_profile_buttons: Array[Button]
var _melodic_key_toggle: Button
var _melodic_key_name: Label
var _melodic_signature: Label
var _melodic_key_arrow: Label
var _melodic_key_options: VBoxContainer
var _melodic_status: Label
var _melodic_expand: Button
var _melodic_details: VBoxContainer
var _melodic_leap_buttons: Array[Button]
var _melodic_ledger_buttons: Array[Button]
var _melodic_mode_buttons: Array[Button]
var _melodic_sign_buttons: Array[Button]
var _melodic_key_groups: Dictionary[int, VBoxContainer]
var _melodic_key_buttons: Dictionary[int, Button]
var _melodic_sign_group := 0
var _key_training_section: VBoxContainer
var _key_training_buttons: Array[Button]
var _order_settings: VBoxContainer
var _order_direction_buttons: Array[Button]
var _order_count_buttons: Array[Button]
var _major_settings: VBoxContainer
var _reading_settings: VBoxContainer
var _key_reading_buttons: Array[Button]
var _major_group_buttons: Array[Button]
var _major_key_groups: Dictionary[int, VBoxContainer]
var _major_key_buttons: Dictionary[int, Button]
var _start: Button
@onready var _midi: MidiBridge = get_node("/root/MidiInput")


func _ready() -> void:
	theme = _style.make_theme()
	var background := TextureRect.new()
	background.texture = Style.background()
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_frame = _column(self, 23)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_build_header()

	_home_scroll = _make_scroll("WorkspaceModules")
	_build_home(_column(_home_scroll, 44))
	_scroll = _make_scroll("ExerciseSettings")
	var pages := _column(_scroll, 0)
	for mode: Settings.Mode in PRACTICE:
		_settings_pages[mode] = _column(pages, 32)
		_settings_pages[mode].hide()
	_build_staff_settings()
	_build_name_settings()
	_build_chord_settings()
	_build_melody_settings()

	var footer := _column(_frame, 2)
	_melodic_status = _label("Нет фраз для выбранной тональности, ключа и ограничений.", 22, Style.INK)
	_melodic_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_melodic_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_melodic_status)
	_start = Button.new()
	_start.name = "Start"
	_start.text = "Начать"
	_start.theme_type_variation = &"Primary"
	_start.custom_minimum_size.y = 108
	_start.add_theme_font_size_override("font_size", 34)
	_start.add_theme_stylebox_override("disabled", Finish.flat(Style.SURFACE, Style.LINE, 19, 2))
	_start.add_theme_color_override("font_disabled_color", Style.MUTED)
	_start.pressed.connect(func() -> void: start_requested.emit())
	footer.add_child(_start)
	_staff_start_styles = {
		&"normal": Finish.flat(Color("#c4cdd3"), Color("#e1e7eb"), 24, 2),
		&"hover": Finish.flat(Color("#d6dfe3"), Color("#eef3f5"), 24, 2),
		&"pressed": Finish.flat(Color("#a8b9c2"), Color("#d4e0e4"), 24, 2),
		&"hover_pressed": Finish.flat(Color("#a8b9c2"), Color("#d4e0e4"), 24, 2),
	}
	_set_settings_visible(false)

	_credits = Credits.new()
	_credits.hide()
	add_child(_credits)
	_credits.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_credits.closed.connect(close_credits)
	_credits.midi_diagnostics_requested.connect(func() -> void: midi_diagnostics_requested.emit())
	_credits.dragon_adventure_requested.connect(func() -> void: dragon_adventure_requested.emit())
	_midi.connection_changed.connect(_refresh_midi_entry.unbind(3))
	_midi.quick_reconnect_changed.connect(_refresh_midi_entry)
	_midi.input_source_changed.connect(_refresh_midi_entry)
	_refresh_midi_entry()

	resized.connect(_layout)
	visibility_changed.connect(_layout)
	_layout()


func _build_header() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 15)
	_frame.add_child(header)
	_brand_mark = Panel.new()
	_brand_mark.custom_minimum_size = Vector2(66, 66)
	_brand_mark.size_flags_vertical = SIZE_SHRINK_CENTER
	_brand_mark.mouse_filter = MOUSE_FILTER_IGNORE
	_brand_mark.add_theme_stylebox_override("panel", Finish.flat(Color("#21484c"), Color("#3c696d"), 16, 2))
	_brand_mark.draw.connect(func() -> void:
		var baseline := _brand_mark.size * 0.5 + Vector2(-1.342, 0.88) * 8.0
		_brand_mark.draw_char(Finish.MUSIC_FONT, baseline, "\uE050", 32, Style.INK))
	header.add_child(_brand_mark)
	_title = _label("Nik's Piano", 40, Style.INK, _style.title_font)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	_back = _header_action("SettingsBack", "Назад", "back")
	_back.pressed.connect(close_settings)
	header.add_child(_back)
	_headline = _label("", 38, Style.INK, _style.title_font)
	_headline.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_headline)

	_toolbar = HBoxContainer.new()
	_toolbar.name = "Toolbar"
	_toolbar.add_theme_constant_override("separation", 12)
	header.add_child(_toolbar)
	_info = _header_action("Information", "Об игре", "info")
	_info.pressed.connect(func() -> void: _credits.open())
	_toolbar.add_child(_info)
	_sound = _header_action("Sound", "Звук", "sound")
	_sound.toggle_mode = true
	_sound.toggled.connect(audio.set_enabled)
	audio.enabled_changed.connect(_sync_sound)
	_toolbar.add_child(_sound)
	_sync_sound(audio.enabled)

	_header_rule = HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Style.LINE
	line.thickness = 2
	_header_rule.add_theme_stylebox_override("separator", line)
	_frame.add_child(_header_rule)


func _build_home(home: VBoxContainer) -> void:
	_mode_buttons.resize(Settings.Mode.size())
	var practice := _section(home, "Практика")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	practice.add_child(grid)
	for mode: Settings.Mode in PRACTICE:
		_add_mode(grid, mode, true)

	var theory := _section(home, "Теория и творчество")
	_add_mode(theory, Settings.Mode.CIRCLE)
	_add_mode(theory, Settings.Mode.HARMONY_LAB)
	var tools := _section(home, "Инструменты")
	tools.name = "Instruments"
	_add_mode(tools, Settings.Mode.FREE_PIANO)
	var midi_row := HBoxContainer.new()
	midi_row.add_theme_constant_override("separation", 12)
	tools.add_child(midi_row)
	_midi_entry = _card(midi_row, "MIDI-клавиатура", "Подключить инструмент", "piano", false, false, true)
	_midi_entry.name = "MidiKeyboard"
	_midi_entry.custom_minimum_size.y = 108
	_midi_detail = _midi_entry.find_child("CardDetail", true, false) as Label
	_midi_detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	_midi_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_midi_entry.pressed.connect(func() -> void: midi_requested.emit())
	_midi_reconnect = _header_action("MidiReconnect", "Переподключить MIDI-клавиатуру", "reconnect")
	_midi_reconnect.custom_minimum_size.x = 108
	midi_row.add_child(_midi_reconnect)
	_midi_reconnect.pressed.connect(_midi.reconnect_last_device)
	_midi_notice = _label("", 23, Style.MUTED)
	_midi_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tools.add_child(_midi_notice)


func _refresh_midi_entry() -> void:
	var remembered := preferences.remembered_midi_name
	var connected := _midi.is_device_connected()
	var connecting := _midi.is_reconnecting() or _midi.state == "connecting"
	if connected:
		_midi_detail.text = "%s · Подключено" % _midi.device_name
	elif connecting:
		_midi_detail.text = "Подключение…"
	elif not remembered.is_empty():
		_midi_detail.text = "%s · Не подключено" % remembered
	else:
		_midi_detail.text = "Подключить инструмент"
	_midi_entry.accessibility_description = _midi_detail.text
	_midi_reconnect.visible = not remembered.is_empty()
	_midi_reconnect.disabled = connecting or (connected and preferences.input_source == Event.Source.MIDI)
	_midi_reconnect.accessibility_name = "Использовать подключённую MIDI-клавиатуру" if connected else "Переподключить MIDI-клавиатуру"
	_midi_reconnect.accessibility_description = remembered
	_midi_reconnect.tooltip_text = _midi_reconnect.accessibility_name
	_midi_notice.visible = not _midi.quick_notice.is_empty() and not connected and not connecting
	if _midi_notice.visible:
		_midi_notice.text = MidiBridge.RECONNECT_MESSAGES.get(_midi.quick_notice.get_slice(":", 0),
			"Подключиться не удалось. Повтори попытку или открой список MIDI.")


func _add_mode(parent: Container, mode: Settings.Mode, tile := false) -> void:
	var button := _card(parent, MODE_TITLES[mode], MODE_DETAILS[mode], MODE_ICONS[mode], tile)
	button.pressed.connect(_select_mode.bind(mode))
	_mode_buttons[mode] = button


func _build_staff_settings() -> void:
	var page := _settings_pages[Settings.Mode.STAFF]
	page.add_theme_constant_override("separation", 18)
	var title := _label(MODE_TITLES[Settings.Mode.STAFF], 49, Style.INK, _style.title_font)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(title)

	var clefs := _choice_row(_staff_section(page, "Ключ"))
	var clef_group := ButtonGroup.new()
	var captions := Notes.CLEF_NAMES + ["Оба"]
	for mask in range(1, Notes.ALL_CLEFS + 1):
		var button := _staff_chip(clefs, "", clef_group)
		button.accessibility_name = captions[mask - 1]
		_add_staff_clef_caption(button, mask, captions[mask - 1])
		button.pressed.connect(_select_staff_clefs.bind(mask))
		_staff_clef_buttons.append(button)

	_octave_map = OctaveMap.new()
	_octave_map.name = "OctaveMap"
	_octave_map.octave_pressed.connect(_toggle_octave)
	page.add_child(_octave_map)

	var reach := _choice_row(_staff_section(page, "Дополнительные линейки"))
	var reach_group := ButtonGroup.new()
	var reach_captions := ["Только нотный стан", "До 3 линеек", "До 5 линеек"]
	for level: Notes.Reach in Notes.Reach.values():
		var button := _staff_chip(reach, reach_captions[level], reach_group)
		button.accessibility_name = reach_captions[level]
		button.pressed.connect(_select_staff_reach.bind(level))
		_staff_reach_buttons.append(button)

func _staff_section(parent: Container, caption: String) -> VBoxContainer:
	var section := _section(parent, caption, 30)
	section.add_theme_constant_override("separation", 10)
	var heading: Label = section.get_child(0)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return section


func _add_staff_clef_caption(button: Button, mask: int, caption: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 8.0
	row.offset_right = -8.0
	var glyphs := Control.new()
	glyphs.custom_minimum_size.x = 51.0 if mask == Notes.ALL_CLEFS else 26.0
	glyphs.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(glyphs)
	glyphs.draw.connect(func() -> void:
		var x := 0.0
		if (mask & (1 << Notes.Clef.TREBLE)) != 0:
			glyphs.draw_char(Finish.MUSIC_FONT, Vector2(x, glyphs.size.y * 0.5 + 6.0), "\uE050", 36, Style.INK)
			x += 23.0
		if (mask & (1 << Notes.Clef.BASS)) != 0:
			glyphs.draw_char(Finish.MUSIC_FONT, Vector2(x, glyphs.size.y * 0.5 - 5.0), "\uE062", 36, Style.INK))
	glyphs.resized.connect(glyphs.queue_redraw)
	var label := _label(caption, 24, Style.INK, _style.strong_font)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.resized.connect(func() -> void:
		var width := _style.strong_font.get_string_size(tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var points := clampi(floori(24.0 * (label.size.x - 3.0) / maxf(width, 1.0)), 18, 24)
		if points != label.get_theme_font_size("font_size"):
			label.add_theme_font_size_override("font_size", points))
	row.add_child(label)


static func _staff_chip(parent: Container, caption: String, group: ButtonGroup = null) -> Button:
	var button := _chip(parent, caption, group, 26)
	button.custom_minimum_size.y = 92
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.clip_text = true
	button.add_theme_stylebox_override("disabled", Finish.flat(Color("#152026"), Color("#28373f"), 19, 2))
	button.add_theme_color_override("font_disabled_color", Color("#829098"))
	return button


func _build_name_settings() -> void:

	var naming := _section(_settings_pages[Settings.Mode.NAMES], "Названия нот")
	var formats := _choice_row(naming)
	var radio := ButtonGroup.new()
	for caption in ["До Ре Ми", "C D E"]:
		var button := _chip(formats, caption, radio)
		button.pressed.connect(_select_naming.bind(not _naming_buttons.is_empty()))
		_naming_buttons.append(button)


func _build_chord_settings() -> void:
	var page := _settings_pages[Settings.Mode.CHORDS]
	page.add_theme_constant_override("separation", 20)
	var exercises := _section(page, "Упражнение")
	var exercise_group := ButtonGroup.new()
	for pair in [range(2), range(2, 4)]:
		var row := _choice_row(exercises)
		for mode: Triads.Mode in pair:
			var button := _melodic_chip(row, Triads.MODE_NAMES[mode], exercise_group, 28)
			button.pressed.connect(_select_chord_exercise.bind(mode))
			_chord_exercises.append(button)

	_chord_material_section = _section(page, "Материал")
	_chord_material = _arpeggio_choices(_chord_material_section, Arpeggios.CHORD_MODES, _select_chord_material, 100)
	_chord_picker = _column(_chord_material_section, 8)
	_chord_picker_toggle = _melodic_chip(_chord_picker, "", null, 27)
	_chord_picker_toggle.toggled.connect(_toggle_chord_picker)
	_chord_picker_options = _column(_chord_picker, 8)
	_chord_picker_options.hide()
	_chord_quality = _arpeggio_choices(_chord_picker_options, ["Мажор", "Минор"], _select_chord_quality, 100)
	_chord_roots = _build_chord_roots(_chord_picker_options, _select_chord_root, 100, 8)

	_chord_clef_section = _section(page, "Нотный ключ")
	_chord_clefs = _arpeggio_choices(_chord_clef_section, Notes.CLEF_NAMES, _select_chord_clef, 100)

	var groups := _section(page, "Группы аккордов")
	_chord_group_heading = groups.get_child(0) as Label
	for index in range(Chords.GROUPS.size()):
		var button := _card(groups, Chords.GROUP_TITLES[index], ", ".join(Chords.GROUPS[index]), "chords", false, true)
		button.pressed.connect(_toggle_chord_group.bind(index))
		_chord_buttons.append(button)


func _build_melody_settings() -> void:
	var page := _settings_pages[Settings.Mode.MELODIES]
	page.add_theme_constant_override("separation", 22)
	_melody_choices = _column(page, 10)
	var exercise_group := ButtonGroup.new()
	_exercise_buttons.resize(Exercises.Kind.size())
	for choice: Array in MELODY_CHOICES:
		var kind: Exercises.Kind = choice[0]
		var button := _card(_melody_choices, choice[1], choice[2], choice[3], false, true, true)
		button.button_group = exercise_group
		button.pressed.connect(_select_exercise.bind(kind))
		_exercise_buttons[kind] = button

	_build_interval_settings(page)
	_build_arpeggio_settings(page)
	_build_melodic_reading_settings(page)
	_build_key_training_settings(page)
	_melody_clef_section = _section(page, "Нотный ключ")
	var clefs := _choice_row(_melody_clef_section)
	var clef_group := ButtonGroup.new()
	for clef: Notes.Clef in Notes.Clef.values():
		var button := _chip(clefs, "Скрипичный" if clef == Notes.Clef.TREBLE else "Басовый", clef_group)
		button.pressed.connect(_select_clef.bind(clef))
		_clef_buttons.append(button)


func _build_interval_settings(page: VBoxContainer) -> void:
	_interval_section = _column(page, 10)
	var exercises := _section(_interval_section, "Упражнение", 24)
	exercises.add_theme_constant_override("separation", 7)
	var mode_row := _choice_row(exercises)
	var modes := ButtonGroup.new()
	for mode: Intervals.Mode in Intervals.Mode.values():
		var button := _melodic_chip(mode_row, Intervals.MODE_NAMES[mode], modes, 26)
		button.pressed.connect(_select_interval_mode.bind(mode))
		_interval_modes.append(button)

	var target_header := _choice_row(_interval_section)
	var target_label := _label("Что тренируем", 24, Style.SECTION, _style.strong_font)
	target_label.size_flags_horizontal = SIZE_EXPAND_FILL
	target_header.add_child(target_label)
	_interval_all_targets = _chip(target_header, "Все", null, 24)
	_interval_all_targets.set_toggle_mode(false)
	_interval_all_targets.size_flags_horizontal = SIZE_SHRINK_END
	_interval_all_targets.custom_minimum_size = Vector2(114, 100)
	_interval_all_targets.pressed.connect(_select_all_interval_targets)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_interval_section.add_child(grid)
	theme.set_type_variation(&"IntervalCard", &"CheckBox")
	var card_colors := {
		&"normal": [Color("#192329"), Style.LINE],
		&"hover": [Color("#202e34"), Color("#435d63")],
		&"pressed": [Color("#1c393d"), Color("#4b8587")],
		&"hover_pressed": [Color("#234448"), Color("#639e9d")],
		&"focus": [Color.TRANSPARENT, Color("#91d6d0")],
	}
	for state: StringName in card_colors:
		var colors: Array = card_colors[state]
		var box := Finish.flat(colors[0], colors[1], 19, 2)
		box.set_content_margin_all(9)
		theme.set_stylebox(state, &"IntervalCard", box)
	theme.set_icon(&"checked", &"IntervalCard", _style.icon("checkbox_checked"))
	theme.set_icon(&"unchecked", &"IntervalCard", _style.icon("checkbox_unchecked"))

	for number in Intervals.NUMBERS:
		var target := _interval_card(Intervals.TARGET_NAMES[number - 2])
		var preview := IntervalPreview.new()
		preview.size_flags_horizontal = SIZE_EXPAND_FILL
		preview.mouse_filter = MOUSE_FILTER_IGNORE
		var row := target.get_child(0) as HBoxContainer
		row.add_child(preview)
		_interval_previews.append(preview)
		target.pressed.connect(_toggle_interval_target.bind(number))
		grid.add_child(target)
		_interval_targets.append(target)
	_interval_exact = _interval_card("Точное определение")
	_interval_exact.pressed.connect(_toggle_interval_exact)
	grid.add_child(_interval_exact)


func _interval_card(caption: String) -> CheckBox:
	var card := CheckBox.new()
	card.theme_type_variation = &"IntervalCard"
	card.accessibility_name = caption
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 114
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	card.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 57
	row.offset_right = -12
	var label := _label(caption, 27, Style.INK, _style.strong_font)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.size_flags_stretch_ratio = 1.15
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(label)
	return card


func _build_arpeggio_settings(page: VBoxContainer) -> void:
	_arpeggio_section = _column(page, 16)
	var section := _arpeggio_setting("Аккорд")
	_arpeggio_toggle = _chip(section, "")
	_arpeggio_toggle.custom_minimum_size.y = 88
	_arpeggio_toggle.toggled.connect(_toggle_arpeggio_picker)
	var inset := MarginContainer.new()
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 22)
	_arpeggio_toggle.add_child(inset)
	var row := _choice_row(inset)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var summary := _column(row, 1)
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	_arpeggio_chord_name = _label("", 30, Style.INK, _style.strong_font)
	_arpeggio_notes = _label("", 25, Style.SECTION)
	for label in [_arpeggio_chord_name, _arpeggio_notes]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		summary.add_child(label)
	_arpeggio_arrow = _label("▾", 28, Style.ICON)
	_arpeggio_arrow.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_arpeggio_arrow)

	_arpeggio_picker = _column(section, 8)
	_arpeggio_picker.hide()
	_arpeggio_quality = _arpeggio_choices(_arpeggio_picker, ["Мажор", "Минор"], _select_arpeggio_quality)
	_arpeggio_roots = _build_chord_roots(_arpeggio_picker, _select_arpeggio_root)

	_arpeggio_positions = _arpeggio_choices(_arpeggio_setting("Положение"), Arpeggios.POSITION_NAMES, _select_arpeggio_position)
	_arpeggio_movements = _arpeggio_choices(_arpeggio_setting("Движение"), Arpeggios.MOVEMENT_NAMES, _select_arpeggio_movement)
	_arpeggio_chord_modes = _arpeggio_choices(_arpeggio_setting("Смена аккордов"), Arpeggios.CHORD_MODES, _select_arpeggio_mode)
	_arpeggio_positions[Arpeggios.Position.ALL].size_flags_stretch_ratio = 0.62
	for index in [Arpeggios.Movement.UP, Arpeggios.Movement.DOWN]:
		_arpeggio_movements[index].size_flags_stretch_ratio = 0.76


static func _build_chord_roots(picker: Container, select_root: Callable, height := 64, gap := 12) -> Array[Button]:
	var buttons: Array[Button] = []
	var root_group := ButtonGroup.new()
	for span in range(2):
		var row := _choice_row(picker)
		row.add_theme_constant_override("separation", gap)
		for pitch in range(span * 6, span * 6 + 6):
			var button := _melodic_chip(row, "", root_group, 27)
			button.custom_minimum_size.y = height
			button.pressed.connect(select_root.bind(pitch))
			buttons.append(button)
	return buttons


func _arpeggio_setting(caption: String) -> VBoxContainer:
	var section := _section(_arpeggio_section, caption)
	section.add_theme_constant_override("separation", 8)
	return section


static func _arpeggio_choices(section: Container, captions: Array, action: Callable, height := 74) -> Array[Button]:
	var choices: Array[Button] = []
	var row := _choice_row(section)
	var group := ButtonGroup.new()
	for caption: String in captions:
		var button := _melodic_chip(row, caption, group, 24)
		button.custom_minimum_size.y = height
		button.pressed.connect(action.bind(choices.size()))
		choices.append(button)
	return choices


func _build_melodic_reading_settings(page: VBoxContainer) -> void:
	_melodic_section = _column(page, 22)
	var profiles := _section(_melodic_section, "Профиль чтения")
	var profile_group := ButtonGroup.new()
	for pair in [range(2), range(2, 4)]:
		var row := _choice_row(profiles)
		for profile: MelodicReading.Profile in pair:
			var button := _melodic_chip(row, MelodicReading.PROFILE_NAMES[profile], profile_group)
			button.pressed.connect(_select_melodic_profile.bind(profile))
			_melodic_profile_buttons.append(button)

	_build_melodic_key_selector(_section(_melodic_section, "Тональность"))
	var advanced := _column(_melodic_section, 14)
	_melodic_expand = _melodic_chip(advanced, tr("Настроить чтение") + "  ▾")
	_melodic_expand.toggled.connect(_toggle_melodic_details)
	_melodic_details = _column(advanced, 16)
	_melodic_details.hide()
	var leaps := _choice_row(_section(_melodic_details, "Максимальный скачок", 24))
	var leap_group := ButtonGroup.new()
	for leap: MelodicReading.Leap in MelodicReading.Leap.values():
		var button := _melodic_chip(leaps, MelodicReading.LEAP_NAMES[leap], leap_group, 24)
		button.pressed.connect(_select_melodic_leap.bind(leap))
		_melodic_leap_buttons.append(button)
	var ledgers := _choice_row(_section(_melodic_details, "Дополнительные линейки", 24))
	var ledger_group := ButtonGroup.new()
	for count in range(4):
		var button := _melodic_chip(ledgers, "Без дополнительных" if count == 0 else tr("До %d") % count, ledger_group, 24)
		if count == 0:
			button.size_flags_stretch_ratio = 1.85
			button.accessibility_name = "Без дополнительных линеек"
		button.pressed.connect(_select_melodic_ledger.bind(count))
		_melodic_ledger_buttons.append(button)


func _build_melodic_key_selector(section: VBoxContainer) -> void:
	_melodic_key_toggle = _chip(section, "")
	_melodic_key_toggle.toggled.connect(_toggle_melodic_key)
	var inset := MarginContainer.new()
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	_melodic_key_toggle.add_child(inset)
	inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 12 if side in ["top", "bottom"] else 22)
	var summary := _choice_row(inset)
	var labels := _column(summary, 2)
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	_melodic_key_name = _label("", 28, Style.INK, _style.strong_font)
	_melodic_signature = _label("", 24, Style.SECTION)
	for label: Label in [_melodic_key_name, _melodic_signature]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		labels.add_child(label)
	_melodic_key_arrow = _label("▾", 28, Style.ICON)
	_melodic_key_arrow.mouse_filter = MOUSE_FILTER_IGNORE
	summary.add_child(_melodic_key_arrow)
	inset.minimum_size_changed.connect(func() -> void:
		_melodic_key_toggle.custom_minimum_size.y = maxf(100.0, inset.get_combined_minimum_size().y))

	_melodic_key_options = _column(section, 10)
	_melodic_key_options.hide()
	var modes := _choice_row(_melodic_key_options)
	var mode_group := ButtonGroup.new()
	for caption in ["Мажор", "Натуральный минор"]:
		var button := _melodic_chip(modes, caption, mode_group)
		button.pressed.connect(_select_melodic_mode.bind(not _melodic_mode_buttons.is_empty()))
		_melodic_mode_buttons.append(button)
	var signs := _choice_row(_melodic_key_options)
	var sign_group := ButtonGroup.new()
	for direction: int in [0, 1, -1]:
		var caption := ["Без знаков", "Диезы", "Бемоли"][_melodic_sign_buttons.size()] as String
		var button := _melodic_chip(signs, caption, sign_group)
		button.pressed.connect(_select_melodic_sign_group.bind(direction))
		_melodic_sign_buttons.append(button)
	var key_group := ButtonGroup.new()
	for direction: int in [1, -1]:
		var keys := _column(_melodic_key_options, 10)
		_melodic_key_groups[direction] = keys
		for counts in [range(1, 5), range(5, 8)]:
			var row := _choice_row(keys)
			for count: int in counts:
				var signature := count * direction
				var button := _chip(row, "", key_group)
				button.pressed.connect(_select_melodic_key.bind(signature))
				_melodic_key_buttons[signature] = button


func _build_key_training_settings(page: VBoxContainer) -> void:
	_key_training_section = _column(page, 22)
	var study_rows := _column(_key_training_section, 10)
	var studies := _choice_row(study_rows)
	var study_group := ButtonGroup.new()
	var study_titles := ["Порядок знаков", "Гамма в тональности", "Чтение в тональности"]
	for mode: KeyTraining.Mode in KeyTraining.Mode.values():
		var row: Container = study_rows if mode == KeyTraining.Mode.READING else studies
		var button := _chip(row, study_titles[mode], study_group, 26)
		button.pressed.connect(_select_key_training.bind(mode))
		_key_training_buttons.append(button)

	_order_settings = _column(_key_training_section, 22)
	var directions := _choice_row(_section(_order_settings, "Тип знаков"))
	var direction_group := ButtonGroup.new()
	for direction: int in [1, -1]:
		var button := _chip(directions, "Диезы" if direction > 0 else "Бемоли", direction_group)
		button.pressed.connect(_select_order_direction.bind(direction))
		_order_direction_buttons.append(button)
	var counts := _choice_row(_section(_order_settings, "Количество знаков"))
	counts.add_theme_constant_override("separation", 8)
	var count_group := ButtonGroup.new()
	for count in range(1, 8):
		var button := _chip(counts, str(count), count_group)
		button.pressed.connect(_select_order_count.bind(count))
		_order_count_buttons.append(button)

	_major_settings = _section(_key_training_section, "Мажорная тональность")
	var groups := _choice_row(_major_settings)
	var major_group := ButtonGroup.new()
	var headings := ["C · Без знаков", "Диезы", "Бемоли"]
	for index in range(headings.size()):
		var sign := [0, 1, -1][index] as int
		var button := _chip(groups, headings[index], major_group, 26)
		button.pressed.connect(_select_major_group.bind(sign))
		_major_group_buttons.append(button)
	var key_group := ButtonGroup.new()
	for sign: int in [1, -1]:
		var keys := _column(_major_settings, 10)
		_major_key_groups[sign] = keys
		for counts_in_row in [range(1, 5), range(5, 8)]:
			var row := _choice_row(keys)
			for count: int in counts_in_row:
				var signature := count * sign
				var key := Theory.major_by_signature(signature)
				var button := _chip(row, key.note_name(0), key_group)
				button.accessibility_name = key.russian_name()
				button.pressed.connect(_select_major_key.bind(signature))
				_major_key_buttons[signature] = button

	_reading_settings = _section(_key_training_section, "Способ тренировки")
	var approaches := _choice_row(_reading_settings)
	var approach_group := ButtonGroup.new()
	var approach_titles := ["Закрепление", "Обычное чтение"]
	for approach: KeyReading.Approach in KeyReading.Approach.values():
		var button := _chip(approaches, approach_titles[approach], approach_group, 26)
		button.pressed.connect(_select_key_reading.bind(approach))
		_key_reading_buttons.append(button)


func _make_scroll(id: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = id
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 14
	scroll.follow_focus = true
	_frame.add_child(scroll)
	return scroll


func _card(parent: Container, title: String, detail: String, symbol: String, tile: bool,
		selectable := false, compact := false) -> Button:
	var button := Button.new()
	button.accessibility_name = title
	button.accessibility_description = detail
	button.theme_type_variation = &"Tile" if tile else &"Navigation"
	button.toggle_mode = selectable
	button.custom_minimum_size.y = 206 if tile else (102 if detail.is_empty() else 134)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(button)

	var inset := MarginContainer.new()
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 24 if side in ["left", "right"] else (11 if compact else 20))

	var labels := VBoxContainer.new()
	labels.mouse_filter = MOUSE_FILTER_IGNORE
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 3)
	var name_label := _label(title, 29, Style.INK, _style.strong_font)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	labels.add_child(name_label)
	if not detail.is_empty():
		var description := _label(detail, 23, Style.INK.darkened(0.10) if compact else Style.MUTED)
		description.name = "CardDetail"
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		labels.add_child(description)

	if tile:
		var stack := _column(inset, 0)
		var mark := _icon_rect(symbol, 42)
		mark.size_flags_horizontal = SIZE_SHRINK_END
		stack.add_child(mark)
		labels.size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_END
		stack.add_child(labels)
	else:
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 24)
		inset.add_child(row)
		row.add_child(_icon_rect(symbol, 40))
		row.add_child(labels)
		var indicator := _icon_rect("check" if selectable else "arrow", 34)
		indicator.modulate.a = 0.0 if selectable else 1.0
		row.add_child(indicator)
		if selectable:
			button.set_meta(&"selection_indicator", indicator)
	return button


func _icon_rect(symbol: String, side: int) -> TextureRect:
	var result := TextureRect.new()
	result.texture = _style.icon(symbol)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = Vector2.ONE * side
	result.size_flags_vertical = SIZE_SHRINK_CENTER
	result.modulate = Style.ICON
	result.mouse_filter = MOUSE_FILTER_IGNORE
	return result


func _header_action(id: String, caption: String, symbol: String) -> Button:
	var button := Button.new()
	button.name = id
	button.accessibility_name = caption
	button.tooltip_text = caption
	button.theme_type_variation = &"HeaderAction"
	button.custom_minimum_size = Vector2.ONE * 100
	button.icon = _style.icon(symbol)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 43)
	return button


func _sync_sound(enabled: bool) -> void:
	_sound.set_pressed_no_signal(enabled)
	_sound.icon = _style.icon("sound" if enabled else "muted")
	_sound.accessibility_name = "Выключить звук" if enabled else "Включить звук"
	_sound.tooltip_text = _sound.accessibility_name


func _label(caption: String, points: int, color: Color, font: Font = null) -> Label:
	var label := Finish.label(caption, points, color)
	if font != null:
		label.add_theme_font_override("font", font)
	return label


func _section(parent: Container, caption: String, points := 26) -> VBoxContainer:
	var group := _column(parent, 14)
	group.add_child(_label(caption, points, Style.SECTION, _style.strong_font))
	return group


static func _column(parent: Control, separation: int) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.size_flags_horizontal = SIZE_EXPAND_FILL
	result.mouse_filter = MOUSE_FILTER_IGNORE
	result.add_theme_constant_override("separation", separation)
	parent.add_child(result)
	return result


static func _choice_row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


static func _chip(parent: Container, caption: String, group: ButtonGroup = null, points := 28) -> Button:
	var button := Button.new()
	button.text = caption
	button.theme_type_variation = &"Choice"
	button.custom_minimum_size.y = 100
	button.add_theme_font_size_override("font_size", points)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.toggle_mode = true
	button.button_group = group
	parent.add_child(button)
	return button


static func _melodic_chip(parent: Container, caption: String, group: ButtonGroup = null, points := 26) -> Button:
	var button := _chip(parent, caption, group, points)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.clip_text = true
	return button


func _layout() -> void:
	var bounds := Finish.safe_bounds(self)
	var margin := clampf(bounds.size.x * 0.049, 30.0, 48.0)
	var width := minf(840.0, bounds.size.x - margin * 2.0)
	var vertical_margin := clampf(bounds.size.y * 0.024, 18.0, 34.0)
	_frame.position = Vector2(bounds.get_center().x - width * 0.5, bounds.position.y + vertical_margin)
	_frame.size = Vector2(width, bounds.size.y - vertical_margin * 2.0)
	var compact_staff := _scroll.visible and preferences.mode == Settings.Mode.STAFF and bounds.size.y <= 1300.0
	_frame.add_theme_constant_override("separation", 15 if compact_staff else 23)
	_settings_pages[Settings.Mode.STAFF].add_theme_constant_override("separation", 10 if compact_staff else 18)
	_octave_map.set_extra_height(clampf((bounds.size.y - 1280.0) * 0.23, 0.0, 84.0))


func _select_mode(mode: Settings.Mode) -> void:
	preferences.mode = mode
	if mode == Settings.Mode.STAFF:
		preferences.reset_staff()
	preferences.save()
	if not _settings_pages.has(mode):
		start_requested.emit()
		return
	_headline.text = MODE_TITLES[mode]
	_refresh()
	_set_settings_visible(true)
	if mode == Settings.Mode.MELODIES and preferences.melody_kind == Exercises.Kind.PHRASE:
		_reveal_melodic_control(_clef_buttons[0])
	else:
		_scroll.set_deferred("scroll_vertical", 0)


func _set_settings_visible(active: bool) -> void:
	var staff_settings := active and preferences.mode == Settings.Mode.STAFF
	_home_scroll.visible = not active
	_scroll.visible = active
	var scroll_settings := staff_settings or (active and preferences.mode == Settings.Mode.CHORDS)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if scroll_settings else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_start.visible = active and _can_start_selected_exercise()
	_melodic_status.visible = active and preferences.mode == Settings.Mode.MELODIES and _start.disabled
	_title.visible = not active or staff_settings
	_brand_mark.visible = not active
	_headline.visible = active and not staff_settings
	_back.visible = active
	_info.visible = not active
	_header_rule.visible = not staff_settings
	_start.text = "СТАРТ" if staff_settings else "Начать"
	_start.add_theme_font_size_override("font_size", 43 if staff_settings else 34)
	for state in _staff_start_styles:
		if staff_settings:
			_start.add_theme_stylebox_override(state, _staff_start_styles[state])
		else:
			_start.remove_theme_stylebox_override(state)
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		if staff_settings:
			_start.add_theme_color_override(state, Color("#10191e"))
		else:
			_start.remove_theme_color_override(state)
	for mode: Settings.Mode in _settings_pages:
		_settings_pages[mode].visible = active and preferences.mode == mode
	_layout()


func close_settings() -> bool:
	if not _scroll.visible:
		return false
	if _interval_settings_open:
		_show_interval_settings(false)
		_scroll.ensure_control_visible.call_deferred(_exercise_buttons[Exercises.Kind.INTERVAL])
		return true
	_melodic_key_toggle.button_pressed = false
	_melodic_expand.button_pressed = false
	_arpeggio_toggle.button_pressed = false
	_set_settings_visible(false)
	return true


func close_credits() -> bool:
	if not _credits.visible:
		return false
	_credits.hide()
	_info.grab_focus()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and close_settings():
		get_viewport().set_input_as_handled()


func _select_naming(letters: bool) -> void:
	preferences.letter_names = letters
	_changed()


func _select_exercise(kind: Exercises.Kind) -> void:
	if kind != Exercises.Kind.ARPEGGIO:
		_arpeggio_toggle.button_pressed = false
	if kind != Exercises.Kind.PHRASE:
		_melodic_key_toggle.button_pressed = false
		_melodic_expand.button_pressed = false
	preferences.melody_kind = kind
	if kind == Exercises.Kind.INTERVAL:
		_show_interval_settings(true)
		return
	_changed()
	if kind == Exercises.Kind.KEY_SIGNATURES:
		_scroll.ensure_control_visible.call_deferred(_key_training_buttons[preferences.melody_key_training])
	elif kind == Exercises.Kind.PHRASE:
		_reveal_melodic_control(_clef_buttons[0])
	elif kind == Exercises.Kind.ARPEGGIO:
		_reveal_arpeggio_control(_clef_buttons[0])


func _show_interval_settings(open: bool) -> void:
	_interval_settings_open = open
	_headline.text = _exercise_buttons[Exercises.Kind.INTERVAL].accessibility_name if open else MODE_TITLES[Settings.Mode.MELODIES]
	_headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if open else TextServer.AUTOWRAP_OFF
	_headline.add_theme_font_size_override("font_size", 34 if open else 38)
	_melody_choices.visible = not open
	_changed()
	_scroll.set_deferred("scroll_vertical", 0)


func _can_start_selected_exercise() -> bool:
	return preferences.mode != Settings.Mode.MELODIES or preferences.melody_kind != Exercises.Kind.INTERVAL or _interval_settings_open


func _reveal_arpeggio_control(control: Control) -> void:
	await get_tree().process_frame
	if control.is_visible_in_tree() and preferences.melody_kind == Exercises.Kind.ARPEGGIO:
		_scroll.ensure_control_visible(control)


func _toggle_arpeggio_picker(expanded: bool) -> void:
	_arpeggio_picker.visible = expanded
	_arpeggio_arrow.text = "▴" if expanded else "▾"
	if expanded:
		_reveal_arpeggio_control(_arpeggio_roots[-1])


func _select_arpeggio_quality(quality: int) -> void:
	var chord := Arpeggios.chord_by_symbol(preferences.arpeggios.chord_symbol)
	preferences.arpeggios.chord_symbol = Arpeggios.chord_by_root(chord.root, quality == 1).symbol
	_changed()


func _select_arpeggio_root(root: int) -> void:
	var minor := preferences.arpeggios.chord_symbol.ends_with("m")
	preferences.arpeggios.chord_symbol = Arpeggios.chord_by_root(root, minor).symbol
	_changed()


func _select_arpeggio_position(position: Arpeggios.Position) -> void:
	preferences.arpeggios.position = position
	_changed()


func _select_arpeggio_movement(movement: Arpeggios.Movement) -> void:
	preferences.arpeggios.movement = movement
	_changed()


func _select_arpeggio_mode(mode: int) -> void:
	preferences.arpeggios.mixed_chords = mode == 1
	_changed()


func _reveal_melodic_control(control: Control) -> void:
	# Wait for the newly visible sections to be measured before scrolling.
	await get_tree().process_frame
	if control.is_visible_in_tree() and preferences.melody_kind == Exercises.Kind.PHRASE:
		_scroll.ensure_control_visible(control)


func _select_melodic_profile(profile: MelodicReading.Profile) -> void:
	if profile != preferences.melodic_reading.profile:
		preferences.melodic_reading.select_profile(profile)
		_changed()


func _toggle_melodic_details(expanded: bool) -> void:
	_melodic_details.visible = expanded
	_melodic_expand.text = tr("Настроить чтение") + ("  ▴" if expanded else "  ▾")
	if expanded:
		_reveal_melodic_control(_melodic_ledger_buttons[0])


func _toggle_melodic_key(expanded: bool) -> void:
	_melodic_key_options.visible = expanded
	_melodic_key_arrow.text = "▴" if expanded else "▾"
	if expanded:
		_melodic_sign_group = signi(preferences.melodic_reading.signature)
		_refresh_melodic_reading()
		var last_control := _melodic_sign_buttons[0] if _melodic_sign_group == 0 else _melodic_key_buttons[7 * _melodic_sign_group]
		_reveal_melodic_control(last_control)


func _select_melodic_leap(leap: MelodicReading.Leap) -> void:
	preferences.melodic_reading.leap = leap
	_changed()


func _select_melodic_ledger(count: int) -> void:
	preferences.melodic_reading.ledger = count
	_changed()


func _select_melodic_mode(minor: bool) -> void:
	preferences.melodic_reading.minor = minor
	_changed()


func _select_melodic_sign_group(direction: int) -> void:
	_melodic_sign_group = direction
	if direction == 0:
		_select_melodic_key(0)
	else:
		_refresh_melodic_reading()
		_reveal_melodic_control(_melodic_key_buttons[7 * direction])


func _select_melodic_key(signature: int) -> void:
	preferences.melodic_reading.signature = signature
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and _melodic_key_options.is_ancestor_of(focus):
		_melodic_key_toggle.grab_focus()
	_melodic_key_toggle.button_pressed = false
	_changed()
	_reveal_melodic_control(_melodic_key_toggle)


func _select_key_training(mode: KeyTraining.Mode) -> void:
	preferences.melody_key_training = mode
	_changed()


func _select_key_reading(approach: KeyReading.Approach) -> void:
	preferences.melody_key_reading = approach
	_changed()


func _select_order_direction(direction: int) -> void:
	preferences.melody_order_limit = direction * absi(preferences.melody_order_limit)
	_changed()


func _select_order_count(count: int) -> void:
	preferences.melody_order_limit = signi(preferences.melody_order_limit) * count
	_changed()


func _select_major_group(direction: int) -> void:
	if direction != signi(preferences.melody_major_signature):
		_select_major_key(direction)


func _select_major_key(signature: int) -> void:
	preferences.melody_major_signature = signature
	_changed()


func _toggle_interval_exact() -> void:
	preferences.intervals.exact_identification = _interval_exact.button_pressed
	_changed()


func _select_interval_mode(mode: Intervals.Mode) -> void:
	preferences.intervals.mode = mode
	_changed()


func _toggle_interval_target(number: int) -> void:
	preferences.intervals.toggle_number(number)
	_changed()


func _select_all_interval_targets() -> void:
	preferences.intervals.set_selection(Intervals.NUMBERS)
	_changed()


func _select_clef(clef: Notes.Clef) -> void:
	if preferences.melody_kind == Exercises.Kind.PHRASE:
		preferences.melodic_reading.clef = clef
	elif preferences.melody_kind == Exercises.Kind.ARPEGGIO:
		preferences.arpeggios.clef = clef
	elif preferences.melody_kind == Exercises.Kind.INTERVAL:
		preferences.intervals.clef = clef
	else:
		preferences.melody_clef = clef
	_changed()


func _toggle_octave(octave: int) -> void:
	var bit := 1 << octave
	if (preferences.staff_pool().available_octaves & bit) != 0:
		preferences.staff_octaves ^= bit
		_changed()


func _select_staff_clefs(clefs: int) -> void:
	preferences.staff_clefs = clefs
	preferences.staff_octaves = STAFF_OCTAVE_PRESETS[clefs - 1]
	_changed()


func _select_staff_reach(reach: Notes.Reach) -> void:
	preferences.staff_reach = reach
	preferences.staff_octaves &= preferences.staff_pool().available_octaves
	_changed()


func _toggle_chord_group(index: int) -> void:
	preferences.toggle_chord_group(index)
	_changed()


func _select_chord_exercise(mode: Triads.Mode) -> void:
	preferences.chord_training.mode = mode
	_chord_picker_toggle.button_pressed = false
	_changed()


func _select_chord_material(material: int) -> void:
	preferences.chord_training.mixed_chords = material == 1
	_chord_picker_toggle.button_pressed = false
	_changed()


func _select_chord_clef(clef: Notes.Clef) -> void:
	preferences.chord_training.clef = clef
	_changed()


func _toggle_chord_picker(expanded: bool) -> void:
	_chord_picker_options.visible = expanded
	_refresh_chord_picker()
	if expanded:
		_scroll.ensure_control_visible.call_deferred(_chord_roots[-1])


func _select_chord_quality(quality: int) -> void:
	var chord := Arpeggios.chord_by_symbol(preferences.chord_training.chord_symbol)
	preferences.chord_training.chord_symbol = Arpeggios.chord_by_root(chord.root, quality == 1).symbol
	_changed()


func _select_chord_root(root: int) -> void:
	var minor := preferences.chord_training.chord_symbol.ends_with("m")
	preferences.chord_training.chord_symbol = Arpeggios.chord_by_root(root, minor).symbol
	_changed()


func _changed() -> void:
	preferences.save()
	_refresh()


func _refresh() -> void:
	_select_one(_naming_buttons, int(preferences.letter_names))
	if preferences.mode == Settings.Mode.STAFF:
		_refresh_staff()
	else:
		_start.disabled = false
	_refresh_chord_training()
	for index in range(_exercise_buttons.size()):
		_set_card_selected(_exercise_buttons[index], index == preferences.melody_kind)
	_interval_section.visible = _interval_settings_open
	_melody_clef_section.visible = preferences.melody_kind != Exercises.Kind.INTERVAL or _interval_settings_open
	_start.visible = _scroll.visible and _can_start_selected_exercise()
	_arpeggio_section.visible = preferences.melody_kind == Exercises.Kind.ARPEGGIO
	_melodic_section.visible = preferences.melody_kind == Exercises.Kind.PHRASE
	var clef := preferences.melody_clef
	if _arpeggio_section.visible:
		clef = preferences.arpeggios.clef
		_refresh_arpeggios()
	elif _melodic_section.visible:
		clef = preferences.melodic_reading.clef
	elif _interval_section.visible:
		clef = preferences.intervals.clef
		_refresh_intervals()
	_select_one(_clef_buttons, clef)
	_melodic_status.hide()
	if _melodic_section.visible and preferences.mode == Settings.Mode.MELODIES:
		_refresh_melodic_reading()
	_refresh_key_training()


func _refresh_chord_training() -> void:
	var config := preferences.chord_training
	_select_one(_chord_exercises, config.mode)
	_chord_clef_section.visible = config.mode != Triads.Mode.KEYS
	_select_one(_chord_clefs, config.clef)
	_chord_material_section.visible = config.mode in [Triads.Mode.CONSTRUCTION, Triads.Mode.INVERSIONS]
	_select_one(_chord_material, int(config.mixed_chords))
	_chord_picker.visible = not config.mixed_chords
	_chord_group_heading.text = "Группы для смешанных заданий" if _chord_material_section.visible and _chord_picker.visible else "Группы аккордов"
	_refresh_chord_picker()
	for index in range(_chord_buttons.size()):
		_set_card_selected(_chord_buttons[index], (preferences.chord_mask & (1 << index)) != 0)


func _refresh_chord_picker() -> void:
	var chord := Arpeggios.chord_by_symbol(preferences.chord_training.chord_symbol)
	var minor := chord.symbol.ends_with("m")
	var caption := "%s · %s" % [Triads.symbol(chord), Arpeggios.chord_name(chord).get_slice(" · ", 1)]
	_chord_picker_toggle.accessibility_name = caption
	_chord_picker_toggle.text = caption + ("  ▴" if _chord_picker_options.visible else "  ▾")
	_refresh_chord_roots(_chord_roots, chord.root, minor)
	_select_one(_chord_quality, int(minor))


func _refresh_intervals() -> void:
	var config := preferences.intervals
	_select_one(_interval_modes, config.mode)
	_interval_exact.set_pressed_no_signal(config.exact_identification)
	for index in range(_interval_targets.size()):
		var number := Intervals.NUMBERS[index]
		_interval_targets[index].set_pressed_no_signal(number in config.selected_numbers)
		var preview := _interval_previews[index]
		if preview.lower == null or preview.lower.clef != config.clef:
			var pitches := IntervalPreview.example_pitches(config.clef, number)
			preview.set_pitches(pitches[0], pitches[1])


func _refresh_arpeggios() -> void:
	var config := preferences.arpeggios
	var chord := Arpeggios.chord_by_symbol(config.chord_symbol)
	var minor := chord.symbol.ends_with("m")
	_arpeggio_chord_name.text = Arpeggios.chord_name(chord)
	_arpeggio_notes.text = Arpeggios.note_names(chord)
	_arpeggio_toggle.accessibility_name = _arpeggio_chord_name.text
	_arpeggio_toggle.accessibility_description = _arpeggio_notes.text
	_refresh_chord_roots(_arpeggio_roots, chord.root, minor)
	_select_one(_arpeggio_quality, int(minor))
	_select_one(_arpeggio_positions, config.position)
	_select_one(_arpeggio_movements, config.movement)
	_select_one(_arpeggio_chord_modes, int(config.mixed_chords))


static func _refresh_chord_roots(buttons: Array[Button], root: int, minor: bool) -> void:
	for pitch in range(buttons.size()):
		buttons[pitch].text = Arpeggios.root_name(Arpeggios.chord_by_root(pitch, minor))
	_select_one(buttons, root)


func _refresh_melodic_reading() -> void:
	var config := preferences.melodic_reading
	var selected_key := config.key()
	_melodic_key_name.text = selected_key.dual_name()
	_melodic_signature.text = _melodic_signature_description(selected_key)
	_melodic_key_toggle.accessibility_name = tr("Тональность: %s") % _melodic_key_name.text
	_melodic_key_toggle.accessibility_description = _melodic_signature.text
	_select_one(_melodic_profile_buttons, config.profile)
	_select_one(_melodic_leap_buttons, config.leap)
	_select_one(_melodic_ledger_buttons, config.ledger)
	_select_one(_melodic_mode_buttons, int(config.minor))
	_select_one(_melodic_sign_buttons, [0, 1, -1].find(_melodic_sign_group))
	for direction in _melodic_key_groups:
		_melodic_key_groups[direction].visible = direction == _melodic_sign_group
	for signature in _melodic_key_buttons:
		var key := Theory.major_by_signature(signature)
		if config.minor:
			key = key.relative_minor()
		var button := _melodic_key_buttons[signature]
		button.text = key.note_name(0)
		button.accessibility_name = key.russian_name()
		button.set_pressed_no_signal(signature == config.signature)
	_start.disabled = not MelodicReading.new(config).can_start()
	_melodic_status.visible = _scroll.visible and _start.disabled


func _melodic_signature_description(key: Theory.Tonality) -> String:
	var signs := key.signature_names()
	if signs.is_empty():
		return tr("Без знаков")
	var count := signs.size()
	var names := ", ".join(signs)
	if key.signature > 0:
		if count == 1:
			return tr("1 диез: %s") % names
		return (tr("%d диеза: %s") if count < 5 else tr("%d диезов: %s")) % [count, names]
	if count == 1:
		return tr("1 бемоль: %s") % names
	return (tr("%d бемоля: %s") if count < 5 else tr("%d бемолей: %s")) % [count, names]


func _refresh_key_training() -> void:
	_key_training_section.visible = preferences.melody_kind == Exercises.Kind.KEY_SIGNATURES
	_select_one(_key_training_buttons, preferences.melody_key_training)
	_order_settings.visible = preferences.melody_key_training == KeyTraining.Mode.ORDER
	_major_settings.visible = preferences.melody_key_training != KeyTraining.Mode.ORDER
	_reading_settings.visible = preferences.melody_key_training == KeyTraining.Mode.READING
	_select_one(_key_reading_buttons, preferences.melody_key_reading)
	_select_one(_order_direction_buttons, int(preferences.melody_order_limit < 0))
	_select_one(_order_count_buttons, absi(preferences.melody_order_limit) - 1)
	var signature := preferences.melody_major_signature
	_select_one(_major_group_buttons, [0, 1, -1].find(signi(signature)))
	for direction in _major_key_groups:
		_major_key_groups[direction].visible = direction == signi(signature)
	for key in _major_key_buttons:
		_major_key_buttons[key].set_pressed_no_signal(key == signature)


func _refresh_staff() -> void:
	var pool := preferences.staff_pool()
	_select_one(_staff_clef_buttons, preferences.staff_clefs - 1)
	_select_one(_staff_reach_buttons, preferences.staff_reach)
	_octave_map.set_range(preferences.staff_octaves, preferences.staff_clefs, pool)
	_start.disabled = pool.pitches.is_empty()


static func _set_card_selected(button: Button, selected: bool) -> void:
	button.set_pressed_no_signal(selected)
	var indicator: TextureRect = button.get_meta(&"selection_indicator")
	indicator.modulate.a = float(selected)


static func _select_one(buttons: Array[Button], index: int) -> void:
	for choice in range(buttons.size()):
		buttons[choice].set_pressed_no_signal(choice == index)
