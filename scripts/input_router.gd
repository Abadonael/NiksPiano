extends Node

const Event := preload("res://scripts/musical_event.gd")
const InputService := preload("res://scripts/musical_input.gd")
const MidiBridge := preload("res://scripts/midi_input.gd")

var _exercise: Control
var _handler: Callable
var _source := Event.Source.TOUCH
var _kinds: Array[Event.Kind] = []
var _held: Dictionary[Vector2i, bool] = {}
var _midi_since_ns := 0
var _suspended := false
@onready var _midi: MidiBridge = get_node("/root/MidiInput")


func _ready() -> void:
	var input: InputService = get_node("/root/MusicalInput")
	input.event_received.connect(_route)
	input.midi_session_changed.connect(func() -> void: _held.clear())


func activate(exercise: Control, handler: Callable, source: Event.Source, kinds: Array[Event.Kind]) -> void:
	_exercise = exercise
	_handler = handler
	_source = source
	_kinds = kinds.duplicate()
	arm_question(exercise)


func set_source(exercise: Control, source: Event.Source) -> void:
	if _exercise == exercise and _source != source:
		_source = source
		arm_question(exercise)


func deactivate(exercise: Control) -> void:
	if _exercise == exercise:
		_exercise = null
		_handler = Callable()
		_kinds.clear()


func arm_question(exercise: Control) -> void:
	if _exercise == exercise and _source == Event.Source.MIDI:
		_midi_since_ns = _midi.monotonic_time_ns()


func set_suspended(suspended: bool) -> void:
	_suspended = suspended
	if not suspended and is_instance_valid(_exercise):
		arm_question(_exercise)


func _route(event: Event) -> void:
	if event.source == Event.Source.MIDI:
		if event.session_id == 0 or event.session_id != _midi.session_id or not _midi.is_device_connected():
			return
		var key := Vector2i(event.channel, event.midi_note)
		if event.kind == Event.Kind.NOTE_ON:
			if _held.has(key):
				return
			_held[key] = true
		elif event.kind == Event.Kind.NOTE_OFF:
			_held.erase(key)
		# Ignore callbacks captured before the current question, even if delivered later.
		if event.received_ns < _midi_since_ns:
			return
	if (_suspended or event.source != _source or event.kind not in _kinds
			or not is_instance_valid(_exercise) or not _exercise.is_visible_in_tree()
			or not _handler.is_valid()):
		return
	_handler.call(event)
