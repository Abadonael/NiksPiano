extends Control

const Finish := preload("res://scripts/finish.gd")
const Art := preload("res://dragon_adventure/art.gd")
const Rig := preload("res://dragon_adventure/dragon_rig.gd")
const Level := preload("res://dragon_adventure/level.gd")
const VALLEY := preload("res://dragon_adventure/art/valley.webp")
const MEADOW := preload("res://dragon_adventure/art/meadow.webp")
const SUN_VALLEY := preload("res://dragon_adventure/art/sun/sun_valley.webp")
const SUN_MEADOW := preload("res://dragon_adventure/art/sun/sun_meadow.webp")
const SUN_BACK := preload("res://dragon_adventure/art/sun/sun_gate_back.png")
const SUN_FRONT := preload("res://dragon_adventure/art/sun/sun_gate_front.png")
const MOON_VALLEY := preload("res://dragon_adventure/art/moon/moon_valley.webp")
const MOON_MEADOW := preload("res://dragon_adventure/art/moon/moon_meadow.webp")
const MOON_SKY := preload("res://dragon_adventure/art/moon/moon_sky_crescent.png")
const MOON_BACK := {0:preload("res://dragon_adventure/art/moon/moon_gate_moonstone_back.png"),2:preload("res://dragon_adventure/art/moon/moon_gate_silverwood_back.png")}
const MOON_FRONT := {0:preload("res://dragon_adventure/art/moon/moon_gate_moonstone_front.png"),2:preload("res://dragon_adventure/art/moon/moon_gate_silverwood_front.png")}
const MOON_PASSAGE_X := {0:370.0,2:402.5}
const MOON_FLOWERS := [
	preload("res://dragon_adventure/art/moon/moon_flora_bellflowers.png"),
	preload("res://dragon_adventure/art/moon/moon_flora_wildflowers.png"),
	preload("res://dragon_adventure/art/moon/moon_flora_crystals.png"),
]
const SUN_FLOWERS := [
	preload("res://dragon_adventure/art/sun/sun_flora_sunflowers.png"),
	preload("res://dragon_adventure/art/sun/sun_flora_poppies.png"),
	preload("res://dragon_adventure/art/sun/sun_flora_wildflowers.png"),
]
# Each pair is between two consecutive gates: texture, fraction of gap, width at 248px height.
const SUN_FLOWER_PAIRS := [
	[Vector3(0,0.28,156), Vector3(2,0.72,91)],
	[Vector3(1,0.32,138), Vector3(2,0.76,82)],
	[Vector3(2,0.29,103), Vector3(0,0.70,164)],
	[Vector3(1,0.36,125), Vector3(0,0.74,141)],
	[Vector3(2,0.25,85), Vector3(1,0.66,155)],
	[Vector3(0,0.34,170), Vector3(2,0.77,98)],
	[Vector3(1,0.27,145), Vector3(2,0.68,105)],
]
const FOREST_BACK := {
	0: preload("res://dragon_adventure/art/forest_gates/A2_back.png"),
	2: preload("res://dragon_adventure/art/forest_gates/B2_back.png"),
}
const FOREST_FRONT := {
	0: preload("res://dragon_adventure/art/forest_gates/A2_front.png"),
	2: preload("res://dragon_adventure/art/forest_gates/B2_front.png"),
}
const FOREST_PASSAGE_X := {0: 375.0, 2: 395.0}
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
var _front_layer: Node2D
var distance := 0.0
var speed := 0.0
var goal := 0.0
var _departing_at := -GATE_SPACING
var _gate_step := 0
var _departing_gate := 0
var _pending_advance := false
var _waiting_stars := 0
var _flights: Array[Vector3] = []
var _star_pop := 0.0
var _badge := Finish.flat(Color("#faf0dbe8"), Color("#b2a687c0"), 22, 1)

static var _foregrounds: Dictionary = {}
static var _distant_views: Dictionary = {}
var _foreground: Texture2D
var _distant: Texture2D
var _valley: Texture2D
var _sun := false
var _moon := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_sun = level.dragon_id == &"sun"
	_moon = level.dragon_id == &"moon"
	_valley = MOON_VALLEY if _moon else SUN_VALLEY if _sun else VALLEY
	var meadow := MOON_MEADOW if _moon else SUN_MEADOW if _sun else MEADOW
	var scenery := level.dragon_id if _sun or _moon else &"forest"
	if not _foregrounds.has(scenery):
		_foregrounds[scenery] = _faded_panorama(meadow, false)
		_distant_views[scenery] = _faded_panorama(_valley, true)
	_foreground = _foregrounds[scenery]
	_distant = _distant_views[scenery]
	if level.dragon_id != &"forest" and not _sun and not _moon:
		for obstacle in level.obstacles:
			Art.gate(obstacle)
	rig = Rig.new()
	rig.dragon_index = dragon_index
	add_child(rig)
	if level.dragon_id == &"forest" or _sun or _moon:
		_front_layer = Node2D.new()
		_front_layer.name = "GateForeground"
		_front_layer.draw.connect(_draw_front)
		add_child(_front_layer)


# Fade the upper panorama above the first ground-attached plants. The original
# valley underneath moves with the meadow, so no vegetation can slide in the blend.
func _faded_panorama(texture: Texture2D, distant: bool) -> ImageTexture:
	var image := texture.get_image()
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	for y in image.get_height():
		var v := float(y) / image.get_height()
		var coverage := 1.0-smoothstep(0.52,0.63,v) if distant else smoothstep(0.015,0.32,v) if _moon else smoothstep(0.06,0.58,v)
		var alpha := roundi(coverage*255.0)
		for x in image.get_width():
			pixels[(y*image.get_width()+x)*4+3] = alpha
	return ImageTexture.create_from_image(Image.create_from_data(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8,pixels))


func _process(delta: float) -> void:
	# Use small physics steps so slow frames cannot overshoot the stopping point.
	var remaining := minf(delta, 0.10)
	while remaining > 0.00001 and rig.grounding == 0.0:
		var step := minf(remaining, 1.0 / 120.0)
		_travel(step)
		remaining -= step
	# A committed crossing eases to its existing stop before descent begins.
	# No new crossing can start until the full recovery has reached flight.
	rig.update_pose(delta, speed, size, distance == goal and speed < 0.003)
	if _pending_advance and rig.can_advance():
		_pending_advance = false
		_advance_gate()
	if _waiting_stars > 0 and not _pending_advance and _gate_x(_departing_at) <= DRAGON_X:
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
	if _front_layer != null:
		_front_layer.queue_redraw()


func _travel(delta: float) -> void:
	var left := maxf(goal - distance, 0.0)
	var desired := minf(MAX_SPEED, sqrt(2.0 * BRAKING * left))
	var previous := speed
	speed = move_toward(speed, desired, (BRAKING if speed > desired else ACCELERATION) * delta)
	distance += minf(left, (previous + speed) * 0.5 * delta)


func advance(star_earned := false) -> void:
	if star_earned:
		_waiting_stars += 1
	if rig != null and not rig.can_advance():
		_pending_advance = true
		return
	_advance_gate()


func wrong(errors: int) -> void:
	if _pending_advance and _waiting_stars > 0:
		# The score is already earned even if its requested crossing is cancelled.
		_launch_stars(_waiting_stars, clampf(_gate_x(goal), 0.12, WAIT_X))
		_waiting_stars = 0
	_pending_advance = false
	rig.wrong(errors)


func _advance_gate() -> void:
	# While the next gate is still approaching, more answers share the physical crossing.
	# Travel debt stays below one gate plus the short visible approach.
	if _gate_x(goal) <= 0.69:
		_departing_at = goal
		_departing_gate = _gate_index()
		goal += GATE_SPACING
		_gate_step = (_gate_step + 1) % level.obstacles.size()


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


func _ground_scroll() -> float:
	return 0.07 + distance


func _gate_index() -> int:
	return level.obstacles[_gate_step]


func _draw() -> void:
	if size.y <= 0.0:
		return
	var panorama_width := size.x * 1.17
	# Ground positions use the same normalized displacement as _gate_x().
	var ground_scroll := _ground_scroll()
	_draw_panorama(_valley, panorama_width, 0.0, size.y, ground_scroll)
	_draw_panorama(_distant, panorama_width, 0.0, size.y, 0.07 + distance * 0.13)
	if _moon:
		var moon_width := minf(size.y*0.30,size.x*0.088)
		var extent := MOON_SKY.get_size()*moon_width/MOON_SKY.get_width()
		draw_texture_rect(MOON_SKY,Rect2(Vector2(size.x*0.70-extent.x*0.5,size.y*0.045),extent),false)
	var meadow_height := size.y * (81.0/248.0 if _moon else 0.3025 if _sun else 0.38)
	_draw_panorama(_foreground, panorama_width, size.y-meadow_height, meadow_height, ground_scroll)
	if _sun or _moon: _draw_flowers()
	_draw_gates(self)

	if rig != null:
		var center := Vector2(size.x * DRAGON_X, size.y * 0.944)
		draw_set_transform(center, 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, size.y * lerpf(0.18, 0.20, minf(rig.grounding, 1.0)),
			Color(0.28, 0.30, 0.20, lerpf(0.09, 0.22, minf(rig.grounding, 1.0))), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	if _front_layer == null:
		_draw_rewards(self)


func _draw_front() -> void:
	if size.y <= 0.0:
		return
	_draw_gates(_front_layer, true)
	_draw_rewards(_front_layer)


func _draw_gates(canvas: CanvasItem, front := false) -> void:
	var departing_x := _gate_x(_departing_at)
	if _departing_at >= 0.0 and departing_x > -0.14:
		var opacity := 0.65 * smoothstep(-0.14, 0.39, departing_x)
		var ink := Color(0.90, 0.91, 0.86, opacity)
		if _front_layer != null:
			# Keep the near pillar opaque while it is crossing the dragon.
			ink = ink.lerp(Color.WHITE, smoothstep(DRAGON_X - 0.16, DRAGON_X - 0.10, departing_x))
		var rect := _draw_gate(canvas, _departing_gate, departing_x, ink, front)
		if departing_x > 0.09 and not front:
			var mark := Vector2(rect.get_center().x, size.y * 0.27)
			var radius := size.y * 0.035
			var fade := smoothstep(0.09, 0.24, departing_x)
			canvas.draw_circle(mark, radius, Color("#f4eed7", 0.87 * fade), true, -1, true)
			canvas.draw_polyline(PackedVector2Array([mark + radius * Vector2(-0.47, 0.02),
				mark + radius * Vector2(-0.11, 0.37), mark + radius * Vector2(0.51, -0.42)]),
				Color("#6c825a", fade), maxf(1.5, radius * 0.19), true)
	var arrival := smoothstep(0.0, 0.11, DRAGON_X - departing_x) if _departing_at >= 0.0 else 1.0
	if arrival > 0.0:
		_draw_gate(canvas, _gate_index(), _gate_x(goal), Color(1.0, 1.0, 1.0, arrival), front)


func _draw_panorama(texture: Texture2D, width: float, y: float, height: float, scroll: float) -> void:
	var offset := fposmod(scroll * size.x, width * 2.0)
	var tile := floori(offset / width)
	var x := tile * width - offset
	while x < size.x:
		var mirrored := tile % 2 == 1
		draw_set_transform(Vector2(x + (width if mirrored else 0.0), y),
			0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
		draw_texture_rect(texture, Rect2(0.0, 0.0, width + 0.05, height), false, Color.WHITE if _sun or _moon else level.landscape_tint)
		x += width
		tile += 1
	draw_set_transform(Vector2.ZERO)


func _draw_flowers() -> void:
	# Index the world, not the viewport. Only completely off-screen sprites are culled.
	var first := floori((distance-WAIT_X-0.25)/GATE_SPACING)
	var last := ceili((distance-WAIT_X+1.25)/GATE_SPACING)
	for gap in range(first,last+1):
		for flower: Vector3 in SUN_FLOWER_PAIRS[posmod(gap,SUN_FLOWER_PAIRS.size())]:
			var texture: Texture2D = (MOON_FLOWERS if _moon else SUN_FLOWERS)[int(flower.x)]
			var width := clampf(flower.z*0.90,100.0,145.0) if _moon else flower.z
			var extent := texture.get_size() * (width*minf(size.y/248.0,size.x/960.0)/texture.get_width())
			var center := _gate_x((float(gap)+flower.y)*GATE_SPACING)*size.x
			var rect := Rect2(Vector2(center-extent.x*0.5,size.y*238.0/248.0-extent.y),extent)
			if rect.intersects(Rect2(Vector2.ZERO,size)):
				draw_texture_rect(texture,rect,false)


func _draw_gate(canvas: CanvasItem, index: int, x: float, ink: Color, front: bool) -> Rect2:
	var gate: Texture2D
	var rect: Rect2
	if _moon:
		gate = MOON_FRONT[index] if front else MOON_BACK[index]
		var factor := size.y*(0.300/248.0)
		var origin := Vector2(x*size.x-MOON_PASSAGE_X[index]*factor,size.y*235.0/248.0-750.0*factor)
		rect = Rect2(origin,gate.get_size()*factor)
	elif _sun:
		gate = SUN_FRONT if front else SUN_BACK
		# The narrower projection uses the same passage registration as A2.
		var factor := size.y * (0.275 / 248.0)
		var origin := Vector2(x*size.x-373.0*factor,size.y*238.0/248.0-865.0*factor)
		rect = Rect2(origin,gate.get_size()*factor)
	elif _front_layer != null:
		gate = FOREST_FRONT[index] if front else FOREST_BACK[index]
		# Shared native canvas, passage midpoint and near-foot registration.
		var factor := size.y * (0.32 / 248.0)
		var origin := Vector2(x * size.x - FOREST_PASSAGE_X[index] * factor,
			size.y * (238.0 / 248.0) - 745.0 * factor)
		rect = Rect2(origin, gate.get_size() * factor)
	else:
		gate = Art.gate(index)
		var height := size.y * 0.84
		var extent := gate.get_size() * height / gate.get_height()
		rect = Rect2(Vector2(x * size.x - extent.x * 0.5, size.y - height), extent)
	if rect.intersects(Rect2(Vector2.ZERO, size)):
		canvas.draw_texture_rect(gate, rect, false, ink)
	return rect


func _draw_rewards(canvas: CanvasItem) -> void:
	var count := str(stars)
	var font := ThemeDB.fallback_font
	var points := roundi(badge_height * 0.58)
	var text_width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var width := text_width + badge_height * 1.35
	var rect := Rect2(badge_position - Vector2(width, 0.0), Vector2(width, badge_height))
	canvas.draw_style_box(_badge, rect)
	var center := rect.position + Vector2(badge_height * 0.49, badge_height * 0.5)
	_draw_star(canvas, center, badge_height * (0.25 + 0.035 * _star_pop), 1.0)
	var baseline := rect.position + Vector2(badge_height * 0.94,
		(badge_height + font.get_ascent(points) - font.get_descent(points)) * 0.5)
	canvas.draw_string(font, baseline, count, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color("#5d5344"))

	for flight in _flights:
		var progress := clampf(flight.y / STAR_SECONDS, 0.0, 1.0)
		var start := Vector2(flight.x * size.x, size.y * 0.50)
		var bend := start.lerp(center, 0.44) - Vector2(0, size.y * 0.36)
		var t := smoothstep(0.0, 1.0, progress)
		var position_on_arc := start.lerp(bend, t).lerp(bend.lerp(center, t), t)
		var fade := smoothstep(0.0, 0.13, progress) * (1.0 - smoothstep(0.9, 1.0, progress))
		if fade > 0.0:
			_draw_star(canvas, position_on_arc, lerpf(0.24, 0.18, t) * badge_height, fade)


func _draw_star(canvas: CanvasItem, center: Vector2, radius: float, alpha: float) -> void:
	var outline := PackedVector2Array()
	for vertex in 10:
		var tip := Vector2.from_angle(-PI * 0.5 + vertex * TAU / 10.0)
		outline.append(center + tip * radius * (1.0 if vertex % 2 == 0 else 0.57))
	canvas.draw_colored_polygon(outline, Color("#f0cd76", alpha))
	outline.append(outline[0])
	canvas.draw_polyline(outline, Color("#ac874d", alpha), 1.4, true)
