extends Resource

const Notes := preload("res://scripts/notes.gd")

@export var dragon_id: StringName
@export var title: String
@export var clef := Notes.Clef.TREBLE
@export var keyboard_c := 60
@export_range(1, 2) var keyboard_octaves := 1
@export var notes: Array[int] = []
@export_range(1, 999) var stars_to_unlock_next := 10
@export var obstacles: Array[int] = [0]
@export var landscape_tint := Color.WHITE
