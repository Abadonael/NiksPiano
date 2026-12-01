extends RefCounted

const Exercises := preload("res://scripts/melody_exercises.gd")

enum Result { IGNORED, WRONG, CORRECT, COMPLETE }

var exercise: Exercises.Exercise
var completed := 0


func reset(next_exercise: Exercises.Exercise) -> void:
	exercise = next_exercise
	completed = 0


func press(midi: int, held: Array[int] = []) -> Result:
	if exercise == null or completed == exercise.attack_count:
		return Result.IGNORED
	if exercise.kind == Exercises.Kind.INTERVAL:
		var lower := exercise.notes[0].midi
		var upper := exercise.notes[1].midi
		if midi != lower and midi != upper:
			return Result.WRONG
		if lower in held and upper in held:
			completed = 1
			return Result.COMPLETE
		return Result.CORRECT
	var expected := exercise.notes[completed].midi
	if exercise.study == Exercises.Study.SIGN_ORDER:
		var low := Exercises.first_midi(exercise.clef)
		if midi < low or midi >= low + Exercises.KEYBOARD_SIZE or posmod(midi - expected, 12) != 0:
			return Result.WRONG
	elif midi != expected:
		return Result.WRONG
	completed += 1
	return Result.COMPLETE if completed == exercise.attack_count else Result.CORRECT
