extends RefCounted

const Exercises := preload("res://scripts/melody_exercises.gd")

enum Result { IGNORED, WRONG, CORRECT, COMPLETE }

var exercise: Exercises.Exercise
var completed := 0


func reset(next_exercise: Exercises.Exercise) -> void:
	exercise = next_exercise
	completed = 0


func press(midi: int) -> Result:
	if exercise == null or completed == exercise.attack_count:
		return Result.IGNORED
	var expected := exercise.notes[completed].midi
	if exercise.study == Exercises.Study.SIGN_ORDER:
		var low := Exercises.first_midi(exercise.clef)
		if midi < low or midi >= low + Exercises.KEYBOARD_SIZE or posmod(midi - expected, 12) != 0:
			return Result.WRONG
	elif midi != expected:
		return Result.WRONG
	completed += 1
	return Result.COMPLETE if completed == exercise.attack_count else Result.CORRECT
