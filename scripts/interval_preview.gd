extends Control

const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const Staff := preload("res://scripts/staff.gd")
const Style := preload("res://scripts/workspace_style.gd")

var lower: Notes.Pitch
var upper: Notes.Pitch


func _ready() -> void:
	resized.connect(queue_redraw)


func set_pitches(low: Notes.Pitch, high: Notes.Pitch) -> void:
	lower = low
	upper = high
	queue_redraw()


static func example_pitches(clef: Notes.Clef, number: int) -> Array[Notes.Pitch]:
	var octave := 4 if clef == Notes.Clef.TREBLE else 3
	var distance := number - 1
	return [Notes.written_pitch(octave, 0, clef),
		Notes.written_pitch(octave + int(distance == Notes.KEY_COUNT), distance % Notes.KEY_COUNT, clef)]


func staff_space() -> float:
	return minf(size.x / 7.8, size.y / 8.0)


func staff_bottom() -> float:
	return size.y * 0.5 + 2.0 * staff_space()


func note_center(pitch: Notes.Pitch) -> Vector2:
	var space := staff_space()
	# In a second, put the upper head to the right of the lower one.
	var offset := 1.25 if pitch == upper and upper.step - lower.step == 1 else 0.0
	return Vector2(size.x * 0.5 + (1.3 + offset) * space, staff_bottom() - pitch.step * space * 0.5)


func _draw() -> void:
	var space := staff_space()
	if lower == null or space < 1.0:
		return
	var bottom := staff_bottom()
	var left := size.x * 0.5 - 3.8 * space
	var right := size.x * 0.5 + 3.8 * space
	var thickness := maxf(space * 0.075, 1.15)
	for line in range(5):
		var y := bottom - line * space
		draw_line(Vector2(left, y), Vector2(right, y), Style.MUTED, thickness, true)
	var font_size := roundi(4.0 * space)
	var treble := lower.clef == Notes.Clef.TREBLE
	var clef := "\uE050" if treble else "\uE062"
	var clef_y := bottom - (1.0 if treble else 3.0) * space
	draw_char(Finish.MUSIC_FONT, Vector2(left + space * 0.25, clef_y), clef, font_size, Style.INK)
	for pitch in [lower, upper]:
		var center := note_center(pitch)
		for step in Notes.ledger_steps(pitch.step):
			var y := bottom - step * space * 0.5
			draw_line(Vector2(center.x - 0.89 * space, y), Vector2(center.x + 0.89 * space, y),
				Style.MUTED, thickness, true)
		var origin := center - Vector2(Staff.NOTE_WIDTH * space * 0.5, 0)
		draw_char(Finish.MUSIC_FONT, origin, "\uE0A4", font_size, Style.INK)
