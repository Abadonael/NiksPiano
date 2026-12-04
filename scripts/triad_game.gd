extends Control

signal menu_requested

const Event := preload("res://scripts/musical_event.gd")
const Router := preload("res://scripts/input_router.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const ChordGame := preload("res://scripts/chord_game.gd")
const Finish := preload("res://scripts/finish.gd")
const HeaderButton := preload("res://scripts/header_button.gd")
const IntervalGame := preload("res://scripts/interval_game.gd")
const MelodyPiano := preload("res://scripts/melody_piano.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const Triads := preload("res://scripts/triad_training.gd")
const TriadStaff := preload("res://scripts/triad_staff.gd")

const RETRY_SECONDS := 0.6
const FEEDBACK_SECONDS := 2.35
const ANSWER_GAP := 14.0

var audio: PianoAudio
var _practice: Triads
var _menu: Button
var _sound: HeaderButton
var _staff: TriadStaff
var _piano: MelodyPiano
var _prompt: Label
var _feedback: Label
var _buttons: Array[Button]
var _retry_timer: Timer
var _transition: Tween
@onready var _router: Router = get_node("/root/InputRouter")
var _playback_cancelled := false
var _wrong_index := -1
var _answer_styles: Dictionary[String, StyleBox] = {}
var _wrong_style := Finish.flat(Color("#482b34"), TriadStaff.ERROR_INK, 13, 2)
var _correct_style := Finish.flat(Color("#203b32"), Finish.SUCCESS_GREEN, 13, 2)


func _ready() -> void:
	_menu = Finish.menu_button()
	_menu.pressed.connect(func() -> void: menu_requested.emit())
	add_child(_menu)
	_sound = HeaderButton.new()
	_sound.audio = audio
	add_child(_sound)
	audio.enabled_changed.connect(func(enabled: bool) -> void:
		if not enabled:
			_playback_cancelled = true
	)
	_staff = TriadStaff.new()
	_staff.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_staff)
	_piano = MelodyPiano.new()
	add_child(_piano)
	_prompt = Finish.label("", 38, Finish.WHITE, 0.5)
	_feedback = Finish.label("", 32, Finish.SUCCESS_GREEN, 0.5)
	for label in [_prompt, _feedback]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(label)

	for index in range(4):
		var button := Finish.action_button("", 34)
		button.clip_text = true
		button.pressed.connect(_answer.bind(index))
		add_child(button)
		_buttons.append(button)
	for state in ["normal", "hover", "pressed"]:
		_answer_styles[state] = _buttons[0].get_theme_stylebox(state)
	_retry_timer = Timer.new()
	_retry_timer.one_shot = true
	_retry_timer.wait_time = RETRY_SECONDS
	_retry_timer.timeout.connect(_clear_retry)
	add_child(_retry_timer)
	resized.connect(_layout)
	get_window().size_changed.connect(_layout)
	visibility_changed.connect(_layout)


func start(config: Triads.Configuration, groups: int) -> void:
	stop()
	_practice = Triads.new(config, groups)
	_show_question()


func stop() -> void:
	if _practice == null:
		return
	_retry_timer.stop()
	_retry_timer.paused = false
	if _transition != null:
		_transition.kill()
		_transition = null
	audio.fade_keys(PianoAudio.STOP_FADE_SECONDS)
	audio.fade_triad(PianoAudio.STOP_FADE_SECONDS)
	_practice = null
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
	_clear_retry()
	_feedback.text = ""
	var question := _practice.question
	_piano.visible = _practice.mode == Triads.Mode.CONSTRUCTION
	_piano.midi_base = _practice.keyboard_base if _piano.visible else -1
	_piano.clear_feedback()
	_staff.show_triad(_practice.clef, question.pitches, _practice.visible_tones())
	match _practice.mode:
		Triads.Mode.RECOGNITION:
			_prompt.text = "Какое это трезвучие?"
		Triads.Mode.CONSTRUCTION:
			_prompt.text = "Постройте %s\n%s" % [
				Triads.symbol(question.chord), Arpeggios.chord_name(question.chord).get_slice(" · ", 1)]
		Triads.Mode.INVERSIONS:
			_prompt.text = "%s\nКакое положение аккорда?" % Arpeggios.chord_name(question.chord)
	for index in range(_buttons.size()):
		var button := _buttons[index]
		button.visible = index < question.choices.size()
		button.disabled = false
		button.remove_theme_stylebox_override("disabled")
		button.remove_theme_color_override("font_disabled_color")
		if button.visible:
			button.text = question.choices[index]
	_layout()


func _answer(index: int) -> void:
	if _practice == null:
		return
	match _practice.answer(index):
		Triads.Result.WRONG:
			_clear_retry()
			_wrong_index = index
			for state in _answer_styles:
				_buttons[index].add_theme_stylebox_override(state, _wrong_style)
			_retry_timer.start()
		Triads.Result.COMPLETE:
			_complete()


func _clear_retry() -> void:
	if _wrong_index < 0:
		return
	var button := _buttons[_wrong_index]
	for state in _answer_styles:
		button.add_theme_stylebox_override(state, _answer_styles[state])
	_wrong_index = -1


func answer_note(event: Event) -> void:
	if _practice == null or _practice.mode != Triads.Mode.CONSTRUCTION or _practice.complete:
		return
	var key := event.midi_note - _practice.keyboard_base
	if event.source == Event.Source.TOUCH:
		audio.play_note(event.midi_note)
	var result := _practice.press_event(event)
	match result:
		Triads.Result.WRONG:
			if _piano.contains_key(key):
				_piano.show_feedback(key, false)
			else:
				_piano.show_midi_notice(event, false)
		Triads.Result.ACCEPTED, Triads.Result.COMPLETE:
			_piano.mark_correct(key)
			_staff.reveal(_practice.visible_tones(), _practice.accepted_tones)
	if result == Triads.Result.COMPLETE:
		_complete()


func _complete() -> void:
	_retry_timer.stop()
	_clear_retry()
	var question := _practice.question
	if _piano.visible:
		_piano.clear_feedback()
		for pitch in question.pitches.slice(1):
			_piano.mark_correct(pitch.midi - _practice.keyboard_base)
	else:
		var correct := _buttons[question.correct_index]
		correct.add_theme_stylebox_override("disabled", _correct_style)
		correct.add_theme_color_override("font_disabled_color", Finish.SUCCESS_GREEN)
		for button in _buttons:
			button.disabled = true
		_staff.reveal(Triads.ALL_TONES, Triads.ALL_TONES)
	_feedback.text = question.feedback(_practice.mode)
	_playback_cancelled = not audio.enabled
	_transition = create_tween().set_parallel(true)
	if not _playback_cancelled:
		if _piano.visible:
			var guard := ChordGame.SILENCE_MIX_GUARD_FRAMES / AudioServer.get_mix_rate()
			var demo_delay := ChordGame.KEY_HOLD_SECONDS + ChordGame.KEY_RELEASE_SECONDS + ChordGame.SILENCE_SECONDS + guard
			_transition.tween_callback(audio.release_keys.bind(ChordGame.KEY_RELEASE_SECONDS)).set_delay(ChordGame.KEY_HOLD_SECONDS)
			_transition.tween_callback(_play_voicing).set_delay(demo_delay)
		else:
			_play_voicing()
	_transition.tween_callback(audio.fade_triad.bind(ChordGame.TRIAD_FADE_SECONDS)).set_delay(
		FEEDBACK_SECONDS - ChordGame.TRIAD_FADE_SECONDS)
	_transition.tween_callback(_advance).set_delay(FEEDBACK_SECONDS)


func _play_voicing() -> void:
	if not _playback_cancelled:
		audio.play_triad(_practice.question.midi_pitches())


func _advance() -> void:
	_transition = null
	_practice.next_question()
	_show_question()


func _layout() -> void:
	if _practice == null:
		return
	var bounds := Finish.safe_bounds(self)
	var inset := bounds.size.y * 0.035
	var header := bounds.size.y * 0.14
	_menu.position = bounds.position + Vector2(inset, inset)
	_menu.size = Vector2.ONE * header
	_sound.set_metrics(header, header * 0.78)
	_sound.position = Vector2(bounds.end.x - inset - header, _menu.position.y)

	if _piano.visible:
		_layout_construction(bounds, inset * 2.0 + header)
	else:
		_layout_choices(bounds, inset, header)
	_staff.queue_redraw()


func _layout_choices(bounds: Rect2, inset: float, header: float) -> void:
	var height := bounds.size.y
	var rail := inset * 2.0 + header
	var width := bounds.size.x - 2.0 * inset
	_prompt.add_theme_font_size_override("font_size", 37)
	_prompt.position = bounds.position + Vector2(rail, inset * 0.5)
	_prompt.size = Vector2(bounds.size.x - 2.0 * rail, header + inset)
	_staff.position = bounds.position + Vector2(inset, height * 0.195)
	_staff.size = Vector2(width, height * 0.38)
	_feedback.add_theme_font_size_override("font_size", 32)
	_feedback.position = bounds.position + Vector2(inset, height * 0.58)
	_feedback.size = Vector2(width, height * 0.215)

	var count := _practice.question.choices.size()
	var button_width := minf(326.0, (width - ANSWER_GAP * (count - 1)) / count)
	var row_width := count * button_width + (count - 1) * ANSWER_GAP
	for index in range(count):
		var button := _buttons[index]
		button.position = bounds.position + Vector2((bounds.size.x - row_width) * 0.5 + index * (button_width + ANSWER_GAP),
			height * 0.825)
		button.size = Vector2(button_width, height * 0.14)


func _layout_construction(bounds: Rect2, rail: float) -> void:
	var piano_top := bounds.size.y * 0.37
	var side := bounds.size.x * 0.006
	var score_width := bounds.size.x - rail * 2.0
	var text_width := score_width * 0.51
	_prompt.add_theme_font_size_override("font_size", 36)
	_prompt.position = bounds.position + Vector2(rail, 0)
	_prompt.size = Vector2(text_width, piano_top * 0.52)
	_feedback.add_theme_font_size_override("font_size", 30)
	_feedback.position = bounds.position + Vector2(rail, piano_top * 0.52)
	_feedback.size = Vector2(text_width, piano_top * 0.45)
	_staff.position = bounds.position + Vector2(rail + text_width + ANSWER_GAP, 0)
	_staff.size = Vector2(score_width - text_width - ANSWER_GAP, piano_top)
	_piano.position = bounds.position + Vector2(side, piano_top)
	_piano.size = Vector2(bounds.size.x - 2.0 * side, bounds.size.y * 0.987 - piano_top)
	if OS.get_name() == "Android":
		var pixels_per_dp := maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
		var pixels_per_unit := get_viewport().get_final_transform().get_scale().x
		_piano.fit_black_touch_width(IntervalGame.BLACK_TOUCH_DP * pixels_per_dp / maxf(0.01, pixels_per_unit))
