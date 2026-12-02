extends SceneTree

const Main := preload("res://main.tscn")
const Settings := preload("res://scripts/settings.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const Chords := preload("res://scripts/chords.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Notes := preload("res://scripts/notes.gd")
const Finish := preload("res://scripts/finish.gd")
const OUTPUT := "res://builds/screenshots/0.7.10-arpeggios"
const WRITTEN_TRIADS := {
	"C": "C – E – G", "Am": "A – C – E", "D": "D – F♯ – A", "Bb": "B♭ – D – F",
	"C#m": "C♯ – E – G♯", "F#": "F♯ – A♯ – C♯", "Ebm": "E♭ – G♭ – B♭", "Db": "D♭ – F – A♭",
}

var _app: Control
var _menu: Control
var _game: Control
var _portrait: Vector2i
var _graphical: bool
var _checks := 0
var _failures := 0
var _audio: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_graphical = DisplayServer.get_name() != "headless"
	if not _graphical:
		root.size = Vector2i(320, 640)
		_check_catalog()
		_check_shuffle()
	_portrait = root.size
	var folder := "res://.godot/checks/arpeggios/%d" % OS.get_process_id()
	_expect(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated settings fixture")
	var path := folder.path_join("settings.cfg")
	_check_migration(folder.path_join("legacy.cfg"))
	if _graphical:
		_expect(DirAccess.make_dir_recursive_absolute(OUTPUT) == OK, "screenshot directory")
	_app = Main.instantiate()
	_app.preferences = Settings.new(path)
	root.add_child(_app)
	_menu = _app.get_node("Menu")
	_game = _app.get_node("MelodyGame")
	_game.audio.note_started.connect(func(midi: int) -> void: _audio.append(midi))
	await _settle()
	await _check_workflow(path)
	_game.audio.set_enabled(false)
	await create_timer(0.13).timeout
	_app.queue_free()
	await _settle()
	print("Arpeggios %dx%d (%s): %d checks, %d failures" % [_portrait.x, _portrait.y,
		"graphical" if _graphical else "headless", _checks, _failures])
	quit(int(_failures > 0))


func _check_catalog() -> void:
	var catalog := Chords.enabled_chords(Chords.ALL_GROUPS)
	_expect(catalog.size() == 24, "canonical catalog contains 24 triads")
	for chord in catalog:
		if WRITTEN_TRIADS.has(chord.symbol):
			_expect(Arpeggios.note_names(chord) == WRITTEN_TRIADS[chord.symbol], "canonical spelling of " + chord.symbol)
		_expect(Arpeggios.chord_by_root(chord.root, chord.symbol.ends_with("m")).symbol == chord.symbol,
			"picker selects canonical symbol " + chord.symbol)
		for clef: Notes.Clef in Notes.Clef.values():
			for position: Arpeggios.Position in [Arpeggios.Position.ROOT, Arpeggios.Position.FIRST, Arpeggios.Position.SECOND]:
				for movement: Arpeggios.Movement in [Arpeggios.Movement.UP, Arpeggios.Movement.DOWN, Arpeggios.Movement.UP_DOWN]:
					var config := Arpeggios.Configuration.new()
					config.chord_symbol = chord.symbol
					config.position = position
					config.movement = movement
					config.clef = clef
					_check_figure(Arpeggios.new(config).next(), chord, clef, position, movement)
	var c_sharp := Chords.Triad.new("C#", 1)
	var sharp_figure := Arpeggios.build_figure(c_sharp, Arpeggios.Position.ROOT, Arpeggios.Movement.UP_DOWN, Notes.Clef.TREBLE)
	_expect(Arpeggios.note_names(c_sharp) == "C♯ – E♯ – G♯" and sharp_figure.notes[1].written_name() == "E♯4",
		"the C-sharp spelling example writes E-sharp on the E staff position")
	_expect(Exercises.accidental_signs(sharp_figure.measures[0], 0) == _signs([1, 1, 1, 1])
		and Exercises.accidental_signs(sharp_figure.measures[1], 0) == _signs([1, 1, 1]),
		"signs repeat at the octave and on the next measure")
	_expect(Arpeggios.build_figure(null, Arpeggios.Position.ROOT, Arpeggios.Movement.UP, Notes.Clef.TREBLE) == null
		and Arpeggios.build_figure(c_sharp, Arpeggios.Position.ALL, Arpeggios.Movement.UP, Notes.Clef.TREBLE) == null,
		"invalid placements terminate without generating a figure")


func _check_figure(figure: Arpeggios.Figure, chord: Chords.Triad, clef: Notes.Clef,
		position: Arpeggios.Position, movement: Arpeggios.Movement) -> void:
	var sample := "%s clef=%d position=%d movement=%d" % [chord.symbol, clef, position, movement]
	_expect(figure != null, "playable figure " + sample)
	if figure == null:
		return
	_expect(Exercises.is_valid(figure) and figure.chord_symbol == chord.symbol and figure.chord.symbol == chord.symbol
		and figure.position == position and figure.movement == movement and figure.clef == clef and figure.key_signature == 0,
		"structure and chord label match configuration " + sample)
	var bass: int = chord.pitches[position]
	var first := 60 if clef == Notes.Clef.TREBLE else 36
	var pitch_range := range(first, first + 24)
	var order := [0, 1, 2, 0]
	if movement == Arpeggios.Movement.DOWN:
		order.reverse()
	elif movement == Arpeggios.Movement.UP_DOWN:
		order.append_array([2, 1, 0])
	var pitches: Array[int] = []
	var tonic_letter := "CDEFGAB".find(chord.symbol[0])
	for i in range(figure.notes.size()):
		var note := figure.notes[i]
		var tone := (position + int(order[i])) % 3
		pitches.append(note.midi)
		_expect(note.midi % 12 == chord.pitches[tone] and note.letter == (tonic_letter + 2 * tone) % 7
			and note.midi in pitch_range, "triad tone, spelling and range " + sample)
	var descending := movement == Arpeggios.Movement.DOWN
	for i in range(1, pitches.size()):
		_expect(pitches[i] < pitches[i - 1] if descending or i > 3 else pitches[i] > pitches[i - 1], "contour " + sample)
	_expect(int(pitches.min()) % 12 == bass and pitches.max() - pitches.min() == 12
		and (movement != Arpeggios.Movement.UP_DOWN or pitches.front() == pitches.back()), "inversion and octave " + sample)
	var rhythm: Array[Array] = []
	for bar in figure.measures:
		var before: Dictionary[Vector2i, int] = {}
		var durations: Array[int] = []
		var signs := Exercises.accidental_signs(bar, 0)
		for slot in range(bar.events.size()):
			var event := bar.events[slot]
			var note := event.pitches[0]
			var place := Vector2i(note.letter, note.octave)
			var implied := before.get(place, 0) as int
			_expect(signs[slot][0] == (Exercises.NO_SIGN if note.accidental == implied else note.accidental),
				"accidental lasts for the same written pitch within its measure " + sample)
			before[place] = note.accidental
			durations.append(event.duration)
		rhythm.append(durations)
	var expected := [[2, 2, 2, 2], [2, 2, 4]] if movement == Arpeggios.Movement.UP_DOWN else [[2, 2, 2, 2]]
	_expect(rhythm == expected and pitches.size() == order.size(), "complete 4/4 measures " + sample)
	if chord.symbol == "C":
		var root_examples := [[60, 64, 67, 72], [64, 67, 72, 76], [67, 72, 76, 79]]
		var ascending: Array = root_examples[position]
		var expected_pitches: Array[int] = []
		for i in range(order.size()):
			var voicing_index := 3 if (descending and i == 0) or (not descending and i == 3) else int(order[i])
			expected_pitches.append(int(ascending[voicing_index]) - (60 - first))
		_expect(pitches == expected_pitches, "exact C-major notes from the brief " + sample)


func _check_shuffle() -> void:
	seed(710)
	var config := Arpeggios.Configuration.new()
	config.position = Arpeggios.Position.ALL
	config.movement = Arpeggios.Movement.MIXED
	var fixed := Arpeggios.new(config)
	config.mixed_chords = true
	var mixed := Arpeggios.new(config)
	var previous_position := -1
	var previous_movement := -1
	var previous_root := -1
	for cycle in range(4):
		var chords: Dictionary[String, bool] = {}
		for group in range(8):
			var positions: Dictionary[int, bool] = {}
			var movements: Dictionary[int, bool] = {}
			for pick in range(3):
				var fixed_figure := fixed.next()
				var mixed_figure := mixed.next()
				_expect(fixed_figure.chord_symbol == "C", "fixed chord remains C")
				_expect(mixed_figure.position != previous_position and mixed_figure.movement != previous_movement
					and mixed_figure.chord.root != previous_root, "shuffle avoids immediate repeats across cycles")
				_expect(mixed_figure.notes.all(func(note: Exercises.SpelledNote) -> bool:
					return note.midi % 12 in mixed_figure.chord.pitches), "mixed figure uses exactly one triad")
				positions[mixed_figure.position] = true
				movements[mixed_figure.movement] = true
				chords[mixed_figure.chord_symbol] = true
				previous_position = mixed_figure.position
				previous_movement = mixed_figure.movement
				previous_root = mixed_figure.chord.root
			_expect(positions.size() == 3 and movements.size() == 3, "complete inversion and movement shuffle cycles")
		_expect(chords.size() == 24, "complete chord shuffle cycle")


func _check_migration(path: String) -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("melodies", "difficulty", Exercises.Difficulty.ADVANCED)
	legacy.set_value("melodies", "length", 24)
	legacy.set_value("melodies", "clef", Notes.Clef.BASS)
	legacy.set_value("harmony", "by_measure", false)
	legacy.save(path)
	var loaded := Settings.new(path)
	loaded.load_settings()
	_expect(loaded.arpeggios.chord_symbol == "C" and loaded.arpeggios.position == Arpeggios.Position.ROOT
		and loaded.arpeggios.movement == Arpeggios.Movement.UP_DOWN and not loaded.arpeggios.mixed_chords
		and loaded.arpeggios.clef == Notes.Clef.BASS, "old settings migrate the clef and default the new controls")
	loaded.arpeggios.clef = Notes.Clef.TREBLE
	loaded.save()
	loaded.load_settings()
	_expect(loaded.arpeggios.clef == Notes.Clef.TREBLE and loaded.melody_clef == Notes.Clef.BASS
		and loaded.melody_length == 24 and loaded.melody_difficulty == Exercises.Difficulty.ADVANCED
		and not loaded.harmony_by_measure, "saving the new clef preserves other and legacy options")


func _check_workflow(path: String) -> void:
	await _activate(_menu._mode_buttons[Settings.Mode.MELODIES])
	await _activate(_menu._exercise_buttons[Exercises.Kind.ARPEGGIO])
	_expect(_menu._arpeggio_section.is_visible_in_tree() and not _menu._difficulty_section.is_visible_in_tree()
		and _menu._arpeggio_chord_name.text == "C major · До мажор" and _menu._arpeggio_notes.text == "C – E – G",
		"default Arpeggio configuration")
	for button: Button in _menu._arpeggio_positions + _menu._arpeggio_movements + _menu._arpeggio_chord_modes:
		var available := button.size.x - button.get_theme_stylebox("normal").get_minimum_size().x
		var font := button.get_theme_font("font")
		for word in button.text.split(" "):
			_expect(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x <= available,
				"option fits the compact portrait without splitting a word: " + word)
	await _capture("01-configuration")
	await _activate(_menu._arpeggio_toggle)
	_expect(_menu._arpeggio_picker.is_visible_in_tree() and _menu._arpeggio_roots[1].text == "D♭", "major roots use canonical spellings")
	await _capture("02-chord-selector")
	await _activate(_menu._arpeggio_toggle)
	await _activate(_menu._arpeggio_movements[Arpeggios.Movement.UP])
	await _activate(_menu._start)
	_expect(_game.visible and root.size == Vector2i(_portrait.y, _portrait.x), "Start opens the actual landscape exercise")
	var keyboard: Rect2 = _game._piano.get_global_rect()
	await _capture("03-c-major-root-up")
	await _back()
	await _activate(_menu._arpeggio_movements[Arpeggios.Movement.UP_DOWN])
	await _activate(_menu._start)
	await _capture("04-c-major-root-up-down")
	await _back()
	await _activate(_menu._arpeggio_positions[Arpeggios.Position.ALL])
	await _activate(_menu._start)
	var seen: Dictionary[int, bool] = {}
	for round_index in range(3):
		var figure: Arpeggios.Figure = _game._progress.exercise
		_expect(figure != null and figure.chord_symbol == "C" and figure.movement == Arpeggios.Movement.UP_DOWN
			and _game._progress.completed == 0 and _game._piano.get_global_rect() == keyboard,
			"fixed-arpeggio advancement retains chord, movement and keyboard and clears progress")
		if figure == null:
			return
		seen[figure.position] = true
		if figure.position == Arpeggios.Position.FIRST:
			_expect(_game._arpeggio_detail.text == "1-е обращение · E – G – C" and _game._arpeggio_movement.text == "Вверх-вниз",
				"first inversion description")
			await _capture("05-c-major-first-inversion")
		elif figure.position == Arpeggios.Position.SECOND:
			await _capture("06-c-major-second-inversion")
		if round_index == 0:
			await _check_completion(figure)
		else:
			_game._next_exercise()
	_expect(seen.size() == 3, "C major rotates through all inversions in the app")
	await _back()
	await _activate(_menu._arpeggio_toggle)
	await _activate(_menu._arpeggio_quality[1])
	_expect(_menu._arpeggio_roots[1].text == "C♯" and _menu._arpeggio_roots[3].text == "E♭", "minor roots use canonical spellings")
	await _activate(_menu._arpeggio_roots[9])
	await _activate(_menu._arpeggio_toggle)
	_expect(_app.preferences.arpeggios.chord_symbol == "Am" and _app.preferences.arpeggios.position == Arpeggios.Position.ALL
		and _app.preferences.arpeggios.movement == Arpeggios.Movement.UP_DOWN, "changing chord preserves the figure settings")
	await _activate(_menu._arpeggio_positions[Arpeggios.Position.ROOT])
	await _activate(_menu._start)
	_expect(_game._arpeggio_title.text == "A minor · Ля минор", "game heading changes with the chord")
	await _capture("07-a-minor")
	await _back()
	await _activate(_menu._arpeggio_toggle)
	await _activate(_menu._arpeggio_quality[0])
	await _activate(_menu._arpeggio_roots[6])
	await _activate(_menu._arpeggio_toggle)
	await _activate(_menu._start)
	_expect(_game._arpeggio_notes.text == "F♯ – A♯ – C♯" and _game._staff._signs[0] == _signs([1, 1, 1, 1])
		and _game._staff._signs[1] == _signs([1, 1, 1]), "F-sharp major displays written accidentals in both bars")
	await _capture("08-f-sharp-major")
	await _back()
	await _activate(_menu._clef_buttons[Notes.Clef.BASS])
	await _activate(_menu._arpeggio_movements[Arpeggios.Movement.DOWN])
	await _activate(_menu._start)
	var bass: Arpeggios.Figure = _game._progress.exercise
	_expect(bass.clef == Notes.Clef.BASS and bass.movement == Arpeggios.Movement.DOWN
		and bass.notes.front().written_name() == "F♯3" and bass.notes.back().written_name() == "F♯2",
		"descending bass figure keeps the low root as its inversion")
	await _capture("09-bass-clef-down")
	await _back()
	await _activate(_menu._arpeggio_chord_modes[1])
	await _activate(_menu._arpeggio_positions[Arpeggios.Position.ALL])
	await _activate(_menu._arpeggio_movements[Arpeggios.Movement.MIXED])
	await _activate(_menu._start)
	_expect(_game._progress.exercise != bass and _game._progress.completed == 0 and _game._success.is_stopped(),
		"configuration changes start a fresh exercise and timer")
	await _back()
	var saved := Settings.new(path)
	saved.load_settings()
	_expect(saved.arpeggios.chord_symbol == "F#" and saved.arpeggios.clef == Notes.Clef.BASS
		and saved.arpeggios.mixed_chords and saved.arpeggios.position == Arpeggios.Position.ALL
		and saved.arpeggios.movement == Arpeggios.Movement.MIXED and saved.melody_clef == Notes.Clef.TREBLE,
		"all Arpeggio settings persist separately")
	await _activate(_menu._arpeggio_chord_modes[0])
	await _activate(_menu._start)
	_expect(_game._progress.exercise.chord_symbol == "F#", "turning mixed chords off restores the selected chord")
	await _back()


func _check_completion(figure: Arpeggios.Figure) -> void:
	_expect(_game._staff.visible_measures() == Vector2i(0, 2) and _game._staff.note_ink(0) == _game._staff.TARGET_INK,
		"both measures and the active note are visible before playing")
	var wrong_octave := figure.notes[0].midi + 12
	_tap_note(wrong_octave)
	_expect(_game._progress.completed == 0 and _game._piano._red_until.has(wrong_octave - 60), "wrong octave flashes red")
	var before := _audio.size()
	for note in figure.notes:
		_tap_note(note.midi)
	_expect(_game._progress.completed == 7 and _game._staff.note_ink(6) == Finish.SUCCESS_GREEN
		and _game._staff.visible_measures() == Vector2i(0, 2) and _game._success.wait_time == 0.8,
		"exact taps, including returning to the same MIDI pitch, complete both bars")
	await create_timer(0.93).timeout
	_expect(_game._progress.exercise != figure and _audio.size() - before == 7,
		"automatic advancement plays no added audio")


func _tap_note(midi: int) -> void:
	var offset := midi - Exercises.first_midi(_game._progress.exercise.clef)
	var octave := floori(offset / 12.0)
	var white := Chords.WHITE_PITCHES.find(posmod(offset, 12))
	var rect: Rect2 = _game._piano.white_rect(octave * 7 + white) if white >= 0 else _game._piano.black_rect(
		octave * 7 + _game._piano.BLACK_BOUNDARIES[Chords.BLACK_PITCHES.find(posmod(offset, 12))])
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = _game._piano.global_position + Vector2(rect.get_center().x, rect.size.y * (0.86 if white >= 0 else 0.5))
		touch.pressed = pressed
		root.push_input(touch, true)


func _back() -> void:
	await _activate(_game._menu)
	_expect(_menu.visible and root.size == _portrait and _game._success.is_stopped() and _game._progress.exercise == null,
		"Back restores portrait and clears the previous exercise")


func _activate(button: Button) -> void:
	var scroll: ScrollContainer = _menu._home_scroll if _menu._home_scroll.visible else _menu._scroll
	if scroll.is_ancestor_of(button):
		scroll.ensure_control_visible(button)
		await _settle()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
	await _settle()


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(label: String) -> void:
	if not _graphical:
		return
	var focus := root.gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	await _settle()
	await RenderingServer.frame_post_draw
	if _game.visible:
		var exercise: Exercises.Exercise = _game._progress.exercise
		var staff: Rect2 = _game._staff.get_global_rect()
		var keys: Rect2 = root.get_final_transform() * _game._piano.get_global_rect()
		_expect(_game._staff.visible_measures() == Vector2i(0, exercise.measures.size())
			and staff.end.y <= _game._piano.position.y and keys.size.y >= 0.64 * root.size.y
			and keys.size.x >= 0.98 * root.size.x, "complete score and full keyboard fit " + label)
	var image := root.get_texture().get_image()
	var filename := "%dx%d-%s.png" % [root.size.x, root.size.y, label]
	_expect(image.get_size() == root.size and image.save_png(OUTPUT.path_join(filename)) == OK, "screenshot " + filename)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


static func _signs(values: Array) -> Array[PackedInt32Array]:
	var packed: Array[PackedInt32Array] = []
	for value: int in values:
		packed.append(PackedInt32Array([value]))
	return packed
