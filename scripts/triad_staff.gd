extends "res://scripts/melody_staff.gd"

const Triads := preload("res://scripts/triad_training.gd")
const WIDTH_IN_SPACES := 14.0
const NOTE_X := 8.6
const ACCIDENTAL_CLEARANCE := 7

var _clef: Notes.Clef
var _triad: Array[Exercises.SpelledNote] = []
var _steps := PackedInt32Array()
var _accidental_columns := PackedInt32Array()
var _visible_tones := 0
var _green_tones := 0


func show_triad(clef: Notes.Clef, pitches: Array[Exercises.SpelledNote], visible_tones := Triads.ALL_TONES) -> void:
	_clef = clef
	_triad = pitches
	_steps.clear()
	_accidental_columns.clear()
	_rise = 5.50 if clef == Notes.Clef.TREBLE else 4.55
	_drop = 1.70 if clef == Notes.Clef.TREBLE else 0.50
	for pitch in pitches:
		var step := pitch.staff_step(clef)
		_steps.append(step)
		var altered := pitch.accidental != 0
		_fit_height(step, 1.95 if altered else 0.6, 1.65 if altered else 0.6)
	# Reserve the final columns even while construction notes are hidden.
	_accidental_columns.resize(pitches.size())
	var column_bottoms := PackedInt32Array()
	for index in range(pitches.size() - 1, -1, -1):
		if pitches[index].accidental == 0:
			continue
		var column := 0
		while column < column_bottoms.size() and column_bottoms[column] - _steps[index] < ACCIDENTAL_CLEARANCE:
			column += 1
		if column == column_bottoms.size():
			column_bottoms.append(_steps[index])
		else:
			column_bottoms[column] = _steps[index]
		_accidental_columns[index] = column
	reveal(visible_tones, 0)


func reveal(visible_tones: int, green_tones: int) -> void:
	_visible_tones = visible_tones
	_green_tones = green_tones
	queue_redraw()


func staff_space() -> float:
	if _triad.is_empty():
		return 0.0
	return maxf(0.0, minf(size.y / (_rise + _drop + 2.0 * VERTICAL_PAD), (size.x - 4.0) / WIDTH_IN_SPACES))


func _draw() -> void:
	var space := staff_space()
	if space <= 0.0:
		return
	var width := WIDTH_IN_SPACES * space
	var left := (size.x - width) * 0.5
	var bottom := (size.y + (_rise - _drop) * space) * 0.5
	_draw_staff(left, left + width, left + 0.35 * space, bottom, space, _clef == Notes.Clef.TREBLE)
	var x := left + NOTE_X * space
	for index in range(_triad.size()):
		if not (_visible_tones & (1 << index)):
			continue
		var ink := Finish.SUCCESS_GREEN if _green_tones & (1 << index) else INK
		_draw_head(x, _steps[index], Exercises.WHOLE, bottom, space, ink)
		var sign := _triad[index].accidental
		if sign != 0:
			var sign_x := x - (2.15 + 1.28 * _accidental_columns[index]) * space
			_draw_symbol(_accidental(sign), sign_x, _steps[index], bottom, space, ink)
