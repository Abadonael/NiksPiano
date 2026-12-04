extends RefCounted

const Event := preload("res://scripts/musical_event.gd")
const AnswerPolicy := preload("res://scripts/answer_policy.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")

enum Result { IGNORED, WRONG, CORRECT, COMPLETE }

var exercise: Exercises.Exercise
var completed := 0


func reset(next_exercise: Exercises.Exercise) -> void:
	exercise = next_exercise
	completed = 0


func press(midi: int) -> Result:
	return press_event(Event.new(midi))


func press_event(event: Event) -> Result:
	if exercise == null or completed == exercise.attack_count:
		return Result.IGNORED
	var expected := exercise.notes[completed].midi
	if exercise.study == Exercises.Study.SIGN_ORDER:
		var low := Exercises.first_midi(exercise.clef)
		if (event.source == Event.Source.TOUCH and (event.midi_note < low or event.midi_note >= low + Exercises.KEYBOARD_SIZE)
				or not AnswerPolicy.same_pitch_class(event, expected)):
			return Result.WRONG
	elif not AnswerPolicy.exact_pitch(event, expected):
		return Result.WRONG
	completed += 1
	return Result.COMPLETE if completed == exercise.attack_count else Result.CORRECT
