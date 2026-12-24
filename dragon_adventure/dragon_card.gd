extends Button

const Finish := preload("res://scripts/finish.gd")
const Level := preload("res://dragon_adventure/level.gd")
const Notes := preload("res://scripts/notes.gd")
const Art := preload("res://dragon_adventure/art.gd")
const Family := preload("res://dragon_adventure/family.gd")
const Grey := preload("res://dragon_adventure/reserved_card.gdshader")
const VALLEY := preload("res://dragon_adventure/art/valley.webp")
const MOON_VALLEY := preload("res://dragon_adventure/art/moon/moon_valley.webp")
const SUN_VALLEY := preload("res://dragon_adventure/art/sun/sun_valley.webp")
const MUSIC_FONT := preload("res://assets/Bravura.otf")
const INK := Color("#4b5445")

var level: Level
var dragon_index := 0
var stars := 0
var selected := false
var _portrait: Texture2D


func _ready() -> void:
	_portrait = Art.portrait(dragon_index)
	if not Family.is_released(dragon_index):
		var grey := ShaderMaterial.new()
		grey.shader = Grey
		material = grey
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, empty)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if not disabled else CURSOR_ARROW
	accessibility_name = "%s, ★ %d, %d нот" % [level.title, stars, level.notes.size()]
	for changed: Signal in [resized, mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		changed.connect(queue_redraw)


func _draw() -> void:
	var rim := Color("#80976b") if selected else Color("#bcaa8f")
	var highlight := has_focus() or (is_hovered() and not disabled)
	var edge := 4 if highlight or selected else 2
	draw_style_box(Finish.flat(Color("#faf0dc"), rim, 16, edge), Rect2(Vector2.ZERO, size))
	var picture := Rect2(Vector2(8, 8), Vector2(size.x - 16, size.y * 0.79 - 8))
	if level.dragon_id in [&"sun",&"moon"]:
		var scenery := MOON_VALLEY if level.dragon_id == &"moon" else SUN_VALLEY
		draw_texture_rect_region(scenery,picture,Rect2(580,50,1000,620))
	else:
		draw_texture_rect_region(VALLEY, picture,
			Rect2(190.0 + dragon_index * 155.0, 100, 730, 440), level.landscape_tint.lerp(Color.WHITE, 0.12))
	draw_rect(picture, Color("#f8ecd5") * Color(1, 1, 1, 0.15 if not disabled else 0.35))
	var factor := minf(picture.size.y * 0.94 / _portrait.get_height(), picture.size.x * 0.94 / _portrait.get_width())
	var extent := _portrait.get_size() * factor
	draw_texture_rect(_portrait, Rect2(picture.get_center() - extent * 0.5, extent), false,
		Color.WHITE if not disabled else Color("#e8e4d6e5"))

	var font := ThemeDB.fallback_font
	var points := roundi(clampf(size.y * 0.105, 18, 30))
	var baseline := size.y * 0.92
	draw_string(font, Vector2(18, baseline), level.title, HORIZONTAL_ALIGNMENT_LEFT, -1, points, INK)
	var digits := str(level.notes.size())
	var right := size.x - 17.0 - font.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	draw_string(font, Vector2(right, baseline), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, points, INK)
	var bass := level.clef == Notes.Clef.BASS
	draw_string(MUSIC_FONT, Vector2(right - points * 1.15, baseline - (points * 0.55 if bass else points * 0.31)),
		"\uE062" if bass else "\uE050", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(points * 1.4), INK)

	var badge_points := roundi(points * 0.80)
	var count := str(stars)
	var badge_width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_points).x + badge_points * 2.3
	var badge := Rect2(15, 14, badge_width, badge_points * 1.5)
	draw_style_box(Finish.flat(Color("#fbf2dfeb"), Color("#c2b18e"), 12, 1), badge)
	draw_string(font, badge.position + Vector2(badge_points * 0.41, badge_points * 1.10), "★",
		HORIZONTAL_ALIGNMENT_LEFT, -1, badge_points, Color("#a87d34"))
	draw_string(font, badge.position + Vector2(badge_points * 1.61, badge_points * 1.10), count,
		HORIZONTAL_ALIGNMENT_LEFT, -1, badge_points, INK)
	if disabled:
		_draw_lock(Vector2(size.x - 29.0, badge.get_center().y))


func _draw_lock(center: Vector2) -> void:
	draw_circle(center, 16, Color("#f9efdced"), true, -1.0, true)
	draw_arc(center - Vector2(0, 2), 5, PI, TAU, 15, INK, 1.8, true)
	draw_style_box(Finish.flat(INK, Color.TRANSPARENT, 2),
		Rect2(center - Vector2(7, 2), Vector2(14, 10)))
	draw_circle(center + Vector2(0, 2.5), 1.2, Color("#f9efdc"), true, -1.0, true)
