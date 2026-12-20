extends Button

const INK := Color("#4b5445")
const FACE := Color("#f9f0dce8")
const OUTLINE := Color("#b3aa8fbf")

enum Icon { BACK, SOUND, MIDI, PROFILE }

var symbol := Icon.BACK
var active := false


func _ready() -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, empty)
	accessibility_name = ["Вернуться", "Звук", "Подключение MIDI", "Профиль"][symbol]
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func set_active(value: bool) -> void:
	active = value
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var center := size * 0.5
	var radius := side * 0.42
	var ink := INK
	draw_circle(center, radius, FACE.darkened(0.09) if is_hovered() or button_pressed else FACE,
		true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, 48, INK if has_focus() else OUTLINE, 1.5, true)
	draw_set_transform(center, 0.0, Vector2.ONE * (side / 64.0))
	match symbol:
		Icon.BACK:
			draw_polyline(PackedVector2Array([Vector2(-1, -8), Vector2(-9, 0),
				Vector2(-1, 8)]), ink, 2.8, true)
			draw_line(Vector2(-9, 0), Vector2(10, 0), ink, 2.8, true)
		Icon.SOUND:
			draw_colored_polygon(PackedVector2Array([Vector2(-12, -4), Vector2(-7, -4),
				Vector2(-1, -9), Vector2(-1, 9), Vector2(-7, 4), Vector2(-12, 4)]), ink)
			if active:
				for radius_wave in [7.0, 12.0]:
					draw_arc(Vector2.ZERO, radius_wave, -0.75, 0.75, 14, ink, 2.0, true)
			else:
				draw_line(Vector2(4, -4), Vector2(11, 4), ink, 2.0, true)
				draw_line(Vector2(4, 4), Vector2(11, -4), ink, 2.0, true)
		Icon.MIDI:
			draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 28, ink, 1.9, true)
			for pin in [Vector2(-5, 1), Vector2(-3, -3), Vector2(0, -5), Vector2(3, -3), Vector2(5, 1)]:
				draw_circle(pin, 1.25, ink, true, -1.0, true)
			if active:
				draw_circle(Vector2(10, 8), 4.0, Color("#638b53"), true, -1.0, true)
		Icon.PROFILE:
			draw_arc(Vector2(0, -5), 4.2, 0, TAU, 24, ink, 2.0, true)
			draw_arc(Vector2(0, 9), 8.0, PI, TAU, 24, ink, 2.0, true)
