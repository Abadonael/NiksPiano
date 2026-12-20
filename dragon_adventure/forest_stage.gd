extends Control

const Finish := preload("res://scripts/finish.gd")
const Art := preload("res://dragon_adventure/art.gd")
const Rig := preload("res://dragon_adventure/dragon_rig.gd")
const Level := preload("res://dragon_adventure/level.gd")
const VALLEY := preload("res://dragon_adventure/art/valley.webp")
const MEADOW := preload("res://dragon_adventure/art/meadow.webp")
const WAIT_X := 0.53
const DRAGON_X := 0.275
const GATE_SPACING := 0.685
const MAX_SPEED := 0.70
const ACCELERATION := 1.65
const BRAKING := 1.15
const STAR_SECONDS := 0.90
const MAX_STAR_FLIGHTS := 6

var level: Level
var dragon_index := 0
var stars := 0
var badge_position := Vector2.ZERO
var badge_height := 54.0
var rig: Rig
var distance := 0.0
var speed := 0.0
var goal := 0.0
var _departing_at := -GATE_SPACING
var _gate_step := 0
var _departing_gate := 0
var _waiting_stars := 0
var _flights: Array[Vector3] = []
var _star_pop := 0.0
var _badge := Finish.flat(Color("#faf0dbe8"), Color("#b2a687c0"), 22, 1)

static var _foreground: Texture2D


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	if _foreground == null:
		var meadow := MEADOW.get_image()
		meadow.convert(Image.FORMAT_RGBA8)
		var pixels := meadow.get_data()
		for y in meadow.get_height():
			var alpha := roundi(smoothstep(0.06, 0.58, float(y) / meadow.get_height()) * 255.0)
			for x in meadow.get_width():
				pixels[(y * meadow.get_width() + x) * 4 + 3] = alpha
		_foreground = ImageTexture.create_from_image(
			Image.create_from_data(meadow.get_width(), meadow.get_height(), false, Image.FORMAT_RGBA8, pixels))
	for obstacle in level.obstacles:
		Art.gate(obstacle)
	rig = Rig.new()
	rig.dragon_index = dragon_index
	add_child(rig)


func _process(delta: float) -> void:
	# Use small physics steps so slow frames cannot overshoot the stopping point.
	var remaining := minf(delta, 0.10)
	while remaining > 0.00001:
		var step := minf(remaining, 1.0 / 120.0)
		_travel(step)
		remaining -= step
	rig.update_pose(delta, speed, size)
	if _waiting_stars > 0 and _gate_x(_departing_at) <= DRAGON_X:
		_launch_stars(_waiting_stars, clampf(_gate_x(_departing_at), 0.12, DRAGON_X))
		_waiting_stars = 0
	_star_pop = move_toward(_star_pop, 0.0, delta * 3.2)
	for index in range(_flights.size() - 1, -1, -1):
		_flights[index].y += delta
		if _flights[index].y >= STAR_SECONDS:
			stars += int(_flights[index].z)
			_star_pop = 1.0
			_flights.remove_at(index)
	queue_redraw()


func _travel(delta: float) -> void:
	var left := maxf(goal - distance, 0.0)
	var desired := minf(MAX_SPEED, sqrt(2.0 * BRAKING * left))
	var previous := speed
	speed = move_toward(speed, desired, (BRAKING if speed > desired else ACCELERATION) * delta)
	distance += minf(left, (previous + speed) * 0.5 * delta)


func advance(star_earned := false) -> void:
	# While the next gate is still approaching, more answers share the physical crossing.
	# Travel debt stays below one gate plus the short visible approach.
	if _gate_x(goal) <= 0.69:
		_departing_at = goal
		_departing_gate = _gate_index()
		goal += GATE_SPACING
		_gate_step = (_gate_step + 1) % level.obstacles.size()
	if star_earned:
		_waiting_stars += 1


func reward_preview() -> void:
	_launch_stars(1, clampf(_gate_x(_departing_at), 0.12, DRAGON_X) if _departing_at >= 0.0 else WAIT_X)


func reset_stars(count: int) -> void:
	_waiting_stars = 0
	_flights.clear()
	stars = count
	_star_pop = 0.0


func _launch_stars(count: int, from_x: float) -> void:
	if _flights.size() >= MAX_STAR_FLIGHTS:
		_flights[-1].z += count
	else:
		_flights.append(Vector3(from_x, 0.0, count))


func _gate_x(at: float) -> float:
	return WAIT_X + at - distance


func _gate_index() -> int:
	return level.obstacles[_gate_step]


func _draw() -> void:
	if size.y <= 0.0:
		return
	var panorama_width := size.x * 1.17
	_draw_panorama(VALLEY, panorama_width, 0.0, size.y, 0.07 + distance * 0.13)
	_draw_panorama(_foreground, panorama_width, size.y * 0.62, size.y * 0.38, 0.07 + distance * 0.50)

	var departing_x := _gate_x(_departing_at)
	if _departing_at >= 0.0 and departing_x > -0.14:
		var opacity := 0.65 * smoothstep(-0.14, 0.39, departing_x)
		var rect := _draw_gate(_departing_gate, departing_x, Color(0.90, 0.91, 0.86, opacity))
		if departing_x > 0.09:
			var mark := Vector2(rect.get_center().x, size.y * 0.27)
			var radius := size.y * 0.035
			var fade := smoothstep(0.09, 0.24, departing_x)
			draw_circle(mark, radius, Color("#f4eed7", 0.87 * fade), true, -1, true)
			draw_polyline(PackedVector2Array([mark + radius * Vector2(-0.47, 0.02),
				mark + radius * Vector2(-0.11, 0.37), mark + radius * Vector2(0.51, -0.42)]),
				Color("#6c825a", fade), maxf(1.5, radius * 0.19), true)
	var arrival := smoothstep(0.0, 0.11, DRAGON_X - departing_x) if _departing_at >= 0.0 else 1.0
	if arrival > 0.0:
		_draw_gate(_gate_index(), _gate_x(goal), Color(1.0, 1.0, 1.0, arrival))

	if rig != null:
		var center := Vector2(size.x * DRAGON_X, size.y * 0.944)
		draw_set_transform(center, 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, size.y * lerpf(0.18, 0.20, rig.grounding),
			Color(0.28, 0.30, 0.20, lerpf(0.09, 0.22, rig.grounding)), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)

	_draw_rewards()


func _draw_panorama(texture: Texture2D, width: float, y: float, height: float, scroll: float) -> void:
	var offset := fposmod(scroll * size.x, width * 2.0)
	var tile := floori(offset / width)
	var x := tile * width - offset
	while x < size.x:
		var mirrored := tile % 2 == 1
		draw_set_transform(Vector2(x + (width if mirrored else 0.0), y),
			0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
		draw_texture_rect(texture, Rect2(0.0, 0.0, width + 0.05, height), false, level.landscape_tint)
		x += width
		tile += 1
	draw_set_transform(Vector2.ZERO)


func _draw_gate(index: int, x: float, ink: Color) -> Rect2:
	var gate := Art.gate(index)
	var height := size.y * 0.84
	var extent := gate.get_size() * height / gate.get_height()
	var rect := Rect2(Vector2(x * size.x - extent.x * 0.5, size.y - height), extent)
	if rect.intersects(Rect2(Vector2.ZERO, size)):
		draw_texture_rect(gate, rect, false, ink)
	return rect


func _draw_rewards() -> void:
	var count := str(stars)
	var font := ThemeDB.fallback_font
	var points := roundi(badge_height * 0.58)
	var text_width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var width := text_width + badge_height * 1.35
	var rect := Rect2(badge_position - Vector2(width, 0.0), Vector2(width, badge_height))
	draw_style_box(_badge, rect)
	var center := rect.position + Vector2(badge_height * 0.49, badge_height * 0.5)
	_draw_star(center, badge_height * (0.25 + 0.035 * _star_pop), 1.0)
	var baseline := rect.position + Vector2(badge_height * 0.94,
		(badge_height + font.get_ascent(points) - font.get_descent(points)) * 0.5)
	draw_string(font, baseline, count, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color("#5d5344"))

	for flight in _flights:
		var progress := clampf(flight.y / STAR_SECONDS, 0.0, 1.0)
		var start := Vector2(flight.x * size.x, size.y * 0.50)
		var bend := start.lerp(center, 0.44) - Vector2(0, size.y * 0.36)
		var t := smoothstep(0.0, 1.0, progress)
		var position_on_arc := start.lerp(bend, t).lerp(bend.lerp(center, t), t)
		var fade := smoothstep(0.0, 0.13, progress) * (1.0 - smoothstep(0.9, 1.0, progress))
		if fade > 0.0:
			_draw_star(position_on_arc, lerpf(0.24, 0.18, t) * badge_height, fade)


func _draw_star(center: Vector2, radius: float, alpha: float) -> void:
	var outline := PackedVector2Array()
	for vertex in 10:
		var tip := Vector2.from_angle(-PI * 0.5 + vertex * TAU / 10.0)
		outline.append(center + tip * radius * (1.0 if vertex % 2 == 0 else 0.57))
	draw_colored_polygon(outline, Color("#f0cd76", alpha))
	outline.append(outline[0])
	draw_polyline(outline, Color("#ac874d", alpha), 1.4, true)
