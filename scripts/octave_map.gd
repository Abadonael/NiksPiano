extends Control

const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const FreeKeyboard := preload("res://scripts/free_keyboard.gd")

const INSET := 14.0
const LABEL_HEIGHT := 28.0
const KEY_HEIGHT := 77.0
const KEY_TOP := INSET + LABEL_HEIGHT
const OCTAVE_COUNT := Notes.LAST_STAFF_OCTAVE - Notes.FIRST_STAFF_OCTAVE + 1
const OCTAVE_CAPTIONS := ["Контр.", "Большая", "Малая", "Первая", "Вторая", "Третья"]
const BLACK_BOUNDARIES := [1, 2, 4, 5, 6]
const KEY_INK := Color("#b9c3c9")
const ELIGIBLE_KEY := Color("#8ed0c5")
const NOTE_INK := Color("#b9e9df")
const STAFF_LINE := Color("#85959c")
const SELECTED_BAND := Color("#183b3b")
const BAND_LINE := Color("#43575f")
const SINGLE_ROW_HEIGHT := 142.0
const DOUBLE_ROW_HEIGHT := 132.0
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


var _panel := Finish.flat(Color("#121f25"), Color("#40565d"), 25, 2)
var _selected_octaves := 0
var _clefs := 0
var _extra_height := 0.0
var _eligible_keys: Dictionary[int, bool]
var _treble: Array[Notes.Pitch] = []
var _bass: Array[Notes.Pitch] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	accessibility_name = "Доступные ноты на клавиатуре и нотном стане"
	resized.connect(queue_redraw)


func set_range(octaves: int, clefs: int, pool: Notes.StaffPool) -> void:
	_selected_octaves = octaves & pool.available_octaves
	_clefs = clefs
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
	var staff_height := SINGLE_ROW_HEIGHT + _extra_height
	if _clefs == Notes.ALL_CLEFS:
		staff_height = maxf(staff_height, 2.0 * DOUBLE_ROW_HEIGHT)
	custom_minimum_size.y = KEY_TOP + KEY_HEIGHT + staff_height + INSET * 2.0


func _draw() -> void:
	if _clefs == 0 or size.x <= INSET * 2.0:
		return
	draw_style_box(_panel, Rect2(Vector2.ZERO, size))
	var width := size.x - INSET * 2.0
	var octave_width := width / OCTAVE_COUNT
	var key_width := octave_width / Notes.KEY_COUNT
	var font := get_theme_default_font()
	for octave in range(Notes.FIRST_STAFF_OCTAVE, Notes.LAST_STAFF_OCTAVE + 1):
		var octave_index := octave - Notes.FIRST_STAFF_OCTAVE
		var x := INSET + octave_index * octave_width
		var selected := (_selected_octaves & (1 << octave)) != 0
		var band := Color("#18272e")
		var heading := Color("#25343c")
		if selected:
			band = SELECTED_BAND
			heading = Color("#245052")
		draw_rect(Rect2(x, INSET, octave_width, size.y - 2.0 * INSET), band)
		draw_rect(Rect2(x, INSET, octave_width, LABEL_HEIGHT), heading)
		_draw_octave_name(font, tr(OCTAVE_CAPTIONS[octave_index], &"Staff preview octave"), x, octave_width, selected)
		for letter in range(Notes.KEY_COUNT):
			var midi := Notes.midi_for(octave, letter)
			var color := ELIGIBLE_KEY if _eligible_keys.has(midi) else KEY_INK
			var key := _white_key_rect(octave_index * Notes.KEY_COUNT + letter, key_width)
			draw_rect(key, color)
			draw_rect(Rect2(key.position.x, key.end.y - 5.0, key.size.x, 5.0), color.darkened(0.16))
			if midi == Notes.MIDDLE_C:
				var center := Vector2(key.get_center().x, key.position.y + key.size.y * 0.91)
				draw_circle(center, key.size.x * 0.15, FreeKeyboard.C4_MARKER_COLOR, true, -1.0, true)
		var black_width := key_width * 0.63
		for boundary: int in BLACK_BOUNDARIES:
			var black_x := x + boundary * key_width - black_width * 0.5
			draw_rect(Rect2(black_x, KEY_TOP, black_width, KEY_HEIGHT * 0.63), Color("#0b1319"))
			draw_rect(Rect2(black_x + 1.0, KEY_TOP, black_width - 2.0, KEY_HEIGHT * 0.56), Color("#152029"))
		draw_line(Vector2(x, INSET), Vector2(x, KEY_TOP), BAND_LINE)
		draw_line(Vector2(x, KEY_TOP + KEY_HEIGHT), Vector2(x, size.y - INSET), BAND_LINE)

	var staff_top := KEY_TOP + KEY_HEIGHT + INSET
	var staff_height := size.y - staff_top - INSET
	if _clefs == Notes.ALL_CLEFS:
		var row := staff_height * 0.5
		_draw_staff_row(_treble, Notes.Clef.TREBLE, staff_top, row, key_width)
		draw_line(Vector2(INSET, staff_top + row), Vector2(size.x - INSET, staff_top + row), BAND_LINE)
		_draw_staff_row(_bass, Notes.Clef.BASS, staff_top + row, row, key_width)
	elif _clefs == 1 << Notes.Clef.TREBLE:
		_draw_staff_row(_treble, Notes.Clef.TREBLE, staff_top, staff_height, key_width)
	else:
		_draw_staff_row(_bass, Notes.Clef.BASS, staff_top, staff_height, key_width)


func _draw_octave_name(font: Font, caption: String, x: float, width: float, selected: bool) -> void:
	var natural_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var font_size := clampi(floori(21.0 * (width - 5.0) / maxf(1.0, natural_width)), 1, 21)
	var color := Color("#d5eee9") if selected else Color("#c4cfd3")
	var y := INSET + (LABEL_HEIGHT - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	draw_string(font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


static func _white_key_rect(index: int, key_width: float) -> Rect2:
	return Rect2(INSET + index * key_width, KEY_TOP, key_width - 1.0, KEY_HEIGHT)


func _draw_staff_row(pitches: Array[Notes.Pitch], clef: Notes.Clef, top: float, height: float, key_width: float) -> void:
	var staff := StaffGeometry.new(top, height, key_width)
	for step in range(0, 9, 2):
		var y := staff.y_at(step)
		draw_line(Vector2(INSET, y), Vector2(size.x - INSET, y), STAFF_LINE, 1.7, true)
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
