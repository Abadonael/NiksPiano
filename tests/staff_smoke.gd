extends SceneTree

const Main := preload("res://main.tscn")
const Notes := preload("res://scripts/notes.gd")
const NoteBag := preload("res://scripts/note_bag.gd")
const Settings := preload("res://scripts/settings.gd")
const Staff := preload("res://scripts/staff.gd")
const Menu := preload("res://scripts/menu.gd")
const Game := preload("res://scripts/game.gd")
const Map := preload("res://scripts/octave_map.gd")
const PianoAudio := preload("res://scripts/piano_audio.gd")
const OUTPUT := "res://builds/screenshots/0.7.11-staff-map"
const S23 := Vector2i(360, 732)
const DEFAULT := [1 << 4, 1, Notes.Reach.STAFF]
const NATURALS := [0, 2, 4, 5, 7, 9, 11]
const GREAT := [36, 38, 40, 41, 43, 45, 47]
const SMALL := [48, 50, 52, 53, 55, 57, 59]
const FIRST := [60, 62, 64, 65, 67, 69, 71]
const SECOND := [72, 74, 76, 77, 79, 81, 83]
# Literal specification tables: clef, ledger setting, then octave C1 through C6.
const EXPECTED_MIDI := [
	[
		[[], [], [], FIRST, SECOND, []],
		[[], [], [52, 53, 55, 57, 59], FIRST, SECOND, [84, 86, 88, 89]],
		[[], [45, 47], SMALL, FIRST, SECOND, [84, 86, 88, 89, 91, 93, 95]],
	],
	[
		[[], GREAT, SMALL, [60], [], []],
		[[31, 33, 35], GREAT, SMALL, [60, 62, 64, 65, 67, 69], [], []],
		[[24, 26, 28, 29, 31, 33, 35], GREAT, SMALL, FIRST, [72, 74, 76], []],
	],
]

var _checks := 0
var _failures := 0
var _headless: bool
var _window: Vector2i
var _app: Control
var _menu: Menu
var _game: Game
var _settings: Settings
var _played: Array[int] = []
var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(7404)
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		root.size = S23
	_window = root.size
	_folder = "res://.godot/checks/staff-map-%d" % OS.get_process_id()
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated settings directory")
	if not _headless:
		_check(DirAccess.make_dir_recursive_absolute(OUTPUT) == OK, "screenshot directory")
	_settings = Settings.new(_folder.path_join("settings.cfg"))
	_app = Main.instantiate()
	_app.preferences = _settings
	root.add_child(_app)
	_menu = _app._menu
	_game = _app._game
	_app._audio.note_started.connect(func(midi: int) -> void: _played.append(midi))
	await _check_clef_presets()
	if "--preview-only" not in OS.get_cmdline_user_args():
		_check_matrix()
		_check_cycles()
		_check_migration()
		await _check_core_gameplay()
		await _check_ui()
	_app._audio.fade_keys(PianoAudio.STOP_FADE_SECONDS)
	await create_timer(0.15).timeout
	print("Staff %dx%d (%s): %d checks, %d failures" % [
		_window.x, _window.y, "headless" if _headless else "graphical", _checks, _failures])
	quit(int(_failures != 0))


func _check_clef_presets() -> void:
	_settings.letter_names = true
	_settings.melody_length = 8
	_settings.free_locked = false
	_settings.circle_sector = 4
	await _activate(_menu._mode_buttons[Settings.Mode.STAFF])
	_check(_settings.staff_configuration() == DEFAULT, "fresh entry starts with the approved default")
	_check_layout()
	var default_layout := _staff_layout_rects()
	await _capture_pool("01-default-treble")

	var played_before := _played.size()
	await _tap(_octave(5), _menu._octave_map._key_top() + Map.KEY_HEIGHT * 0.3)
	_check(_settings.staff_octaves == (1 << 4) | (1 << 5), "one touch on the keyboard toggles the entire octave once")
	await _tap(_octave(4), _menu._octave_map.size.y - Map.LABEL_HEIGHT * 0.5)
	_check(_settings.staff_octaves == 1 << 5, "a touch on the label toggles the same sector")
	await _activate(_menu._staff_clef_buttons[0])
	_check(_settings.staff_configuration() == DEFAULT, "pressing the active treble button restores First")
	await _tap(_octave(1), _menu._octave_map._key_top() + Map.KEY_HEIGHT * 0.3)
	_check(_settings.staff_configuration() == DEFAULT and _octave(1).disabled,
		"an unavailable sector ignores a touch")
	await _tap(_octave(4), Map.INSET + 12.0)
	_check(_settings.staff_octaves == 0 and _menu._start.disabled and not _game.visible,
		"tapping the last selected staff sector empties the selection and disables Start")
	_check(default_layout == _staff_layout_rects(), "empty selection leaves the controls in place")
	_check(_played.size() == played_before, "staff, keyboard, labels and disabled sectors never play audio")
	await _capture_pool("08-empty-selection")
	_app._show_game()
	_check(_menu.visible and not _game.visible, "launch rejects an empty pool even outside the button")
	await _activate(_menu._staff_clef_buttons[0])

	await _activate(_menu._staff_clef_buttons[1])
	_check(_settings.staff_configuration() == [1 << 3, 2, Notes.Reach.STAFF] and _octave(3).button_pressed
		and _midi_ids(_settings.staff_pool().pitches) == SMALL, "direct bass switch starts in the complete Small octave")
	await _capture_pool("02-bass-small")
	await _activate(_octave(2))
	await _activate(_menu._staff_clef_buttons[1])
	_check(_settings.staff_octaves == 1 << 3, "pressing the active bass button restores Small")
	await _activate(_menu._staff_clef_buttons[2])
	_check(_settings.staff_configuration() == [(1 << 3) | (1 << 4), 3, Notes.Reach.STAFF]
		and _octave(3).button_pressed and _octave(4).button_pressed, "Both defaults to Small and First")
	await _capture_pool("03-both-clefs")
	_check_layout()
	await _activate(_octave(3))
	await _activate(_menu._staff_clef_buttons[2])
	_check(_settings.staff_octaves == (1 << 3) | (1 << 4), "pressing the active Both button restores both octaves")

	await _activate(_menu._staff_clef_buttons[0])
	_check(_settings.staff_configuration() == DEFAULT, "returning to treble restores First")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.THREE])
	_check(_settings.staff_octaves == 1 << 4 and not _octave(3).disabled and not _octave(6).disabled,
		"widening ledger reach exposes octaves without selecting them")
	await _activate(_octave(3))
	await _capture_pool("06-three-ledger-lines")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.FIVE])
	await _activate(_octave(6))
	await _activate(_octave(2))
	_check(_settings.staff_octaves == (1 << 2) | (1 << 3) | (1 << 4) | (1 << 6)
		and not _octave(5).disabled and not _octave(5).button_pressed,
		"nonadjacent available octaves can be selected independently")
	await _capture_pool("04-nonadjacent-octaves-five-lines")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.THREE])
	_check(_settings.staff_octaves == (1 << 3) | (1 << 4) | (1 << 6) and _octave(2).disabled,
		"reducing ledger reach removes only the fully unavailable selection")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.STAFF])
	_check(_settings.staff_configuration() == DEFAULT and _octave(3).disabled and _octave(6).disabled,
		"leaving only the staff removes other unavailable selections")
	await _capture_pool("05-unavailable-octaves")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.FIVE])
	_check(_settings.staff_octaves == 1 << 4 and not _octave(2).disabled and not _octave(2).button_pressed,
		"widening reach does not restore a deselected octave")
	await _activate(_menu._staff_clef_buttons[1])
	_check(_settings.staff_configuration() == [1 << 3, 2, Notes.Reach.FIVE], "a clef preset preserves ledger allowance")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.STAFF])
	await _activate(_menu._staff_clef_buttons[1])
	_check(not _octave(4).disabled, "First is available in bass with Only Staff")
	await _activate(_octave(4))
	await _activate(_octave(3))
	var c4_only := [1 << 4, 2, Notes.Reach.STAFF]
	_check(_settings.staff_configuration() == c4_only and _midi_ids(_settings.staff_pool().pitches) == [60]
		and not _menu._start.disabled, "manual bass First allows an intentional C4-only exercise")
	await _capture_pool("07-partial-bass-c4")
	await _activate(_menu._start)
	_check(_game.visible and _game._staff.target != null and _game._staff.target.midi == 60
		and _game._staff.target.clef == Notes.Clef.BASS, "C4-only launches in bass")
	await _activate(_game._menu)
	_check(_settings.staff_configuration() == c4_only, "returning from gameplay preserves the selection and allowance")
	var reloaded := Settings.new(_settings._path)
	reloaded.load_settings()
	_check(reloaded.letter_names and reloaded.melody_length == 8 and not reloaded.free_locked and reloaded.circle_sector == 4,
		"Staff presets preserve other modes' saved preferences")
	await _activate(_menu._back)
	await _activate(_menu._mode_buttons[Settings.Mode.STAFF])
	_check(_settings.staff_configuration() == DEFAULT, "a fresh workspace entry resets all three settings")
	await _activate(_menu._back)


func _check_matrix() -> void:
	_check(Notes.ALL_OCTAVES == 126, "staff supports exactly octave bits 1 through 6")
	_check(Notes.OCTAVE_LABELS == [
		"Контроктава", "Большая октава", "Малая октава", "Первая октава", "Вторая октава", "Третья октава"],
		"six Russian octave labels")
	_check(Map.OCTAVE_CAPTIONS == ["Контр.", "Большая", "Малая", "1-я", "2-я", "3-я"], "approved map labels")
	_check(Notes.diatonic_step(4, 1, Notes.Clef.TREBLE) == -1
		and Notes.diatonic_step(4, 2, Notes.Clef.TREBLE) == 0, "treble D4 is below the staff and E4 is on the bottom line")
	for octave in range(1, 7):
		_check(Notes.octave_range(octave) == "C%d–B%d" % [octave, octave]
			and Notes.midi_for(octave, 0) == 12 * (octave + 1)
			and Notes.midi_for(octave, 6) == 12 * (octave + 1) + 11, "octave bounds %d" % octave)
	for step in range(-11, 20):
		var expected: Array[int] = []
		for line in [-2, -4, -6, -8, -10]:
			if step <= line:
				expected.append(line)
		for line in [10, 12, 14, 16, 18]:
			if step >= line:
				expected.append(line)
		_check(Notes.ledger_steps(step) == expected, "ledger positions at step %d" % step)
	var configurations := 0
	for clefs in range(1, 4):
		for reach: Notes.Reach in Notes.Reach.values():
			var all := _expected_pool(126, clefs, reach)
			var available := 0
			for value: Array in all.values():
				available |= 1 << int(value[0])
			for mask in range(64):
				configurations += 1
				var octaves := mask << 1
				# Inject unsupported bits to verify they can never create a question.
				_settings.staff_octaves = octaves | 1 | (1 << 7) | (1 << 8)
				_settings.staff_clefs = clefs
				_settings.staff_reach = reach
				var actual := _settings.staff_pool()
				var expected := _expected_pool(octaves, clefs, reach)
				var context := "octaves %d, clefs %d, reach %d" % [octaves, clefs, reach]
				var actual_written := _written_pairs(actual.pitches)
				_check(actual_written == expected and actual.pitches.size() == expected.size()
					and actual.available_octaves == available, "exact pool for " + context)
				if reach != Notes.Reach.STAFF:
					var previous := _expected_pool(octaves, clefs, reach - 1)
					_check(previous.keys().all(func(id: int) -> bool: return actual_written.has(id)),
						"ledger expansion retains existing questions for " + context)
				_check_matrix_preview(expected, available, octaves, context)
	_settings.reset_staff()
	_check(configurations == 576, "all 576 settings combinations tested")
	print("Staff eligibility: %d configurations checked against the specification tables." % configurations)

	for reach: Notes.Reach in Notes.Reach.values():
		_check(_midi_ids(Notes.staff_pool(1 << 4, 1, reach).pitches) == FIRST, "treble C4–B4 always includes D4")
		_check(_midi_ids(Notes.staff_pool(1 << 5, 1, reach).pitches) == SECOND, "treble C5–B5 always includes G5, A5 and B5")
		_check(_midi_ids(Notes.staff_pool(1 << 2, 2, reach).pitches) == GREAT, "bass C2–B2 always includes C2 and D2")
		_check(_midi_ids(Notes.staff_pool(1 << 3, 2, reach).pitches) == SMALL, "bass C3–B3 always includes B3")
	var bass := _midi_ids(Notes.staff_pool(1 << 4, 2, Notes.Reach.STAFF).pitches)
	_check(bass == [60], "bass Middle C exception does not admit neighboring D4")
	var small := _midi_ids(Notes.staff_pool(1 << 3, 1, Notes.Reach.STAFF).pitches)
	_check(small.is_empty(), "treble only staff excludes B3 and does not inject C4")
	_check(_midi_ids(Notes.staff_pool(1 << 2, 1, Notes.Reach.FIVE).pitches) == [45, 47], "treble five reaches A2 and B2")
	_check(_midi_ids(Notes.staff_pool(1 << 5, 2, Notes.Reach.FIVE).pitches) == [72, 74, 76], "bass five reaches C5, D5 and E5")


func _check_matrix_preview(expected: Dictionary, available: int, octaves: int, context: String) -> void:
	_menu._refresh_staff()
	var map := _menu._octave_map
	var expected_midi := {}
	var expected_treble := {}
	var expected_bass := {}
	for id: int in expected:
		@warning_ignore("integer_division")
		var midi := id / 2
		expected_midi[midi] = true
		var row := expected_treble if id % 2 == 0 else expected_bass
		row[id] = expected[id]
	_check(map._eligible_keys == expected_midi and map._selected_octaves == (octaves & available),
		"preview keyboard exactly matches specification for " + context)
	for octave in range(1, 7):
		var bit := 1 << octave
		_check(_octave(octave).disabled == ((available & bit) == 0)
			and _octave(octave).button_pressed == ((available & octaves & bit) != 0),
			"map sector availability and selection match the specification for " + context)
	_check(_written_pairs(map._treble) == expected_treble and map._treble.size() == expected_treble.size()
		and _written_pairs(map._bass) == expected_bass and map._bass.size() == expected_bass.size(),
		"preview staff rows exactly match specification for " + context)
	_check(_menu._start.disabled == expected.is_empty(), "Start reflects the pool for " + context)


static func _written_pairs(pitches: Array[Notes.Pitch]) -> Dictionary:
	var written := {}
	for pitch in pitches:
		written[pitch.midi * 2 + pitch.clef] = [pitch.octave, pitch.letter, pitch.step]
	return written


static func _expected_pool(octaves: int, clefs: int, reach: int) -> Dictionary:
	var expected := {}
	for clef in range(2):
		if (clefs & (1 << clef)) == 0:
			continue
		for octave in range(1, 7):
			if (octaves & (1 << octave)) == 0:
				continue
			for midi: int in EXPECTED_MIDI[clef][reach][octave - 1]:
				var letter := NATURALS.find(midi % 12)
				var step := (octave - 4) * 7 + letter - 2 if clef == 0 else (octave - 2) * 7 + letter - 4
				expected[midi * 2 + clef] = [octave, letter, step]
	return expected


func _check_cycles() -> void:
	var bag := NoteBag.new()
	_check(bag.next() == null, "empty bag returns immediately")
	for clefs in range(1, 4):
		for reach: Notes.Reach in Notes.Reach.values():
			var pool := Notes.staff_pool(Notes.ALL_OCTAVES, clefs, reach).pitches
			var expected := _expected_pool(126, clefs, reach)
			bag.use_questions(pool, [clefs, reach])
			var last: Notes.Pitch
			var first_order: Array[int] = []
			var different_order := false
			for cycle in range(10):
				var drawn: Array[int] = []
				for index in range(pool.size()):
					var pitch := bag.next()
					var id := pitch.midi * 2 + pitch.clef
					_check(expected.has(id) and not drawn.has(id), "bag draws each eligible written pitch once")
					_check(last == null or (pitch.midi != last.midi and pitch.letter != last.letter),
						"no avoidable pitch and answer-key repeats in full cycles")
					drawn.append(id)
					last = pitch
				if cycle == 0:
					first_order = drawn
				else:
					different_order = different_order or drawn != first_order
			_check(different_order, "shuffles between cycles")
	var middle_c_duet := Notes.staff_pool(1 << 4, 3, Notes.Reach.STAFF).pitches
	bag.use_questions(middle_c_duet, [4])
	var middle_c_clefs := 0
	for index in range(middle_c_duet.size()):
		var pitch := bag.next()
		if pitch.midi == 60:
			middle_c_clefs |= 1 << pitch.clef
	_check(middle_c_clefs == 3, "same MIDI pitch in both clefs gets both written questions")
	bag.use_questions(Notes.staff_pool(1 << 4, 2, Notes.Reach.STAFF).pitches, [5])
	_check(bag.next().midi == 60 and bag.next().midi == 60, "single pitch safely repeats across cycles")
	bag.use_questions([], [6])
	_check(bag.next() == null, "changing to empty pool clears previous questions")


func _check_core_gameplay() -> void:
	await _activate(_menu._mode_buttons[Settings.Mode.STAFF])
	await _capture_pool("01-treble-first-only")
	await _check_game_cycle(1 << 4, 1, Notes.Reach.STAFF, 62, "09-game-d4")

	# Leave a partially consumed cycle, change the allowance and change it back before starting.
	await _activate(_menu._start)
	_app._show_menu()
	await _settle()
	await _activate(_menu._start)
	_check(_game._bag._questions.size() == FIRST.size() - 2, "unchanged settings resume the current cycle")
	_app._show_menu()
	await _settle()
	await _activate(_menu._staff_reach_buttons[Notes.Reach.THREE])
	await _activate(_menu._staff_reach_buttons[Notes.Reach.STAFF])
	await _check_game_cycle(1 << 4, 1, Notes.Reach.STAFF)

	await _activate(_menu._start)
	_app._show_menu()
	await _settle()
	await _activate(_octave(5))
	await _activate(_octave(4))
	await _capture_pool("02-treble-second-only")
	await _check_game_cycle(1 << 5, 1, Notes.Reach.STAFF, 83, "10-game-b5")

	await _activate(_octave(4))
	await _capture_pool("03-treble-first-second-only")
	await _check_game_cycle((1 << 4) | (1 << 5), 1, Notes.Reach.STAFF)
	await _activate(_octave(4))
	await _activate(_octave(5))

	await _activate(_menu._staff_clef_buttons[1])
	await _activate(_octave(2))
	await _capture_pool("04-bass-great-small-only")
	await _check_game_cycle((1 << 2) | (1 << 3), 2, Notes.Reach.STAFF, 36, "11-game-bass-c2")
	await _activate(_octave(2))
	await _activate(_octave(3))

	await _activate(_menu._staff_reach_buttons[Notes.Reach.THREE])
	await _activate(_octave(1))
	await _capture_pool("07-bass-contra-three")
	await _activate(_octave(1))
	await _activate(_menu._staff_clef_buttons[0])
	await _activate(_octave(4))
	await _activate(_octave(3))
	await _capture_pool("05-treble-small-three")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.FIVE])
	_check(_midi_ids(_settings.staff_pool().pitches) == SMALL, "five ledger lines complete the extended small octave")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.STAFF])
	_check(_settings.staff_pool().pitches.is_empty() and _menu._start.disabled,
		"returning to Only Staff removes exactly the extended small octave")
	await _activate(_menu._staff_reach_buttons[Notes.Reach.THREE])
	await _activate(_octave(3))
	await _activate(_menu._staff_reach_buttons[Notes.Reach.FIVE])
	await _activate(_octave(6))
	await _capture_pool("06-treble-third-five")
	await _activate(_menu._staff_clef_buttons[2])
	await _activate(_octave(3))
	await _activate(_octave(2))
	await _activate(_octave(6))
	await _capture_pool("08-both-mixed-five")
	await _check_game_cycle((1 << 2) | (1 << 4) | (1 << 6), 3, Notes.Reach.FIVE)
	await _activate(_menu._back)


func _check_game_cycle(octaves: int, clefs: int, reach: Notes.Reach, capture_midi := -1, label := "") -> void:
	var expected := _expected_pool(octaves, clefs, reach)
	_check(_settings.staff_configuration() == [octaves, clefs, reach], "scenario selects the intended configuration")
	await _activate(_menu._start)
	_check(_game.visible and _game._staff.target != null, "scenario launches real Staff gameplay")
	if not _game.visible or _game._staff.target == null:
		return
	_check(_game._bag._questions.size() == expected.size() - 1, "a changed configuration starts a full shuffle cycle")
	var played: Array[Notes.Pitch] = []
	var last: Notes.Pitch
	for index in range(expected.size()):
		var pitch := _game._staff.target
		played.append(pitch)
		_check(_game._answer == pitch.letter and _game._staff._step_y(pitch.step) > 0.0
			and _game._staff._step_y(pitch.step) < _game._staff.size.y, "eligible note fits and uses its natural answer key")
		_check(last == null or pitch.midi != last.midi, "real gameplay avoids repeating the same MIDI pitch where possible")
		last = pitch
		if pitch.midi == capture_midi:
			if not _headless:
				await _capture(label)
			var sounds := _played.size()
			_play_key(pitch.letter)
			_check(_game._piano.correct and _played.size() == sounds + 1 and _played.back() == pitch.midi,
				"the restored note accepts its white key and sounds its exact MIDI pitch")
			if index + 1 < expected.size():
				if _game._feedback.is_stopped():
					_game._next_note()
				else:
					await _game._feedback.timeout
		elif index + 1 < expected.size():
			_game._next_note()
	_check(_written_pairs(played) == expected and _game._bag._questions.is_empty(),
		"actual gameplay completes exactly one cycle of every required written pitch")
	_app._show_menu()
	await _settle()


func _check_migration() -> void:
	var path := _folder.path_join("migration.cfg")
	var config := ConfigFile.new()
	var prefs := Settings.new(path)
	config.set_value("menu", "sound_enabled", false)
	config.set_value("harmony", "by_measure", false)
	config.set_value("menu", "untouched", "keep")
	config.set_value("menu", "range_mask", 1)
	config.save(path)
	prefs.load_settings()
	_check(prefs.staff_configuration() == DEFAULT, "0.7.2 factory mask uses the new default")
	for mask in range(2, 16):
		config.set_value("menu", "range_mask", mask)
		config.save(path)
		prefs.load_settings()
		var pairs := []
		for index in range(4):
			if (mask & (1 << index)) != 0:
				pairs.append([[4, 5, 2, 3][index], int(index >= 2)])
		_check(not prefs.staff_pool().pitches.is_empty(), "legacy mask still offers practice %d" % mask)
		for pitch in prefs.staff_pool().pitches:
			_check([pitch.octave, int(pitch.clef)] in pairs, "legacy mask introduces no octave/clef pair")

	config.set_value("staff", "version", 1)
	config.set_value("staff", "octaves", (1 << 7) | (1 << 3) | (1 << 5))
	config.set_value("staff", "clefs", 3)
	config.set_value("staff", "reach", 4)
	config.set_value("staff", "exercise", 2)
	config.set_value("staff", "legacy_pairs", 0)
	config.save(path)
	prefs.load_settings()
	_check(prefs.staff_configuration() == [(1 << 3) | (1 << 5), 3, Notes.Reach.THREE]
		and prefs.staff_pool().pitches.size() > 10, "experimental fields map to the six octaves and discard landmark exercise")
	prefs.save()
	var migrated := Settings.new(path)
	migrated.load_settings()
	config = ConfigFile.new()
	config.load(path)
	_check(migrated.staff_configuration() == prefs.staff_configuration() and not migrated.sound_enabled
		and not migrated.harmony_by_measure and config.get_value("menu", "untouched") == "keep"
		and config.get_value("staff", "version") == 2 and not config.has_section_key("staff", "exercise")
		and not config.has_section_key("staff", "legacy_pairs"), "v2 round-trip preserves unrelated saved data")

	config.set_value("staff", "version", 1)
	config.set_value("staff", "octaves", (1 << 4) | (1 << 2))
	config.set_value("staff", "clefs", 3)
	config.set_value("staff", "reach", 4)
	config.set_value("staff", "legacy_pairs", (1 << 4) | (1 << (2 + 9)))
	config.save(path)
	prefs.load_settings()
	_check(prefs.staff_clefs == 3 and prefs.staff_octaves == 1 << 2
		and _midi_ids(prefs.staff_pool().pitches) == [36, 38, 40, 41, 43, 45, 47],
		"legacy locked combinations keep the representable octave and never add a new pair")
	config.set_value("staff", "octaves", 1 << 4)
	config.set_value("staff", "clefs", 2)
	config.set_value("staff", "reach", 0)
	config.set_value("staff", "legacy_pairs", 0)
	config.save(path)
	prefs.load_settings()
	_check(prefs.staff_clefs == 2 and prefs.staff_pool().pitches.is_empty(),
		"a previously empty bass first octave stays empty despite the new C4 rule")
	config.set_value("staff", "octaves", 1 << 7)
	config.save(path)
	prefs.load_settings()
	_check(prefs.staff_octaves == 0 and prefs.staff_pool().pitches.is_empty(), "out-of-scope legacy selection stays empty")
	config.set_value("staff", "octaves", "damaged")
	config.save(path)
	prefs.load_settings()
	_check(prefs.staff_configuration() == DEFAULT, "corrupt staff data uses the factory settings")


func _check_ui() -> void:
	await _activate(_menu._mode_buttons[Settings.Mode.STAFF])
	_check(_settings.staff_configuration() == DEFAULT and _menu._staff_clef_buttons[0].button_pressed
		and _menu._staff_reach_buttons[0].button_pressed and _octave(4).button_pressed,
		"fresh menu shows treble, first octave and only staff")
	_check(not _menu._start.disabled and _menu._start.text == "СТАРТ", "Start is enabled")
	_check_layout()
	var map := _menu._octave_map
	_check(_menu._scroll.get_global_rect().grow(1.0).encloses(map.get_global_rect()),
		"the whole default preview fits above Start without scrolling")
	_check(not _menu._scroll.get_v_scroll_bar().visible, "default layout does not scroll")
	await _activate(_menu._staff_clef_buttons[2])
	await _activate(_menu._staff_reach_buttons[Notes.Reach.FIVE])
	await _activate(_octave(1))
	await _activate(_octave(6))
	_check(_octave(1).button_pressed and _octave(6).button_pressed and _menu._staff_clef_buttons[2].button_pressed,
		"mixed clefs support nonadjacent low and high selections together")
	await _capture_pool("09-both-clefs-wide-range")
	_check_layout()
	var scroll_rect := _menu._scroll.get_global_rect()
	if map.get_global_rect().end.y > scroll_rect.end.y:
		_menu._scroll.ensure_control_visible(map)
		await _settle()
		_check(scroll_rect.grow(1.0).encloses(map.get_global_rect()), "scrolling reveals the complete two-clef preview")
		if not _headless:
			await _capture("09-both-clefs-scrolled")
	var reloaded := Settings.new(_settings._path)
	reloaded.load_settings()
	_check(reloaded.staff_configuration() == _settings.staff_configuration(), "controls persist all three preferences")
	_check(map._treble.size() > 0 and map._bass.size() > 0, "both preview rows contain independently positioned notes")

	await _activate(_menu._start)
	_check(_game.visible and _game._staff.visible and _game._piano.visible and not _menu.visible,
		"Start launches one written question and the original answer keyboard")
	var showed_high := false
	var showed_low := false
	var showed_octave_label := false
	var actual_pool := _settings.staff_pool().pitches
	for index in range(actual_pool.size()):
		var pitch := _game._staff.target
		_check(actual_pool.has(pitch) and _game._answer == pitch.letter, "game consumes the same pool as the visualization")
		_check(_game._octave.text == Notes.octave_label(pitch.octave), "game displays only the current target's full octave name")
		if pitch.clef == Notes.Clef.TREBLE and pitch.midi == 95:
			await _capture_notation("08-game-treble-ledgers", pitch)
			showed_high = true
		if pitch.clef == Notes.Clef.BASS and pitch.midi == 24:
			await _capture_notation("09-game-bass-ledgers", pitch)
			showed_low = true
		if pitch.octave == 3 and not _headless and not showed_octave_label:
			await _capture("10-game-octave-label")
			showed_octave_label = true
		if index + 1 < actual_pool.size():
			_game._next_note()
	_check(showed_high and showed_low, "both clefs reached their high/low ledger questions in one shuffled cycle")
	await _check_game_feedback()

	_app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	_check(_menu._scroll.visible and _menu._settings_pages[Settings.Mode.STAFF].visible
		and _settings.staff_configuration() == reloaded.staff_configuration(), "Back from gameplay retains the current settings session")
	await _activate(_menu._back)
	await _activate(_menu._mode_buttons[Settings.Mode.STAFF])
	_check(_settings.staff_configuration() == DEFAULT and _octave(4).button_pressed
		and _menu._staff_reach_buttons[0].button_pressed and _menu._staff_clef_buttons[0].button_pressed,
		"entering Staff again from Workspace starts with defaults")
	await _activate(_menu._staff_clef_buttons[1])
	await _activate(_menu._back)
	await _activate(_menu._mode_buttons[Settings.Mode.STAFF])
	_check(_settings.staff_configuration() == DEFAULT, "every fresh entry resets all three Staff settings")
	await _activate(_menu._back)
	await _activate(_menu._mode_buttons[Settings.Mode.NAMES])
	_check(_menu._start.text == "Начать", "Note Names retains its original settings")
	await _activate(_menu._naming_buttons[1])
	await _activate(_menu._start)
	_check(_game.visible and not _game._staff.visible and _game._note_name.text == Notes.LETTERS[_game._answer],
		"Note Names still uses the selected naming style")
	var seen := {}
	for index in range(7):
		seen[_game._answer] = true
		_check(_game._note_name.text == Notes.LETTERS[_game._answer], "Note Names displays the seven shuffled pitches")
		if index < 6:
			_game._next_note()
	_check(seen.size() == 7, "Note Names finishes a seven-question cycle")


func _check_game_feedback() -> void:
	var target := _game._staff.target
	var wrong := (target.letter + 1) % 7
	var heard := _played.size()
	await _activate(_game._sound)
	_play_key(wrong)
	_check(not _app._audio.enabled and _played.size() == heard and _game._piano.highlighted_key == wrong
		and not _game._piano.correct and _game._staff.mistake == wrong, "muted wrong answer preserves red feedback without sound")
	await _activate(_game._sound)
	var voice_index: int = _app._audio._next_key
	_play_key(target.letter)
	var player: AudioStreamPlayer = _app._audio._keys[voice_index]
	var anchor := clampi(PianoAudio.free_sample_midi(target.midi), 36, 84)
	_check(_app._audio.enabled and _played.size() == heard + 1 and _played.back() == target.midi
		and player.stream == PianoAudio.sample_at(anchor)
		and is_equal_approx(player.pitch_scale, pow(2.0, (target.midi - anchor) / 12.0)),
		"unmuted answer plays the displayed MIDI pitch through the existing sampled voice")
	_check(_game._piano.correct and _game._staff.mistake == -1 and _game._staff.target_ink != Staff.INK,
		"correct answer is green and clears the wrong note")
	await create_timer(_game._feedback.wait_time + 0.06).timeout
	_check(_game._staff.target.midi != target.midi and _game._piano.highlighted_key == -1,
		"next question arrives automatically and clears feedback")


func _check_layout() -> void:
	var page: VBoxContainer = _menu._settings_pages[Settings.Mode.STAFF]
	var map := _menu._octave_map
	var scroll := _menu._scroll.get_global_rect()
	var start := _menu._start.get_global_rect()
	_check(_menu.get_global_rect().encloses(start) and scroll.end.y <= start.position.y, "Start is fixed below scrolling content")
	_check(page.get_child_count() == 4 and page.get_child(2) == map and map.get_child_count() == 6,
		"the map sits between the clef and ledger sections and owns all six octave controls")
	var previous := -INF
	for section: Control in page.get_children():
		var rect := section.get_global_rect()
		_check(previous <= rect.position.y and rect.position.x >= scroll.position.x and rect.end.x <= scroll.end.x + 1.0,
			"Staff sections fit horizontally and maintain vertical order")
		previous = rect.end.y
	var sector_width := (map.size.x - Map.INSET * 2.0) / 6.0
	for index in range(6):
		var sector := _octave(index + 1)
		_check(is_equal_approx(sector.size.x, sector_width)
			and is_equal_approx(sector.position.x, Map.INSET + index * sector_width)
			and sector.get_rect().end.y >= map._key_top() + Map.KEY_HEIGHT + Map.LABEL_HEIGHT - 8.0,
			"sector spans its aligned staff, keyboard and label column")
		_check((root.get_final_transform() * sector.get_global_rect()).size.x >= 44.0, "comfortable sector width")
	_check(not _menu._scroll.get_v_scroll_bar().visible, "map and ledger controls fit in the portrait viewport")
	for button: Button in _menu._staff_clef_buttons + _menu._staff_reach_buttons:
		_check(button.get_global_rect().position.x >= scroll.position.x
			and button.get_global_rect().end.x <= scroll.end.x + 1.0, "control fits horizontally")
		var height := (root.get_final_transform() * button.get_global_rect()).size.y
		_check(height >= 40.0, "comfortable compact touch target")
		var font := button.get_theme_font("font")
		var points := button.get_theme_font_size("font_size")
		if not button.text.is_empty():
			var wrapped := TextParagraph.new()
			wrapped.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			wrapped.width = button.size.x - button.get_theme_stylebox("normal").get_minimum_size().x
			wrapped.add_string(button.text, font, points)
			_check(wrapped.get_size().y <= button.size.y, "wrapped button text fits: " + button.text)
		for child: Label in button.find_children("*", "Label", true, false):
			_check(button.get_global_rect().grow(0.5).encloses(child.get_global_rect()),
				"clef text fits: %s, %s within %s" % [child.text, child.get_global_rect(), button.get_global_rect()])
			_check(child.get_visible_line_count() == child.get_line_count(), "all clef text lines are visible")
			_check(child.get_line_count() == 1, "Russian clef caption stays on one line")


func _staff_layout_rects() -> Array[Rect2]:
	var controls := [_menu._scroll, _menu._start, _menu._octave_map]
	controls.append_array(_menu._octave_map._sectors)
	controls.append_array(_menu._staff_clef_buttons)
	controls.append_array(_menu._staff_reach_buttons)
	var bounds: Array[Rect2] = []
	for control: Control in controls:
		bounds.append(control.get_global_rect())
	return bounds


func _capture_pool(label: String) -> void:
	var map := _menu._octave_map
	var pitches := _settings.staff_pool().pitches
	var expected := _expected_pool(_settings.staff_octaves, _settings.staff_clefs, _settings.staff_reach)
	var expected_keys := {}
	for id: int in expected:
		@warning_ignore("integer_division")
		expected_keys[id / 2] = true
	_check(_written_pairs(pitches) == expected, "screenshot scenario matches the specification")
	_check(map._eligible_keys.size() == expected_keys.size()
		and (map._treble.size() + map._bass.size()) == pitches.size(), "preview covers the pool without extra pitches")
	for pitch in pitches:
		var row := map._treble if pitch.clef == Notes.Clef.TREBLE else map._bass
		_check(map._eligible_keys.has(pitch.midi) and row.has(pitch), "preview uses the actual pitch and clef objects")
	if _headless:
		return
	_menu._scroll.scroll_vertical = 0
	await _settle()
	var image := await _capture(label)
	var width := (map.size.x - 2.0 * Map.INSET) / 42.0
	var key_top := map._key_top()
	_check(Map.INSET < key_top and key_top + Map.KEY_HEIGHT < map.size.y, "staff is above keys and octave labels are below")
	for octave in range(1, 7):
		var band := 1 << octave
		var available := (_settings.staff_pool().available_octaves & band) != 0
		var selected := (_settings.staff_octaves & band) != 0
		var neutral := Map.KEY_INK if available else Map.MUTED_KEY
		if selected:
			neutral = Map.SELECTED_KEY
		for letter in range(7):
			var x := Map.INSET + width * ((octave - 1) * 7 + letter + 0.5)
			var pixel := _pixel(image, map.global_position + Vector2(x, key_top + Map.KEY_HEIGHT * 0.76))
			var eligible := Notes.midi_for(octave, letter) in expected_keys
			_check(pixel.to_rgba32() == (Map.ELIGIBLE_KEY if eligible else neutral).to_rgba32(),
				"on-screen natural key color matches pool for %s octave %d note %d" % [label, octave, letter])
		for boundary in range(1, 7):
			var x := Map.INSET + width * ((octave - 1) * 7 + boundary)
			var pixel := _pixel(image, map.global_position + Vector2(x + width * 0.14, key_top + 20.0))
			_check((pixel.r < 0.18) == (boundary in [1, 2, 4, 5, 6]), "30 black keys follow the correct pattern")
		var c_key := map._white_key_rect((octave - 1) * 7, width)
		var marker := map.global_position + Vector2(c_key.get_center().x, c_key.position.y + c_key.size.y * 0.91)
		var ink := _pixel(image, marker)
		_check((ink.r < 0.4 and ink.g - ink.r > 0.14) == (octave == 4), "only true C4 has a dedicated keyboard marker")
	var button := _octave(4)
	var dot := _pixel(image, Vector2(button.get_global_rect().end.x - 10.0, map.global_position.y + key_top + Map.KEY_HEIGHT + 10.0))
	var expected_dot := Map.ORIENTATION_INK
	_check(absf(dot.r - expected_dot.r) < 0.12 and absf(dot.g - expected_dot.g) < 0.12,
		"first-octave orientation dot is visible regardless of selection")

	var scroll_rect := _menu._scroll.get_global_rect()
	if map.get_global_rect().end.y > scroll_rect.end.y + 0.5:
		_menu._scroll.ensure_control_visible(map)
		await _settle()
		_check(scroll_rect.grow(1.0).encloses(map.get_global_rect()), "the entire preview fits after vertical scrolling")
		image = await _capture(label + "-scrolled")
	var top := Map.INSET
	var height := key_top - top
	if _settings.staff_clefs == Notes.ALL_CLEFS:
		_check_preview_row(image, map._treble, top, height * 0.5, width)
		_check_preview_row(image, map._bass, top + height * 0.5, height * 0.5, width)
	else:
		_check_preview_row(image, pitches, top, height, width)


func _check_preview_row(image: Image, pitches: Array[Notes.Pitch], top: float, height: float, width: float) -> void:
	var geometry := Map.StaffGeometry.new(top, height, width)
	var step := geometry.half_space
	var radii := geometry.head_radii
	var angle := Map.NOTEHEAD_TILT
	var outer_x := Vector2(radii.x * cos(angle), radii.y * sin(angle)).length()
	var outer_y := Vector2(radii.x * sin(angle), radii.y * cos(angle)).length()
	_check(outer_y >= step * 0.9 and outer_y <= step and outer_x > outer_y,
		"tilted notehead fills nearly a staff space and retains oval proportions")
	_check(outer_x * 2.0 < width and geometry.ledger_half_width > outer_x
		and geometry.ledger_half_width * 2.0 < width, "adjacent heads and ledger segments stay in their own columns")
	_check(is_equal_approx(geometry.y_at(1), (geometry.y_at(0) + geometry.y_at(2)) * 0.5)
		and is_equal_approx(geometry.y_at(-2) - geometry.y_at(0), 2.0 * step),
		"staff, spaces and ledgers use the same step scale")
	_check(geometry.y_at(19) - outer_y > top and geometry.y_at(-11) + outer_y < top + height,
		"the full five-ledger range and head contours fit the row")
	var origin := _menu._octave_map.global_position
	for pitch in pitches:
		var index := (pitch.octave - 1) * 7 + pitch.letter
		var x := Map.INSET + width * (index + 0.5)
		var center := root.get_final_transform() * (origin + Vector2(x, geometry.y_at(pitch.step)))
		var mid := _notehead_pixel_center(image, center)
		_check(absf(mid - center.y) <= 1.25, "rendered notehead centers on diatonic step %d" % pitch.step)
		for ledger in Notes.ledger_steps(pitch.step):
			# Sample a line clear of the head's antialiased edge.
			if absi(ledger - pitch.step) >= 2:
				var location := origin + Vector2(x, geometry.y_at(ledger))
				var pixel := Vector2i(root.get_final_transform() * location)
				var line_ink := maxf(image.get_pixelv(pixel).r, image.get_pixelv(pixel + Vector2i.UP).r)
				line_ink = maxf(line_ink, image.get_pixelv(pixel + Vector2i.DOWN).r)
				_check(line_ink > 0.22, "ledger ink is within one raster pixel of its exact staff step")


static func _notehead_pixel_center(image: Image, center: Vector2) -> float:
	var weighted_y := 0.0
	var coverage := 0.0
	for y in range(floori(center.y - 4.0), ceili(center.y + 4.0)):
		for x in range(floori(center.x - 2.0), ceili(center.x + 2.0)):
			var pixel := image.get_pixel(x, y)
			if pixel.g > 0.45 and pixel.g - pixel.b > 0.012:
				var weight := pixel.g - pixel.b
				weighted_y += (y + 0.5) * weight
				coverage += weight
	return weighted_y / coverage if coverage > 0.0 else INF


func _capture_notation(label: String, pitch: Notes.Pitch) -> void:
	var notation := _game._staff
	var ledgers := Notes.ledger_steps(pitch.step)
	_check(ledgers.size() >= 5 and notation._step_y(pitch.step) > 0
		and notation._step_y(pitch.step) < notation.size.y, "extreme note and ledger lines fit the staff view")
	if _headless:
		return
	var image := await _capture(label)
	var x := lerpf(50.0, notation.size.x - 50.0, 0.63)
	for line in ledgers:
		var ledger := notation.global_position + Vector2(x - notation._space * 0.72, notation._step_y(line))
		var pixel := _pixel(image, ledger)
		var neighbor := _pixel(image, ledger + Vector2(0, notation._space * 0.24))
		_check(pixel.r - neighbor.r > 0.27, "each ledger line is visible at the rendered diatonic position")


func _octave(octave: int) -> Button:
	return _menu._octave_map._sectors[octave - 1]


static func _midi_ids(pitches: Array[Notes.Pitch]) -> Array[int]:
	var ids: Array[int] = []
	for pitch in pitches:
		if pitch.midi not in ids:
			ids.append(pitch.midi)
	ids.sort()
	return ids


func _activate(button: Button) -> void:
	for scroll in [_menu._home_scroll, _menu._scroll]:
		if scroll.visible and scroll.is_ancestor_of(button):
			scroll.ensure_control_visible(button)
	await _settle()
	_click(button.get_global_rect().get_center())
	await _settle()


func _play_key(letter: int) -> void:
	var key: Rect2 = _game._piano.white_rect(letter)
	_click(_game._piano.global_position + Vector2(key.get_center().x, key.end.y - 20.0))


func _tap(button: Button, map_y: float) -> void:
	_menu._scroll.ensure_control_visible(button)
	await _settle()
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		var point := Vector2(button.get_global_rect().get_center().x, _menu._octave_map.global_position.y + map_y)
		event.position = root.get_final_transform() * point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _settle()


func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(label: String) -> Image:
	var focused := root.gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	await _settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUTPUT.path_join("%dx%d-%s.png" % [_window.x, _window.y, label])
	_check(image.save_png(path) == OK, "saved " + label)
	return image


func _pixel(image: Image, point: Vector2) -> Color:
	var pos := Vector2i(root.get_final_transform() * point).clamp(Vector2i.ZERO, image.get_size() - Vector2i.ONE)
	return image.get_pixelv(pos)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		if _failures <= 30:
			printerr("FAIL: " + description)
