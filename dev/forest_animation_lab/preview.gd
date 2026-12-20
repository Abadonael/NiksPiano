extends Node2D
## Art-only preview, no round, flight scene, profile, MIDI, or persistence.
const Rig := preload("res://dragon_adventure/dragon_rig.gd")
const BODY_BASE := preload("res://dragon_adventure/forest_body.gdshader")
const WING_BASE := preload("res://dragon_adventure/forest_wing.gdshader")
const BODY_CANDIDATE := preload("res://dev/forest_animation_lab/candidate_body.gdshader")
const WING_CANDIDATE := preload("res://dev/forest_animation_lab/candidate_wing.gdshader")
const VALLEY := preload("res://dragon_adventure/art/valley.webp")
const MEADOW := preload("res://dragon_adventure/art/meadow.webp")
const GATE := preload("res://dragon_adventure/art/stone-arch.png")
const LEAF := preload("res://dragon_adventure/art/leaf.png")
const DURATION := {"Hover": 2.8, "Flight": 2.8, "Annoyed": 0.8, "Landing": 1.3, "Grounded": 2.8, "Takeoff": 1.1, "Sequence": 11.6}
var rig: Rig
var mode := "Hover"
var clock := 0.0
var magic_target := 0
var magic_start := Vector3.ZERO
var magic := Vector3.ZERO
var magic_elapsed := 1.1
var speed := 1.0
var playing := true
var looping := true
var candidate := true
var enlarged := false
var background := 0
var _leaf2: Sprite2D
var _foreground: ImageTexture

func _ready() -> void:
	# Recreate just the original Forest rig, not the game stage. The artwork is reused as-is.
	rig = Rig.new()
	add_child(rig)
	_leaf2 = Sprite2D.new()
	_leaf2.texture = LEAF
	_leaf2.scale = Vector2.ONE * 0.57
	rig.add_child(_leaf2)
	# Same foreground feather as the production stage (no resource writes).
	var meadow := MEADOW.get_image()
	meadow.convert(Image.FORMAT_RGBA8)
	var pixels := meadow.get_data()
	for y in meadow.get_height():
		var a := roundi(smoothstep(0.06, 0.58, float(y) / meadow.get_height()) * 255.0)
		for x in meadow.get_width():
			pixels[(y * meadow.get_width() + x) * 4 + 3] = a
	_foreground = ImageTexture.create_from_image(Image.create_from_data(meadow.get_width(), meadow.get_height(), false, Image.FORMAT_RGBA8, pixels))
	set_candidate(true)
	render_pose()

func set_candidate(value: bool) -> void:
	candidate = value
	if not is_instance_valid(rig):
		return
	# Replace ShaderMaterial on the lab-only instance, never on a shared resource.
	var body_material := ShaderMaterial.new()
	body_material.shader = BODY_CANDIDATE if value else BODY_BASE
	body_material.set_shader_parameter("face", Rig.BLINK)
	body_material.set_shader_parameter("flowers", Rig.FLOWERS)
	rig._body_material = body_material
	for child in rig.get_children():
		if child is Sprite2D and child.texture == Rig.BODY:
			child.material = body_material
	for i in rig._wings.size():
		var wing_material := ShaderMaterial.new()
		wing_material.shader = WING_CANDIDATE if value else WING_BASE
		wing_material.set_shader_parameter("rear", i == 0)
		wing_material.set_shader_parameter("veins", Rig.VEINS)
		rig._wings[i].material = wing_material
		rig._wing_materials[i] = wing_material
	render_pose()

func set_mode(value: String) -> void:
	mode = value
	clock = 0.0
	render_pose()

func set_magic(value: int, immediate := false) -> void:
	magic_target = clampi(value, 0, 10)
	magic_start = magic
	magic_elapsed = 1.1 if immediate else 0.0
	if immediate:
		magic = _target_magic()
	render_pose()

func _target_magic() -> Vector3:
	return Vector3(float(magic_target >= 3), float(magic_target >= 7), float(magic_target == 10))

func duration() -> float:
	return DURATION[mode]

func tick(delta: float) -> void:
	clock += delta
	if clock >= duration():
		if looping:
			clock = fposmod(clock, duration())
		else:
			clock = duration()
			playing = false
	magic_elapsed = minf(1.1, magic_elapsed + delta)
	magic = magic_start.lerp(_target_magic(), smoothstep(0.0, 1.1, magic_elapsed))
	render_pose()

func _process(delta: float) -> void:
	if playing:
		tick(delta * speed)

func seek(value: float) -> void:
	clock = clampf(value, 0.0, duration())
	render_pose()

func _pose_at(t: float) -> Vector3:
	# x = grounding, y = reaction, z = world speed. Sequence exercises every transition.
	match mode:
		"Hover": return Vector3(0, 0, 0)
		"Flight": return Vector3(0, 0, 0.50)
		"Annoyed": return Vector3(0, sin(PI * clampf(t / duration(), 0, 1)), 0)
		"Landing": return Vector3(smoothstep(0.0, duration(), t), 0, 0)
		"Grounded": return Vector3(1, 0, 0)
		"Takeoff": return Vector3(1.0 - smoothstep(0.0, duration(), t), 0, 0.5 * smoothstep(0.5, 1.1, t))
		"Sequence":
			if t < 2.0: return Vector3(0, 0, 0)
			if t < 4.0: return Vector3(0, 0, 0.5 * smoothstep(2.0, 2.5, t))
			if t < 4.8: return Vector3(0, sin(PI * (t - 4.0) / 0.8), 0)
			if t < 6.1: return Vector3(smoothstep(4.8, 6.1, t), 0, 0)
			if t < 8.5: return Vector3(1, 0, 0)
			if t < 9.6: return Vector3(1.0 - smoothstep(8.5, 9.6, t), 0, 0.5 * smoothstep(9.0, 9.6, t))
			return Vector3(0, 0, 0.50 * (1.0 - smoothstep(10.9, 11.6, t)))
	return Vector3.ZERO

func render_pose() -> void:
	if not is_instance_valid(rig):
		return
	var pose := _pose_at(clock)
	rig.state = Rig.State.GROUNDED if pose.x >= 0.999 else Rig.State.FLY if pose.z > 0 else Rig.State.HOVER
	rig.grounding = pose.x
	rig.reaction = pose.y
	rig.veins = magic.x
	rig.flowers = magic.y
	rig.pearl = magic.z
	# Deterministic evaluation: a given time produces the same pose, even after scrubbing.
	var cyclic := mode in ["Hover", "Flight", "Grounded"]
	rig._time = clock * TAU / (2.4 * duration()) if cyclic else clock
	rig._wing_cycle = fposmod(clock * TAU * (1.0 if mode == "Grounded" else 2.0) / duration() if cyclic else clock * 4.0, TAU)
	rig._next_blink = 1000000.0
	var blink_t := fposmod(clock + 0.5, duration() if cyclic else 4.6)
	rig._blink = 0.16 - blink_t if blink_t < 0.16 else 0.0
	rig._leaf_time = fposmod(clock + 0.55, 5.2)
	var view := Vector2(960, 440 if enlarged else 248)
	rig.update_pose(0.0, pose.z, view)
	if candidate:
		# Keep moderate movement: no new anatomy implied. Flight uses the existing flying source.
		# The approved flying illustration is nose-up: a restrained clockwise lean
		# during forward flight makes its trajectory more horizontal.
		rig.rotation += 0.30 * pose.z / 0.5 * (1.0 - pose.x)
		# Avoid opening the original wing/neck gap by folding only within its painted range.
		for wing in rig._wings:
			wing.rotation += 0.18 * pose.x
		for material in rig._wing_materials:
			material.set_shader_parameter("magic", magic.x)
			material.set_shader_parameter("harmony", magic.z)
		rig._body_material.set_shader_parameter("harmony", magic.z)
		rig._pearl.modulate.a = magic.z * 0.34
		var p := fposmod(clock + 0.9, 5.2) / 2.3
		_leaf2.visible = magic.z > 0.01 and p < 1.0
		_leaf2.position = Vector2(-85.0 - p * 64.0, -30.0 + p * 40.0)
		_leaf2.modulate.a = sin(PI * clampf(p, 0, 1)) * magic.z * 0.78
		_leaf2.rotation = 0.35 + p * 0.4
	else:
		_leaf2.hide()
	if enlarged:
		rig.scale *= 1.47
		rig.position.x = 480.0
		rig.position.y = lerpf(216.0, 413.0 - rig.scale.y * 103.0, pose.x)
	else:
		rig.position.y += (440.0 - 248.0) * 0.5
	queue_redraw()

func _draw() -> void:
	var h := 440.0 if enlarged else 248.0
	var y := (440.0 - h) * 0.5
	draw_rect(Rect2(0, 0, 960, 440), Color("#252b2b"))
	var rect := Rect2(0, y, 960, h)
	if background == 0:
		# Same source textures, same aspect and approximate scene scale as gameplay; no world movement.
		var pano_width := 960.0 * 1.17
		draw_texture_rect(VALLEY, Rect2(-67.2, y, pano_width, h), false)
		if _foreground != null:
			draw_texture_rect(_foreground, Rect2(-67.2, y + h * 0.62, pano_width, h * 0.38), false)
		if not enlarged:
			var height := h * 0.84
			var extent := GATE.get_size() * height / GATE.get_height()
			draw_texture_rect(GATE, Rect2(Vector2(960 * 0.53 - extent.x * 0.5, y + h - height), extent), false)
	else:
		draw_rect(rect, Color("#f5f1e7") if background == 1 else Color("#35433d"))
		var baseline := y + h * 0.942
		draw_line(Vector2(0, baseline), Vector2(960, baseline), Color("#abae9f") if background == 1 else Color("#6e8276"), 1.0, true)
	if is_instance_valid(rig):
		var ground_y := y + h * 0.942
		var center := Vector2(rig.position.x, ground_y)
		draw_set_transform(center, 0.0, Vector2(1, 0.22))
		draw_circle(Vector2.ZERO, h * (0.18 if not enlarged else 0.21), Color(0.20, 0.25, 0.17, lerpf(0.09, 0.19, rig.grounding)), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
