extends RefCounted

const Family := preload("res://dragon_adventure/family.gd")
const Level := preload("res://dragon_adventure/level.gd")
const RELEASE_RESET := "reset_0_8_0"

var god_mode: bool
var _path: String
var _config := ConfigFile.new()


func _init(directory: String, is_god_mode: bool) -> void:
	god_mode = is_god_mode
	_path = directory.path_join("dragon_adventure_god.cfg" if god_mode else "dragon_adventure_player.cfg")
	var loaded := _config.load(_path) == OK or _config.load(_path + ".bak") == OK
	if not loaded:
		_config = ConfigFile.new()
	# Pre-release profiles and pilot saves start over. Commit the marker with the reset.
	if not _config.get_value("profile", RELEASE_RESET, false):
		for level in Family.LEVELS:
			if _config.has_section(level.dragon_id):
				_config.erase_section(level.dragon_id)
		_config.set_value("profile", "selected", "forest")
		_config.set_value("profile", RELEASE_RESET, true)
		if loaded:
			save()
	elif _update_unlocks():
		save()


func selected() -> int:
	var selected_id: String = _config.get_value("profile", "selected", "forest")
	for index in Family.LEVELS.size():
		if Family.LEVELS[index].dragon_id == selected_id and is_available(index):
			return index
	return 0


func select_dragon(index: int) -> void:
	if not is_available(index): return
	_config.set_value("profile", "selected", String(Family.LEVELS[index].dragon_id))
	save()


func stars(index: int) -> int:
	return maxi(0, int(_config.get_value(Family.LEVELS[index].dragon_id, "stars", 0)))


func is_available(index: int) -> bool:
	return Family.is_released(index) and (index == 0 or god_mode or _config.get_value(Family.LEVELS[index].dragon_id, "unlocked", false))


func read_progress(level: Level) -> Dictionary:
	var result := {}
	for field in ["stars", "magic", "streak", "unclean", "target", "bag"]:
		if _config.has_section_key(level.dragon_id, field):
			result[field] = _config.get_value(level.dragon_id, field)
	return result.duplicate(true)


func write_progress(level: Level, progress: Dictionary) -> void:
	var snapshot := progress.duplicate(true)
	for field in snapshot:
		_config.set_value(level.dragon_id, field, snapshot[field])
	_update_unlocks()
	save()


func _update_unlocks() -> bool:
	var changed := false
	for step in range(1,Family.RELEASED.size()):
		var previous := Family.RELEASED[step-1]
		var next := Family.LEVELS[Family.RELEASED[step]]
		if stars(previous) >= Family.LEVELS[previous].stars_to_unlock_next and not _config.get_value(next.dragon_id,"unlocked",false):
			_config.set_value(next.dragon_id,"unlocked",true)
			changed = true
	return changed


func reset_test_progress() -> void:
	if god_mode:
		_config.clear()
		_config.set_value("profile", RELEASE_RESET, true)
		save()


func save() -> Error:
	var error := _write()
	if error != OK:
		push_warning("Could not save Dragon Adventure progress: %s" % error_string(error))
	return error


func _write() -> Error:
	var path := ProjectSettings.globalize_path(_path)
	var temporary := path + ".tmp"
	var backup := path + ".bak"
	var error := _config.save(temporary)
	if error != OK:
		return error
	if FileAccess.file_exists(path):
		error = DirAccess.rename_absolute(path, backup)
		if error != OK:
			return error
	error = DirAccess.rename_absolute(temporary, path)
	if error == OK and FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return error
