extends RefCounted

const Event := preload("res://scripts/musical_event.gd")
const Chords := preload("res://scripts/chords.gd")


static func natural_note(event: Event, letter: int) -> bool:
	return letter >= 0 and letter < Chords.WHITE_PITCHES.size() and event.letter == letter


static func exact_pitch(event: Event, midi: int) -> bool:
	return midi >= 0 and midi <= 127 and event.midi_note == midi


static func same_pitch_class(event: Event, midi: int) -> bool:
	return midi >= 0 and midi <= 127 and event.pitch_class == midi % Chords.PITCH_CLASSES


static func pitch_class_member(event: Event, expected: Array[int]) -> bool:
	return event.pitch_class != Event.ABSENT and event.pitch_class in expected


static func pitch_class_set(notes: Array[Event], expected: Array[int]) -> bool:
	var actual: Dictionary[int, bool] = {}
	for note in notes:
		if not pitch_class_member(note, expected):
			return false
		actual[note.pitch_class] = true
	for pitch_class in expected:
		if not actual.has(pitch_class):
			return false
	return true


static func ordered_pitches(notes: Array[Event], expected: Array[int]) -> bool:
	if notes.size() != expected.size():
		return false
	for index in range(notes.size()):
		if not exact_pitch(notes[index], expected[index]):
			return false
	return true


static func unordered_pitches(notes: Array[Event], expected: Array[int]) -> bool:
	if notes.size() != expected.size():
		return false
	var remaining := expected.duplicate()
	for note in notes:
		if note.midi_note == Event.ABSENT or note.midi_note not in remaining:
			return false
		remaining.erase(note.midi_note)
	return true
