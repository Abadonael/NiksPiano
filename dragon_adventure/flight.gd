extends Control

signal back_requested
signal midi_requested

const Level := preload("res://dragon_adventure/level.gd")
const Round := preload("res://dragon_adventure/round.gd")
const Profile := preload("res://dragon_adventure/profile.gd")
const Stage := preload("res://dragon_adventure/forest_stage.gd")
const StageButton := preload("res://dragon_adventure/stage_button.gd")
const Keyboard := preload("res://dragon_adventure/keyboard.gd")
const Staff := preload("res://scripts/staff.gd")
const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const Audio := preload("res://scripts/piano_audio.gd")
const InputService := preload("res://scripts/musical_input.gd")
const Router := preload("res://scripts/input_router.gd")
const Midi := preload("res://scripts/midi_input.gd")
const Event := preload("res://scripts/musical_event.gd")
const PAPER := preload("res://dragon_adventure/art/paper.webp")
const STAFF_INK := preload("res://dragon_adventure/staff_ink.gdshader")
var level: Level
var profile: Profile
var dragon_index := 0
var audio: Audio
var _round: Round
var _stage: Stage
var _staff: Staff
var _keyboard: Keyboard
var _back: StageButton
var _sound: StageButton
var _midi_button: StageButton
var _staff_card := Rect2()
var _paper_frame := Finish.flat(Color("#fff3e1"), Color("#e1c8b3"), 17, 2)
var _feedback_time := 0.0
var _input_enabled := true
var _staff_steps := Vector2i.ZERO
@onready var _router: Router = get_node("/root/InputRouter")
@onready var _input_service: InputService = get_node("/root/MusicalInput")
@onready var _midi: Midi = get_node("/root/MidiInput")


func _ready() -> void:
	_round = Round.new(level, profile.read_progress(level))
	_stage = Stage.new()
	_stage.name = "FlightStage"
	_stage.level = level
	_stage.dragon_index = dragon_index
	_stage.stars = _round.stars
	add_child(_stage)
	_stage.rig.show_magic(_round.magic, true)
	_staff = Staff.new()
	_staff.name = "Staff"
	_staff.fit_played_pitch = true
	_staff.mouse_filter = MOUSE_FILTER_IGNORE
	var material_ink := ShaderMaterial.new()
	material_ink.shader = STAFF_INK
	_staff.material = material_ink
	add_child(_staff)
	for midi_note in level.notes:
		var step := Notes.sharp_spelled_pitch(midi_note, level.clef).step
		_staff_steps = Vector2i(mini(_staff_steps.x, step), maxi(_staff_steps.y, step))
	_keyboard = Keyboard.new()
	_keyboard.name = "Keyboard"
	_keyboard.first_pitch = level.keyboard_c
	_keyboard.octaves = level.keyboard_octaves
	_keyboard.active = level.notes
	_keyboard.note_pressed.connect(_input_service.touch_pitch)
	add_child(_keyboard)
	_back = _add_button("Back", StageButton.Icon.BACK, func() -> void: back_requested.emit())
	_midi_button = _add_button("Midi", StageButton.Icon.MIDI, func() -> void: midi_requested.emit())
	_sound = _add_button("Sound", StageButton.Icon.SOUND, func() -> void: audio.set_enabled(not audio.enabled))
	audio.enabled_changed.connect(_sound.set_active)
	_sound.set_active(audio.enabled)
	resized.connect(_layout)
	_midi.connection_changed.connect(_sync_input.unbind(3))
	_router.activate(self, _answer, _source(), [Event.Kind.NOTE_ON])
	_sync_input()
	_show_question()


func _exit_tree() -> void:
	_router.deactivate(self)


func leave() -> void:
	_router.deactivate(self)
	audio.fade_keys(0.1)
	hide()


func set_answer_input(enabled: bool) -> void:
	_input_enabled = enabled
	if enabled:
		_router.arm_question(self)


func _source() -> Event.Source:
	return Event.Source.MIDI if _midi.is_device_connected() else Event.Source.TOUCH


func _sync_input() -> void:
	var source := _source()
	_router.set_source(self, source)
	_keyboard.visible = source == Event.Source.TOUCH
	_keyboard.clear_touches()
	_midi_button.set_active(source == Event.Source.MIDI)
	_layout()


func _answer(event: Event) -> void:
	if _input_enabled:
		_submit(event.midi_note, event.source == Event.Source.TOUCH)


func _submit(pitch: int, play_audio := false) -> void:
	var result := _round.submit(pitch)
	if result == Round.Result.IGNORED:
		return
	var correct := result != Round.Result.WRONG
	if play_audio:
		audio.play_note(pitch)
	_keyboard.show_feedback(pitch, correct)
	_stage.rig.show_magic(_round.magic)
	# Save the accepted answer and award before any gate or star has moved.
	profile.write_progress(level, _round.progress())
	if correct:
		_stage.rig.correct()
		_stage.advance(result == Round.Result.STAR)
		_show_question()
	else:
		_staff.show_midi_mistake(pitch)
		_fit_staff()
		_stage.wrong(_round.consecutive_errors)
	_feedback_time = 0.22 if correct else 0.45


func _process(delta: float) -> void:
	if _feedback_time <= 0.0:
		return
	_feedback_time -= delta
	if _feedback_time <= 0.0:
		_staff.clear_midi_mistake()
		_fit_staff()
		_keyboard.show_feedback(-1, false)


func _show_question() -> void:
	_staff.show_note(Notes.sharp_spelled_pitch(_round.target, level.clef))
	_fit_staff()


func set_test_magic(value: int) -> void:
	if profile.god_mode:
		_round.magic = clampi(value, 0, Round.MAX_MAGIC)
		_stage.rig.show_magic(_round.magic)
		profile.write_progress(level, _round.progress())


func reset_test_stars() -> void:
	if profile.god_mode:
		_round.stars = 0
		_stage.reset_stars(0)
		profile.write_progress(level, _round.progress())


func test_star() -> void:
	if profile.god_mode:
		_round.stars += 1
		profile.write_progress(level, _round.progress())
		_stage.reward_preview()


func _add_button(node_name: String, icon: StageButton.Icon, callback: Callable) -> StageButton:
	var button := StageButton.new()
	button.name = node_name
	button.symbol = icon
	button.pressed.connect(callback)
	add_child(button)
	return button


func _layout() -> void:
	var bounds := Finish.safe_bounds(self)
	var touch := _keyboard.visible
	var play_height := bounds.size.y * (0.50 if touch else 0.615)
	var staff_height := bounds.size.y * (0.25 if touch else 0.385)
	var y := bounds.position.y + play_height
	var gap := clampf(bounds.size.y * 0.015, 6.0, 14.0)
	_stage.size = Vector2(size.x, y)
	_staff_card = Rect2(bounds.position.x + gap, y + gap * 0.4,
		bounds.size.x - gap * 2.0, staff_height - gap * 0.8)
	_staff.size = Vector2(minf(_staff_card.size.x - gap * 2.0, bounds.size.x * 0.69),
		_staff_card.size.y - gap * 0.65)
	_staff.position = _staff_card.get_center() - _staff.size * 0.5
	_fit_staff()
	_keyboard.position = Vector2(bounds.position.x + gap, y + staff_height)
	_keyboard.size = Vector2(bounds.size.x - gap * 2.0, maxf(0.0, bounds.end.y - _keyboard.position.y - gap))
	var target := clampf(bounds.size.y * 0.10, 52.0, 78.0)
	var top := bounds.position.y + gap * 0.65
	_back.position = Vector2(bounds.position.x + gap, top)
	_midi_button.position = _back.position + Vector2(target, 0.0)
	_sound.position = _midi_button.position + Vector2(target, 0.0)
	for button in [_back, _midi_button, _sound]:
		button.size = Vector2.ONE * target
	_stage.badge_height = target * 0.70
	_stage.badge_position = Vector2(bounds.end.x - gap * 1.6, top + target * 0.15)
	queue_redraw()


func _fit_staff() -> void:
	_staff.fit_notation(_staff.size.y * 0.75, _staff_steps)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#cbb19d"))
	if _staff_card.has_area():
		draw_style_box(_paper_frame, _staff_card)
		draw_texture_rect(PAPER, _staff_card.grow(-8.0), false, Color(1, 1, 1, 0.42))
