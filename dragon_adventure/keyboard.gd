extends Control

signal note_pressed(pitch: int)

const Chords := preload("res://scripts/chords.gd")
const Finish := preload("res://scripts/finish.gd")
const Piano := preload("res://scripts/free_keyboard.gd")
const BLACK_BOUNDARIES := [1, 2, 4, 5, 6]
const SUCCESS := Color("#b5cca3")
const ERROR := Color("#e0a797")

var first_pitch := 60
var octaves := 1
var active: Array[int] = []
var feedback_pitch := -1
var feedback_correct := false
var _white := Finish.flat(Color("#fff8e9"), Color("#bfa795"), 12, 2)
var _inactive := Finish.flat(Color("#e1d8c8"), Color("#bfa795"), 12, 2)
var _correct := Finish.flat(SUCCESS, Color("#719263"), 12, 2)
var _wrong := Finish.flat(ERROR, Color("#b6615b"), 12, 2)
var _black := Finish.flat(Color("#4b4945"), Color("#373832"), 8, 2)
var _black_shadow := Finish.flat(Color("#50403955"), Color.TRANSPARENT, 8)
var _touches: Dictionary[int, bool] = {}


func _ready() -> void:
	accessibility_name = "Экранное пианино"
	resized.connect(queue_redraw)


func clear_touches() -> void:
	_touches.clear()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (not event.pressed or event.is_canceled()):
		_touches.erase(event.index)


func show_feedback(pitch: int, correct: bool) -> void:
	feedback_pitch = pitch
	feedback_correct = correct
	queue_redraw()


func white_rect(index: int) -> Rect2:
	var width := size.x / (Chords.WHITE_PITCHES.size() * octaves)
	var gap := clampf(width * 0.027, 1.4, 3.0)
	return Rect2(index * width + gap * 0.5, 0.0, width - gap, size.y)


func black_rect(boundary: int) -> Rect2:
	var width := size.x / (Chords.WHITE_PITCHES.size() * octaves)
	var black_width := width * Piano.BLACK_WIDTH
	return Rect2(width * boundary - black_width * 0.5, 0.0, black_width, size.y * Piano.BLACK_HEIGHT)


func key_at(point: Vector2) -> int:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return -1
	for boundary in _black_boundaries():
		if black_rect(boundary).has_point(point):
			return _white_pitch(boundary) - 1
	var index := floori(point.x / size.x * Chords.WHITE_PITCHES.size() * octaves)
	return _white_pitch(index)


func _white_pitch(index: int) -> int:
	@warning_ignore("integer_division")
	return first_pitch + index / 7 * 12 + Chords.WHITE_PITCHES[index % 7]


func _black_boundaries() -> Array[int]:
	var boundaries: Array[int] = []
	for octave in octaves:
		for boundary: int in BLACK_BOUNDARIES:
			boundaries.append(octave * 7 + boundary)
	return boundaries


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	if event is InputEventScreenTouch:
		if not event.pressed or event.is_canceled():
			_touches.erase(event.index)
			return
		if _touches.has(event.index):
			accept_event()
			return
		_touches[event.index] = true
	var touch_attack: bool = event is InputEventScreenTouch and event.pressed and not event.is_canceled()
	var mouse_attack: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not touch_attack and not mouse_attack:
		return
	var pitch := key_at(event.position)
	if pitch in active:
		note_pressed.emit(pitch)
	accept_event()


func _draw() -> void:
	for index in Chords.WHITE_PITCHES.size() * octaves:
		var pitch := _white_pitch(index)
		var rect := white_rect(index)
		var style := _white if pitch in active else _inactive
		if pitch == feedback_pitch:
			style = _correct if feedback_correct else _wrong
		draw_style_box(style, rect)
		var lip := rect.end.y - 7.0
		draw_line(Vector2(rect.position.x + 10.0, lip), Vector2(rect.end.x - 10.0, lip),
			Color("#ffffff80"), 1.5, true)
	for boundary in _black_boundaries():
		var rect := black_rect(boundary)
		draw_style_box(_black_shadow, Rect2(rect.position + Vector2(1.0, 3.0), rect.size))
		draw_style_box(_black, rect)
		var lip := rect.end.y - 6.0
		draw_line(Vector2(rect.position.x + 8.0, lip), Vector2(rect.end.x - 8.0, lip),
			Color("#cbc2ad38"), 1.5, true)
