extends Control

signal menu_requested

const Finish := preload("res://scripts/finish.gd")
const HeaderButton := preload("res://scripts/header_button.gd")
const Notes := preload("res://scripts/notes.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const MelodicReading := preload("res://scripts/melodic_reading.gd")
const KeyTraining := preload("res://scripts/key_signature_training.gd")
const KeyReading := preload("res://scripts/key_signature_reading.gd")
const Theory := preload("res://scripts/key_theory.gd")
const Progress := preload("res://scripts/melody_progress.gd")
const MelodyPiano := preload("res://scripts/melody_piano.gd")
const MelodyStaff := preload("res://scripts/melody_staff.gd")
const SUCCESS_SECONDS := 0.8
const BLACK_TOUCH_DP := 40.0
const SIGNATURE_TITLE_SIZE := 34

var audio: PianoAudio
var _generator := Exercises.new()
var _progress := Progress.new()
var _kind: Exercises.Kind
var _difficulty: Exercises.Difficulty
var _length: int
var _clef: Notes.Clef
var _arpeggios: Arpeggios
var _key_training: KeyTraining
var _melodic_reading: MelodicReading
var _menu: Button
var _sound: HeaderButton
var _arpeggio_heading: VBoxContainer
var _arpeggio_title: Label
var _arpeggio_notes: Label
var _arpeggio_detail: Label
var _arpeggio_movement: Label
var _interval_answer: Label
var _signature_prompt: Label
var _staff: MelodyStaff
var _piano: MelodyPiano
var _success: Timer


func _ready() -> void:
	_menu = Finish.menu_button()
	_menu.pressed.connect(func() -> void: menu_requested.emit())
	add_child(_menu)
	_sound = HeaderButton.new()
	_sound.audio = audio
	add_child(_sound)
	_arpeggio_heading = VBoxContainer.new()
	_arpeggio_heading.name = "ArpeggioHeading"
	_arpeggio_heading.mouse_filter = MOUSE_FILTER_IGNORE
	_arpeggio_heading.add_theme_constant_override("separation", 0)
	add_child(_arpeggio_heading)
	_arpeggio_heading.hide()
	_arpeggio_title = _arpeggio_label(34, Finish.WHITE, 0.4)
	_arpeggio_notes = _arpeggio_label(29, Finish.WHITE)
	_arpeggio_detail = _arpeggio_label(25, Finish.WHITE.darkened(0.21))
	_arpeggio_movement = _arpeggio_label(25, Finish.WHITE.darkened(0.21))
	_signature_prompt = Finish.label("", SIGNATURE_TITLE_SIZE)
	_signature_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_signature_prompt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_signature_prompt.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_signature_prompt)

	_staff = MelodyStaff.new()
	_staff.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_staff)
	_interval_answer = Finish.label("", 28, Finish.SUCCESS_GREEN)
	_interval_answer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interval_answer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_interval_answer)
	_piano = MelodyPiano.new()
	_piano.key_pressed.connect(_answer_with)
	add_child(_piano)
	_success = Timer.new()
	_success.one_shot = true
	_success.wait_time = SUCCESS_SECONDS
	_success.timeout.connect(_next_exercise)
	add_child(_success)

	resized.connect(_layout)
	get_window().size_changed.connect(_layout)
	visibility_changed.connect(_layout)
	_layout()


func _arpeggio_label(points: int, color: Color, weight := 0.0) -> Label:
	var label := Finish.label("", points, color, weight)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = MOUSE_FILTER_IGNORE
	_arpeggio_heading.add_child(label)
	return label


func start(kind: Exercises.Kind, difficulty: Exercises.Difficulty, length: int, clef: Notes.Clef) -> void:
	_arpeggios = null
	_key_training = null
	_melodic_reading = null
	_kind = kind
	_difficulty = difficulty
	_length = length
	_clef = clef
	_success.stop()
	_next_exercise()


func start_arpeggios(config: Arpeggios.Configuration) -> void:
	_key_training = null
	_melodic_reading = null
	_arpeggios = Arpeggios.new(config)
	_success.stop()
	_next_exercise()


func start_melodic_reading(config: MelodicReading.Configuration) -> bool:
	var reading := MelodicReading.new(config)
	if not reading.can_start():
		return false
	_arpeggios = null
	_key_training = null
	_melodic_reading = reading
	_success.stop()
	_next_exercise()
	return true


func start_key_signatures(clef: Notes.Clef, mode: KeyTraining.Mode, order_limit: int, major_signature: int,
		approach := KeyReading.Approach.REINFORCEMENT) -> void:
	_arpeggios = null
	_melodic_reading = null
	_key_training = KeyTraining.new(clef, mode, order_limit, major_signature, approach)
	_success.stop()
	_next_exercise()


func stop() -> void:
	_success.stop()
	_arpeggios = null
	_key_training = null
	_melodic_reading = null
	_show_exercise(null)


func _next_exercise() -> void:
	if _arpeggios != null:
		_show_exercise(_arpeggios.next())
	elif _melodic_reading != null:
		_show_exercise(_melodic_reading.next())
	elif _key_training != null:
		_show_exercise(_key_training.next())
	else:
		_show_exercise(_generator.next(_kind, _difficulty, _length, _clef))


func _show_exercise(exercise: Exercises.Exercise) -> void:
	_progress.reset(exercise)
	_staff.show_phrase(exercise)
	var figure := exercise as Arpeggios.Figure
	_arpeggio_heading.visible = figure != null
	if figure != null:
		_arpeggio_title.text = Arpeggios.chord_name(figure.chord)
		_arpeggio_notes.text = Arpeggios.note_names(figure.chord)
		_arpeggio_detail.text = Arpeggios.POSITION_NAMES[figure.position]
		_arpeggio_movement.text = Arpeggios.MOVEMENT_NAMES[figure.movement]
		_arpeggio_movement.visible = figure.position != Arpeggios.Position.ROOT
		if _arpeggio_movement.visible:
			_arpeggio_detail.text += " · " + Arpeggios.note_names(figure.chord, figure.position)
		else:
			_arpeggio_detail.text += " · " + _arpeggio_movement.text
	_interval_answer.text = ""
	_signature_prompt.hide()
	if exercise != null and (exercise.kind == Exercises.Kind.KEY_SIGNATURES or exercise.study == Exercises.Study.MELODIC_READING):
		match exercise.study:
			Exercises.Study.MELODIC_READING: _signature_prompt.text = exercise.key_name
			Exercises.Study.SIGN_ORDER: _signature_prompt.text = KeyTraining.QUESTION
			_: _signature_prompt.text = Theory.major_by_signature(exercise.key_signature).dual_name()
		_signature_prompt.add_theme_color_override("font_color", Finish.WHITE)
		_signature_prompt.show()
	_piano.clear_feedback()
	_layout()


func _answer_with(key: int) -> void:
	var exercise := _progress.exercise
	if exercise == null:
		return
	var first := Exercises.first_midi(exercise.clef)
	var midi := first + key
	audio.play_note(midi)
	var held: Array[int] = []
	if exercise.kind == Exercises.Kind.INTERVAL:
		held = _piano.held_pitches(first)
	var result := _progress.press(midi, held)
	if result == Progress.Result.IGNORED:
		return
	_piano.show_feedback(key, result != Progress.Result.WRONG)
	_staff.show_progress(_progress.completed)
	if result == Progress.Result.COMPLETE:
		if exercise.study == Exercises.Study.SIGN_ORDER:
			_signature_prompt.text = KeyTraining.order_answer(exercise.notes[0])
			_signature_prompt.add_theme_color_override("font_color", Finish.SUCCESS_GREEN)
		elif exercise.kind == Exercises.Kind.INTERVAL:
			_interval_answer.text = exercise.interval_name
			for note in exercise.notes:
				var expected := note.midi - first
				_piano.show_feedback(expected, true)
				_piano.mark_correct(expected)
		_success.start()


func _layout() -> void:
	var bounds := Finish.safe_bounds(self)
	var side := bounds.size.x * 0.006
	var bottom := bounds.size.y * 0.013
	var upper := bounds.size.y * 0.335
	var target := clampf(bounds.size.y * 0.19, 56.0, 92.0)
	var rail := target + side * 2.0
	_menu.position = bounds.position + Vector2(side, side)
	_menu.size = Vector2.ONE * target
	_sound.set_metrics(target, target * 0.78)
	_sound.position = Vector2(bounds.end.x - side - target, _menu.position.y)
	var score_width := maxf(0.0, bounds.size.x - rail * 2.0)
	if _signature_prompt.visible and not _signature_prompt.text.is_empty():
		var title_width := _signature_prompt.get_theme_font("font").get_string_size(_signature_prompt.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, SIGNATURE_TITLE_SIZE).x
		var fitted_size := floori(SIGNATURE_TITLE_SIZE * score_width / maxf(1.0, title_width))
		_signature_prompt.add_theme_font_size_override("font_size", clampi(fitted_size, 18, SIGNATURE_TITLE_SIZE))
	var prompt_height := maxf(40.0, _signature_prompt.get_minimum_size().y) if _signature_prompt.visible else 0.0
	_signature_prompt.position = bounds.position + Vector2(rail, 0.0)
	_signature_prompt.size = Vector2(score_width, prompt_height)
	_staff.position = bounds.position + Vector2(rail, prompt_height)
	_staff.size = Vector2(score_width, upper - prompt_height)
	if _arpeggio_heading.visible:
		_layout_arpeggio(bounds, rail, upper, score_width)
	_staff.queue_redraw()
	var answer_height := MelodyStaff.ANSWER_HEIGHT
	_interval_answer.position = _staff.position + Vector2(0.0, upper - answer_height - MelodyStaff.ANSWER_BOTTOM_MARGIN)
	_interval_answer.size = Vector2(_staff.size.x, answer_height)
	_piano.position = bounds.position + Vector2(side, upper)
	_piano.size = Vector2(bounds.size.x - 2.0 * side, bounds.size.y - upper - bottom)
	if OS.get_name() == "Android":
		var pixels_per_dp := maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
		var pixels_per_unit := get_viewport().get_final_transform().get_scale().x
		_piano.fit_black_touch_width(BLACK_TOUCH_DP * pixels_per_dp / maxf(0.01, pixels_per_unit))


func _layout_arpeggio(bounds: Rect2, rail: float, upper: float, width: float) -> void:
	var heading_width := minf(520.0, width * 0.41)
	var gap := 16.0
	var title_font := _arpeggio_title.get_theme_font("font")
	var title_width := title_font.get_string_size(_arpeggio_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	_arpeggio_title.add_theme_font_size_override("font_size", clampi(floori(34 * heading_width / maxf(1.0, title_width)), 20, 34))
	_arpeggio_heading.size = Vector2(heading_width, _arpeggio_heading.get_combined_minimum_size().y)
	_arpeggio_heading.position = bounds.position + Vector2(rail, (upper - _arpeggio_heading.size.y) * 0.5)
	_staff.position = bounds.position + Vector2(rail + heading_width + gap, 0.0)
	_staff.size = Vector2(maxf(0.0, width - heading_width - gap), upper)
