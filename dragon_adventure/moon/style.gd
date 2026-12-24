extends RefCounted
const ATLAS := preload("res://dragon_adventure/art/moon/moon_ornament_atlas.png")
const CRESCENT := preload("res://dragon_adventure/art/moon/moon_ornament_crescent.png")
const COMET := preload("res://dragon_adventure/art/moon/moon_comet_trail.png")
# Registered bounds of the leaf tip in each already-approved held painting.
const TAILS := {
	"approach": Vector4(240,430,245,200),
	"contact": Vector4(224,445,235,210),
	"weight": Vector4(198,655,255,225),
	"seated": Vector4(50,260,98,98),
	"resting": Vector4(46,132,98,96),
	"rising": Vector4(52,221,94,98),
	"lift_head": Vector4(48,164,92,98),
	"push": Vector4(48,194,96,98),
}
static func bind(mat: ShaderMaterial, enabled: bool) -> void:
	mat.set_shader_parameter("moon",enabled)
	if enabled: mat.set_shader_parameter("sun_flank",ATLAS)

static func register_ground(mat: ShaderMaterial, key: String, landmarks: Array) -> void:
	var flower := Vector2(landmarks[2][0],landmarks[2][1])
	var radius := Vector2(landmarks[0][0],landmarks[0][1]).distance_to(Vector2(landmarks[1][0],landmarks[1][1]))*0.59
	mat.set_shader_parameter("release_flower_rect",Vector3(flower.x,flower.y,radius))
	mat.set_shader_parameter("moon_tail_rect",TAILS[key])

static func tail_root(key: String) -> Vector2:
	var box: Vector4 = TAILS[key]
	return Vector2(box.x,box.y+box.w*0.43)

static func tail_size(key: String) -> float:
	return TAILS[key].z*0.98
