extends RefCounted

const Notes := preload("res://scripts/notes.gd")

var _pool: Array[Notes.Pitch] = []
var _configuration: Array[int] = []
var _questions: Array[Notes.Pitch] = []
var _last: Notes.Pitch


func use_questions(pool: Array[Notes.Pitch], configuration: Array[int], restart_cycle := false) -> void:
	if configuration != _configuration or restart_cycle:
		_pool = pool.duplicate()
		_configuration = configuration.duplicate()
		_questions.clear()


func next() -> Notes.Pitch:
	if _pool.is_empty():
		return null
	if _questions.is_empty():
		_fill()
	_last = _questions.pop_front()
	return _last


func _fill() -> void:
	var remaining := _pool.duplicate()
	remaining.shuffle()
	var midi_counts: Dictionary[int, int] = {}
	var letter_counts: Dictionary[int, int] = {}
	for pitch in remaining:
		midi_counts[pitch.midi] = midi_counts.get(pitch.midi, 0) + 1
		letter_counts[pitch.letter] = letter_counts.get(pitch.letter, 0) + 1

	var previous := _last
	while not remaining.is_empty():
		var forced_midi := _dominant_pitch(midi_counts, remaining.size())
		var forced_letter := _dominant_pitch(letter_counts, remaining.size())
		var index := _pick(remaining, previous, forced_midi, forced_letter)
		previous = remaining.pop_at(index)
		_questions.append(previous)
		midi_counts[previous.midi] -= 1
		letter_counts[previous.letter] -= 1


static func _dominant_pitch(counts: Dictionary[int, int], remaining: int) -> int:
	# A group occupying over half the remaining slots needs both ends to avoid repeats.
	for pitch in counts:
		if counts[pitch] * 2 > remaining:
			return pitch
	return -1


static func _pick(remaining: Array[Notes.Pitch], previous: Notes.Pitch, forced_midi: int, forced_letter: int) -> int:
	var previous_midi := previous.midi if previous != null else -1
	var previous_letter := previous.letter if previous != null else -1
	var previous_clef := int(previous.clef) if previous != null else -1
	var best := 0
	var best_rank := -1
	for index in range(remaining.size()):
		var pitch := remaining[index]
		# The exact pitch takes priority. Keep the original white-key variety where possible.
		var rank := 16 * int(pitch.midi != previous_midi) + 8 * int(pitch.midi == forced_midi)
		rank += 4 * int(pitch.letter != previous_letter) + 2 * int(pitch.letter == forced_letter)
		rank += int(pitch.clef != previous_clef)
		if rank > best_rank:
			best = index
			best_rank = rank
	return best
