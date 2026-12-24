extends RefCounted

const FLANK := preload("res://dragon_adventure/art/sun/sun_ornament_flank.png")
const FOREHEAD := preload("res://dragon_adventure/art/sun/sun_ornament_forehead.png")
const WING := preload("res://dragon_adventure/art/sun/sun_ornament_wing.png")

# Interior of the visible folded wing in each existing registered painting.
const GROUND_WINGS := {
	"approach": Vector4(715, 350, 310, 170),
	"contact": Vector4(735, 475, 280, 130),
	"weight": Vector4(605, 640, 280, 112),
	"seated": Vector4(195, 205, 124, 66),
	"resting": Vector4(205, 130, 140, 62),
	"rising": Vector4(215, 192, 132, 52),
	"lift_head": Vector4(185, 153, 114, 40),
	"push": Vector4(150, 108, 146, 86),
}

static func bind(material: ShaderMaterial, enabled: bool) -> void:
	material.set_shader_parameter("sun", enabled)
	if enabled:
		material.set_shader_parameter("sun_flank", FLANK)
		material.set_shader_parameter("sun_forehead", FOREHEAD)
		material.set_shader_parameter("sun_wing", WING)


static func register_ground(material: ShaderMaterial, key: String, landmarks: Array, anchor: Array) -> void:
	var near_eye := Vector2(landmarks[0][0], landmarks[0][1])
	var far_eye := Vector2(landmarks[1][0], landmarks[1][1])
	var brow := Vector2(landmarks[2][0], landmarks[2][1])
	var forehead := near_eye.lerp(far_eye, 0.43) + (brow-near_eye)*0.46
	var width := near_eye.distance_to(far_eye)*0.58
	material.set_shader_parameter("sun_forehead_rect", Vector3(forehead.x, forehead.y, width))
	material.set_shader_parameter("sun_flank_rect", Vector3(anchor[0], anchor[1], anchor[2]*5.0))
	material.set_shader_parameter("sun_wing_rect", GROUND_WINGS[key])
