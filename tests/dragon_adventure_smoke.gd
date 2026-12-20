extends SceneTree

const Main := preload("res://main.tscn")
const Adventure := preload("res://dragon_adventure/adventure.gd")
const Family := preload("res://dragon_adventure/family.gd")
const Round := preload("res://dragon_adventure/round.gd")
const Profile := preload("res://dragon_adventure/profile.gd")
const Stage := preload("res://dragon_adventure/forest_stage.gd")
const Rig := preload("res://dragon_adventure/dragon_rig.gd")
const Settings := preload("res://scripts/settings.gd")
const Bridge := preload("res://scripts/midi_input.gd")
const Staff := preload("res://scripts/staff.gd")
const OUTPUT := "res://builds/screenshots/0.7.20-dragon-adventure"

var _folder := "res://.godot/dragon-adventure-test-%d" % OS.get_process_id()
var _midi: Bridge
var _played: Array[int] = []
var _checks := 0
var _failed := 0
var _app_checked := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	_check_rules()
	_check_profiles()
	_check_motion_model()
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(360, 732)
	await _check_app()
	_check(_app_checked, "the Adventure integration tour completed")
	for name in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(name))
	DirAccess.remove_absolute(_folder)
	print("Dragon Adventure: %d checks, %d failures" % [_checks, _failed])
	quit(int(_failed > 0))


func _check_rules() -> void:
	var expected := [
		[60, 62, 64, 65], [60, 62, 64, 65, 67, 69, 71], [60, 62, 64, 65, 67, 69, 71],
		[72, 74, 76, 77, 79, 81, 83],
		[60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81, 83],
		[48, 50, 52, 53, 55, 57, 59],
	]
	for index in Family.LEVELS.size():
		var level := Family.LEVELS[index]
		_check(level.notes == expected[index] and level.clef == int(index == 5)
			and level.keyboard_octaves == (2 if index == 4 else 1), "level configuration " + level.title)
		var round := Round.new(level)
		var previous := -1
		for cycle in 5:
			var values: Array[int] = []
			for pitch in level.notes:
				var note := round.target
				_check(previous != note, "bag prevents repeats across questions")
				values.append(note)
				previous = note
				round.submit(note)
			values.sort()
			_check(values == expected[index], "bag contains every exact pitch for " + level.title)
		_check(round.stars == floori(5.0 * level.notes.size() / 3.0) and round.magic == 10,
			"every correct answer counts and magic caps at ten")
		_check(round.submit(round.target - 12) == Round.Result.WRONG and round.magic == 7 and round.streak == 0,
			"the note name in a wrong octave is a mistake")
		var same := round.target
		_check(round.submit(same) == Round.Result.CORRECT and round.target != same and round.streak == 0
			and round.consecutive_errors == 0 and round.magic == 8,
			"correct retry advances immediately and the missed question does not count towards a star")

	var forest := Round.new(Family.LEVELS[0])
	for pitch in [-1, 128, 61, 63, 66, 68, 70, 67, 69, 71]:
		_check(forest.submit(pitch) == Round.Result.IGNORED, "Forest ignores chromatic and inactive playable keys")
	var repeated := forest.target
	forest.submit(repeated)
	for attempt in 12:
		forest.submit(repeated)
	_check(forest.stars == 0 and forest.magic == 0 and forest.consecutive_errors == 2,
		"repeated identical attacks cannot farm answers and the error reaction saturates")


func _check_profiles() -> void:
	var pilot := ConfigFile.new()
	pilot.set_value("forest", "stars", 12)
	_check(pilot.save(_folder.path_join("dragon_adventure.cfg")) == OK, "seed pilot stars")
	var player := Profile.new(_folder, false)
	var god := Profile.new(_folder, true)
	_check(player.stars(0) == 12 and player.is_available(1) and not player.is_available(2)
		and god.stars(0) == 0 and god.is_available(5), "pilot migration opens only Sun in Player")
	pilot.set_value("forest", "stars", 99)
	pilot.save(_folder.path_join("dragon_adventure.cfg"))
	var player_reload := Profile.new(_folder, false)
	_check(player_reload.stars(0) == 12, "completed migration never merges the legacy data again")
	var forest := Family.LEVELS[0]
	var sun := Family.LEVELS[1]
	var god_round := Round.new(forest)
	god_round.stars = 300
	god_round.magic = 10
	god_round.streak = 2
	god.write_progress(forest, god_round.progress())
	god.select_dragon(5)
	var god_reload := Profile.new(_folder, true)
	_check(god_reload.selected() == 5 and god_reload.stars(0) == 300
		and god_reload.read_progress(forest).magic == 10 and player_reload.selected() == 0,
		"selected dragon, magic and stars persist only in the active profile")
	var foreign_copy := god_reload.read_progress(forest)
	foreign_copy.bag.clear()
	_check(not god_reload.read_progress(forest).bag.is_empty(), "profile returns a detached progress snapshot")
	player.write_progress(forest, {"stars": 35, "magic": 7})
	_check(not player.is_available(2), "extra Forest stars cannot open Flower")
	player.write_progress(sun, {"stars": 10})
	player.write_progress(sun, {"stars": 0})
	_check(Profile.new(_folder, false).is_available(2) and not player.is_available(3),
		"Sun opens Flower permanently without consuming stars or opening Cloud")
	god.reset_test_progress()
	player.reset_test_progress()
	_check(god.stars(0) == 0 and god.selected() == 0 and player.stars(0) == 35,
		"reset only clears the test file")
	var player_path := _folder.path_join("dragon_adventure_player.cfg")
	_check(DirAccess.rename_absolute(player_path, player_path + ".bak") == OK
		and Profile.new(_folder, false).stars(0) == 35, "interrupted replacement can reload the previous save")
	_check(DirAccess.rename_absolute(player_path + ".bak", player_path) == OK, "restore the test fixture")
	# The integration tour starts from an unmodified Player profile with a single playable card.
	DirAccess.remove_absolute(player_path)
	DirAccess.remove_absolute(_folder.path_join("dragon_adventure.cfg"))


func _check_motion_model() -> void:
	var stage := Stage.new()
	stage.level = Family.LEVELS[2]
	var visited := {}
	var compliant := true
	var continuous := true
	var tick := 1.0 / 120.0
	for step in 720:
		if step % 18 == 0:
			stage.advance()
		var before := stage.speed
		stage._travel(tick)
		visited[stage._gate_index()] = true
		var change := stage.speed - before
		compliant = compliant and stage.speed <= Stage.MAX_SPEED and stage.distance <= stage.goal
		compliant = compliant and change <= Stage.ACCELERATION * tick + 0.00001
		compliant = compliant and change >= -Stage.BRAKING * tick - 0.00001
		if step > 45:
			continuous = continuous and stage.speed > 0.12
	_check(compliant and continuous, "sustained rapid answers preserve continuous, speed-limited, eased travel")
	_check(visited.size() == 3, "Flower cycles through stone, mushroom and branch gates during flight")
	for step in 240:
		stage._travel(tick)
	_check(is_zero_approx(stage.speed) and is_equal_approx(stage._gate_x(stage.goal), Stage.WAIT_X),
		"the final advance ends at the expected gate position with zero speed")
	stage.free()


func _check_app() -> void:
	var app = Main.instantiate()
	app.preferences = Settings.new(_folder.path_join("settings.cfg"))
	root.add_child(app)
	_midi = root.get_node("MidiInput")
	_midi._set_connection("idle", "", "")
	app._audio.note_started.connect(func(note: int) -> void: _played.append(note))
	var former_size := root.size
	var former_scale := root.content_scale_size
	var menu: Control = app._menu
	menu._select_mode(Settings.Mode.CHORDS)
	menu._info.pressed.emit()
	var info: Control = menu._credits
	info._dragon.pressed.emit()
	await process_frame
	var game: Adventure = app._adventure
	if game == null:
		_check(false, "Adventure opens from About")
		app.queue_free()
		return
	game.progress_directory = _folder
	game._return_to_player()
	_check(not menu.visible and game.visible and root.size.x > root.size.y
		and root.content_scale_size == Vector2i(former_scale.y, former_scale.x)
		and game._cards.size() == 6 and game._cards[1].disabled and not game._cards[0].disabled,
		"About opens six landscape cards with only Forest available")
	await _capture("01-selection")
	game._cards[0].pressed.emit()
	var flight := game._flight
	var stage := flight._stage
	var keys := flight._keyboard
	_check(keys.visible and flight._staff.target.clef == 0 and stage.rig.state == Rig.State.HOVER
		and not game._debug_button.visible, "Forest starts hovering with offline keyboard and treble staff")
	await _capture("02-forest-hover")
	for boundary in [1, 2, 4, 5, 6]:
		var black := keys.black_rect(boundary)
		_check(keys.key_at(black.get_center()) in [61, 63, 66, 68, 70], "black key geometry")
		_touch(keys, black.get_center())
	for index in 7:
		var white := keys.white_rect(index)
		_check(keys.key_at(Vector2(white.get_center().x, white.end.y - 5)) == [60, 62, 64, 65, 67, 69, 71][index],
			"Forest white key geometry")
		if index > 3:
			_touch(keys, white.get_center())
	_check(_played.is_empty(), "black and inactive white keys never answer")
	var first := flight._round.target
	var wrong := 62 if first == 60 else 60
	var wrong_point := _point(keys, wrong)
	_touch(keys, wrong_point, true)
	_touch(keys, wrong_point, true)
	_check(_played == [wrong] and flight._staff.target_ink == Staff.ERROR_INK
		and stage.rig.state == Rig.State.ANNOYED, "first mistake reacts once and duplicate touch is suppressed")
	_release(keys, wrong_point)
	_touch(keys, wrong_point)
	_check(stage.rig.state == Rig.State.LANDING, "second attack starts landing immediately")
	await create_timer(0.82).timeout
	_check(stage.rig.state == Rig.State.GROUNDED and stage.rig.grounding > 0.99, "landing reaches the ground")
	await _capture("03-forest-grounded")
	_touch(keys, wrong_point)
	_check(stage.rig.state == Rig.State.GROUNDED and flight._round.target == first,
		"more errors on the ground preserve the same task and pose")
	flight._sound.pressed.emit()
	var stored := Settings.new(_folder.path_join("settings.cfg"))
	stored.load_settings()
	_check(not flight._sound.active and not app._audio.enabled and not stored.sound_enabled,
		"sound uses the main preference")
	_touch(keys, _point(keys, first))
	_check(stage.rig.state == Rig.State.TAKEOFF and flight._round.target != first and flight._round.magic == 1
		and _played.size() == 3, "muted correct answer advances immediately and launches takeoff")
	await create_timer(1.65).timeout
	_check(stage.rig.state == Rig.State.HOVER and stage.speed < 0.003
		and is_equal_approx(stage._gate_x(stage.goal), Stage.WAIT_X) and flight._round.magic == 1,
		"a single crossing settles at the waiting position, magic does not decay")

	# Burst input is intentionally faster than a gate transition.
	var start_distance := stage.distance
	var max_speed := 0.0
	for frame in 7:
		for attempt in 3:
			var target := flight._round.target
			_touch(keys, _point(keys, target))
			_check(flight._round.target != target, "fast correct attack immediately arms one new question")
		await create_timer(0.12).timeout
		_check(stage.distance > start_distance and stage.goal - stage.distance <= Stage.GATE_SPACING + 0.16,
			"travel keeps moving and does not accumulate a visual queue")
		start_distance = stage.distance
		max_speed = maxf(max_speed, stage.speed)
	_check(flight._round.stars == 7 and stage.stars < 7 and max_speed <= Stage.MAX_SPEED,
		"all burst rewards are saved, with bounded speed and delayed visual counter")
	var current_phase := flight._round.magic
	await create_timer(1.8).timeout
	_check(stage.stars == 7 and stage._flights.is_empty() and stage._waiting_stars == 0
		and stage.speed < 0.003 and stage.rig.pearl > 0.99 and flight._round.magic == current_phase,
		"all visual stars arrive, the camera stops, and the final magic phase settles")
	await _capture("04-forest-magic")

	var midi_question := flight._round.target
	var staff_y := flight._staff.size.y
	_midi._set_connection("connected", "sim", "Synthetic", 1)
	_check(not keys.visible and flight._staff.size.y > staff_y and midi_question == flight._round.target,
		"connection hides screen keys and keeps the question")
	flight._midi_button.pressed.emit()
	_send(midi_question)
	_check(app._midi_panel.visible and flight._round.target == midi_question, "MIDI panel suspends answers")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_send(midi_question)
	_check(not app._midi_panel.visible and flight._round.target == midi_question,
		"held MIDI attack cannot answer when returning from the panel")
	_send(midi_question, 0)
	_send(61)
	_send(67)
	_check(flight._round.magic == 10, "black and inactive pitch attacks are ignored in MIDI")
	_send(midi_question + 12)
	_check(flight._round.target == midi_question and flight._staff.target_ink == Staff.ERROR_INK
		and flight._round.magic == 7, "exact octave mismatch uses red feedback and reduces magic to seven")
	await create_timer(1.16).timeout
	_check(stage.rig.pearl < 0.01 and stage.rig.flowers > 0.99 and stage.rig.veins > 0.99,
		"dropping from ten to seven retains decorative layers")
	_send(midi_question)
	_send(midi_question)
	_check(flight._round.magic == 8 and flight._round.target != midi_question and _played.size() == 3,
		"MIDI holds are filtered and the app does not duplicate instrument audio")
	await _capture("05-forest-midi")
	var next := flight._round.target
	_midi._set_connection("lost", "", "")
	_check(keys.visible and flight._round.target == next, "disconnect restores touch immediately")
	_midi._set_connection("connected", "sim", "Synthetic", 2)
	_send(next, 80, 1)
	_check(not keys.visible and flight._round.target == next, "reconnect rejects attacks from previous sessions")
	_midi._set_connection("idle", "", "")

	for attempt in 3:
		_touch(keys, _point(keys, flight._round.target))
	_check(stage.stars == 7 and flight._round.stars == 8, "one star is still in transit or awaiting crossing")
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(game._flight == null and game._cards[0].stars == 8, "leaving during the animation keeps the saved star")
	game._profile_icon.button_down.emit()
	await create_timer(0.18).timeout
	game._profile_icon.button_up.emit()
	_check(not game._profile.god_mode, "an ordinary profile tap leaves Player active")
	game._profile_icon.button_down.emit()
	await create_timer(1.25).timeout
	game._profile_icon.button_up.emit()
	_check(game._profile.god_mode and not game._cards[5].disabled and game._cards[0].stars == 0,
		"long press enables the separate God Mode profile and all six cards")
	await _capture("06-god-selection")
	for index in range(1, Family.LEVELS.size()):
		game._cards[index].pressed.emit()
		flight = game._flight
		_check(flight.dragon_index == index and flight._keyboard.octaves == Family.LEVELS[index].keyboard_octaves
			and flight._staff.target.clef == Family.LEVELS[index].clef,
			"selection launches staff and keyboard for " + Family.LEVELS[index].title)
		if index == 4:
			_check(flight._keyboard.key_at(_point(flight._keyboard, 72)) == 72
				and flight._keyboard.key_at(flight._keyboard.black_rect(8).get_center()) == 73,
				"Moon second octave touch geometry is exact")
			await _capture("07-moon")
		game.handle_back()
	game._cards[0].pressed.emit()
	flight = game._flight
	stage = flight._stage
	game._debug_button.pressed.emit()
	_check(game._debug != null, "God Mode displays debug tools only in its flight")
	await _capture("08-debug")
	for phase: int in [0, 3, 7, 10]:
		flight.set_test_magic(phase)
		await create_timer(1.16).timeout
		_check(is_equal_approx(stage.rig.veins, float(phase >= 3))
			and is_equal_approx(stage.rig.flowers, float(phase >= 7))
			and is_equal_approx(stage.rig.pearl, float(phase == 10)), "magic phase %d" % phase)
	stage.rig.annoy()
	stage.rig.land()
	stage.rig.takeoff()
	stage.rig.land()
	flight._submit(flight._round.target)
	await create_timer(0.8).timeout
	_check(stage.rig.grounding < 0.01 and stage.rig.reaction < 0.01
		and stage.rig.state in [Rig.State.HOVER, Rig.State.FLY], "interrupted poses settle into ordinary flight")
	flight.test_star()
	_check(game._profile.stars(0) == 1 and stage.stars == 0, "God star previews the same delayed visual reward")
	game._debug.reset_requested.emit()
	await process_frame
	_check(game._confirmation.visible and game._profile.stars(0) == 1, "full test reset waits for confirmation")
	game._confirmation.hide()
	game._confirmation.confirmed.emit()
	_check(game._profile.god_mode and game._profile.stars(0) == 0 and game._flight == null,
		"confirmed test reset returns to selection")
	game._player_button.pressed.emit()
	_check(not game._profile.god_mode and game._cards[0].stars == 8 and game._cards[1].disabled,
		"explicit return restores independent Player progress")
	game._activate_god_mode()
	game.handle_back()
	await process_frame
	_check(app._adventure == null and menu.visible and info.visible and root.size == former_size
		and root.content_scale_size == former_scale and app.preferences.mode == Settings.Mode.CHORDS,
		"exit restores window geometry, About and previous main-game selection")
	info._dragon.pressed.emit()
	await process_frame
	game = app._adventure
	_check(not game._profile.god_mode, "a new Adventure entry always opens Player")
	game.handle_back()
	app.queue_free()
	await process_frame
	_app_checked = true


func _point(keys: Control, pitch: int) -> Vector2:
	var index := 0
	while keys._white_pitch(index) != pitch:
		index += 1
	var rect: Rect2 = keys.white_rect(index)
	return Vector2(rect.get_center().x, rect.end.y - 6)


func _touch(keys: Control, point: Vector2, hold := false) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = point
	keys._gui_input(event)
	if not hold:
		_release(keys, point)


func _release(keys: Control, point: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	keys._gui_input(event)


func _send(pitch: int, velocity := 80, session := 1) -> void:
	_midi._receive_from_native(0x90, pitch, velocity, 1234567, -1, session)


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var folder := OUTPUT.path_join("%dx%d" % [root.size.x, root.size.y])
	DirAccess.make_dir_recursive_absolute(folder)
	_check(root.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK, "saved " + name)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failed += 1
		push_error(description)
