extends Sprite2D
## Gate 4.2 holds the five supplied paintings at their original resolution.
## Only uniform scale and rigid screen translation are applied to a held key.
const ROOT := "res://dragon_adventure/forest/assets/landing/"
const LABELS := ["Airborne", "Approach", "First forepaw contact", "Weight transfer", "Seated"]
var registration: Dictionary = {}
var textures: Array[ImageTexture] = []
var available := false
var current_key := 0
var artist_origin := Vector2.ZERO

func _ready() -> void:
	centered = false
	hide()
	var path := ROOT+"registration.json"
	if not FileAccess.file_exists(path): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary: return
	registration = data
	for frame in registration["frames"]:
		var art := Image.new()
		if art.load_png_from_buffer(FileAccess.get_file_as_bytes(ROOT+"source/"+str(frame["file"]).replace(".png",".ftex"))) != OK: return
		if art == null or art.is_empty(): return
		textures.append(ImageTexture.create_from_image(art))
	available = textures.size() == LABELS.size()

func _vec(pair: Array) -> Vector2:
	return Vector2(float(pair[0]),float(pair[1]))

func duration() -> float:
	return float(registration.get("duration",1.45))

func key_time(index: int) -> float:
	return float(registration["key_times"][clampi(index,0,LABELS.size()-1)])

func key_at(time: float) -> int:
	var key := 0
	for i in range(LABELS.size()):
		if time >= key_time(i): key = i
	return key

func origin_at(time: float, key: int) -> Vector2:
	var frame: Dictionary = registration["frames"][key]
	if key >= 2:
		# The same near-forepaw support point is planted in all three
		# contact/ground poses. Never translate a held grounded sprite.
		return _vec(frame["origin"])
	# One continuous head trajectory during the airborne part. At the
	# contact boundary this reaches the head position of the planted key.
	var progress := smoothstep(0.0,float(registration["airborne_descent_end"]),time)
	var head := _vec(registration["start_head"]).lerp(_vec(registration["contact_head"]),progress)
	return head-_vec(frame["head_landmarks"][0])*float(frame["scale"])

func show_landing(time: float, canvas_origin: Vector2, factor: float) -> void:
	if not available: return
	current_key = key_at(time)
	var frame: Dictionary = registration["frames"][current_key]
	texture = textures[current_key]
	artist_origin = origin_at(time,current_key)
	position = canvas_origin+artist_origin*factor
	scale = factor*float(frame["scale"])*Vector2(float(frame["size"][0])/texture.get_width(),float(frame["size"][1])/texture.get_height())
	show()
