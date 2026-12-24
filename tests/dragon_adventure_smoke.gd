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
const OUTPUT := "res://builds/screenshots/0.8.0-dragon-adventure"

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
	_check_forest_lifecycle()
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
	_check(forest.stars == 0 and forest.magic == 0 and forest.consecutive_errors == 3,
		"repeated identical attacks cannot farm answers and the error reaction saturates")


func _check_profiles() -> void:
	var player_path := _folder.path_join("dragon_adventure_player.cfg")
	var god_path := _folder.path_join("dragon_adventure_god.cfg")
	var pilot_path := _folder.path_join("dragon_adventure.cfg")
	var pilot := ConfigFile.new()
	for level in Family.LEVELS:
		var progress := Round.new(level).progress()
		progress.merge({"stars": 12, "magic": 9, "streak": 2, "unclean": true, "unlocked": true}, true)
		for field in progress:
			pilot.set_value(level.dragon_id, field, progress[field])
	pilot.set_value("profile", "selected", "moon")
	_check(pilot.save(pilot_path) == OK, "seed pilot stars")
	_check(Profile.new(_folder, false).stars(0) == 0, "the upgrade does not import pilot stars")
	_check(pilot.save(player_path) == OK and pilot.save(god_path + ".bak") == OK,
		"seed pre-release Player save and God Mode recovery save")
	var player := Profile.new(_folder, false)
	var god := Profile.new(_folder, true)
	for index in Family.LEVELS.size():
		var level := Family.LEVELS[index]
		_check(player.stars(index) == 0 and god.stars(index) == 0
			and player.read_progress(level).is_empty() and god.read_progress(level).is_empty(),
			"upgrade clears the saved round for " + level.title)
		_check(player.is_available(index) == (index == 0) and god.is_available(index) == Family.is_released(index),
			"release availability for " + level.title)
	_check(player.selected() == 0 and god.selected() == 0, "the upgrade starts both profiles at Forest")
	var forest := Family.LEVELS[0]
	var sun := Family.LEVELS[1]
	var player_round := Round.new(forest, player.read_progress(forest))
	for answer in Round.STAR_STREAK:
		player_round.submit(player_round.target)
	player.write_progress(forest, player_round.progress())
	var player_reload := Profile.new(_folder, false)
	_check(player_reload.stars(0) == 1 and player_reload.read_progress(forest) == player_round.progress(),
		"a newly earned star and round survive reopening the upgraded save with pilot data still present")
	var god_round := Round.new(forest)
	god_round.stars = 300
	god_round.magic = 10
	god_round.streak = 2
	god.write_progress(forest, god_round.progress())
	god.select_dragon(4)
	god.select_dragon(5)
	var god_reload := Profile.new(_folder, true)
	_check(god_reload.selected() == 4 and god_reload.stars(0) == 300
		and god_reload.read_progress(forest).magic == 10 and player_reload.selected() == 0,
		"selected dragon, magic and stars persist only in the active profile")
	var foreign_copy := god_reload.read_progress(forest)
	foreign_copy.bag.clear()
	_check(not god_reload.read_progress(forest).bag.is_empty(), "profile returns a detached progress snapshot")
	player.write_progress(forest, {"stars": 35, "magic": 7})
	_check(player.is_available(1) and not player.is_available(2) and not player.is_available(4),
		"Forest unlocks Sun without opening reserved characters or skipping ahead to Moon")
	player.write_progress(sun, {"stars": 10})
	player.write_progress(sun, {"stars": 0})
	_check(Profile.new(_folder, false).is_available(4) and not player.is_available(2) and not player.is_available(3) and not player.is_available(5),
		"Sun opens Moon permanently and preserves reserved slots")
	god.reset_test_progress()
	player.reset_test_progress()
	_check(god.stars(0) == 0 and god.selected() == 0 and player.stars(0) == 35,
		"reset only clears the test file")
	_check(DirAccess.rename_absolute(player_path, player_path + ".bak") == OK
		and Profile.new(_folder, false).stars(0) == 35, "interrupted replacement can reload the previous save")
	_check(DirAccess.rename_absolute(player_path + ".bak", player_path) == OK, "restore the test fixture")
	# The integration tour starts from an unmodified Player profile with a single playable card.
	DirAccess.remove_absolute(player_path)
	DirAccess.remove_absolute(pilot_path)


func _check_motion_model() -> void:
	var stage := Stage.new()
	stage.level = Family.LEVELS[4]
	var visited := {}
	var compliant := true
	var continuous := true
	var ground_locked := true
	var tick := 1.0 / 120.0
	for step in 720:
		if step % 18 == 0:
			stage.advance()
		var before := stage.speed
		var scroll_before := stage._ground_scroll()
		var gate_before := stage._gate_x(0.0)
		stage._travel(tick)
		ground_locked = ground_locked and is_equal_approx(stage._ground_scroll()-scroll_before,gate_before-stage._gate_x(0.0))
		visited[stage._gate_index()] = true
		var change := stage.speed - before
		compliant = compliant and stage.speed <= Stage.MAX_SPEED and stage.distance <= stage.goal
		compliant = compliant and change <= Stage.ACCELERATION * tick + 0.00001
		compliant = compliant and change >= -Stage.BRAKING * tick - 0.00001
		if step > 45:
			continuous = continuous and stage.speed > 0.12
	_check(compliant and continuous, "sustained rapid answers preserve continuous, speed-limited, eased travel")
	_check(visited.size() == 2, "Moon cycles moonstone and silverwood gates during flight")
	for step in 240:
		var scroll_before := stage._ground_scroll()
		var gate_before := stage._gate_x(0.0)
		stage._travel(tick)
		ground_locked = ground_locked and is_equal_approx(stage._ground_scroll()-scroll_before,gate_before-stage._gate_x(0.0))
	_check(ground_locked,"ground and fixed world gate displacement match throughout acceleration and braking")
	_check(is_zero_approx(stage.speed) and is_equal_approx(stage._gate_x(stage.goal), Stage.WAIT_X),
		"the final advance ends at the expected gate position with zero speed")
	stage.free()


func _check_forest_lifecycle() -> void:
	var rig := Rig.new()
	root.add_child(rig)
	# Exercise the exact production state model with explicit ticks. The normal
	# app tour below independently tests actual artwork, input and rendering.
	var views := Vector2.ZERO
	rig.update_pose(0.0,0.0,views)
	_check(rig.state == Rig.State.HOVER, "initial hover")
	rig.correct()
	rig.update_pose(0.0,0.2,views)
	_check(rig.state == Rig.State.FLY, "forward flight follows world movement")
	rig.wrong(1)
	_check(rig.state == Rig.State.ANNOYED, "first error requests airborne sneeze")
	rig.update_pose(0.2,0.2,views)
	var reaction_time := rig.air.reaction_time
	rig.annoy()
	_check(rig.air.reaction_time == reaction_time, "active sneeze does not restart")
	rig.wrong(2)
	rig.update_pose(0.4,0.0,views)
	var position := rig.grounding
	var track := rig.track
	rig.correct()
	rig.update_pose(0.05,0.0,views)
	_check(rig.state == Rig.State.LANDING and rig.grounding > position and rig.track == track,
		"correct during landing preserves the required painted descent")
	rig.wrong(1)
	rig.wrong(2)
	rig.wrong(3)
	rig.update_pose(1.45,0.0,views)
	_check(rig.state == Rig.State.LYING_DOWN, "fast third error completes landing before lowering")
	rig.update_pose(1.0,0.0,views)
	_check(rig.state == Rig.State.RESTING, "rapid errors reach rest")
	rig.wrong(3)
	rig.update_pose(10.0,0.0,views)
	_check(rig.state == Rig.State.RESTING and rig.track.is_empty(), "repeated errors have no obsolete reactions")
	rig.correct()
	rig.update_pose(0.3,0.2,views)
	_check(rig.state == Rig.State.RISING, "correct answer rises from rest")
	rig.correct()
	rig.update_pose(0.8,0.2,views)
	_check(rig.state == Rig.State.TAKEOFF, "repeated correct notes do not restart rising")
	rig.update_pose(1.2,0.2,views)
	_check(rig.state == Rig.State.FLY, "rising continues into takeoff and flight")
	# Magic is independent of every active motion track and reaction clock.
	rig.annoy()
	_check_magic_during_motion(rig,Rig.State.ANNOYED)
	rig.land()
	rig.update_pose(0.1,0.0,views)
	_check_magic_during_motion(rig,Rig.State.LANDING)
	rig.update_pose(2.0,0.0,views)
	rig.rest()
	rig.update_pose(0.1,0.0,views)
	_check_magic_during_motion(rig,Rig.State.LYING_DOWN)
	rig.update_pose(1.0,0.0,views)
	rig.correct()
	rig.update_pose(0.1,0.2,views)
	_check_magic_during_motion(rig,Rig.State.RISING)
	rig.update_pose(0.86,0.2,views)
	_check_magic_during_motion(rig,Rig.State.TAKEOFF)
	rig.update_pose(2.0,0.2,views)
	for destination in [0.0,1.0,2.0]:
		rig.destination = destination
		rig.update_pose(3.0,0.0,views)
		for power in [0,3,7,10,7,3,0]:
			rig.show_magic(power)
			rig.update_pose(1.25,0.0,views)
			_check(is_equal_approx(rig.magic,rig.magic_target), "bidirectional magic settles in stable lifecycle state")
	rig.correct()
	for tick in 240:
		rig.show_magic(10 if tick % 2 == 0 else 0)
		if tick % 10 == 0: rig.wrong(1)
		elif tick % 10 == 1: rig.correct()
		rig.update_pose(1.0/60.0,0.2,views)
	rig.correct()
	rig.show_magic(10)
	for tick in 160:
		rig.update_pose(0.05,0.2,views)
	_check(rig.state == Rig.State.FLY and rig.magic == 3.0 and rig.track.is_empty(), "rapid reversal settles in latest requested form and pose")
	rig.free()


func _check_magic_during_motion(rig: Rig, expected: Rig.State) -> void:
	var track := rig.track
	rig.show_magic(7,true)
	rig.show_magic(10)
	rig.update_pose(0.1,0.2,Vector2.ZERO)
	var increasing := rig.magic
	rig.show_magic(0)
	rig.update_pose(0.1,0.2,Vector2.ZERO)
	_check(increasing > 2.0 and rig.magic < increasing and rig.track == track and rig.state == expected,
		"magic reverses without interrupting lifecycle state %s" % Rig.State.keys()[expected])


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
	await create_timer(0.5).timeout
	_check(stage.rig.air.stable_hits > 0 and stage.rig.air.stable_pages.size() <= 2,
		"steady hover uses a bounded cache of existing rendered Forest samples")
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
	_check(_played == [wrong] and _shows_wrong_pitch(flight, first, wrong)
		and stage.rig.state == Rig.State.ANNOYED, "first mistake reacts once and duplicate touch is suppressed")
	_release(keys, wrong_point)
	_touch(keys, wrong_point)
	_check(stage.rig.state == Rig.State.LANDING, "second attack starts landing immediately")
	await create_timer(1.55).timeout
	_check(stage.rig.state == Rig.State.GROUNDED and stage.rig.grounding > 0.99, "landing reaches the ground")
	await _capture("03-forest-grounded")
	_touch(keys, wrong_point)
	_check(stage.rig.state == Rig.State.LYING_DOWN and flight._round.target == first,
		"third error immediately requests lying down and preserves the same task")
	await create_timer(1.02).timeout
	_check(stage.rig.state == Rig.State.RESTING and stage.rig.grounding == 2.0, "lying down reaches rest")
	await _capture("03b-forest-resting")
	_touch(keys, wrong_point)
	_check(stage.rig.state == Rig.State.RESTING and flight._round.target == first,
		"further errors remain resting")
	# Seated sneeze is available independently through the God-mode pose control.
	stage.rig.land()
	await create_timer(1.17).timeout
	stage.rig.annoy()
	_check(stage.rig.air.reaction_is_seated and stage.rig.air.reaction_time == 0.0, "seated Magic Sneeze starts")
	stage.rig.annoy()
	_check(stage.rig.air.reaction_time == 0.0, "seated sneeze does not restart")
	stage.rig.rest()
	await create_timer(1.02).timeout
	flight._sound.pressed.emit()
	var stored := Settings.new(_folder.path_join("settings.cfg"))
	stored.load_settings()
	_check(not flight._sound.active and not app._audio.enabled and not stored.sound_enabled,
		"sound uses the main preference")
	_touch(keys, _point(keys, first))
	_check(stage.rig.state == Rig.State.RISING and flight._round.target != first and flight._round.magic == 1
		and _played.size() == 4, "muted correct answer advances immediately and launches rising")
	await create_timer(4.5).timeout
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
	await create_timer(3.9).timeout
	_check(stage.stars == 7 and stage._flights.is_empty() and stage._waiting_stars == 0
		and stage.speed < 0.003 and stage.rig.pearl > 0.99 and flight._round.magic == current_phase,
		"all visual stars arrive, the camera stops, and the final magic phase settles")
	await _capture("04-forest-magic")
	_check(stage.rig.air.stable_group.ends_with("/3") and stage.rig.air.using_stable,
		"Full Bloom uses its matching cache after the live magic transition")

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
	_check(flight._round.target == midi_question and _shows_wrong_pitch(flight, midi_question, midi_question + 12)
		and flight._round.magic == 7, "exact octave mismatch uses red feedback and reduces magic to seven")
	await create_timer(1.36).timeout
	_check(flight._staff.midi_mistake == null, "wrong MIDI notation clears after the existing feedback window")
	_check(stage.rig.pearl < 0.01 and stage.rig.flowers > 0.99 and stage.rig.veins > 0.99,
		"dropping from ten to seven retains decorative layers")
	_send(midi_question)
	_send(midi_question)
	_check(flight._round.magic == 8 and flight._round.target != midi_question and _played.size() == 4,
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
	_check(game._profile.god_mode and not game._cards[0].disabled and not game._cards[1].disabled and not game._cards[4].disabled and game._cards[2].disabled and game._cards[3].disabled and game._cards[5].disabled and game._cards[0].stars == 0,
		"God Mode enables only the three released cards")
	for reserved in [2,3,5]:
		game._cards[reserved].pressed.emit()
		game._launch(reserved,true)
		_check(game._flight == null,"reserved characters cannot launch via alternate navigation")
	await _capture("06-god-selection")
	for index in [1,4]:
		game._cards[index].pressed.emit()
		flight = game._flight
		_check(flight.dragon_index == index and flight._keyboard.octaves == Family.LEVELS[index].keyboard_octaves
			and flight._staff.target.clef == Family.LEVELS[index].clef,
			"selection launches staff and keyboard for " + Family.LEVELS[index].title)
		if index == 1:
			await _check_sun_gameplay(flight)
		if index == 4:
			_check(flight._keyboard.key_at(_point(flight._keyboard, 72)) == 72
				and flight._keyboard.key_at(flight._keyboard.black_rect(8).get_center()) == 73,
				"Moon second octave touch geometry is exact")
			await _check_moon_gameplay(flight)
			await _capture("07-moon")
		game.handle_back()
	game._cards[0].pressed.emit()
	flight = game._flight
	stage = flight._stage
	game._debug_button.pressed.emit()
	_check(game._debug != null, "God Mode displays debug tools only in its flight")
	var choice: OptionButton = game._debug.find_children("*","OptionButton",true,false)[0]
	_check(choice.item_count == 3 and choice.get_item_id(0)==0 and choice.get_item_id(1)==1 and choice.get_item_id(2)==4,"God Mode selector lists only released dragons")
	await _capture("08-debug")
	for phase: int in [0, 3, 7, 10]:
		flight.set_test_magic(phase)
		await create_timer(1.36).timeout
		_check(is_equal_approx(stage.rig.veins, float(phase >= 3))
			and is_equal_approx(stage.rig.flowers, float(phase >= 7))
			and is_equal_approx(stage.rig.pearl, float(phase == 10)), "magic phase %d" % phase)
	stage.rig.annoy()
	stage.rig.land()
	stage.rig.takeoff()
	stage.rig.land()
	flight._submit(flight._round.target)
	await create_timer(2.8).timeout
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
	game._cards[0].pressed.emit()
	await _check_gameplay_recovery(game._flight)
	await _check_forest_gates(game._flight)
	game.handle_back()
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


func _check_sun_gameplay(flight: Control) -> void:
	var stage: Stage = flight._stage
	var round: Round = flight._round
	var rig := stage.rig
	_check(rig.air.sun and rig.lifecycle.sun and stage.rig.get_index() < stage._front_layer.get_index(),
		"Sun uses the shared lifecycle and complementary gate layers")
	_check(Stage.SUN_BACK.get_size() == Vector2(670,887) and Stage.SUN_BACK.get_size() == Stage.SUN_FRONT.get_size(),
		"Sun gate layers retain their common artist canvas")
	await create_timer(0.5).timeout
	_check(rig.air.stable_hits > 0 and rig.air.stable_pages.size() <= 2,
		"Sun uses bounded cached samples from the shared animation system")
	await _check_gameplay_recovery(flight)
	var heard: Array[int] = []
	for attack in 14:
		var target := round.target
		if target not in heard: heard.append(target)
		_touch(flight._keyboard,_point(flight._keyboard,target))
		_check(round.target != target,"Sun accepts a correct keyboard note immediately")
	heard.sort()
	_check(heard == [60,62,64,65,67,69,71],"Sun accepts every natural note C4 through B4")
	var target := round.target
	_midi._set_connection("connected","sun-test","Synthetic",3)
	_send(target,80,3)
	_send(target,0,3)
	_check(not flight._keyboard.visible and round.target != target,"Sun accepts MIDI through the shared input router")
	_midi._set_connection("idle","","")
	for phase in [0,3,7,10]:
		flight.set_test_magic(phase)
		rig.show_magic(phase,true)
		_check(is_equal_approx(rig.magic,float(int(phase>=3)+int(phase>=7)+int(phase>=10))),"Sun magic phase %d" % phase)
		await _capture("sun-magic-%d" % phase)


func _check_moon_gameplay(flight: Control) -> void:
	var stage: Stage = flight._stage
	var round: Round = flight._round
	var rig := stage.rig
	_check(rig.air.moon and rig.lifecycle.moon and stage._moon and rig.get_index() < stage._front_layer.get_index(),"Moon shares the lifecycle and layered gate renderer")
	_check(stage.level.obstacles == [0,2] and Stage.MOON_BACK[0].get_size() == Stage.MOON_FRONT[0].get_size() and Stage.MOON_BACK[2].get_size() == Stage.MOON_FRONT[2].get_size(),"both Moon gates have matching native layer dimensions")
	await create_timer(0.5).timeout
	_check(rig.air.stable_hits > 0,"Moon natural flight uses stable registered samples")
	await _check_gameplay_recovery(flight)
	var heard: Array[int] = []
	for attack in 28:
		var target := round.target
		if target not in heard: heard.append(target)
		_touch(flight._keyboard,_point(flight._keyboard,target))
		_check(round.target != target,"Moon accepts the played natural keyboard note immediately")
	heard.sort()
	_check(heard == stage.level.notes,"Moon trains all fourteen natural pitches C4 through B5")
	var target := round.target
	_midi._set_connection("connected","moon-test","Synthetic",4)
	_send(target,80,4)
	_send(target,0,4)
	_check(not flight._keyboard.visible and round.target != target,"Moon accepts exact MIDI pitches")
	_midi._set_connection("idle","","")
	stage.set_process(false)
	_step_gameplay(stage,2.5)
	flight.set_test_magic(10)
	rig.show_magic(10,true)
	rig.update_pose(0.55,0.2,stage.size)
	var anchor: Vector2 = rig.air.tail_position
	rig.comet_lag_y = anchor.y + 12.0
	rig._update_comet(0.016, stage.size.y / 800.0, anchor)
	_check(rig.comet_lag_y > anchor.y and rig.comet_lag_y < anchor.y + 12.0
		and absf(rig.comet.position.y - anchor.y) < 2.0, "comet tip stays attached while the far end settles")
	var length := rig.comet_length
	_check(rig.comet.visible and rig.comet_alpha>0.95,"Celestial flight shows the separate comet")
	rig.update_pose(0.6,0.0,stage.size)
	_check(rig.comet.visible and rig.comet_length<length,"comet shortens in hover")
	rig.show_magic(7,true)
	rig.update_pose(0.5,0.0,stage.size)
	_check(not rig.comet.visible,"comet fades on magic regression")
	rig.show_magic(10,true)
	rig.update_pose(0.5,0.0,stage.size)
	rig.land()
	rig.update_pose(0.4,0.0,stage.size)
	_check(not rig.comet.visible,"comet fades during landing")
	rig.update_pose(1.1,0.0,stage.size)
	rig.rest()
	rig.update_pose(1.0,0.0,stage.size)
	_check(not rig.comet.visible and rig.lifecycle.tail.visible,"resting Moon keeps its crescent tip without a comet")
	rig.takeoff()
	_step_gameplay(stage,2.5)
	_check(rig.can_advance(),"Moon completes rising and takeoff")
	var gate := stage._gate_index()
	_touch(flight._keyboard,_point(flight._keyboard,round.target))
	_step_gameplay(stage,2.5)
	_check(stage._gate_index()!=gate and stage.speed<0.003,"Moon alternates its two gates and stops with the world")
	stage.set_process(true)


func _shows_wrong_pitch(flight: Control, expected: int, played: int) -> bool:
	var staff: Staff = flight._staff
	return staff.target.midi == expected and staff.target_ink == Staff.INK \
		and staff.midi_mistake != null and staff.midi_mistake.midi == played and staff.midi_mistake_visible()


func _check_gameplay_recovery(flight: Control) -> void:
	var stage: Stage = flight._stage
	var rig := stage.rig
	var keys: Control = flight._keyboard
	var round: Round = flight._round
	stage.set_process(false)
	for attack in 10:
		var target := round.target
		_touch(keys, _point(keys, target))
		_check(round.target != target, "rapid gameplay answer advances the question immediately")
	_check(round.magic == 10 and round.stars == 3 and is_equal_approx(stage.goal, Stage.GATE_SPACING),
		"ten correct attacks award exact music progress and a single crossing")
	_step_gameplay(stage, 2.5)
	_check(stage.stars == 3 and stage.speed < 0.003, "burst crossing and all star rewards settle")

	var stopped := stage.distance
	var question := round.target
	var wrong := 62 if question == 60 else 60
	for attack in 5:
		_touch(keys, _point(keys, wrong))
	_check(_shows_wrong_pitch(flight, question, wrong), "rapid touch mistakes show the actual note for " + stage.level.title)
	for attack in 5:
		_touch(keys, _point(keys, round.target))
	_check(round.magic == 5 and round.stars == 4 and stage._pending_advance and flight._staff.midi_mistake == null,
		"five wrong then five correct preserve exact scoring and a bounded recovery request")
	_step_gameplay(stage, 1.5)
	_check(rig.state == Rig.State.LYING_DOWN and stage.distance == stopped, "rapid corrections still complete landing")
	_step_gameplay(stage, 0.9)
	_check(rig.state == Rig.State.RISING and stage.distance == stopped, "lying down completes before rising")
	_step_gameplay(stage, 1.1)
	_check(rig.state == Rig.State.TAKEOFF and stage.distance == stopped, "rising completes before takeoff")
	_step_gameplay(stage, 1.3)
	_check(rig.can_advance() and stage.distance > stopped, "gate motion begins after the full recovery")
	_step_gameplay(stage, 2.5)

	for interrupted_state in [Rig.State.RISING, Rig.State.TAKEOFF]:
		for attack in 5:
			_touch(keys, _point(keys, 62 if round.target == 60 else 60))
		_step_gameplay(stage, 2.5)
		stopped = stage.distance
		_touch(keys, _point(keys, round.target))
		_step_gameplay(stage, 0.3 if interrupted_state == Rig.State.RISING else 1.3)
		_check(rig.state == interrupted_state, "gameplay enters the recovery stage to interrupt")
		_touch(keys, _point(keys, 62 if round.target == 60 else 60))
		_check(not stage._pending_advance, "wrong attack cancels the pending gate during recovery")
		_step_gameplay(stage, 0.9 if interrupted_state == Rig.State.RISING else 0.4)
		_check(rig.grounding == 1.0 and rig.air.reaction_time >= 0.0 and rig.air.reaction_is_seated,
			"interrupted recovery plays the compatible seated Magic Sneeze")
		_step_gameplay(stage, 2.5)
		_check(rig.state == Rig.State.RESTING and stage.distance == stopped,
			"interrupted recovery returns to rest without crossing a gate")

	for attack in 8:
		_touch(keys, _point(keys, round.target))
		_touch(keys, _point(keys, 62 if round.target == 60 else 60))
	_touch(keys, _point(keys, round.target))
	_step_gameplay(stage, 7.5)
	_check(rig.can_advance() and stage.speed < 0.003 and not stage._pending_advance
		and is_equal_approx(stage.distance, stopped + Stage.GATE_SPACING),
		"alternating input settles on the last correct intent with only one crossing")
	_check(stage.stars == round.stars and stage._waiting_stars == 0 and stage._flights.is_empty(),
		"no awarded stars or visual work remain stranded after input stops")
	stage.set_process(true)
	await process_frame


func _step_gameplay(stage: Stage, seconds: float) -> void:
	var stationary_on_ground := true
	for tick in roundi(seconds / 0.05):
		var was_grounded := stage.rig.grounding > 0.0
		var before := stage.distance
		stage._process(0.05)
		stationary_on_ground = stationary_on_ground and (not was_grounded or stage.distance == before)
	_check(stationary_on_ground, "world travel stays stopped throughout grounded lifecycle animations")


func _check_forest_gates(flight: Control) -> void:
	var stage: Stage = flight._stage
	_check(stage.level.obstacles == [0, 2] and stage.rig.get_index() < stage._front_layer.get_index(),
		"Forest cycles A2 and B2 with both near pillars drawn after the dragon")
	for index in stage.level.obstacles:
		_check(Stage.FOREST_BACK[index].get_size() == Vector2(704, 779)
			and Stage.FOREST_FRONT[index].get_size() == Stage.FOREST_BACK[index].get_size(),
			"approved gate layers retain their common native canvas")
	stage.set_process(false)
	var review := DisplayServer.get_name() != "headless" and "--gate-review" in OS.get_cmdline_user_args()
	var raised_frame := 0
	if review:
		# Find the highest visible wing sample in the existing Full Bloom flight atlas.
		var top := 300
		for page in 3:
			var image := Image.new()
			image.load_png_from_buffer(FileAccess.get_file_as_bytes(
				"res://dragon_adventure/forest/assets/stable/C_Balanced/3_%02d.ftex" % page))
			for slot in mini(25, 68 - page * 25):
				var tile := image.get_region(Rect2i(slot % 5 * 300, slot / 5 * 300, 300, 300))
				var bounds := tile.get_used_rect()
				if bounds.has_area() and bounds.position.y < top:
					top = bounds.position.y
					raised_frame = page * 25 + slot
	for power in [0, 10]:
		flight.set_test_magic(power)
		stage.rig.show_magic(power, true)
		for crossing in 2:
			var gate := stage._gate_index()
			_touch(flight._keyboard, _point(flight._keyboard, flight._round.target))
			for step in 80:
				if stage._gate_x(stage._departing_at) <= Stage.DRAGON_X:
					break
				stage._process(0.025)
			_check(stage._gate_x(stage._departing_at) <= Stage.DRAGON_X and stage._departing_gate == gate
				and stage._gate_index() != gate and stage.rig.can_advance(),
				"approved gate cycles during an airborne gameplay crossing")
			if review:
				stage.rig.air.seek(raised_frame / 48.0)
				var air := stage.rig.air
				var page := "C_Balanced/%d_%02d" % [0 if power == 0 else 3, raised_frame / 25]
				var slot := raised_frame % 25
				var region := Vector2(slot % 5 * 300, slot / 5 * 300)
				var exact := false
				for attempt in 20:
					stage.rig.update_pose(0.0, stage.speed, stage.size)
					exact = air.using_stable and air.stable_atlas.atlas == air.stable_pages.get(page) \
						and air.stable_atlas.region.position == region
					if exact:
						break
					await create_timer(0.05).timeout
				_check(exact, "review renders the selected raised-wing sample")
				await process_frame
				RenderingServer.force_draw()
				var folder := OUTPUT.path_join("gate-review")
				DirAccess.make_dir_recursive_absolute(folder)
				var filename := "%s-%s.png" % ["A2" if gate == 0 else "B2", "natural" if power == 0 else "full-bloom"]
				_check(root.get_texture().get_image().save_png(folder.path_join(filename)) == OK, "saved " + filename)
			_step_gameplay(stage, 2.5)
	_check(stage.stars == flight._round.stars and stage.speed < 0.003,
		"both gate types retain earned rewards and eased stopping")
	stage.set_process(true)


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
	if DisplayServer.get_name() == "headless" or "--no-captures" in OS.get_cmdline_user_args():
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
