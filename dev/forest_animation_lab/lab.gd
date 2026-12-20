extends Control
const Preview := preload("res://dev/forest_animation_lab/preview.gd")
var preview: Preview
var viewport: SubViewport
var time_slider: HSlider
var power_slider: HSlider
var time_label: Label
var power_label: Label
var play_button: Button
var state_label: Label
var mode_buttons: ButtonGroup = ButtonGroup.new()
var _mode_buttons: Dictionary = {}
var _phase_buttons: Array[Button] = []
var _updating := false
var _capture_dir := ""
var _video := false
var _smoke := false

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(1280, 800)
		get_window().content_scale_size = Vector2i(1280, 800)
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--video-frames":
			_video = true
		elif arg == "--smoke":
			_smoke = true
	_build()
	if _smoke:
		_run_smoke.call_deferred()
	elif not _capture_dir.is_empty():
		_capture.call_deferred()

func _label(parent: Node, value: String, font_size := 18, color := Color("#d8dfce")) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Node, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#1e2724")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(key, 24)
	add_child(margin)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 14)
	margin.add_child(main)
	var heading := _row(main)
	var title := _label(heading, "Forest  /  Animation Lab", 28, Color("#f5f0df"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(heading, "ART REVIEW  ·  0.7.20", 16, Color("#adc2ac"))
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 20)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	split.add_child(left)
	# Full viewport is scaled to fit without changing the rig's game-space coordinates.
	var texture_view := TextureRect.new()
	texture_view.custom_minimum_size = Vector2(660, 305)
	texture_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texture_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(texture_view)
	viewport = SubViewport.new()
	viewport.size = Vector2i(960, 440)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	preview = Preview.new()
	viewport.add_child(preview)
	texture_view.texture = viewport.get_texture()
	var status := _row(left)
	state_label = _label(status, "Hover / Candidate", 17)
	state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_label = _label(status, "0.00 / 2.80 s", 16)
	time_slider = HSlider.new()
	time_slider.min_value = 0.0
	time_slider.step = 1.0 / 60.0
	time_slider.max_value = preview.duration()
	time_slider.value_changed.connect(func(value: float) -> void:
		if not _updating:
			preview.playing = false
			preview.seek(value)
	)
	left.add_child(time_slider)
	var transport := _row(left)
	play_button = _button(transport, "Pause", func() -> void:
		preview.playing = not preview.playing
		if preview.playing and preview.clock >= preview.duration(): preview.seek(0.0)
	)
	_button(transport, "Restart", func() -> void: preview.seek(0.0))
	_button(transport, "−1 frame", func() -> void: _frame(-1))
	_button(transport, "+1 frame", func() -> void: _frame(1))
	var speed_row := _row(left)
	_label(speed_row, "Playback", 16)
	var speeds := OptionButton.new()
	for v in ["0.25×", "0.5×", "1×"]: speeds.add_item(v)
	speeds.select(2)
	speeds.item_selected.connect(func(i: int) -> void: preview.speed = [0.25, 0.5, 1.0][i])
	speed_row.add_child(speeds)
	var loop_toggle := CheckButton.new()
	loop_toggle.text = "Loop"
	loop_toggle.button_pressed = true
	loop_toggle.toggled.connect(func(on: bool) -> void: preview.looping = on)
	speed_row.add_child(loop_toggle)
	_label(left, "Frame step pauses playback. Sequence: hover → flight → reaction → landing → ground → takeoff.", 15, Color("#c0cdbb")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 322
	side.add_theme_constant_override("separation", 9)
	split.add_child(side)
	_label(side, "POSE & STATE", 15, Color("#9fb5a0"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	side.add_child(grid)
	for name_str in ["Hover", "Flight", "Annoyed", "Landing", "Grounded", "Takeoff", "Sequence"]:
		var button := _button(grid, name_str, _select_mode.bind(name_str))
		button.toggle_mode = true
		button.button_group = mode_buttons
		_mode_buttons[name_str] = button
	_mode_buttons["Hover"].button_pressed = true
	side.add_child(HSeparator.new())
	power_label = _label(side, "MAGIC POWER  0 / 10", 16, Color("#b9ccae"))
	power_slider = HSlider.new()
	power_slider.max_value = 10
	power_slider.step = 1
	power_slider.value_changed.connect(func(v: float) -> void:
		preview.set_magic(int(v), not preview.playing)
		_update_power_label()
	)
	side.add_child(power_slider)
	var phases := _row(side)
	for v in [0, 3, 7, 10]:
		_phase_buttons.append(_button(phases, str(v), func() -> void: power_slider.value = v))
	_label(side, "0–2 Plain   ·   3–6 Veins\n7–9 Bloom  ·  10 Harmony", 15, Color("#c0cdbb"))
	side.add_child(HSeparator.new())
	_label(side, "VIEW", 15, Color("#9fb5a0"))
	var version := OptionButton.new()
	version.add_item("Candidate · strengthened magic")
	version.add_item("Original 0.7.20 art")
	version.item_selected.connect(func(i: int) -> void: preview.set_candidate(i == 0))
	side.add_child(version)
	var background := OptionButton.new()
	for name_str in ["Game landscape", "Light background", "Dark background"]: background.add_item(name_str)
	background.item_selected.connect(func(i: int) -> void:
		preview.background = i
		preview.render_pose()
	)
	side.add_child(background)
	var scale_toggle := CheckButton.new()
	scale_toggle.text = "Enlarged inspection"
	scale_toggle.toggled.connect(func(value: bool) -> void:
		preview.enlarged = value
		preview.render_pose()
	)
	side.add_child(scale_toggle)
	_button(side, "Approved ground reference", _show_ground_reference)
	_label(side, "Ground pose is still a rig approximation; reference needs clean, layered source art.", 14, Color("#e1c49b")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var footer := _label(main, "ISOLATED PREVIEW  ·  No game state, star counts or profile reads/writes.  ·  All art gates pending.", 15, Color("#9fb5a0"))
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _show_ground_reference() -> void:
	var img := Image.load_from_file("res://docs/dragon_adventure/references/03_forest_dragon_magic_and_poses.png")
	if img == null:
		return
	var dialog := AcceptDialog.new()
	dialog.title = "Approved concept — grounded pose (not a production sprite)"
	dialog.min_size = Vector2i(500, 400)
	add_child(dialog)
	var atlas := AtlasTexture.new()
	atlas.atlas = ImageTexture.create_from_image(img)
	atlas.region = Rect2(420, 0, 520, 365)
	var tex := TextureRect.new()
	tex.texture = atlas
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(500, 350)
	dialog.add_child(tex)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func _frame(direction: int) -> void:
	preview.playing = false
	var step := direction / 60.0
	preview.seek(preview.clock + step)
	preview.magic_elapsed = clampf(preview.magic_elapsed + step, 0.0, 1.1)
	preview.magic = preview.magic_start.lerp(preview._target_magic(), smoothstep(0.0, 1.1, preview.magic_elapsed))
	preview.render_pose()

func _select_mode(value: String) -> void:
	preview.set_mode(value)
	time_slider.max_value = preview.duration()
	_updating = true
	time_slider.set_value_no_signal(0)
	_updating = false
	preview.playing = true

func _update_power_label() -> void:
	power_label.text = "MAGIC POWER  %d / 10" % preview.magic_target

func _process(_delta: float) -> void:
	if not is_instance_valid(preview): return
	_updating = true
	time_slider.set_value_no_signal(preview.clock)
	_updating = false
	time_label.text = "%.2f / %.2f s" % [preview.clock, preview.duration()]
	play_button.text = "Pause" if preview.playing else "Play"
	state_label.text = "%s / %s" % [preview.mode, "Candidate" if preview.candidate else "Original"]

func _run_smoke() -> void:
	preview.playing = false
	var checks := 0
	for name_str in Preview.DURATION:
		preview.set_mode(name_str)
		for f in [0.0, 0.5, 1.0]:
			preview.seek(preview.duration() * f)
			assert(is_finite(preview.rig.position.x) and is_finite(preview.rig.rotation))
			checks += 1
	for p in range(11):
		preview.set_magic(p, true)
		assert(preview.magic.x == float(p >= 3) and preview.magic.y == float(p >= 7) and preview.magic.z == float(p == 10))
		checks += 1
	preview.set_mode("Landing")
	preview.seek(0); assert(preview.rig.grounding == 0.0)
	preview.seek(preview.duration()); assert(preview.rig.grounding == 1.0)
	preview.set_mode("Takeoff")
	preview.seek(0); assert(preview.rig.grounding == 1.0)
	preview.seek(preview.duration()); assert(preview.rig.grounding == 0.0)
	checks += 4
	preview.set_candidate(false); preview.set_candidate(true)
	preview.enlarged = true
	for b in range(3):
		preview.background = b; preview.render_pose(); checks += 1
	preview.set_magic(0, true); preview.set_magic(10); preview.tick(0.55)
	assert(preview.magic.x > 0 and preview.magic.x < 1)
	preview.tick(0.55); assert(preview.magic == Vector3.ONE)
	checks += 2
	print("FOREST_LAB_SMOKE_OK checks=", checks)
	get_tree().quit()

func _save_stage(name_str: String) -> void:
	preview.render_pose()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	var error := img.save_png(_capture_dir.path_join(name_str + ".png"))
	if error != OK: push_error("Capture failed: " + name_str)

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Screenshot capture requires a windowed rendering driver.")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	preview.playing = false
	preview.enlarged = true
	preview.background = 1
	preview.set_mode("Hover")
	preview.seek(0.7)
	for is_candidate in [false, true]:
		preview.set_candidate(is_candidate)
		for p in [0, 3, 7, 10]:
			preview.set_magic(p, true)
			await _save_stage(("candidate" if is_candidate else "original") + "_phase_%02d" % p)
	preview.set_candidate(true)
	preview.set_magic(0, true)
	for name_str in ["Grounded", "Flight", "Annoyed", "Landing", "Takeoff"]:
		preview.set_mode(name_str)
		preview.seek(0.7 if name_str in ["Grounded", "Flight"] else preview.duration() * 0.5)
		await _save_stage("candidate_" + name_str.to_lower())
	preview.background = 2
	preview.set_mode("Grounded")
	preview.seek(0.7)
	await _save_stage("candidate_grounded_dark")
	preview.set_mode("Flight")
	preview.seek(0.7)
	await _save_stage("candidate_flight_dark")
	preview.background = 0
	preview.enlarged = false
	for p in [0, 3, 7, 10]:
		preview.set_magic(p, true)
		await _save_stage("game_scale_phase_%02d" % p)
	preview.set_magic(10, true)
	power_slider.set_value_no_signal(10); _update_power_label()
	_mode_buttons["Flight"].set_pressed_no_signal(true)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_capture_dir.path_join("lab_screen.png"))
	if _video:
		preview.enlarged = true
		preview.background = 0
		preview.set_mode("Sequence")
		DirAccess.make_dir_recursive_absolute(_capture_dir.path_join("frames"))
		for i in range(232):
			preview.seek(float(i) / 20.0)
			var time := float(i) / 20.0
			# Smooth and deterministic transitions in the review clip, not snap changes.
			preview.magic = Vector3(smoothstep(1.0, 2.1, time), smoothstep(3.9, 5.0, time), smoothstep(8.0, 9.1, time))
			await _save_stage("frames/%04d" % i)
	print("FOREST_LAB_CAPTURE_DONE ", _capture_dir)
	get_tree().quit()
