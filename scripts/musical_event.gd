extends RefCounted

const Chords := preload("res://scripts/chords.gd")
const ABSENT := -1
const PITCH_NAMES := ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

enum Source { TOUCH, MIDI }
enum Kind { NOTE_ON, NOTE_OFF, CONTROL_CHANGE }

var source: Source
var kind: Kind
var midi_note := ABSENT
var pitch_class := ABSENT
# Diatonic letter index in C–D–E–F–G–A–B order.
var letter := ABSENT
var velocity := ABSENT
var controller := ABSENT
var control_value := ABSENT
var channel := ABSENT
var timestamp_ns: int
var received_ns: int
var device_id := ""
var session_id := 0


func _init(number := ABSENT) -> void:
	if number >= 0 and number <= 127:
		set_pitch(number)


func set_pitch(number: int) -> void:
	midi_note = number
	pitch_class = number % Chords.PITCH_CLASSES
	letter = Chords.WHITE_PITCHES.find(pitch_class)


static func pitch_name(note: int) -> String:
	@warning_ignore("integer_division")
	return "%s%d" % [PITCH_NAMES[note % Chords.PITCH_CLASSES], note / Chords.PITCH_CLASSES - 1]
