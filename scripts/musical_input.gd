extends Node

const Event := preload("res://scripts/musical_event.gd")
const Chords := preload("res://scripts/chords.gd")
const MidiBridge := preload("res://scripts/midi_input.gd")

signal event_received(event: Event)
signal midi_session_changed

var _session := 0
@onready var _midi: MidiBridge = get_node("/root/MidiInput")


func _ready() -> void:
	_midi.message_received.connect(_receive_midi)
	_midi.connection_changed.connect(_connection_changed)


func touch_white_key(index: int) -> void:
	if index < 0 or index >= Chords.WHITE_PITCHES.size():
		return
	var event := _touch_event(Event.Kind.NOTE_ON)
	event.letter = index
	event.pitch_class = Chords.WHITE_PITCHES[index]
	event_received.emit(event)


func touch_pitch(note: int, kind := Event.Kind.NOTE_ON) -> void:
	if note < 0 or note > 127 or kind == Event.Kind.CONTROL_CHANGE:
		return
	var event := _touch_event(kind)
	event.set_pitch(note)
	event_received.emit(event)


func _touch_event(kind: Event.Kind) -> Event:
	var event := Event.new()
	event.source = Event.Source.TOUCH
	event.kind = kind
	event.timestamp_ns = Time.get_ticks_usec() * 1_000
	event.received_ns = event.timestamp_ns
	return event


func _connection_changed(_state: String, _id: String, _instrument: String) -> void:
	if _midi.session_id != _session:
		_session = _midi.session_id
		midi_session_changed.emit()


func _receive_midi(status: int, first: int, second: int, timestamp_ns: int, received_ns: int) -> void:
	var event := Event.new()
	event.source = Event.Source.MIDI
	event.channel = (status & 0x0F) + 1
	event.timestamp_ns = timestamp_ns
	event.received_ns = received_ns
	event.device_id = _midi.device_id
	event.session_id = _midi.session_id
	match status & 0xF0:
		0x80, 0x90:
			event.kind = Event.Kind.NOTE_ON if (status & 0xF0) == 0x90 and second > 0 else Event.Kind.NOTE_OFF
			event.set_pitch(first)
			event.velocity = second
		0xB0:
			event.kind = Event.Kind.CONTROL_CHANGE
			event.controller = first
			event.control_value = second
		_:
			return
	event_received.emit(event)
