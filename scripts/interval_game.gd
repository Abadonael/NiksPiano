extends Control

signal menu_requested

const Recognition := preload("res://scripts/interval_recognition.gd")
const MelodyStaff := preload("res://scripts/melody_staff.gd")
const Finish := preload("res://scripts/finish.gd")
const HeaderButton := preload("res://scripts/header_button.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")

const FEEDBACK_SECONDS := 1.35
const RETRY_SECONDS := 0.65
const ANSWER_GAP := 14.0
const ANSWER_COLUMNS := 4

var audio: PianoAudio
var _practice: Recognition
var _menu: Button
var _sound: HeaderButton
var _staff: MelodyStaff
var _prompt: Label
var _feedback: Label
var _rows: Array[HBoxContainer]
var _buttons: Array[Button]
var _retry_timer: Timer
var _transition: Tween


func _ready() -> void:
	_menu = Finish.menu_button()
	_menu.pressed.connect(func() -> void: menu_requested.emit())
	add_child(_menu)
	_sound = HeaderButton.new()
	_sound.audio = audio
	add_child(_sound)
	_staff = MelodyStaff.new()
	_staff.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_staff)
	_prompt = Finish.label("", 38, Finish.WHITE, 0.5)
	_feedback = Finish.label("", 34, Finish.WHITE, 0.5)
	for label in [_prompt, _feedback]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(label)

	for row_index in range(2):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", int(ANSWER_GAP))
		add_child(row)
		_rows.append(row)
		for column in range(ANSWER_COLUMNS if row_index == 0 else 3):
			var button := Finish.action_button("", 32)
			# The pointer can stay over a different choice when the answer rows change.
			button.add_theme_stylebox_override("hover", button.get_theme_stylebox("normal"))
			button.pressed.connect(_answer.bind(_buttons.size()))
			row.add_child(button)
			_buttons.append(button)
	_retry_timer = Timer.new()
	_retry_timer.one_shot = true
	_retry_timer.wait_time = RETRY_SECONDS
	_retry_timer.timeout.connect(func() -> void: _feedback.text = "")
	add_child(_retry_timer)
	resized.connect(_layout)
	get_window().size_changed.connect(_layout)
	visibility_changed.connect(_layout)


func start(config: Recognition.Configuration) -> void:
	stop()
	_practice = Recognition.new(config)
	_show_question()


func stop() -> void:
	_retry_timer.stop()
	if _transition != null:
		_transition.kill()
		_transition = null
		audio.fade_harmony()
	_practice = null
	_staff.show_phrase(null)


func _show_question() -> void:
	_feedback.text = ""
	_staff.show_interval(_practice.clef, _practice.question.pitches)
	_show_choices()


func _show_choices() -> void:
	_prompt.text = _practice.prompt()
	var choices := _practice.choices()
	for index in range(_buttons.size()):
		var button := _buttons[index]
		button.visible = index < choices.size()
		button.disabled = false
		if button.visible:
			button.text = choices[index]
	_layout()


func _answer(index: int) -> void:
	if _practice == null:
		return
	match _practice.answer(index):
		Recognition.Result.WRONG:
			_show_feedback("Попробуйте ещё раз", MelodyStaff.ERROR_INK)
			_retry_timer.start()
		Recognition.Result.QUALITY_REQUIRED:
			_retry_timer.stop()
			_feedback.text = ""
			_show_choices()
		Recognition.Result.COMPLETE:
			_retry_timer.stop()
			_show_feedback(_practice.question.full_name(), Finish.SUCCESS_GREEN)
			_staff.show_progress(1)
			for button in _buttons:
				button.disabled = true
			audio.play_harmony(_practice.question.midi_pitches())
			_transition = create_tween()
			_transition.tween_interval(FEEDBACK_SECONDS - 0.06)
			_transition.tween_callback(audio.fade_harmony)
			_transition.tween_interval(0.06)
			_transition.tween_callback(_advance)


func _show_feedback(caption: String, color: Color) -> void:
	_feedback.add_theme_color_override("font_color", color)
	_feedback.text = caption


func _advance() -> void:
	_transition = null
	_practice.next_question()
	_show_question()


func _layout() -> void:
	if _practice == null:
		return
	var bounds := Finish.safe_bounds(self)
	var height := bounds.size.y
	var inset := height * 0.035
	var header := height * 0.138
	var score_bottom := height * 0.59
	var feedback_height := height * 0.073
	var row_height := height * 0.138
	var two_rows := _buttons[ANSWER_COLUMNS].visible
	_menu.position = bounds.position + Vector2(inset, inset)
	_menu.size = Vector2.ONE * header
	_sound.set_metrics(header, header * 0.78)
	_sound.position = Vector2(bounds.end.x - inset - header, _menu.position.y)

	var title_inset := inset * 2.0 + header
	_prompt.position = bounds.position + Vector2(title_inset, inset)
	_prompt.size = Vector2(maxf(0, bounds.size.x - title_inset * 2.0), header)
	_staff.position = bounds.position + Vector2(inset, inset + header)
	_staff.size = Vector2(bounds.size.x - inset * 2.0, score_bottom - inset - header)
	_staff.queue_redraw()
	_feedback.position = bounds.position + Vector2(inset, score_bottom)
	_feedback.size = Vector2(bounds.size.x - inset * 2.0, feedback_height)

	var answer_width := bounds.size.x - inset * 2.0
	var button_width := minf(224.0, (answer_width - ANSWER_GAP * (ANSWER_COLUMNS - 1)) / ANSWER_COLUMNS)
	for button in _buttons:
		button.custom_minimum_size = Vector2(button_width, row_height)
	var answer_height := row_height * 2.0 + ANSWER_GAP if two_rows else row_height
	var answer_top := (score_bottom + feedback_height + height - answer_height) * 0.5
	for index in range(_rows.size()):
		var row := _rows[index]
		row.position = bounds.position + Vector2(inset, answer_top + index * (row_height + ANSWER_GAP))
		row.size = Vector2(answer_width, row_height)
