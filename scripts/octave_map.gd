extends Control

const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const FreeKeyboard := preload("res://scripts/free_keyboard.gd")

signal octave_pressed(octave: int)

const INSET := 7.0
const LABEL_HEIGHT := 67.0
const KEY_HEIGHT := 100.0
const OCTAVE_COUNT := Notes.LAST_STAFF_OCTAVE - Notes.FIRST_STAFF_OCTAVE + 1
const OCTAVE_CAPTIONS := ["Контр.", "Большая", "Малая", "1-я", "2-я", "3-я"]
const BLACK_BOUNDARIES := [1, 2, 4, 5, 6]
const KEY_INK := Color("#9eabb0")
const MUTED_KEY := Color("#59676c")
const SELECTED_KEY := Color("#829398")
const ELIGIBLE_KEY := Color("#8cc4b8")
const NOTE_INK := Color("#b9e9df")
const STAFF_LINE := Color("#697e87")
const SELECTED_BAND := Color("#1a3b3e")
const BAND_LINE := Color("#364c54")
const SELECTION_LINE := Color("#72b3a9")
const ORIENTATION_INK := Color("#7d9499")
const SINGLE_ROW_HEIGHT := 194.0
const DOUBLE_ROW_HEIGHT := 154.0
const NOTEHEAD_TILT := -0.26


class StaffGeometry:
	var bottom: float
	var half_space: float
	var head_radii: Vector2
	var ledger_half_width: float

	func _init(top: float, height: float, key_width: float) -> void:
		# Fit the full ledger range so changing octaves does not move the staff.
		var limits: Vector2i = Notes.REACH_LIMITS[Notes.Reach.FIVE]
		half_space = minf(key_width * 0.42, (height - 14.0) / (limits.y - limits.x + 4.0))
		bottom = top + height * 0.5 + (limits.y + limits.x) * half_space * 0.5
		# A head nearly fills its space but stays within one white-key column.
		head_radii = Vector2(1.10, 0.92) * half_space
		ledger_half_width = minf(key_width * 0.49, head_radii.x + half_space * 0.23)

	func y_at(step: int) -> float:
		return bottom - step * half_space


var _panel := Finish.flat(Color("#111f25"), Color("#40565d"), 16, 2)
var _sectors: Array[Button]
var _selected_octaves := 0
var _available_octaves := 0
var _clefs := 0
var _extra_height := 0.0
var _eligible_keys: Dictionary[int, bool]
var _treble: Array[Notes.Pitch] = []
var _bass: Array[Notes.Pitch] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var transparent := StyleBoxEmpty.new()
	var focus := Finish.flat(Color.TRANSPARENT, Color("#cadfdd"), 4, 2)
	for octave in range(Notes.FIRST_STAFF_OCTAVE, Notes.LAST_STAFF_OCTAVE + 1):
		var sector := Button.new()
		sector.name = "Octave%d" % octave
		sector.accessibility_name = tr(Notes.octave_label(octave))
		sector.toggle_mode = true
		sector.disabled = true
		for state in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled"]:
			sector.add_theme_stylebox_override(state, transparent)
		sector.add_theme_stylebox_override(&"focus", focus)
		sector.pressed.connect(func() -> void: octave_pressed.emit(octave))
		add_child(sector)
		_sectors.append(sector)
	resized.connect(_layout_sectors)
	_update_minimum()
	_layout_sectors()


func set_range(octaves: int, clefs: int, pool: Notes.StaffPool) -> void:
	_available_octaves = pool.available_octaves
	_selected_octaves = octaves & _available_octaves
	_clefs = clefs
	for index in range(_sectors.size()):
		var bit := 1 << (index + Notes.FIRST_STAFF_OCTAVE)
		var sector := _sectors[index]
		sector.disabled = (_available_octaves & bit) == 0
		sector.set_pressed_no_signal((_selected_octaves & bit) != 0)
		sector.accessibility_description = tr("Недоступна при выбранном ключе и числе линеек") if sector.disabled else ""
	_eligible_keys.clear()
	_treble.clear()
	_bass.clear()
	for pitch in pool.pitches:
		_eligible_keys[pitch.midi] = true
		var row := _treble if pitch.clef == Notes.Clef.TREBLE else _bass
		row.append(pitch)
	_update_minimum()
	queue_redraw()


func set_extra_height(extra: float) -> void:
	_extra_height = extra
	_update_minimum()


func _update_minimum() -> void:
	var staff_height := 2.0 * DOUBLE_ROW_HEIGHT if _clefs == Notes.ALL_CLEFS else SINGLE_ROW_HEIGHT
	custom_minimum_size.y = staff_height + _extra_height + KEY_HEIGHT + LABEL_HEIGHT + INSET * 2.0


func _layout_sectors() -> void:
	var width := _octave_width()
	for index in range(_sectors.size()):
		_sectors[index].position = Vector2(INSET + index * width, INSET)
		_sectors[index].size = Vector2(width, size.y - 2.0 * INSET)
	queue_redraw()


func _octave_width() -> float:
	return maxf(size.x - 2.0 * INSET, 0.0) / OCTAVE_COUNT


func _key_top() -> float:
	return size.y - INSET - LABEL_HEIGHT - KEY_HEIGHT


func _draw() -> void:
	if _clefs == 0 or size.x <= INSET * 2.0:
		return
	draw_style_box(_panel, Rect2(Vector2.ZERO, size))
	var octave_width := _octave_width()
	var key_width := octave_width / Notes.KEY_COUNT
	var key_top := _key_top()
	var label_top := key_top + KEY_HEIGHT
	for index in range(OCTAVE_COUNT):
		var octave := index + Notes.FIRST_STAFF_OCTAVE
		var bit := 1 << octave
		var x := INSET + index * octave_width
		var available := (_available_octaves & bit) != 0
		var selected := (_selected_octaves & bit) != 0
		var band := Color("#17282f") if available else Color("#121e24")
		var label_fill := Color("#20333a") if available else Color("#162329")
		if selected:
			band = SELECTED_BAND
			label_fill = Color("#244b4d")
		draw_rect(Rect2(x, INSET, octave_width, key_top - INSET), band)
		draw_rect(Rect2(x, label_top, octave_width, LABEL_HEIGHT), label_fill)
		_draw_octave_label(index, x, octave_width, label_top, available, selected)

		var base_key := KEY_INK if available else MUTED_KEY
		if selected:
			base_key = SELECTED_KEY
		for letter in range(Notes.KEY_COUNT):
			var midi := Notes.midi_for(octave, letter)
			var color := ELIGIBLE_KEY if _eligible_keys.has(midi) else base_key
			var key := _white_key_rect(index * Notes.KEY_COUNT + letter, key_width)
			draw_rect(key, color)
			draw_rect(Rect2(key.position.x, key.end.y - 5.0, key.size.x, 5.0), color.darkened(0.16))
			if midi == Notes.MIDDLE_C:
				var center := Vector2(key.get_center().x, key.position.y + key.size.y * 0.91)
				draw_circle(center, key_width * 0.25, Color("#cbd6d8"), true, -1.0, true)
				draw_circle(center, key_width * 0.16, FreeKeyboard.C4_MARKER_COLOR, true, -1.0, true)
		var black_width := key_width * 0.63
		for boundary: int in BLACK_BOUNDARIES:
			var black_x := x + boundary * key_width - black_width * 0.5
			draw_rect(Rect2(black_x, key_top, black_width, KEY_HEIGHT * 0.63), Color("#0b1217"))
			draw_rect(Rect2(black_x + 1.0, key_top, black_width - 2.0, KEY_HEIGHT * 0.56),
				Color("#1f3036") if available else Color("#172128"))
		if index > 0:
			draw_line(Vector2(x, INSET), Vector2(x, size.y - INSET), BAND_LINE, 2.0)

	var staff_height := key_top - INSET
	if _clefs == Notes.ALL_CLEFS:
		var row := staff_height * 0.5
		_draw_staff_row(_treble, Notes.Clef.TREBLE, INSET, row, key_width)
		draw_line(Vector2(INSET, INSET + row), Vector2(size.x - INSET, INSET + row), BAND_LINE)
		_draw_staff_row(_bass, Notes.Clef.BASS, INSET + row, row, key_width)
	elif _clefs == 1 << Notes.Clef.TREBLE:
		_draw_staff_row(_treble, Notes.Clef.TREBLE, INSET, staff_height, key_width)
	else:
		_draw_staff_row(_bass, Notes.Clef.BASS, INSET, staff_height, key_width)
	draw_line(Vector2(INSET, key_top), Vector2(size.x - INSET, key_top), BAND_LINE, 2.0)
	draw_line(Vector2(INSET, label_top), Vector2(size.x - INSET, label_top), BAND_LINE, 2.0)

	for index in range(OCTAVE_COUNT):
		if (_selected_octaves & (1 << (index + Notes.FIRST_STAFF_OCTAVE))) != 0:
			var sector := Rect2(_sectors[index].position, _sectors[index].size)
			draw_rect(sector.grow(-1.5), SELECTION_LINE, false, 2.5)


func _draw_octave_label(index: int, x: float, width: float, top: float, available: bool, selected: bool) -> void:
	var font := get_theme_font(&"font", &"Button")
	var caption := tr(OCTAVE_CAPTIONS[index], &"Staff octave map")
	var natural_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	var font_size := clampi(floori(23.0 * (width - 10.0) / maxf(1.0, natural_width)), 1, 23)
	var color := Color("#d5eee9") if selected else Color("#c4cfd3")
	if not available:
		color = Color("#819298")
	var y := top + 23.0 + font.get_ascent(font_size) - font.get_height(font_size) * 0.5
	draw_string(font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
	var state_mark := Vector2(x + width * 0.5, top + 48.0)
	if selected:
		draw_polyline(PackedVector2Array([state_mark + Vector2(-7.0, 0.0), state_mark + Vector2(-2.0, 5.0),
			state_mark + Vector2(7.0, -6.0)]), SELECTION_LINE, 2.8, true)
	elif not available:
		draw_line(state_mark - Vector2(5.0, 0.0), state_mark + Vector2(5.0, 0.0), color, 2.0, true)
	if index + Notes.FIRST_STAFF_OCTAVE == 4:
		draw_circle(Vector2(x + width - 10.0, top + 10.0), 3.0, ORIENTATION_INK, true, -1.0, true)


func _white_key_rect(index: int, key_width: float) -> Rect2:
	return Rect2(INSET + index * key_width + 0.8, _key_top(), key_width - 1.6, KEY_HEIGHT)


func _draw_staff_row(pitches: Array[Notes.Pitch], clef: Notes.Clef, top: float, height: float, key_width: float) -> void:
	var staff := StaffGeometry.new(top, height, key_width)
	var octave_width := _octave_width()
	for index in range(OCTAVE_COUNT):
		var x := INSET + index * octave_width
		var available := (_available_octaves & (1 << (index + Notes.FIRST_STAFF_OCTAVE))) != 0
		var ink := STAFF_LINE if available else STAFF_LINE.darkened(0.42)
		for step in range(0, 9, 2):
			var y := staff.y_at(step)
			draw_line(Vector2(x, y), Vector2(x + octave_width, y), ink, 1.6, true)
	var treble := clef == Notes.Clef.TREBLE
	var clef_step := 2 if treble else 6
	draw_char(Finish.MUSIC_FONT, Vector2(INSET + 10.0, staff.y_at(clef_step)),
		"\uE050" if treble else "\uE062", roundi(staff.half_space * 8.0), Color("#e6eeef"))

	var oval_scale := Vector2(1.0, staff.head_radii.y / staff.head_radii.x)
	for pitch in pitches:
		var index := (pitch.octave - Notes.FIRST_STAFF_OCTAVE) * Notes.KEY_COUNT + pitch.letter
		var x := _white_key_rect(index, key_width).get_center().x
		for ledger in Notes.ledger_steps(pitch.step):
			var ledger_y := staff.y_at(ledger)
			draw_line(Vector2(x - staff.ledger_half_width, ledger_y), Vector2(x + staff.ledger_half_width, ledger_y),
				Color("#a5c6c5"), 1.5, true)
		draw_set_transform(Vector2(x, staff.y_at(pitch.step)), NOTEHEAD_TILT, oval_scale)
		draw_circle(Vector2.ZERO, staff.head_radii.x, NOTE_INK, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
