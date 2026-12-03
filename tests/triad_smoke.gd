extends SceneTree

const Main := preload("res://main.tscn")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const Chords := preload("res://scripts/chords.gd")
const Finish := preload("res://scripts/finish.gd")
const Menu := preload("res://scripts/menu.gd")
const Notes := preload("res://scripts/notes.gd")
const Settings := preload("res://scripts/settings.gd")
const TriadGame := preload("res://scripts/triad_game.gd")
const Triads := preload("res://scripts/triad_training.gd")
const Theory := preload("res://tests/triad_theory.gd")
const OUTPUT := "res://builds/screenshots/0.7.15-chords"

var _app: Control
var _menu: Menu
var _game: TriadGame
var _graphical: bool
var _portrait: Vector2i
var _triad_attacks: Array[Array] = []
var _key_attacks: Array[int] = []
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(715)
	_graphical = DisplayServer.get_name() != "headless"
	if _graphical:
		expect(DirAccess.make_dir_recursive_absolute(OUTPUT) == OK, "screenshot directory")
	else:
		root.size = Vector2i(320, 640)
		Theory.new().run(self)
	_portrait = root.size
	var folder := "res://.godot/checks/triads/%d" % OS.get_process_id()
	expect(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated settings fixture")
	var path := folder.path_join("settings.cfg")
	_check_old_settings(path)
	_app = Main.instantiate()
	_app.preferences = Settings.new(path)
	root.add_child(_app)
	_menu = _app.get_node("Menu")
	_game = _app.get_node("TriadGame")
	_game.audio.triad_started.connect(func(midi: Array[int]) -> void: _triad_attacks.append(midi))
	_game.audio.note_started.connect(func(midi: int) -> void: _key_attacks.append(midi))
	await _settle()
	await _check_settings()
	await _check_recognition()
	await _check_construction(path)
	await _check_inversions()
	await _check_bass()
	_app.queue_free()
	await _settle()
	print("Triads %dx%d %s: %d checks, %d failures." % [
		_portrait.x, _portrait.y, "graphical" if _graphical else "headless", _checks, _failures])
	quit(int(_failures > 0))


func _check_old_settings(path: String) -> void:
	var original := ConfigFile.new()
	original.set_value("menu", "chord_mask", Chords.DEFAULT_GROUPS)
	original.set_value("arpeggios", "chord", "G#m")
	original.set_value("arpeggios", "clef", Notes.Clef.BASS)
	original.set_value("harmony", "by_measure", false)
	expect(original.save(path) == OK, "write pre-0.7.15 settings")
	var saved := Settings.new(path)
	saved.load_settings()
	var config := saved.chord_training
	expect(config.mode == Triads.Mode.KEYS and config.clef == Notes.Clef.TREBLE
		and config.chord_symbol == "C" and not config.mixed_chords, "default legacy exercise, C major and treble")
	expect(saved.chord_mask == Chords.DEFAULT_GROUPS and saved.arpeggios.chord_symbol == "G#m"
		and saved.arpeggios.clef == Notes.Clef.BASS and not saved.harmony_by_measure, "old settings load independently")


func _check_settings() -> void:
	await _activate(_menu._mode_buttons[Settings.Mode.CHORDS])
	expect(_menu._chord_exercises[Triads.Mode.KEYS].button_pressed and not _menu._chord_clef_section.visible
		and not _menu._chord_material_section.visible, "legacy exercise initially selected")
	expect(_menu._chord_buttons[0].button_pressed and _menu._chord_buttons[1].button_pressed
		and not _menu._chord_buttons[2].button_pressed and not _menu._chord_buttons[3].button_pressed,
		"legacy chord group membership and default selection")
	for index in range(Triads.MODE_NAMES.size()):
		var button := _menu._chord_exercises[index]
		_check_button(button)
		expect(button.size.y * root.get_final_transform().get_scale().y >= 44, "large exercise choice")
		expect(button.text == Triads.MODE_NAMES[index], "exercise card label")
	await _capture("01-default-settings")
	if _graphical:
		root.size = Vector2i(_portrait.y, _portrait.x)
		await _settle()
		expect(_menu._scroll.get_global_rect().end.y < _menu._start.get_global_rect().position.y,
			"short settings viewport keeps fixed Start below its scroll area")
		await _capture("02-short-landscape-settings")
		root.size = _portrait
		await _settle()
	await _activate(_menu._chord_exercises[Triads.Mode.RECOGNITION])
	expect(_menu._chord_clef_section.visible and not _menu._chord_picker.is_visible_in_tree()
		and not _menu._chord_material_section.visible, "recognition settings show a clef without revealing a chord")
	await _capture("03-four-exercises")


func _check_recognition() -> void:
	await _launch()
	_seek_question("C")
	_check_layout(4)
	expect(_game._staff._visible_tones == Triads.ALL_TONES and _game._feedback.text.is_empty()
		and _game._prompt.text == "Какое это трезвучие?", "recognition shows all notes and conceals the identity")
	await _capture("04-recognition-c-major")
	var question := _game._practice.question
	var wrong := (question.correct_index + 1) % 4
	_click(_game._buttons[wrong].get_global_rect().get_center())
	expect(_game._wrong_index == wrong and not _game._practice.complete and _game._practice.question == question
		and _triad_attacks.is_empty(), "wrong recognition answer flashes red and keeps the question")
	_click(_game._buttons[question.correct_index].get_global_rect().get_center())
	expect(_game._practice.complete and _triad_attacks == [[60, 64, 67]]
		and _game._feedback.text.contains("Большая терция + малая терция"), "recognition plays and explains C major")
	await _await_advance(question)
	_seek_question("Cm")
	await _capture("05-recognition-c-minor")
	question = _game._practice.question
	_click(_game._buttons[question.correct_index].get_global_rect().get_center())
	expect(_triad_attacks.back() == [60, 63, 67] and _game._feedback.text.contains("Малая терция + большая терция"),
		"recognition plays and explains C minor")
	await _capture("06-recognition-feedback")
	await _back()


func _check_construction(path: String) -> void:
	await _activate(_menu._chord_exercises[Triads.Mode.CONSTRUCTION])
	expect(_menu._chord_material_section.visible and _menu._chord_picker.is_visible_in_tree(),
		"construction offers fixed and mixed material")
	await _activate(_menu._chord_picker_toggle)
	for root_button in _menu._chord_roots:
		_check_button(root_button)
		var target := root_button.size * root.get_final_transform().get_scale()
		expect(minf(target.x, target.y) >= 43, "compact chord-picker root remains tappable")
	await _activate(_menu._chord_quality[1])
	expect(_app.preferences.chord_training.chord_symbol == "Cm", "root and quality produce a canonical symbol")
	await _capture("07-fixed-chord-picker")
	await _activate(_menu._chord_roots[2])
	await _activate(_menu._chord_quality[0])
	expect(_app.preferences.chord_training.mode == Triads.Mode.CONSTRUCTION
		and _app.preferences.chord_training.chord_symbol == "D"
		and _app.preferences.chord_training.clef == Notes.Clef.TREBLE, "changing chord preserves the exercise and clef")
	await _activate(_menu._chord_roots[0])
	await _activate(_menu._chord_quality[1])
	var saved := Settings.new(path)
	saved.load_settings()
	expect(saved.chord_training.mode == Triads.Mode.CONSTRUCTION and saved.chord_training.chord_symbol == "Cm"
		and not saved.chord_training.mixed_chords and saved.arpeggios.chord_symbol == "G#m"
		and not saved.harmony_by_measure, "chord-picker settings persist independently")
	await _launch()
	var question := _game._practice.question
	_check_layout(0)
	expect(_game._staff._visible_tones == 1 and _game._piano._green_keys.is_empty()
		and _game._feedback.text.is_empty(), "only the root is visible and the piano starts without hints")
	await _capture("08-construction-root")
	var space := _game._staff.staff_space()
	_play_key(0)
	_play_key(15)
	expect(_game._piano._red_until.has(15) and _game._practice.accepted_tones == 0,
		"the provided root and a wrong-octave third do not count")
	_play_key(7)
	_play_key(7)
	expect(_game._staff._visible_tones == 0b101 and _game._staff._green_tones == 0b100
		and _game._piano._green_keys.keys() == [7] and is_equal_approx(_game._staff.staff_space(), space),
		"one accepted tone stays green and keeps the staff metrics")
	await _capture("09-construction-partial")
	var demos := _triad_attacks.size()
	_play_key(3)
	expect(_game._staff._visible_tones == Triads.ALL_TONES and _game._piano._green_keys.has(3)
		and _game._piano._red_until.is_empty()
		and _key_attacks.back() == 63 and _triad_attacks.size() == demos, "final key plays before the chord demo")
	await _capture("10-construction-complete")
	await create_timer(0.35).timeout
	expect(_triad_attacks.size() == demos, "key release and silence precede the full chord")
	await _await_advance(question)
	expect(_triad_attacks.size() == demos + 1 and _triad_attacks.back() == [60, 63, 67]
		and _game._practice.question.chord.symbol == "Cm" and _game._staff._visible_tones == 1,
		"completion plays the exact written voicing and keeps the fixed chord")
	_play_key(3)
	_play_key(7)
	demos = _triad_attacks.size()
	_click(_game._sound.get_global_rect().get_center())
	expect(not _game.audio.enabled, "sound switch stays accessible during completion")
	await create_timer(1.15).timeout
	expect(_triad_attacks.size() == demos, "muting cancels a pending construction demonstration")
	_click(_game._sound.get_global_rect().get_center())
	await _back()


func _check_inversions() -> void:
	await _activate(_menu._chord_exercises[Triads.Mode.INVERSIONS])
	await _activate(_menu._chord_picker_toggle)
	await _activate(_menu._chord_quality[0])
	await _launch()
	_check_layout(3)
	_seek_question("C", Arpeggios.Position.FIRST)
	expect(_game._practice.question.midi_pitches() == [64, 67, 72], "C major first inversion is E4–G4–C5")
	await _capture("11-first-inversion")
	_seek_question("C", Arpeggios.Position.SECOND)
	expect(_game._practice.question.midi_pitches() == [67, 72, 76], "C major second inversion is G4–C5–E5")
	await _capture("12-second-inversion")
	_click(_game._buttons[2].get_global_rect().get_center())
	expect(_triad_attacks.back() == [67, 72, 76] and _game._feedback.text.contains("квинта (G4)"),
		"inversion feedback and audio correspond to the displayed bass and voicing")
	await _capture("13-inversion-feedback")
	await _back()


func _check_bass() -> void:
	await _activate(_menu._chord_exercises[Triads.Mode.RECOGNITION])
	await _activate(_menu._chord_buttons[3])
	await _launch()
	_seek_question("F#")
	expect(_game._staff._accidental_columns == PackedInt32Array([2, 1, 0]),
		"F sharp major uses three separate accidental columns")
	await _capture("14-f-sharp-major")
	await _back()
	await _activate(_menu._chord_clefs[Notes.Clef.BASS])
	await _launch()
	_seek_question("Ebm")
	expect(_game._staff._clef == Notes.Clef.BASS and _game._practice.question.midi_pitches() == [39, 42, 46],
		"bass recognition uses the written C2–B3 register")
	await _capture("15-bass-recognition")
	await _back()


func _launch() -> void:
	_click(_menu._start.get_global_rect().get_center())
	await _settle()
	expect(_game.visible and not _app._chord_game.visible and not _menu.visible
		and root.size.x > root.size.y, "normal Start launches the new exercise in landscape")


func _back() -> void:
	_click(_game._menu.get_global_rect().get_center())
	await _settle()
	expect(_menu.visible and not _game.visible and _game._practice == null and root.size == _portrait,
		"Back restores the Chords settings and portrait size")


func _seek_question(chord: String, position := Arpeggios.Position.ROOT) -> void:
	for _draw in range(50):
		var question := _game._practice.question
		if question.chord.symbol == chord and question.position == position:
			_game._show_question()
			return
		_game._practice.next_question()
	expect(false, "sample question available: " + chord)


func _await_advance(question: Triads.Question) -> void:
	var deadline := create_timer(TriadGame.FEEDBACK_SECONDS + 0.6)
	while _game._practice.question == question and deadline.time_left > 0:
		await process_frame
	expect(_game._practice.question != question, "completed question advances automatically")


func _check_layout(answer_count: int) -> void:
	var bounds := Finish.safe_bounds(_game)
	var scale := root.get_final_transform().get_scale()
	var count := 0
	for button in _game._buttons:
		if button.visible:
			count += 1
			_check_button(button)
			expect(bounds.encloses(button.get_rect()) and button.size.y * scale.y >= 44,
				"landscape answers fit with large touch targets")
	expect(count == answer_count and _game._piano.visible == (count == 0), "only relevant answer inputs")
	for control in [_game._menu, _game._sound, _game._staff, _game._prompt, _game._feedback]:
		expect(bounds.encloses(control.get_rect()), "landscape control fits: " + str(control.name))
	expect(_game._staff.staff_space() * scale.y >= 10, "notation is legible")
	expect(not _game._feedback.get_rect().intersects(_game._staff.get_rect())
		and not _game._prompt.get_rect().intersects(_game._staff.get_rect()), "labels do not overlap notation")
	if _game._piano.visible:
		expect(bounds.encloses(_game._piano.get_rect()) and _game._piano.size.x >= bounds.size.x * 0.98
			and _game._piano.size.y >= bounds.size.y * 0.61, "construction keeps full-width two-octave keyboard")
		expect(not _game._piano.get_rect().intersects(_game._staff.get_rect())
			and not _game._piano.get_rect().intersects(_game._feedback.get_rect()), "feedback and staff fit above the piano")


func _check_button(button: Button) -> void:
	var font := button.get_theme_font("font")
	var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		button.get_theme_font_size("font_size")).x
	expect(text_width + button.get_theme_stylebox("normal").get_minimum_size().x <= button.size.x,
		"control text fits: " + button.text)


func _play_key(key: int) -> void:
	var piano := _game._piano
	var pitch := key % 12
	var octave := floori(key / 12.0)
	var black := Chords.BLACK_PITCHES.find(pitch)
	var point: Vector2
	if black >= 0:
		point = piano.black_rect(octave * 7 + piano.BLACK_BOUNDARIES[black]).get_center()
	else:
		var rect := piano.white_rect(octave * 7 + Chords.WHITE_PITCHES.find(pitch))
		point = rect.position + rect.size * Vector2(0.5, 0.85)
	_click(piano.global_position + point)


func _activate(button: Button) -> void:
	var scroll := _menu._home_scroll if _menu._home_scroll.visible else _menu._scroll
	scroll.ensure_control_visible(button)
	await _settle()
	_click(button.get_global_rect().get_center())
	await _settle()


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)


func _settle() -> void:
	for _frame in range(3):
		await process_frame


func _capture(name: String) -> void:
	if not _graphical:
		return
	var focused := root.gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	await _settle()
	await RenderingServer.frame_post_draw
	var filename := OUTPUT.path_join("%dx%d-%s.png" % [_portrait.x, _portrait.y, name])
	var image := root.get_texture().get_image()
	expect(image.get_size() == root.size and image.save_png(filename) == OK, "capture " + name)


func expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
