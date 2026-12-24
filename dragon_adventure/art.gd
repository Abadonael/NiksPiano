extends RefCounted

const FAMILY := preload("res://dragon_adventure/art/family-sheet.webp")
const OBSTACLES := preload("res://dragon_adventure/art/obstacle-sheet.png")
const STONE := preload("res://dragon_adventure/art/stone-arch.png")
const SUN_PORTRAIT := preload("res://dragon_adventure/art/sun/sun_portrait.png")
const MOON_PORTRAIT := preload("res://dragon_adventure/art/moon/moon_portrait.png")
const FAMILY_REGIONS := [
	Rect2i(1, 0, 263, 219), Rect2i(263, 0, 249, 219), Rect2i(512, 0, 266, 219),
	Rect2i(1, 239, 254, 228), Rect2i(255, 239, 244, 228), Rect2i(499, 239, 279, 228),
]
const GATE_REGIONS := [
	Rect2i(), Rect2i(345, 16, 262, 258), Rect2i(878, 17, 308, 257),
	Rect2i(608, 17, 271, 256), Rect2i(1184, 5, 253, 269),
]

static var _portraits: Dictionary[int, Texture2D] = {}
static var _gates: Dictionary[int, Texture2D] = {}


static func portrait(index: int) -> Texture2D:
	if not _portraits.has(index):
		# Released dragons use their registered seated paintings for selection.
		if index == 1: _portraits[index] = SUN_PORTRAIT
		elif index == 4: _portraits[index] = MOON_PORTRAIT
		elif index == 0:
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(
				"res://dragon_adventure/forest/assets/landing/source/05_seated_approved.ftex")) == OK:
				_portraits[index] = ImageTexture.create_from_image(image)
		if not _portraits.has(index):
			_portraits[index] = _cutout(FAMILY, FAMILY_REGIONS[index])
	return _portraits[index]


static func gate(index: int) -> Texture2D:
	if index == 0:
		return STONE
	if not _gates.has(index):
		_gates[index] = _cutout(OBSTACLES, GATE_REGIONS[index])
	return _gates[index]


static func _cutout(sheet: Texture2D, region: Rect2i) -> ImageTexture:
	var art := sheet.get_image().get_region(region)
	art.convert(Image.FORMAT_RGBA8)
	# The approved sheets have warm paper. Keep the watercolor pigment and feather paper-colored edges.
	for y in region.size.y:
		for x in region.size.x:
			var pixel := art.get_pixel(x, y)
			var paper_distance := maxf(maxf(0.98 - pixel.r, 0.924 - pixel.g), (pixel.b - 0.85) * 1.1)
			pixel.a = smoothstep(0.047, 0.089, paper_distance)
			art.set_pixel(x, y, pixel)
	return ImageTexture.create_from_image(art)
