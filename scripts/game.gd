extends Control

signal menu_requested

const Finish := preload("res://scripts/finish.gd")
const Notes := preload("res://scripts/notes.gd")
const Settings := preload("res://scripts/settings.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const NoteBag := preload("res://scripts/note_bag.gd")
const Staff := preload("res://scripts/staff.gd")
const Piano := preload("res://scripts/piano.gd")
const HeaderButton := preload("res://scripts/header_button.gd")
const Event := preload("res://scripts/musical_event.gd")
const AnswerPolicy := preload("res://scripts/answer_policy.gd")
const InputService := preload("res://scripts/musical_input.gd")
const Router := preload("res://scripts/input_router.gd")
const FEEDBACK_SECONDS := 0.4

var audio: PianoAudio
var _source := Event.Source.TOUCH
var _staff_mode := true
var _letter_names := false
var _bag := NoteBag.new()
var _question: Notes.Pitch
var _staff_pool: Notes.StaffPool
var _question_steps := Vector2i.ZERO
var _answer := -1
var _menu: Button
var _sound: HeaderButton
var _staff: Staff
var _piano: Piano
var _note_name: Label
var _octave: Label
var _feedback: Timer
var _midi_feedback: Label
@onready var _router: Router = get_node("/root/InputRouter")


func _ready() -> void:
	_menu = Finish.menu_button()
	_menu.pressed.connect(func() -> void: menu_requested.emit())
	add_child(_menu)
	_sound = HeaderButton.new()
	_sound.audio = audio
	add_child(_sound)

	_staff = Staff.new()
	_staff.name = "Staff"
	_staff.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_staff)
	_note_name = Finish.label("", 132, Finish.WHITE, 0.85)
	_note_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_note_name)
	_piano = Piano.new()
	_piano.name = "Piano"
	var input: InputService = get_node("/root/MusicalInput")
	_piano.key_pressed.connect(input.touch_white_key)
	add_child(_piano)
	_octave = Finish.label("", 26)
	_octave.name = "Octave"
	_octave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_octave)
	_midi_feedback = Finish.label("", 28, Color("#ff9d9d"))
	_midi_feedback.name = "MidiAnswerFeedback"
	_midi_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_midi_feedback)

	_feedback = Timer.new()
	_feedback.name = "Feedback"
	_feedback.wait_time = FEEDBACK_SECONDS
	_feedback.one_shot = true
	_feedback.timeout.connect(_next_note)
	add_child(_feedback)
	resized.connect(_layout)
	visibility_changed.connect(_layout)
	_layout()


func start(preferences: Settings) -> bool:
	var staff_mode := preferences.mode == Settings.Mode.STAFF
	var questions: Array[Notes.Pitch] = []
	var configuration: Array[int] = [int(preferences.letter_names)]
	var restart_cycle := false
	if staff_mode:
		var pool := preferences.staff_pool()
		# A settings change replaces the cached pool even when the user changes back before starting.
		restart_cycle = _staff_pool != pool
		_staff_pool = pool
		questions = pool.pitches
		configuration = preferences.staff_configuration()
		if questions.is_empty():
			return false
	else:
		for letter in range(Notes.KEY_COUNT):
			questions.append(Notes.written_pitch(4, letter, Notes.Clef.TREBLE))
	_feedback.stop()
	_feedback.paused = false
	_bag.use_questions(questions, configuration, restart_cycle)
	_staff_mode = staff_mode
	_letter_names = preferences.letter_names
	_question_steps = Vector2i.ZERO
	for pitch in questions:
		_question_steps.x = mini(_question_steps.x, pitch.step)
		_question_steps.y = maxi(_question_steps.y, pitch.step)
	_staff.visible = staff_mode
	_octave.visible = staff_mode
	_note_name.visible = not staff_mode
	_activate_input(preferences.input_source)
	_next_note()
	_layout()
	return true


func stop() -> void:
	_router.deactivate(self)
	_feedback.stop()
	_feedback.paused = false
	_answer = -1


func uses_midi() -> bool:
	return _source == Event.Source.MIDI


func pause_midi() -> void:
	_feedback.paused = true
	_router.deactivate(self)


func resume_midi() -> void:
	if _feedback.paused:
		_activate_input(Event.Source.MIDI)
		_feedback.paused = false


func resume_on_screen() -> void:
	_staff.clear_midi_mistake()
	_midi_feedback.text = ""
	_activate_input(Event.Source.TOUCH)
	_feedback.paused = false
	_layout()


func _activate_input(source: Event.Source) -> void:
	_source = source
	_piano.visible = source == Event.Source.TOUCH
	_sound.visible = _piano.visible
	_midi_feedback.visible = not _piano.visible
	_router.activate(self, _answer_with, source, [Event.Kind.NOTE_ON])


func _next_note() -> void:
	_question = _bag.next()
	var target := _question
	_answer = target.letter
	_piano.highlight(-1)
	_midi_feedback.text = ""
	_note_name.add_theme_color_override("font_color", Finish.WHITE)
	if _staff_mode:
		_staff.show_note(target)
		_octave.text = Notes.octave_label(target.octave)
	else:
		var names := Notes.LETTERS if _letter_names else Notes.RUSSIAN
		_note_name.text = names[_answer]
	_router.arm_question(self)


func _answer_with(event: Event) -> void:
	if _answer < 0:
		return
	var target := _question
	var correct := AnswerPolicy.natural_note(event, target.letter)
	if event.source == Event.Source.TOUCH:
		var midi := event.midi_note
		if midi == Event.ABSENT:
			midi = Notes.midi_for(target.octave, event.letter)
		audio.play_note(midi)
	elif _staff_mode:
		correct = AnswerPolicy.exact_pitch(event, target.midi)
	if not _feedback.is_stopped():
		return
	if event.source == Event.Source.TOUCH:
		_piano.highlight(event.letter, correct)
		if _staff_mode:
			_staff.show_answer(event.letter, correct)
	elif _staff_mode:
		if correct:
			_staff.show_answer(event.letter, true)
		else:
			_staff.show_midi_mistake(event.midi_note)
		_refresh_staff_feedback()
	elif correct:
		_midi_feedback.text = ""
		_note_name.add_theme_color_override("font_color", Finish.SUCCESS_GREEN)
	else:
		_midi_feedback.text = "%s — сыграй %s" % [Event.pitch_name(event.midi_note), _note_name.text]
	if correct:
		_feedback.start()


func _refresh_staff_feedback() -> void:
	var played := _staff.midi_mistake
	if played == null or _staff.midi_mistake_visible():
		_midi_feedback.text = ""
		return
	var played_name := Event.pitch_name(played.midi)
	var expected_name := Event.pitch_name(_question.midi)
	var wrong_octave := played.letter == _question.letter and played.accidental == 0
	_midi_feedback.text = ("%s — неверная октава, нужна %s" if wrong_octave else "%s — нужна %s") % [
		played_name, expected_name]


func _layout() -> void:
	var piano_y := size.y * 0.673
	var piano_height := minf(size.x * 0.437, size.y * 0.251)
	var bounds := Finish.safe_bounds(self)
	var header_y := maxf(31.0, size.y * 0.03)
	_menu.position = bounds.position + Vector2(25.0, header_y)
	_menu.size = Vector2(58.0, 58.0)
	_sound.position = Vector2(bounds.end.x - 25.0 - _sound.size.x,
		_menu.position.y + (_menu.size.y - _sound.size.y) * 0.5)
	var header_bottom := maxf(_menu.get_rect().end.y, _sound.get_rect().end.y)
	var staff_top := header_bottom + 10.0
	var header_to_piano := piano_y - _menu.get_rect().end.y
	var preferred_bottom := piano_y - 109.0 - header_to_piano * 0.10
	var notation_limit := piano_y - 64.0
	var name_y := piano_y - 306.0
	if uses_midi():
		preferred_bottom = bounds.position.y + bounds.size.y * 0.46
		notation_limit = bounds.end.y - 218.0
		name_y = bounds.position.y + bounds.size.y * 0.40
	_staff.position = Vector2(bounds.position.x, staff_top)
	_staff.size = Vector2(bounds.size.x, maxf(1.0, notation_limit - staff_top))
	_staff.fit_notation(preferred_bottom - staff_top, _question_steps)
	_note_name.position = Vector2(bounds.position.x, name_y)
	_note_name.size = Vector2(bounds.size.x, 214.0)
	var piano_margin := size.x * 0.023
	_piano.position = Vector2(piano_margin, piano_y)
	_piano.size = Vector2(size.x - piano_margin * 2.0, piano_height)
	_octave.position = Vector2(bounds.position.x, staff_top + _staff.notation_bottom() + 10.0)
	_octave.size = Vector2(bounds.size.x, 42.0)
	var feedback_y := _octave.get_rect().end.y + 10.0 if _staff_mode else _note_name.get_rect().end.y + 12.0
	_midi_feedback.position = Vector2(bounds.position.x, feedback_y)
	_midi_feedback.size = Vector2(bounds.size.x, 44.0)
	if _staff_mode and uses_midi():
		_refresh_staff_feedback()
