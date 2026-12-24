extends Sprite2D
## Held original watercolor paintings, using the existing Gate 4.2 registration.
const ROOT := "res://dragon_adventure/forest/assets/lifecycle/"
const V3 := "res://dragon_adventure/forest/assets/layers/"
const SURFACE := preload("layered_magic.gdshader")
const SunStyle := preload("res://dragon_adventure/sun/style.gd")
const MoonStyle := preload("res://dragon_adventure/moon/style.gd")
var sun := false
var moon := false
var tail: Sprite2D
var tail_position := Vector2.ZERO
const AIR_KEY := "airborne"
const AIR_PHASE := 12.0/48.0
const HOVER_PHASE := 17.0/48.0
const AIR_KEYS := ["airborne", "approach", "contact", "weight", "seated"]
const LENGTHS := {"Flight":68.0/48.0,"Hover":100.0/48.0,"Landing":1.45,"Seated":0.8,"Lying down":0.94,"Resting":1.2,"Rising":1.08,"Takeoff":1.15,"Annoyed":100.0/48.0}
const SEQUENCE := ["Flight","Hover","Landing","Seated","Lying down","Resting","Rising","Seated","Takeoff","Flight"]
const KEYS := {
	"Lying down": [[0.0,"seated"],[0.16,"rising"],[0.39,"lift_head"],[0.72,"resting"]],
	"Rising": [[0.0,"resting"],[0.20,"lift_head"],[0.53,"rising"],[0.90,"seated"]],
	"Takeoff": [[0.0,"seated"],[0.20,"weight"],[0.46,"contact"],[0.56,"push"],[0.92,"airborne"]],
}
var landing: Sprite2D
var registration: Dictionary = {}
var ornaments: Dictionary = {}
var pictures: Dictionary = {}
var materials: Dictionary = {}
var available := false
var current_key := ""
var artist_origin := Vector2.ZERO
var artist_scale := 1.0

func _ready() -> void:
	centered = false
	if moon:
		tail = Sprite2D.new()
		tail.texture = MoonStyle.CRESCENT
		add_child(tail)
	hide()
	registration = _read(ROOT+"registration.json")
	ornaments = _read("res://dragon_adventure/forest/assets/ornament_anchors.json")
	ornaments.merge(_read(ROOT+"overlay_anchors.json"),true)

func bind_landing(value: Sprite2D) -> void:
	landing = value
	available = landing.available and registration.size() == 4
	for key in registration:
		available = available and FileAccess.file_exists(V3+str(registration[key]["file"]).replace(".png",".ftex"))
	for key in ["approach","contact","weight"]:
		for i in range(1,4):
			available = available and FileAccess.file_exists(ROOT+"overlays/%s_%d.ftex" % [key,i])

func prepare() -> void:
	for key in ["approach","contact","weight","seated","rising","lift_head","resting","push"]:
		var frame := frame_for(key)
		var index := AIR_KEYS.find(key)
		var art: Texture2D = landing.textures[index] if index >= 0 else _texture(V3+str(frame["file"]))
		var size := _vec(frame["size"]) if index >= 0 else Vector2(art.get_size())
		_material(key,size)

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func _vec(pair: Array) -> Vector2:
	return Vector2(float(pair[0]),float(pair[1]))

func duration(mode: String) -> float:
	if mode == "Sequence":
		var total := 0.0
		for stage in SEQUENCE: total += float(LENGTHS[stage])
		return total
	return float(LENGTHS[mode])

func stage_at(time: float) -> Dictionary:
	var local := time
	for stage in SEQUENCE:
		var seconds := duration(stage)
		if local < seconds: return {"mode":stage,"time":local}
		local -= seconds
	return {"mode":"Flight","time":duration("Flight")}

func key_at(mode: String, time: float) -> String:
	if mode == "Landing": return AIR_KEYS[landing.key_at(time)]
	if mode == "Seated": return "seated"
	if mode == "Resting": return "resting"
	var key: String = KEYS[mode][0][1]
	for entry in KEYS[mode]:
		if time >= float(entry[0]): key = entry[1]
	return key

func frame_for(key: String) -> Dictionary:
	var landing_index := AIR_KEYS.find(key)
	if landing_index >= 0: return landing.registration["frames"][landing_index]
	return registration[key]

func origin_for(mode: String, time: float, key: String) -> Vector2:
	if mode == "Landing": return landing.origin_at(time,AIR_KEYS.find(key))
	var frame := frame_for(key)
	if key == "push":
		# The extended trailing paw has just released. A fast rigid ascent carries
		# the painted body into the exact approved airborne head position.
		var start := _vec(frame["origin"])
		var head_delta := _vec(landing.registration["start_head"])-(_vec(frame["head"])*float(frame["scale"])+start)
		return start+head_delta*(1.0-pow(1.0-clampf((time-0.56)/0.36,0.0,1.0),2.0))
	return _vec(frame["origin"])

func _texture(path: String) -> ImageTexture:
	if not pictures.has(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path.replace(".png",".ftex"))) != OK: return null
		if image == null or image.is_empty(): return null
		pictures[path] = ImageTexture.create_from_image(image)
	return pictures[path]

func _material(key: String, size: Vector2) -> ShaderMaterial:
	if materials.has(key): return materials[key]
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("artist_size",size)
	SunStyle.bind(mat,sun)
	MoonStyle.bind(mat,moon)
	if sun or moon:
		MoonStyle.register_ground(mat,key,frame_for(key)["head_landmarks"])
		SunStyle.register_ground(mat,key,frame_for(key)["head_landmarks"],ornaments[key]["full"][0])
	# Only the existing botanical material branch is active. No UV or body motion.
	var layers := ROOT+"overlays/" if key in ["approach","contact","weight"] else V3
	for i in 3:
		mat.set_shader_parameter(["awakening","bloom","full_bloom"][i],_texture(layers+key+"_%d.png" % (i+1)))
	if ornaments.has(key):
		for group in ["bloom","full"]:
			var coords := PackedVector3Array()
			for point in ornaments[key][group]: coords.append(Vector3(point[0],point[1],point[2]))
			while coords.size() < 4: coords.append(Vector3.ZERO)
			mat.set_shader_parameter("bloom_flowers" if group == "bloom" else "final_flowers",coords)
	materials[key] = mat
	return mat

func show_paint(mode: String, time: float, canvas_origin: Vector2, factor: float, magic: float) -> void:
	if not available: return
	current_key = key_at(mode,time)
	var frame := frame_for(current_key)
	var index := AIR_KEYS.find(current_key)
	texture = landing.textures[index] if index >= 0 else _texture(V3+str(frame["file"]))
	artist_scale = float(frame["scale"])
	artist_origin = origin_for(mode,time,current_key)
	position = canvas_origin+artist_origin*factor
	var source_size := Vector2(texture.get_size())
	if index >= 0: source_size = _vec(frame["size"])
	scale = Vector2.ONE*factor*artist_scale*source_size/Vector2(texture.get_size())
	if current_key == AIR_KEY or (magic <= 0.0 and not sun and not moon):
		material = null
	else:
		material = _material(current_key,source_size)
		(material as ShaderMaterial).set_shader_parameter("magic",magic)
		if sun or moon: (material as ShaderMaterial).set_shader_parameter("skin_texture",texture)
	if moon:
		tail.visible = current_key != AIR_KEY
		if tail.visible:
			var extent := MoonStyle.tail_size(current_key)
			var conversion := Vector2(texture.get_size())/source_size
			var root := MoonStyle.tail_root(current_key)
			tail_position = position+root*conversion*scale
			tail.position = (root+Vector2(0,-extent*0.18))*conversion
			tail.scale = conversion*extent/tail.texture.get_width()
	show()
