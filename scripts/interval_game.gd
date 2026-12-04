extends Control

signal menu_requested

const Event := preload("res://scripts/musical_event.gd")
const Router := preload("res://scripts/input_router.gd")
const Intervals := preload("res://scripts/interval_recognition.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const MelodyStaff := preload("res://scripts/melody_staff.gd")
const MelodyPiano := preload("res://scripts/melody_piano.gd")
const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const HeaderButton := preload("res://scripts/header_button.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")

const FEEDBACK_SECONDS := 1.35
const RETRY_SECONDS := 0.65
const ANSWER_GAP := 14.0
const BLACK_TOUCH_DP := 40.0

var audio: PianoAudio
var _practice: Intervals
var _menu: Button
var _sound: HeaderButton
var _staff: MelodyStaff
var _piano: MelodyPiano
var _prompt: Label
var _feedback: Label
var _buttons: Array[Button]
var _retry_timer: Timer
var _transition: Tween
@onready var _router: Router = get_node("/root/InputRouter")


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
	_piano = MelodyPiano.new()
	add_child(_piano)
	_prompt = Finish.label("", 38, Finish.WHITE, 0.5)
	_feedback = Finish.label("", 34, Finish.WHITE, 0.5)
	for label in [_prompt, _feedback]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(label)

	for index in range(Intervals.NUMBER_NAMES.size()):
		var button := Finish.action_button("", 32)
		button.clip_text = true
		# The pointer can stay over a different choice when the answer rows change.
		button.add_theme_stylebox_override("hover", button.get_theme_stylebox("normal"))
		button.pressed.connect(_answer.bind(index))
		add_child(button)
		_buttons.append(button)
	_retry_timer = Timer.new()
	_retry_timer.one_shot = true
	_retry_timer.wait_time = RETRY_SECONDS
	_retry_timer.timeout.connect(func() -> void:
		_feedback.text = ""
		_layout()
	)
	add_child(_retry_timer)
	resized.connect(_layout)
	get_window().size_changed.connect(_layout)
	visibility_changed.connect(_layout)


func start(config: Intervals.Configuration) -> void:
	stop()
	_practice = Intervals.new(config)
	_show_question()


func stop() -> void:
	_retry_timer.stop()
	_retry_timer.paused = false
	if _transition != null:
		_transition.kill()
		_transition = null
	audio.fade_harmony()
	_practice = null
	_staff.show_phrase(null)
	_piano.clear_feedback()


func set_midi_paused(paused: bool) -> void:
	_retry_timer.paused = paused
	if _transition != null:
		if paused:
			_transition.pause()
		else:
			_transition.play()


func _show_question() -> void:
	_router.arm_question(self)
	_feedback.text = ""
	var construction := _practice.mode == Intervals.Mode.CONSTRUCTION
	_piano.visible = construction
	_piano.midi_base = _practice.keyboard_base if construction else -1
	_piano.clear_feedback()
	_show_notation()
	_prompt.text = _practice.prompt()
	var choices := _practice.choices()
	for index in range(_buttons.size()):
		var button := _buttons[index]
		button.visible = index < choices.size()
		button.disabled = false
		if button.visible:
			button.text = choices[index]
	_layout()


func _show_notation() -> void:
	var pitches := _practice.question.pitches
	if _practice.mode == Intervals.Mode.CONSTRUCTION:
		var low_octave := floori(_practice.keyboard_base / 12.0) - 1
		var span := Vector2i(Notes.diatonic_step(low_octave, 0, _practice.clef),
			Notes.diatonic_step(low_octave + 1, Notes.KEY_COUNT - 1, _practice.clef))
		var visible_pitches := pitches
		if not _practice.complete:
			visible_pitches = [pitches[0]]
		_staff.show_interval(_practice.clef, visible_pitches, span)
	else:
		_staff.show_interval(_practice.clef, pitches)


func _answer(index: int) -> void:
	if _practice != null:
		_handle_result(_practice.answer(index))


func answer_note(event: Event) -> void:
	if _practice == null:
		return
	var key := event.midi_note - _practice.keyboard_base
	var result := _practice.press_event(event)
	match result:
		Intervals.Result.WRONG:
			if _piano.contains_key(key):
				_piano.show_feedback(key, false)
		Intervals.Result.COMPLETE:
			_piano.clear_feedback()
			_piano.mark_correct(key)
	_handle_result(result)


func _handle_result(result: Intervals.Result) -> void:
	match result:
		Intervals.Result.WRONG:
			_show_feedback("Попробуйте ещё раз", MelodyStaff.ERROR_INK)
			_retry_timer.start()
		Intervals.Result.COMPLETE:
			_retry_timer.stop()
			var question := _practice.question
			var caption := question.full_name()
			if _practice.mode == Intervals.Mode.CONSTRUCTION:
				_show_notation()
				caption += " · " + question.written_pair()
			_show_feedback(caption, Finish.SUCCESS_GREEN)
			_staff.show_progress(1)
			for button in _buttons:
				button.disabled = true
			audio.play_harmony(question.midi_pitches())
			_transition = create_tween()
			_transition.tween_interval(FEEDBACK_SECONDS - 0.06)
			_transition.tween_callback(audio.fade_harmony)
			_transition.tween_interval(0.06)
			_transition.tween_callback(_advance)


func _show_feedback(caption: String, color: Color) -> void:
	_feedback.add_theme_color_override("font_color", color)
	_feedback.text = caption
	_layout()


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
	_menu.position = bounds.position + Vector2(inset, inset)
	_menu.size = Vector2.ONE * header
	_sound.set_metrics(header, header * 0.78)
	_sound.position = Vector2(bounds.end.x - inset - header, _menu.position.y)

	if _practice.mode == Intervals.Mode.CONSTRUCTION:
		_layout_construction(bounds, inset * 2.0 + header)
	else:
		_layout_recognition(bounds, inset, header)
	_staff.queue_redraw()


func _layout_recognition(bounds: Rect2, inset: float, header: float) -> void:
	var height := bounds.size.y
	var score_bottom := height * 0.59
	var feedback_height := height * 0.073
	var answer_width := bounds.size.x - inset * 2.0
	var title_inset := inset * 2.0 + header
	_prompt.add_theme_font_size_override("font_size", 38)
	_feedback.add_theme_font_size_override("font_size", 34)
	_prompt.position = bounds.position + Vector2(title_inset, inset)
	_prompt.size = Vector2(maxf(0, bounds.size.x - title_inset * 2.0), header)
	_staff.position = bounds.position + Vector2(inset, inset + header)
	_staff.size = Vector2(answer_width, score_bottom - inset - header)
	_feedback.position = bounds.position + Vector2(inset, score_bottom)
	_feedback.size = Vector2(answer_width, feedback_height)

	var count := _practice.choices().size()
	var exact := _practice.exact_identification
	var columns := 2 if exact else 4
	var width_limit := 340.0 if exact else 224.0
	var row_height := height * 0.138
	var rows := ceili(float(count) / columns)
	var width := minf(width_limit, (answer_width - ANSWER_GAP * (columns - 1)) / columns)
	var answer_height := row_height * rows + ANSWER_GAP * (rows - 1)
	var top := (score_bottom + feedback_height + height - answer_height) * 0.5
	for index in range(count):
		@warning_ignore("integer_division")
		var row := index / columns
		var column := index % columns
		var in_row := mini(columns, count - row * columns)
		var row_width := width * in_row + ANSWER_GAP * (in_row - 1)
		var button := _buttons[index]
		button.position = bounds.position + Vector2((bounds.size.x - row_width) * 0.5 + column * (width + ANSWER_GAP),
			top + row * (row_height + ANSWER_GAP))
		button.size = Vector2(width, row_height)


func _layout_construction(bounds: Rect2, rail: float) -> void:
	var side := bounds.size.x * 0.006
	var bottom := bounds.size.y * 0.013
	var piano_top := bounds.size.y * 0.335
	var score_width := maxf(0.0, bounds.size.x - rail * 2.0)
	var text_width := score_width * 0.48
	_prompt.add_theme_font_size_override("font_size", 36)
	_feedback.add_theme_font_size_override("font_size", 30)
	_prompt.position = bounds.position + Vector2(rail, piano_top * 0.12)
	_prompt.size = Vector2(text_width, piano_top * 0.50)
	_feedback.position = bounds.position + Vector2(rail, piano_top * 0.63)
	_feedback.size = Vector2(text_width, piano_top * 0.34)
	_staff.position = bounds.position + Vector2(rail + text_width, 0)
	_staff.size = Vector2(score_width - text_width, piano_top)
	_piano.position = bounds.position + Vector2(side, piano_top)
	_piano.size = Vector2(bounds.size.x - 2.0 * side, bounds.size.y - piano_top - bottom)
	if OS.get_name() == "Android":
		var pixels_per_dp := maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
		var pixels_per_unit := get_viewport().get_final_transform().get_scale().x
		_piano.fit_black_touch_width(BLACK_TOUCH_DP * pixels_per_dp / maxf(0.01, pixels_per_unit))
