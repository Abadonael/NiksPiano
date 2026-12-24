extends Control

const Settings := preload("res://scripts/settings.gd")
const Menu := preload("res://scripts/menu.gd")
const Game := preload("res://scripts/game.gd")
const ChordGame := preload("res://scripts/chord_game.gd")
const TriadGame := preload("res://scripts/triad_game.gd")
const Triads := preload("res://scripts/triad_training.gd")
const Intervals := preload("res://scripts/interval_recognition.gd")
const MelodyGame := preload("res://scripts/melody_game.gd")
const IntervalGame := preload("res://scripts/interval_game.gd")
const MelodyExercises := preload("res://scripts/melody_exercises.gd")
const CircleExplorer := preload("res://scripts/circle_explorer.gd")
const CirclePractice := preload("res://scripts/circle_practice.gd")
const Theory := preload("res://scripts/key_theory.gd")
const FreePiano := preload("res://scripts/free_piano.gd")
const FREE_SCENE := preload("res://free_piano.tscn")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const HarmonyLab := preload("res://scripts/harmony_lab.gd")
const MidiDiagnostics := preload("res://scripts/midi_diagnostics.gd")
const Adventure := preload("res://dragon_adventure/adventure.gd")
const DragonProfile := preload("res://dragon_adventure/profile.gd")
const ADVENTURE_SCENE := preload("res://dragon_adventure/adventure.tscn")
const Event := preload("res://scripts/musical_event.gd")
const Finish := preload("res://scripts/finish.gd")
const Style := preload("res://scripts/workspace_style.gd")
const MidiBridge := preload("res://scripts/midi_input.gd")
const Router := preload("res://scripts/input_router.gd")
const CARBON := preload("res://assets/carbon.gdshader")
const PRODUCT_TITLE := "Nik's Piano"

var preferences := Settings.new()
var _audio: PianoAudio
var _menu: Menu
var _game: Game
var _chord_game: ChordGame
var _triad_game: TriadGame
var _melody_game: MelodyGame
var _interval_game: IntervalGame
var _circle: CircleExplorer
var _circle_practice: CirclePractice
var _free_piano: FreePiano
var _harmony_lab: HarmonyLab
var _midi_panel: MidiDiagnostics
var _adventure: Adventure
var _adventure_return_scale: Vector2i
var _adventure_return_orientation: DisplayServer.ScreenOrientation
var _midi_return_focus: Control
var _midi_choice: PanelContainer
var _midi_choice_label: Label
var _midi_choice_connect: Button
var _midi_choice_touch: Button
var _midi_choice_shade: ColorRect
var _pending_midi_start: Callable
var _keyboard_exercise: Control
var _keyboard_pause: Callable
var _keyboard_source := Event.Source.TOUCH
var _carbon: ShaderMaterial
var _portrait_scale: Vector2i
var _portrait_window: Rect2i
var _android_window_mode: DisplayServer.WindowMode
@onready var _midi: MidiBridge = get_node("/root/MidiInput")
@onready var _router: Router = get_node("/root/InputRouter")


func _ready() -> void:
	if OS.has_feature("android"):
		DragonProfile.new("user://", false)
		DragonProfile.new("user://", true)
	get_window().title = PRODUCT_TITLE
	_portrait_scale = get_window().content_scale_size
	var background := ColorRect.new()
	background.mouse_filter = MOUSE_FILTER_IGNORE
	_carbon = ShaderMaterial.new()
	_carbon.shader = CARBON
	background.material = _carbon
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_resize_carbon)
	_resize_carbon()

	preferences.load_settings()
	_midi.preferences = preferences
	_audio = PianoAudio.new()
	_audio.name = "PianoAudio"
	add_child(_audio)
	_audio.set_enabled(preferences.sound_enabled)
	_audio.enabled_changed.connect(_save_sound)
	_menu = Menu.new()
	_menu.name = "Menu"
	_menu.preferences = preferences
	_menu.audio = _audio
	_menu.start_requested.connect(_show_game)
	_menu.midi_requested.connect(_open_midi_panel)
	_menu.midi_diagnostics_requested.connect(_open_midi_panel.bind(true))
	_menu.dragon_adventure_requested.connect(_open_adventure)
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.hide()
	_menu.visibility_changed.connect(func() -> void: background.visible = not _menu.visible)

	_game = Game.new()
	_game.name = "Game"
	_game.audio = _audio
	_game.menu_requested.connect(_show_menu)
	_game.hide()
	add_child(_game)
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_chord_game = ChordGame.new()
	_chord_game.name = "ChordGame"
	_chord_game.audio = _audio
	_chord_game.menu_requested.connect(_show_menu)
	_chord_game.hide()
	add_child(_chord_game)
	_chord_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_triad_game = TriadGame.new()
	_triad_game.name = "TriadGame"
	_triad_game.audio = _audio
	_triad_game.menu_requested.connect(_show_menu)
	_triad_game.hide()
	add_child(_triad_game)
	_triad_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_melody_game = MelodyGame.new()
	_melody_game.name = "MelodyGame"
	_melody_game.audio = _audio
	_melody_game.menu_requested.connect(_show_menu)
	_melody_game.hide()
	add_child(_melody_game)
	_melody_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_interval_game = IntervalGame.new()
	_interval_game.name = "IntervalGame"
	_interval_game.audio = _audio
	_interval_game.menu_requested.connect(_show_menu)
	_interval_game.hide()
	add_child(_interval_game)
	_interval_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_circle = CircleExplorer.new()
	_circle.name = "CircleExplorer"
	_circle.preferences = preferences
	_circle.audio = _audio
	_circle.menu_requested.connect(_show_menu)
	_circle.practice_requested.connect(_show_circle_practice)
	_circle.hide()
	add_child(_circle)
	_circle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_circle_practice = CirclePractice.new()
	_circle_practice.name = "CirclePractice"
	_circle_practice.audio = _audio
	_circle_practice.menu_requested.connect(_return_to_circle)
	_circle_practice.hide()
	add_child(_circle_practice)
	_circle_practice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_free_piano = FREE_SCENE.instantiate()
	_free_piano.audio = _audio
	_free_piano.preferences = preferences
	_free_piano.menu_requested.connect(_show_menu)
	_free_piano.hide()
	add_child(_free_piano)
	_harmony_lab = HarmonyLab.new()
	_harmony_lab.name = "HarmonyLab"
	_harmony_lab.audio = _audio
	_harmony_lab.preferences = preferences
	_harmony_lab.menu_requested.connect(_menu.show)
	_harmony_lab.hide()
	add_child(_harmony_lab)
	_harmony_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_midi_choice()
	_midi_panel = MidiDiagnostics.new()
	_midi_panel.preferences = preferences
	_midi_panel.hide()
	_midi_panel.closed.connect(_close_midi_panel)
	add_child(_midi_panel)
	_midi_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_midi.connection_changed.connect(_refresh_midi_exercise.unbind(3))
	get_tree().quit_on_go_back = false


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _midi_panel != null and _midi_panel.visible:
		_close_midi_panel()
	elif is_instance_valid(_adventure):
		_adventure.handle_back()
	elif _pending_midi_start.is_valid():
		_cancel_midi_start()
	elif _harmony_lab != null and _harmony_lab.visible:
		_harmony_lab.close_page()
	elif _circle_practice != null and _circle_practice.visible:
		_return_to_circle()
	elif _circle != null and _circle.visible:
		if not _circle.close_detail():
			_show_menu()
	elif not _menu.visible:
		_show_menu()
	elif not _menu.close_credits() and not _menu.close_settings():
		get_tree().quit()


func _save_sound(enabled: bool) -> void:
	preferences.sound_enabled = enabled
	preferences.save()


func _open_adventure() -> void:
	if not _menu.visible or _midi_panel.visible or is_instance_valid(_adventure):
		return
	_adventure_return_scale = get_window().content_scale_size
	if OS.get_name() == "Android":
		_adventure_return_orientation = DisplayServer.screen_get_orientation()
	_set_landscape(true)
	_menu.hide()
	_adventure = ADVENTURE_SCENE.instantiate()
	_adventure.audio = _audio
	_adventure.closed.connect(_close_adventure)
	_adventure.midi_requested.connect(_open_midi_panel)
	add_child(_adventure)
	move_child(_adventure, _midi_panel.get_index())


func _close_adventure() -> void:
	if not is_instance_valid(_adventure):
		return
	_adventure.leave()
	_adventure.queue_free()
	_adventure = null
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(_adventure_return_orientation)
	else:
		_set_landscape(false)
	get_window().content_scale_size = _adventure_return_scale
	_menu.show()
	_menu._credits.focus_dragon_link()


func _show_game() -> void:
	if not _menu.visible or _midi_panel.visible:
		return
	if _requires_keyboard() and _wait_for_midi(_show_game):
		return
	if preferences.mode in [Settings.Mode.STAFF, Settings.Mode.NAMES]:
		if not _game.start(preferences):
			return
	if (preferences.mode == Settings.Mode.MELODIES and preferences.melody_kind == MelodyExercises.Kind.PHRASE
			and not _melody_game.start_melodic_reading(preferences.melodic_reading)):
		return
	_menu.hide()
	if preferences.mode == Settings.Mode.HARMONY_LAB:
		_harmony_lab.enter()
		return
	if preferences.mode == Settings.Mode.CIRCLE:
		_circle.show()
		return
	if preferences.mode == Settings.Mode.FREE_PIANO:
		_set_landscape(true)
		if OS.get_name() == "Android":
			_android_window_mode = DisplayServer.window_get_mode()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_free_piano.start()
		_free_piano.show()
		_activate_keyboard(_free_piano, _free_piano.show_midi_note, _free_piano.set_midi_paused,
			[Event.Kind.NOTE_ON, Event.Kind.NOTE_OFF])
		return
	if preferences.mode == Settings.Mode.CHORDS:
		_set_landscape(true)
		if preferences.chord_training.mode == Triads.Mode.KEYS:
			_chord_game.start(preferences.chord_mask)
			_chord_game.show()
			_activate_keyboard(_chord_game, _chord_game.answer_note, _chord_game.set_midi_paused)
		else:
			_triad_game.start(preferences.chord_training, preferences.chord_mask)
			_triad_game.show()
			if preferences.chord_training.mode == Triads.Mode.CONSTRUCTION:
				_activate_keyboard(_triad_game, _triad_game.answer_note, _triad_game.set_midi_paused)
		return
	if preferences.mode == Settings.Mode.MELODIES:
		_set_landscape(true)
		if preferences.melody_kind == MelodyExercises.Kind.INTERVAL:
			_interval_game.start(preferences.intervals)
			_interval_game.show()
			if preferences.intervals.mode == Intervals.Mode.CONSTRUCTION:
				_activate_keyboard(_interval_game, _interval_game.answer_note, _interval_game.set_midi_paused)
			return
		elif preferences.melody_kind == MelodyExercises.Kind.KEY_SIGNATURES:
			_melody_game.start_key_signatures(preferences.melody_clef, preferences.melody_key_training,
				preferences.melody_order_limit, preferences.melody_major_signature, preferences.melody_key_reading)
		elif preferences.melody_kind == MelodyExercises.Kind.ARPEGGIO:
			_melody_game.start_arpeggios(preferences.arpeggios)
		elif preferences.melody_kind != MelodyExercises.Kind.PHRASE:
			_melody_game.start_first_phrases(preferences.melody_clef)
		_melody_game.show()
		_activate_keyboard(_melody_game, _melody_game.answer_note, _melody_game.set_midi_paused)
		return
	_game.show()


func _requires_keyboard() -> bool:
	match preferences.mode:
		Settings.Mode.STAFF, Settings.Mode.NAMES, Settings.Mode.FREE_PIANO:
			return true
		Settings.Mode.CHORDS:
			return preferences.chord_training.mode in [Triads.Mode.KEYS, Triads.Mode.CONSTRUCTION]
		Settings.Mode.MELODIES:
			return (preferences.melody_kind != MelodyExercises.Kind.INTERVAL
				or preferences.intervals.mode == Intervals.Mode.CONSTRUCTION)
	return false


func _wait_for_midi(start: Callable) -> bool:
	if preferences.input_source != Event.Source.MIDI or _midi.is_device_connected():
		return false
	_pending_midi_start = start
	_show_midi_choice(true)
	return true


func _activate_keyboard(exercise: Control, handler: Callable, pause: Callable,
		kinds: Array[Event.Kind] = [Event.Kind.NOTE_ON]) -> void:
	_keyboard_exercise = exercise
	_keyboard_pause = pause
	_keyboard_source = preferences.input_source
	_router.activate(exercise, handler, _keyboard_source, kinds)


func _deactivate_keyboard() -> void:
	if _keyboard_exercise != null:
		_router.deactivate(_keyboard_exercise)
		_keyboard_exercise = null
		_keyboard_pause = Callable()


func _show_menu() -> void:
	if _midi_panel.visible:
		return
	_hide_midi_choice()
	_deactivate_keyboard()
	if _circle.visible:
		_circle.hide()
	elif _free_piano.visible:
		_free_piano.stop()
		_free_piano.hide()
		if OS.get_name() == "Android":
			DisplayServer.window_set_mode(_android_window_mode)
		_set_landscape(false)
	elif _chord_game.visible:
		_chord_game.stop()
		_chord_game.hide()
		_set_landscape(false)
	elif _triad_game.visible:
		_triad_game.stop()
		_triad_game.hide()
		_set_landscape(false)
	elif _melody_game.visible:
		_melody_game.stop()
		_melody_game.hide()
		_set_landscape(false)
	elif _interval_game.visible:
		_interval_game.stop()
		_interval_game.hide()
		_set_landscape(false)
	else:
		_game.stop()
		_game.hide()
	_menu.show()


func _open_midi_panel(show_diagnostics := false) -> void:
	if _midi_panel.visible:
		return
	_midi_return_focus = get_viewport().gui_get_focus_owner()
	_hide_midi_choice()
	_router.set_suspended(true)
	_midi_panel.open(show_diagnostics)


func _close_midi_panel() -> void:
	_midi_panel.close()
	if _pending_midi_start.is_valid():
		_retry_midi_start()
	elif preferences.input_source == Event.Source.TOUCH:
		_resume_on_screen()
	else:
		_refresh_midi_exercise()
	_router.set_suspended(false)
	if is_instance_valid(_midi_return_focus) and _midi_return_focus.is_visible_in_tree():
		_midi_return_focus.grab_focus()


func _build_midi_choice() -> void:
	_midi_choice_shade = ColorRect.new()
	_midi_choice_shade.color = Color("#080a0eca")
	add_child(_midi_choice_shade)
	_midi_choice_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_midi_choice = PanelContainer.new()
	_midi_choice.name = "MidiChoice"
	_midi_choice.theme = Style.new().make_theme()
	var surface := Finish.flat(Style.SURFACE, Style.LINE, 20, 2)
	surface.set_content_margin_all(18)
	_midi_choice.add_theme_stylebox_override("panel", surface)
	add_child(_midi_choice)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_midi_choice.add_child(body)
	_midi_choice_label = Finish.label("", 26)
	_midi_choice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_midi_choice_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	body.add_child(actions)
	_midi_choice_connect = _midi_action(actions, "Подключить MIDI", _open_midi_panel)
	_midi_choice_touch = _midi_action(actions, "Играть на экране", _continue_on_screen)
	_hide_midi_choice()
	resized.connect(_layout_midi_choice)


func _midi_action(parent: HBoxContainer, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.theme_type_variation = &"Choice"
	button.add_theme_font_size_override("font_size", 22)
	button.custom_minimum_size.y = 62
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _show_midi_choice(before_start: bool) -> void:
	_midi_choice_label.text = ("MIDI-клавиатура не подключена" if before_start
		else "Связь с MIDI-клавиатурой потеряна")
	_midi_choice_connect.text = "Подключить MIDI" if before_start else "Подключить"
	var touch_path := _midi_choice_connect.get_path_to(_midi_choice_touch) if before_start else NodePath()
	var connect_path := _midi_choice_touch.get_path_to(_midi_choice_connect) if before_start else NodePath()
	_midi_choice_connect.focus_next = touch_path
	_midi_choice_connect.focus_previous = touch_path
	_midi_choice_touch.focus_next = connect_path
	_midi_choice_touch.focus_previous = connect_path
	_midi_choice_shade.visible = before_start
	if not _midi_choice.visible:
		_midi_choice.show()
		_midi_choice_connect.grab_focus()
	_layout_midi_choice()


func _hide_midi_choice() -> void:
	_midi_choice_shade.hide()
	_midi_choice.hide()


func _cancel_midi_start() -> void:
	_pending_midi_start = Callable()
	_hide_midi_choice()
	if _menu.visible:
		_menu._start.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _pending_midi_start.is_valid() and not _midi_panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_midi_start()


func _continue_on_screen() -> void:
	_midi.select_input_source(Event.Source.TOUCH)
	_hide_midi_choice()
	if _pending_midi_start.is_valid():
		_retry_midi_start()
	else:
		_resume_on_screen()


func _retry_midi_start() -> void:
	var start := _pending_midi_start
	_pending_midi_start = Callable()
	start.call()


func _resume_on_screen() -> void:
	if _game.visible and _game.uses_midi():
		_game.resume_on_screen()
	elif _keyboard_exercise != null and _keyboard_source == Event.Source.MIDI:
		_keyboard_source = Event.Source.TOUCH
		_router.set_source(_keyboard_exercise, _keyboard_source)
		if _keyboard_exercise == _free_piano:
			_free_piano.set_midi_paused(true)
		_keyboard_pause.call(false)


func _refresh_midi_exercise() -> void:
	var staff_or_names := _game.visible and _game.uses_midi()
	var keyboard := _keyboard_exercise != null and _keyboard_source == Event.Source.MIDI
	if not staff_or_names and not keyboard:
		return
	var connected := _midi.is_device_connected()
	if staff_or_names and not connected:
		_game.pause_midi()
	if keyboard and not connected:
		_keyboard_pause.call(true)
	if _midi_panel.visible:
		return
	if connected:
		if staff_or_names:
			_game.resume_midi()
		if keyboard:
			_router.arm_question(_keyboard_exercise)
			_keyboard_pause.call(false)
		_hide_midi_choice()
	else:
		_show_midi_choice(false)


func _layout_midi_choice() -> void:
	var bounds := Finish.safe_bounds(self).grow(-22.0)
	_midi_choice.size = Vector2(minf(576.0, bounds.size.x), 0.0)
	var y := (bounds.get_center().y - _midi_choice.size.y * 0.5 if _pending_midi_start.is_valid()
		else bounds.end.y - _midi_choice.size.y)
	_midi_choice.position = Vector2(bounds.get_center().x - _midi_choice.size.x * 0.5, y)


func _show_circle_practice(key: Theory.Tonality, scale_mode: bool) -> void:
	if _wait_for_midi(_show_circle_practice.bind(key, scale_mode)):
		return
	_circle.hide()
	_set_landscape(true)
	_circle_practice.study(key, scale_mode)
	_circle_practice.show()
	_activate_keyboard(_circle_practice, _circle_practice.answer_note, _circle_practice.set_midi_paused)


func _return_to_circle() -> void:
	_hide_midi_choice()
	_deactivate_keyboard()
	_circle_practice.stop()
	_circle_practice.hide()
	_set_landscape(false)
	_circle.show()


func _set_landscape(landscape: bool) -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(_portrait_scale.y, _portrait_scale.x) if landscape else _portrait_scale
	if OS.get_name() == "Android":
		var orientation := DisplayServer.SCREEN_LANDSCAPE if landscape else DisplayServer.SCREEN_PORTRAIT
		DisplayServer.screen_set_orientation(orientation)
	elif landscape:
		_portrait_window = Rect2i(window.position, window.size)
		var landscape_size := Vector2i(maxi(window.size.x, window.size.y), mini(window.size.x, window.size.y))
		if DisplayServer.get_name() != "headless":
			var screen := DisplayServer.screen_get_usable_rect(window.current_screen).grow(-32)
			var fit := minf(float(screen.size.x) / landscape_size.x, float(screen.size.y) / landscape_size.y)
			landscape_size = Vector2i(Vector2(landscape_size) * minf(1.0, fit))
			var centered := _portrait_window.get_center() - landscape_size / 2
			window.position = centered.clamp(screen.position, screen.end - landscape_size)
		window.size = landscape_size
	else:
		window.size = _portrait_window.size
		window.position = _portrait_window.position


func _resize_carbon() -> void:
	_carbon.set_shader_parameter("canvas_size", size)
