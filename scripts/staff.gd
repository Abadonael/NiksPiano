extends Control

const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const SPACE := 32.0
const NOTE_WIDTH := 1.18
const STEM_THICKNESS := 0.12
const STEM_LENGTH := 3.5
const STEM_UP_BELOW_STEP := 4
const SIDE_MARGIN := 50.0
const CLEF_OFFSET := 22.0
const LEDGER_HALF_WIDTH := 0.88
const LEDGER_THICKNESS := 2.6
const ACCIDENTAL_OFFSET := 2.05
const ERROR_GAP := 3.25
const INK_PADDING := 2.0
const FILLED_HEAD := "\uE0A4"
const OUTLINED_HEAD := "\uE0A3"
const SHARP := "\uE262"
# Bravura glyph bounds relative to their drawing origins, in staff spaces.
const HEAD_BOUNDS := Rect2(0, -0.5, 1.18, 1.0)
const SHARP_BOUNDS := Rect2(0, -1.4, 0.996, 2.792)
const INK := Color("#f5f6f9")
const ERROR_INK := Color("#ff6068")

var target: Notes.Pitch
var mistake := -1
var midi_mistake: Notes.Pitch
var target_ink := INK
var fit_played_pitch := false
var _space := SPACE
var _bottom := 0.0
var _below := 1.7


func show_note(pitch: Notes.Pitch) -> void:
	target = pitch
	mistake = -1
	midi_mistake = null
	target_ink = INK
	queue_redraw()


func fit_notation(preferred_bottom: float, question_steps: Vector2i) -> void:
	# Reserve space for the whole question pool and a sharp on its lowest step.
	var above := maxf(5.5, question_steps.y * 0.5 + 0.65)
	_below = maxf(1.7, -question_steps.x * 0.5 + 1.55)
	_space = minf(SPACE, size.y / (above + _below))
	_bottom = clampf(preferred_bottom, above * _space, size.y - _below * _space)
	if fit_played_pitch and midi_mistake != null and not midi_mistake_visible():
		var step := midi_mistake.step
		var stem_up := step < STEM_UP_BELOW_STEP
		var head_extent := 1.4 if midi_mistake.accidental != 0 else 0.5
		above = maxf(above, step * 0.5 + (STEM_LENGTH if stem_up else head_extent))
		_below = maxf(_below, -step * 0.5 + (head_extent if stem_up else STEM_LENGTH))
		var padding := INK_PADDING + 0.5
		_space = minf(_space, (size.y - padding * 2.0) / (above + _below))
		_space = minf(_space, (size.x - SIDE_MARGIN - _target_x() - padding * 3.0) / 4.3)
		_bottom = clampf(preferred_bottom, above * _space + padding, size.y - _below * _space - padding)
	queue_redraw()


func notation_bottom() -> float:
	return _bottom + _below * _space


func show_answer(pitch_class: int, correct: bool) -> void:
	mistake = -1 if correct else pitch_class
	midi_mistake = null
	target_ink = Finish.SUCCESS_GREEN if correct else INK
	queue_redraw()


func show_midi_mistake(midi: int) -> void:
	mistake = -1
	midi_mistake = Notes.sharp_spelled_pitch(midi, target.clef)
	target_ink = INK
	queue_redraw()


func clear_midi_mistake() -> void:
	midi_mistake = null
	queue_redraw()


func midi_mistake_visible() -> bool:
	if midi_mistake == null:
		return false
	var limits: Vector2i = Notes.REACH_LIMITS[Notes.Reach.FIVE]
	if not fit_played_pitch and (midi_mistake.step < limits.x or midi_mistake.step > limits.y):
		return false
	var ink := _note_bounds(_midi_mistake_x(), midi_mistake.step, midi_mistake.accidental != 0)
	var question_ink := _note_bounds(_target_x(), target.step)
	var drawable := Rect2(SIDE_MARGIN, 0, size.x - SIDE_MARGIN * 2.0, size.y if fit_played_pitch else notation_bottom())
	return drawable.encloses(ink) and ink.position.x > question_ink.end.x


func _draw() -> void:
	if target == null:
		return
	var right := size.x - SIDE_MARGIN
	_draw_staff(SIDE_MARGIN, right, SIDE_MARGIN + CLEF_OFFSET, _bottom, _space, target.clef == Notes.Clef.TREBLE)

	_draw_note_at(_target_x(), target.step, target_ink)
	if midi_mistake_visible():
		_draw_note_at(_midi_mistake_x(), midi_mistake.step, ERROR_INK, true, midi_mistake.accidental != 0)
	elif mistake >= 0:
		var step := Notes.diatonic_step(target.octave, mistake, target.clef)
		var y := _step_y(step)
		var limit: Vector2i = Notes.REACH_LIMITS[Notes.Reach.FIVE]
		if step >= limit.x and step <= limit.y and y >= _space * 0.5 and y <= notation_bottom() - _space * 0.5:
			_draw_note_at(_target_x() + 2.25 * _space, step, ERROR_INK, true)


func _target_x() -> float:
	return lerpf(SIDE_MARGIN, size.x - SIDE_MARGIN, 0.63)


func _midi_mistake_x() -> float:
	var x := _target_x() + ERROR_GAP * _space
	if fit_played_pitch:
		var question_right := _note_bounds(_target_x(), target.step).end.x
		var played_left := _note_bounds(0.0, midi_mistake.step, midi_mistake.accidental != 0).position.x
		x = maxf(x, question_right - played_left + 2.0)
	return x


func _step_y(step: int) -> float:
	return _bottom - step * _space * 0.5


func _draw_staff(left: float, right: float, clef_x: float, bottom: float, space: float, treble: bool) -> void:
	for step in range(0, 9, 2):
		var y := bottom - step * space * 0.5
		draw_line(Vector2(left, y), Vector2(right, y), INK, 2.2 * space / SPACE, true)
	var clef := "\uE050" if treble else "\uE062"
	var clef_step := 2 if treble else 6
	# SMuFL clefs sit on the line of their named pitch. One em is four spaces.
	draw_char(Finish.MUSIC_FONT, Vector2(clef_x, bottom - clef_step * space * 0.5), clef, int(space * 4.0), INK)


func _font_size() -> int:
	return int(_space * 4.0)


func _head_origin(x: float, step: int) -> Vector2:
	return Vector2(x - _space * NOTE_WIDTH * 0.5, _step_y(step))


func _sharp_origin(x: float, step: int) -> Vector2:
	return Vector2(x - ACCIDENTAL_OFFSET * _space, _step_y(step))


func _stem(x: float, step: int) -> Rect2:
	var head := _head_origin(x, step)
	var stem_width := _space * STEM_THICKNESS
	var stem_up := step < STEM_UP_BELOW_STEP
	var direction := -1.0 if stem_up else 1.0
	# Both Bravura noteheads share the same stem anchors in staff spaces.
	var stem_left := head.x + _space * NOTE_WIDTH - stem_width if stem_up else head.x
	var root_y := head.y + direction * 0.168 * _space
	var end_y := head.y + direction * STEM_LENGTH * _space
	return Rect2(stem_left, minf(root_y, end_y), stem_width, absf(root_y - end_y))


func _ledger(x: float, step: int) -> Rect2:
	var half_width := _space * LEDGER_HALF_WIDTH
	var height := LEDGER_THICKNESS * _space / SPACE
	return Rect2(x - half_width, _step_y(step) - height * 0.5, 2.0 * half_width, height)


func _glyph_bounds(origin: Vector2, bounds: Rect2) -> Rect2:
	var space := _font_size() * 0.25
	return Rect2(origin + bounds.position * space, bounds.size * space)


func _note_bounds(x: float, step: int, sharp := false) -> Rect2:
	var bounds := _glyph_bounds(_head_origin(x, step), HEAD_BOUNDS).merge(_stem(x, step))
	for line in Notes.ledger_steps(step):
		bounds = bounds.merge(_ledger(x, line))
	if sharp:
		bounds = bounds.merge(_glyph_bounds(_sharp_origin(x, step), SHARP_BOUNDS))
	return bounds.grow(INK_PADDING)


func _draw_note_at(x: float, step: int, ink: Color, outlined := false, sharp := false) -> void:
	for line in Notes.ledger_steps(step):
		var ledger := _ledger(x, line)
		var y := ledger.get_center().y
		draw_line(Vector2(ledger.position.x, y), Vector2(ledger.end.x, y), ink if outlined else INK,
			ledger.size.y, true)
	var stem := _stem(x, step)
	var stem_x := stem.get_center().x
	draw_line(Vector2(stem_x, stem.position.y), Vector2(stem_x, stem.end.y), ink, stem.size.x, true)
	draw_char(Finish.MUSIC_FONT, _head_origin(x, step), OUTLINED_HEAD if outlined else FILLED_HEAD,
		_font_size(), ink)
	if sharp:
		draw_char(Finish.MUSIC_FONT, _sharp_origin(x, step), SHARP, _font_size(), ink)
