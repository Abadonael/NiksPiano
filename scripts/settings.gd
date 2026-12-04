extends RefCounted

const Notes := preload("res://scripts/notes.gd")
const Chords := preload("res://scripts/chords.gd")
const Exercises := preload("res://scripts/melody_exercises.gd")
const Intervals := preload("res://scripts/interval_recognition.gd")
const Arpeggios := preload("res://scripts/arpeggios.gd")
const Triads := preload("res://scripts/triad_training.gd")
const MelodicReading := preload("res://scripts/melodic_reading.gd")
const KeyTraining := preload("res://scripts/key_signature_training.gd")
const KeyReading := preload("res://scripts/key_signature_reading.gd")
const Theory := preload("res://scripts/key_theory.gd")
const Event := preload("res://scripts/musical_event.gd")

enum Mode { STAFF, NAMES, CHORDS, FREE_PIANO, MELODIES, CIRCLE, HARMONY_LAB }

const STAFF_VERSION := 2
const MELODIC_READING_VERSION := 1
const MELODIC_READING_SECTION := "melodic_reading"
const ARPEGGIO_SECTION := "arpeggios"
const MIDI_SECTION := "midi"
const CHORD_TRAINING_SECTION := "chord_training"
const INTERVAL_SECTION := "interval_recognition"
const INTERVAL_VERSION := 2
const INTERVAL_0712_WIDE := [2, 3] # Through octave, exact.
const INTERVAL_0712_EXACT := 3
const INTERVAL_0713_EXACT := 2
const DEFAULT_STAFF_OCTAVES := 1 << 4
const DEFAULT_STAFF_CLEFS := 1 << Notes.Clef.TREBLE
const LEGACY_OCTAVES := [4, 5, 2, 3]
const EXPERIMENTAL_LIMITS := [Vector2i(0, 8), Vector2i(-1, 9), Vector2i(-3, 11), Vector2i(-5, 13), Vector2i(-7, 15)]

var mode := Mode.STAFF
var input_source := Event.Source.TOUCH
var remembered_midi_name := ""
var remembered_midi_identity := ""
var letter_names := false
var staff_octaves := DEFAULT_STAFF_OCTAVES
var staff_clefs := DEFAULT_STAFF_CLEFS
var staff_reach := Notes.Reach.STAFF
var chord_mask := Chords.DEFAULT_GROUPS
var chord_training := Triads.Configuration.new()
var sound_enabled := true
var free_locked := true
var free_zoom := 1.0
var free_center := -1.0
var melody_kind := Exercises.Kind.ARPEGGIO
var melody_difficulty := Exercises.Difficulty.BEGINNER
var melody_length := Exercises.DEFAULT_LENGTH
var melody_clef := Notes.Clef.TREBLE
var melody_key_training := KeyTraining.Mode.ORDER
var melody_order_limit := 3
var melody_major_signature := 0
var melody_key_reading := KeyReading.Approach.REINFORCEMENT
var melodic_reading := MelodicReading.Configuration.new()
var arpeggios := Arpeggios.Configuration.new()
var intervals := Intervals.Configuration.new()
var circle_sector := 0
var circle_flats := false
var circle_minor := false
var harmony_by_measure := true

var _path: String
var _staff_pool: Notes.StaffPool
var _staff_pool_configuration: Array[int] = []


func _init(path := "") -> void:
	_path = path
	if _path.is_empty():
		if OS.get_name() == "Windows" and OS.has_feature("editor"):
			_path = "res://.piano_settings.cfg"
		else:
			_path = "user://settings.cfg"


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return

	var legacy_mode: Variant = config.get_value("menu", "staff_mode", true)
	var fallback := Mode.NAMES if legacy_mode is bool and not legacy_mode else Mode.STAFF
	var saved_mode: Variant = config.get_value("menu", "mode", fallback)
	var naming: Variant = config.get_value("menu", "letter_names", false)
	var sound: Variant = config.get_value("menu", "sound_enabled", true)
	var saved_source: Variant = config.get_value("menu", "input_source", Event.Source.TOUCH)
	mode = saved_mode as Mode if saved_mode is int and saved_mode in Mode.values() else fallback
	letter_names = naming if naming is bool else false
	sound_enabled = sound if sound is bool else true
	input_source = Event.Source.MIDI if saved_source is int and saved_source == Event.Source.MIDI else Event.Source.TOUCH
	var instrument: Variant = config.get_value(MIDI_SECTION, "name", "")
	var transport: Variant = config.get_value(MIDI_SECTION, "transport", "")
	remembered_midi_name = (instrument.strip_edges()
		if transport is String and transport == "Bluetooth" and instrument is String else "")
	remembered_midi_identity = (validated_midi_identity(config.get_value(MIDI_SECTION, "identity", ""))
		if not remembered_midi_name.is_empty() else "")
	_load_staff(config)
	chord_mask = _load_mask(config, "chord_mask", Chords.ALL_GROUPS, Chords.DEFAULT_GROUPS)
	_load_chord_training(config)
	var locked: Variant = config.get_value("free_piano", "locked", true)
	free_locked = locked if locked is bool else true
	free_zoom = _free_number(config, "zoom", 1.0, 0.01, 100.0)
	free_center = _free_number(config, "center", -1.0, 0.0, 52.0)
	var saved_kind: Variant = config.get_value("melodies", "kind", Exercises.Kind.ARPEGGIO)
	var saved_difficulty: Variant = config.get_value("melodies", "difficulty", Exercises.Difficulty.BEGINNER)
	melody_kind = (saved_kind as Exercises.Kind
		if saved_kind is int and saved_kind in Exercises.Kind.values() else Exercises.Kind.ARPEGGIO)
	melody_difficulty = (saved_difficulty as Exercises.Difficulty
		if saved_difficulty is int and saved_difficulty in Exercises.Difficulty.values() else Exercises.Difficulty.BEGINNER)
	var saved_length: Variant = config.get_value("melodies", "length", Exercises.DEFAULT_LENGTH)
	var saved_clef: Variant = config.get_value("melodies", "clef", Notes.Clef.TREBLE)
	melody_length = saved_length if saved_length is int and saved_length in Exercises.LENGTHS else Exercises.DEFAULT_LENGTH
	melody_clef = saved_clef as Notes.Clef if saved_clef is int and saved_clef in Notes.Clef.values() else Notes.Clef.TREBLE
	var key_training: Variant = config.get_value("melodies", "key_training", KeyTraining.Mode.ORDER)
	melody_key_training = (key_training as KeyTraining.Mode if key_training is int and key_training in KeyTraining.Mode.values()
		else KeyTraining.Mode.ORDER)
	var order_limit: Variant = config.get_value("melodies", "order_limit", 3)
	melody_order_limit = order_limit if order_limit is int and order_limit in range(-7, 8) and order_limit != 0 else 3
	var major_signature: Variant = config.get_value("melodies", "major_signature", 0)
	melody_major_signature = major_signature if major_signature is int and major_signature in range(-7, 8) else 0
	var key_reading: Variant = config.get_value("melodies", "key_reading", KeyReading.Approach.REINFORCEMENT)
	melody_key_reading = (key_reading as KeyReading.Approach if key_reading is int and key_reading in KeyReading.Approach.values()
		else KeyReading.Approach.REINFORCEMENT)
	_load_melodic_reading(config)
	_load_arpeggios(config)
	_load_intervals(config)
	var sector: Variant = config.get_value("circle", "sector", 0)
	var flats: Variant = config.get_value("circle", "prefer_flats", false)
	var minor: Variant = config.get_value("circle", "minor", false)
	circle_sector = sector if sector is int and sector >= 0 and sector < Theory.WHEEL.size() else 0
	circle_flats = flats if flats is bool else false
	circle_minor = minor if minor is bool else false
	var by_measure: Variant = config.get_value("harmony", "by_measure", true)
	harmony_by_measure = by_measure if by_measure is bool else true


func _load_chord_training(config: ConfigFile) -> void:
	chord_training = Triads.Configuration.new()
	var exercise: Variant = config.get_value(CHORD_TRAINING_SECTION, "exercise", Triads.Mode.KEYS)
	var symbol: Variant = config.get_value(CHORD_TRAINING_SECTION, "chord", "C")
	var mixed: Variant = config.get_value(CHORD_TRAINING_SECTION, "mixed_chords", false)
	var clef: Variant = config.get_value(CHORD_TRAINING_SECTION, "clef", Notes.Clef.TREBLE)
	if exercise is int and exercise in Triads.Mode.values():
		chord_training.mode = exercise as Triads.Mode
	if symbol is String and Arpeggios.chord_by_symbol(symbol) != null:
		chord_training.chord_symbol = symbol
	if mixed is bool:
		chord_training.mixed_chords = mixed
	if clef is int and clef in Notes.Clef.values():
		chord_training.clef = clef as Notes.Clef


func _load_intervals(config: ConfigFile) -> void:
	intervals = Intervals.Configuration.new()
	var version: Variant = config.get_value(INTERVAL_SECTION, "version", 0)
	if version not in [0, 1, INTERVAL_VERSION]:
		return
	var mode: Variant = config.get_value(INTERVAL_SECTION, "mode", Intervals.Mode.RECOGNITION)
	var selection: Variant = config.get_value(INTERVAL_SECTION, "selected_numbers", [])
	var exact: Variant = config.get_value(INTERVAL_SECTION, "exact_identification", false)
	if version in [0, 1]:
		var profile: Variant = config.get_value(INTERVAL_SECTION, "profile", 0)
		exact = profile is int and profile == (INTERVAL_0712_EXACT if version == 0 else INTERVAL_0713_EXACT)
		if version == 0:
			var allowed := Intervals.NUMBERS if profile in INTERVAL_0712_WIDE else Intervals.DEFAULT_NUMBERS
			var focus: Variant = config.get_value(INTERVAL_SECTION, "focus", 0)
			selection = [focus] if focus is int and focus in allowed else allowed
	# The old clef was shared by several exercises. Migrate it when it belonged to Interval practice.
	var default_clef := melody_clef if melody_kind == Exercises.Kind.INTERVAL else Notes.Clef.TREBLE
	var clef: Variant = config.get_value(INTERVAL_SECTION, "clef", default_clef)
	intervals.exact_identification = exact if exact is bool else false
	intervals.mode = mode as Intervals.Mode if mode is int and mode in Intervals.Mode.values() else Intervals.Mode.RECOGNITION
	intervals.set_selection(selection if selection is Array else [])
	intervals.clef = clef as Notes.Clef if clef is int and clef in Notes.Clef.values() else default_clef


func _load_arpeggios(config: ConfigFile) -> void:
	var symbol: Variant = config.get_value(ARPEGGIO_SECTION, "chord", "C")
	var position: Variant = config.get_value(ARPEGGIO_SECTION, "position", Arpeggios.Position.ROOT)
	var movement: Variant = config.get_value(ARPEGGIO_SECTION, "movement", Arpeggios.Movement.UP_DOWN)
	var mixed: Variant = config.get_value(ARPEGGIO_SECTION, "mixed_chords", false)
	var clef: Variant = config.get_value(ARPEGGIO_SECTION, "clef", melody_clef)
	arpeggios.chord_symbol = symbol if symbol is String and Arpeggios.chord_by_symbol(symbol) != null else "C"
	arpeggios.position = (position as Arpeggios.Position if position is int and position in Arpeggios.Position.values()
		else Arpeggios.Position.ROOT)
	arpeggios.movement = (movement as Arpeggios.Movement if movement is int and movement in Arpeggios.Movement.values()
		else Arpeggios.Movement.UP_DOWN)
	arpeggios.mixed_chords = mixed if mixed is bool else false
	arpeggios.clef = clef as Notes.Clef if clef is int and clef in Notes.Clef.values() else melody_clef


func _load_melodic_reading(config: ConfigFile) -> void:
	var section := MELODIC_READING_SECTION
	melodic_reading = MelodicReading.Configuration.new()
	var version: Variant = config.get_value(section, "version", 0)
	if version == 0:
		melodic_reading.clef = melody_clef
		return
	if version != MELODIC_READING_VERSION:
		return
	var profile: Variant = config.get_value(section, "profile", MelodicReading.Profile.STEPS)
	if profile is int and profile in MelodicReading.Profile.values():
		melodic_reading.select_profile(profile as MelodicReading.Profile)
	var leap: Variant = config.get_value(section, "leap", melodic_reading.leap)
	if leap is int and leap in MelodicReading.Leap.values():
		melodic_reading.leap = leap as MelodicReading.Leap
	var ledger: Variant = config.get_value(section, "ledger", melodic_reading.ledger)
	if ledger is int and ledger in range(4):
		melodic_reading.ledger = ledger
	var signature: Variant = config.get_value(section, "signature", 0)
	if signature is int and signature in range(-7, 8):
		melodic_reading.signature = signature
	var minor: Variant = config.get_value(section, "minor", false)
	if minor is bool:
		melodic_reading.minor = minor
	var clef: Variant = config.get_value(section, "clef", Notes.Clef.TREBLE)
	if clef is int and clef in Notes.Clef.values():
		melodic_reading.clef = clef as Notes.Clef


static func _free_number(config: ConfigFile, key: String, fallback: float, low: float, high: float) -> float:
	var value: Variant = config.get_value("free_piano", key, fallback)
	if (value is float or value is int) and is_finite(float(value)) and float(value) >= low:
		return minf(float(value), high)
	return fallback


static func _load_mask(config: ConfigFile, key: String, flags: int, fallback: int) -> int:
	var stored: Variant = config.get_value("menu", key, fallback)
	var mask := (int(stored) & flags) if stored is int else 0
	return mask if mask != 0 else fallback


func reset_staff() -> void:
	staff_octaves = DEFAULT_STAFF_OCTAVES
	staff_clefs = DEFAULT_STAFF_CLEFS
	staff_reach = Notes.Reach.STAFF


func _load_staff(config: ConfigFile) -> void:
	reset_staff()
	match config.get_value("staff", "version", 0):
		0: _migrate_stable_staff(config)
		1: _migrate_experimental_staff(config)
		STAFF_VERSION:
			var octaves := _staff_value(config, "octaves", 0, Notes.ALL_OCTAVES, -1)
			var clefs := _staff_value(config, "clefs", 1, Notes.ALL_CLEFS, -1)
			var reach := _staff_value(config, "reach", Notes.Reach.STAFF, Notes.Reach.FIVE, -1)
			if octaves >= 0 and (octaves & ~Notes.ALL_OCTAVES) == 0 and clefs >= 0 and reach >= 0:
				staff_octaves = octaves
				staff_clefs = clefs
				staff_reach = reach as Notes.Reach


static func _staff_value(config: ConfigFile, key: String, low: int, high: int, fallback: int) -> int:
	var value: Variant = config.get_value("staff", key, fallback)
	return value if value is int and value >= low and value <= high else fallback


func _migrate_stable_staff(config: ConfigFile) -> void:
	var mask: Variant = config.get_value("menu", "range_mask", 1)
	# 0.7.2 saved its factory mask along with unrelated menu preferences.
	if not (mask is int and mask > 1 and mask < (1 << LEGACY_OCTAVES.size())):
		return
	staff_octaves = 0
	staff_clefs = 0
	var pairs := 0
	for index in range(LEGACY_OCTAVES.size()):
		if (mask & (1 << index)) == 0:
			continue
		var octave: int = LEGACY_OCTAVES[index]
		var clef := Notes.Clef.TREBLE if index < 2 else Notes.Clef.BASS
		staff_octaves |= 1 << octave
		staff_clefs |= 1 << clef
		pairs |= 1 << (octave + int(clef) * 9)
	staff_reach = Notes.Reach.THREE
	_keep_legacy_pairs(pairs)


func _migrate_experimental_staff(config: ConfigFile) -> void:
	var octaves := _staff_value(config, "octaves", 0, (1 << 9) - 1, -1)
	var clefs := _staff_value(config, "clefs", 1, Notes.ALL_CLEFS, -1)
	var reach := _staff_value(config, "reach", 0, EXPERIMENTAL_LIMITS.size() - 1, -1)
	if octaves < 0 or clefs < 0 or reach < 0:
		return
	staff_octaves = octaves & Notes.ALL_OCTAVES
	staff_clefs = clefs
	staff_reach = Notes.Reach.THREE if reach == 4 else Notes.Reach.STAFF
	var pairs := _staff_value(config, "legacy_pairs", 0, (1 << 18) - 1, 0)
	if pairs != 0:
		_keep_legacy_pairs(pairs)
	var old_limits: Vector2i = EXPERIMENTAL_LIMITS[reach]
	for pitch in Notes.staff_pool(staff_octaves, staff_clefs, Notes.Reach.THREE).pitches:
		if pitch.step >= old_limits.x and pitch.step <= old_limits.y:
			if pairs == 0 or (pairs & _legacy_pair(pitch)) != 0:
				return
	# A previously empty range must not start generating questions after migration.
	for pitch in staff_pool().pitches:
		staff_octaves &= ~(1 << pitch.octave)


func _keep_legacy_pairs(pairs: int) -> void:
	var conflicts := _conflicting_octaves(staff_reach, pairs)
	if conflicts != 0:
		var staff_conflicts := _conflicting_octaves(Notes.Reach.STAFF, pairs)
		if staff_conflicts != conflicts:
			staff_reach = Notes.Reach.STAFF
			conflicts = staff_conflicts
		staff_octaves &= ~conflicts


func _conflicting_octaves(reach: Notes.Reach, pairs: int) -> int:
	var conflicts := 0
	for pitch in Notes.staff_pool(staff_octaves, staff_clefs, reach).pitches:
		if (pairs & _legacy_pair(pitch)) == 0:
			conflicts |= 1 << pitch.octave
	return conflicts


static func _legacy_pair(pitch: Notes.Pitch) -> int:
	return 1 << (pitch.octave + int(pitch.clef) * 9)


func staff_pool() -> Notes.StaffPool:
	var configuration := staff_configuration()
	if configuration != _staff_pool_configuration:
		_staff_pool = Notes.staff_pool(staff_octaves, staff_clefs, staff_reach)
		_staff_pool_configuration = configuration
	return _staff_pool


func staff_configuration() -> Array[int]:
	return [staff_octaves, staff_clefs, staff_reach]


func toggle_chord_group(index: int) -> void:
	var updated := chord_mask ^ (1 << index)
	if updated != 0:
		chord_mask = updated


static func validated_midi_identity(value: Variant) -> String:
	if not value is String:
		return ""
	var address: String = value.to_upper()
	var octets := address.split(":")
	if octets.size() != 6 or address in ["00:00:00:00:00:00", "02:00:00:00:00:00", "FF:FF:FF:FF:FF:FF"]:
		return ""
	for octet in octets:
		if octet.length() != 2 or not "0123456789ABCDEF".contains(octet[0]) or not "0123456789ABCDEF".contains(octet[1]):
			return ""
	return address


func save() -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value("menu", "mode", mode)
	config.set_value("menu", "input_source", input_source)
	if not remembered_midi_name.is_empty():
		config.set_value(MIDI_SECTION, "transport", "Bluetooth")
		config.set_value(MIDI_SECTION, "name", remembered_midi_name)
		config.set_value(MIDI_SECTION, "identity", remembered_midi_identity)
	config.set_value("menu", "letter_names", letter_names)
	config.set_value("menu", "chord_mask", chord_mask)
	config.set_value(CHORD_TRAINING_SECTION, "exercise", chord_training.mode)
	config.set_value(CHORD_TRAINING_SECTION, "chord", chord_training.chord_symbol)
	config.set_value(CHORD_TRAINING_SECTION, "mixed_chords", chord_training.mixed_chords)
	config.set_value(CHORD_TRAINING_SECTION, "clef", chord_training.clef)
	config.set_value("menu", "sound_enabled", sound_enabled)
	config.set_value("staff", "version", STAFF_VERSION)
	config.set_value("staff", "octaves", staff_octaves)
	config.set_value("staff", "clefs", staff_clefs)
	config.set_value("staff", "reach", staff_reach)
	for obsolete in ["exercise", "legacy_pairs"]:
		if config.has_section_key("staff", obsolete):
			config.erase_section_key("staff", obsolete)
	config.set_value("free_piano", "locked", free_locked)
	config.set_value("free_piano", "zoom", free_zoom)
	config.set_value("free_piano", "center", free_center)
	config.set_value("melodies", "kind", melody_kind)
	config.set_value("melodies", "difficulty", melody_difficulty)
	config.set_value("melodies", "length", melody_length)
	config.set_value("melodies", "clef", melody_clef)
	config.set_value("melodies", "key_training", melody_key_training)
	config.set_value("melodies", "order_limit", melody_order_limit)
	config.set_value("melodies", "major_signature", melody_major_signature)
	config.set_value("melodies", "key_reading", melody_key_reading)
	if config.get_value(INTERVAL_SECTION, "version", 0) in [0, 1, INTERVAL_VERSION]:
		config.set_value(INTERVAL_SECTION, "version", INTERVAL_VERSION)
		config.set_value(INTERVAL_SECTION, "mode", intervals.mode)
		config.set_value(INTERVAL_SECTION, "exact_identification", intervals.exact_identification)
		config.set_value(INTERVAL_SECTION, "selected_numbers", intervals.selected_numbers)
		config.set_value(INTERVAL_SECTION, "clef", intervals.clef)
		for obsolete in ["profile", "focus"]:
			if config.has_section_key(INTERVAL_SECTION, obsolete):
				config.erase_section_key(INTERVAL_SECTION, obsolete)
	config.set_value(ARPEGGIO_SECTION, "chord", arpeggios.chord_symbol)
	config.set_value(ARPEGGIO_SECTION, "position", arpeggios.position)
	config.set_value(ARPEGGIO_SECTION, "movement", arpeggios.movement)
	config.set_value(ARPEGGIO_SECTION, "mixed_chords", arpeggios.mixed_chords)
	config.set_value(ARPEGGIO_SECTION, "clef", arpeggios.clef)
	var reading_section := MELODIC_READING_SECTION
	if config.get_value(reading_section, "version", 0) in [0, MELODIC_READING_VERSION]:
		config.set_value(reading_section, "version", MELODIC_READING_VERSION)
		config.set_value(reading_section, "profile", melodic_reading.profile)
		config.set_value(reading_section, "leap", melodic_reading.leap)
		config.set_value(reading_section, "ledger", melodic_reading.ledger)
		config.set_value(reading_section, "signature", melodic_reading.signature)
		config.set_value(reading_section, "minor", melodic_reading.minor)
		config.set_value(reading_section, "clef", melodic_reading.clef)
	config.set_value("circle", "sector", circle_sector)
	config.set_value("circle", "prefer_flats", circle_flats)
	config.set_value("circle", "minor", circle_minor)
	config.set_value("harmony", "by_measure", harmony_by_measure)
	var temporary := _path + ".tmp"
	var result := config.save(temporary)
	if result == OK:
		result = DirAccess.rename_absolute(temporary, _path)
	if result != OK:
		push_warning("Could not save Niks Piano menu settings (%s)." % error_string(result))
