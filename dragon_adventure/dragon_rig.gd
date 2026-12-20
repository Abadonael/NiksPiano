extends Node2D

const Art := preload("res://dragon_adventure/art.gd")
const BODY := preload("res://dragon_adventure/art/forest-dragon.png")
const WING := preload("res://dragon_adventure/art/forest-wing.png")
const BLINK := preload("res://dragon_adventure/art/forest-blink.png")
const VEINS := preload("res://dragon_adventure/art/forest-veins.png")
const FLOWERS := preload("res://dragon_adventure/art/forest-flowers.png")
const PEARL := preload("res://dragon_adventure/art/forest-pearl.png")
const LEAF := preload("res://dragon_adventure/art/leaf.png")
const BODY_SHADER := preload("res://dragon_adventure/forest_body.gdshader")
const WING_SHADER := preload("res://dragon_adventure/forest_wing.gdshader")
const FAMILY_SHADER := preload("res://dragon_adventure/family_magic.gdshader")
const ORIGIN := Vector2(165.0, 125.0)
const HINGE := Vector2(204.0, 135.0)
const FAMILY_MARKS := [
	[Vector2(0.19, 0.26), Vector2(0.59, 0.59), Vector2(0.60, 0.68)],
	[Vector2(0.27, 0.27), Vector2(0.59, 0.54), Vector2(0.53, 0.72)],
	[Vector2(0.24, 0.28), Vector2(0.62, 0.55), Vector2(0.55, 0.76)],
	[Vector2(0.18, 0.27), Vector2(0.62, 0.62), Vector2(0.57, 0.71)],
	[Vector2(0.19, 0.28), Vector2(0.57, 0.63), Vector2(0.53, 0.78)],
]

enum State { HOVER, FLY, ANNOYED, LANDING, GROUNDED, TAKEOFF }

var dragon_index := 0
var state := State.HOVER
var grounding := 0.0
var reaction := 0.0
var veins := 0.0
var flowers := 0.0
var pearl := 0.0
var _power := -1
var _time := 0.0
var _next_blink := 3.2
var _blink := 0.0
var _leaf_time := 0.0
var _wing_cycle := 0.0
var _pose: Tween
var _magic_tweens: Dictionary[StringName, Tween] = {}
var _body_material: ShaderMaterial
var _family_material: ShaderMaterial
var _wing_materials: Array[ShaderMaterial] = []
var _wings: Array[Sprite2D] = []
var _pearl: Sprite2D
var _leaf: Sprite2D


func _ready() -> void:
	if dragon_index != 0:
		var portrait := _sprite(Art.portrait(dragon_index))
		portrait.scale = Vector2.ONE * (275.0 / portrait.texture.get_width())
		_family_material = ShaderMaterial.new()
		_family_material.shader = FAMILY_SHADER
		var points: Array = FAMILY_MARKS[dragon_index - 1]
		_family_material.set_shader_parameter("wing_tip", points[0])
		_family_material.set_shader_parameter("wing_root", points[1])
		_family_material.set_shader_parameter("body_flower", points[2])
		portrait.material = _family_material
		_make_leaf()
		return
	_pearl = _sprite(PEARL, -ORIGIN)
	_make_leaf()
	for rear: bool in [true, false]:
		var wing := _sprite(WING, HINGE - ORIGIN)
		wing.offset = -HINGE
		var shader := ShaderMaterial.new()
		shader.shader = WING_SHADER
		shader.set_shader_parameter("rear", rear)
		shader.set_shader_parameter("veins", VEINS)
		wing.material = shader
		_wings.append(wing)
		_wing_materials.append(shader)
	var body := _sprite(BODY, -ORIGIN - Vector2.ONE * 30.0)
	# A padded quad leaves room for the articulated tail, head and paws.
	body.scale = Vector2(390.0 / 330.0, 314.0 / 254.0)
	_body_material = ShaderMaterial.new()
	_body_material.shader = BODY_SHADER
	_body_material.set_shader_parameter("face", BLINK)
	_body_material.set_shader_parameter("flowers", FLOWERS)
	body.material = _body_material
	_pearl.hide()


func _make_leaf() -> void:
	_leaf = _sprite(LEAF, Vector2.ZERO)
	_leaf.scale = Vector2.ONE * 0.63
	_leaf.hide()


func _sprite(texture: Texture2D, offset := Vector2.INF) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = offset == Vector2.INF
	if not sprite.centered:
		sprite.position = offset
	add_child(sprite)
	return sprite


func correct() -> void:
	if state == State.LANDING or state == State.GROUNDED:
		takeoff()
	elif state == State.ANNOYED:
		_start_pose()
		state = State.FLY
		_pose.tween_property(self, "reaction", 0.0, 0.15)
	elif state == State.HOVER:
		state = State.FLY


func wrong(errors: int) -> void:
	if state == State.LANDING or state == State.GROUNDED:
		return
	if errors >= 2:
		land()
	else:
		annoy()


func annoy() -> void:
	if state == State.LANDING or state == State.GROUNDED:
		return
	_start_pose()
	state = State.ANNOYED
	_pose.set_parallel()
	_pose.tween_property(self, "reaction", 1.0, 0.12)
	_pose.tween_property(self, "grounding", 0.0, 0.36)
	_pose.chain().tween_property(self, "reaction", 0.0, 0.23)
	_pose.chain().tween_callback(_finish_pose.bind(State.HOVER))


func land() -> void:
	if state == State.LANDING or state == State.GROUNDED:
		return
	_start_pose()
	state = State.LANDING
	_pose.set_parallel()
	_pose.tween_property(self, "reaction", 0.0, 0.17)
	_pose.tween_property(self, "grounding", 1.0, lerpf(0.30, 0.73, 1.0 - grounding))
	_pose.chain().tween_callback(_finish_pose.bind(State.GROUNDED))


func takeoff() -> void:
	if state == State.TAKEOFF:
		return
	_start_pose()
	state = State.TAKEOFF
	_pose.set_parallel()
	_pose.tween_property(self, "reaction", 0.0, 0.14)
	_pose.tween_property(self, "grounding", 0.0, lerpf(0.28, 0.70, grounding))
	_pose.chain().tween_callback(_finish_pose.bind(State.FLY))


func _start_pose() -> void:
	if _pose != null and _pose.is_running():
		_pose.kill()
	_pose = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _finish_pose(next: State) -> void:
	state = next


func show_magic(power: int, immediate := false) -> void:
	_phase(&"veins", power >= 3, _power >= 3, immediate)
	_phase(&"flowers", power >= 7, _power >= 7, immediate)
	_phase(&"pearl", power == 10, _power == 10, immediate)
	_power = power


func _phase(property: StringName, enabled: bool, was_enabled: bool, immediate: bool) -> void:
	if enabled == was_enabled and not immediate:
		return
	if _magic_tweens.has(property):
		_magic_tweens[property].kill()
		_magic_tweens.erase(property)
	if immediate:
		set(property, float(enabled))
		return
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self, NodePath(property), float(enabled), 1.1)
	_magic_tweens[property] = motion


func update_pose(delta: float, world_speed: float, view: Vector2) -> void:
	if state == State.FLY and world_speed < 0.003:
		state = State.HOVER
	elif state == State.HOVER and world_speed >= 0.003:
		state = State.FLY
	_time += delta
	_wing_cycle += delta * lerpf(4.0 + world_speed * 1.4, 2.0, grounding)
	_wing_cycle = fposmod(_wing_cycle, TAU)
	if _time >= _next_blink:
		_blink = 0.16
		_next_blink = _time + randf_range(3.9, 6.3)
	_blink = maxf(0.0, _blink - delta)
	var lift := sin(_time * 2.4) * view.y * 0.013 * (1.0 - grounding)
	scale = Vector2.ONE * minf(view.y * 0.66 / 254.0, view.x * 0.26 / 290.0)
	var planted_y := view.y * 0.942 - scale.x * (103.0 if dragon_index == 0 else 109.0)
	position = Vector2(view.x * 0.275, lerpf(view.y * 0.535, planted_y, grounding) + lift)
	rotation = lerpf(-world_speed * 0.040, 0.36 if dragon_index == 0 else 0.0, grounding)
	rotation += sin(_time * 2.4) * 0.019 * (1.0 - grounding) - reaction * 0.037
	_update_leaf(delta)
	if dragon_index != 0:
		# The other dragons use the family portraits with gentle whole-character movement.
		_family_material.set_shader_parameter("veins", veins)
		_family_material.set_shader_parameter("flowers", flowers)
		_family_material.set_shader_parameter("pearl", pearl)
		return

	var wing_strength := lerpf(0.24, 0.021, grounding)
	var fold := 0.31 * grounding
	for index in _wings.size():
		var flap := sin(_wing_cycle - 0.47 * (1 - index))
		_wings[index].rotation = flap * wing_strength - fold
		_wings[index].scale.y = 1.0 + flap * wing_strength * 0.52 - grounding * 0.12
		_wing_materials[index].set_shader_parameter("magic", veins * 0.82)
	_body_material.set_shader_parameter("tail_angle", sin(_wing_cycle - 0.9) * lerpf(0.115, 0.045, grounding))
	_body_material.set_shader_parameter("head_angle", sin(_time * 2.4 - 0.5) * 0.039 + reaction * 0.15)
	_body_material.set_shader_parameter("paw_angle", grounding * -0.24 + sin(_wing_cycle - 0.4) * 0.075 * (1.0 - grounding))
	_body_material.set_shader_parameter("grounding", grounding)
	_body_material.set_shader_parameter("blink", sin(PI * _blink / 0.16))
	_body_material.set_shader_parameter("bloom", flowers)
	_body_material.set_shader_parameter("annoyed", reaction)
	_pearl.visible = pearl > 0.005
	_pearl.modulate.a = pearl * 0.29


func _update_leaf(delta: float) -> void:
	_leaf_time = fposmod(_leaf_time + delta, 5.2) if pearl > 0.005 else 0.0
	var leaf_progress := clampf(_leaf_time / 2.2, 0.0, 1.0)
	_leaf.visible = pearl > 0.005 and _leaf_time < 2.2
	_leaf.position = -ORIGIN + Vector2(20.0 - leaf_progress * 39.0, 135.0 + leaf_progress * 46.0)
	_leaf.rotation = leaf_progress * 0.7
	_leaf.modulate.a = sin(PI * leaf_progress) * pearl * 0.67
