extends RefCounted

const Family := preload("res://dragon_adventure/family.gd")
const Level := preload("res://dragon_adventure/level.gd")

var god_mode: bool
var _directory: String
var _path: String
var _config := ConfigFile.new()


func _init(directory: String, is_god_mode: bool) -> void:
	_directory = directory
	god_mode = is_god_mode
	_path = directory.path_join("dragon_adventure_god.cfg" if god_mode else "dragon_adventure_player.cfg")
	if _config.load(_path) == OK or _config.load(_path + ".bak") == OK:
		return
	_config = ConfigFile.new()
	if not god_mode:
		_migrate_pilot()


func _migrate_pilot() -> void:
	var legacy := ConfigFile.new()
	if legacy.load(_directory.path_join("dragon_adventure.cfg")) != OK:
		return
	for index in Family.LEVELS.size():
		var id := Family.LEVELS[index].dragon_id
		if legacy.has_section_key(id, "stars"):
			_config.set_value(id, "stars", maxi(0, int(legacy.get_value(id, "stars"))))
	_update_unlocks()
	save()


func selected() -> int:
	var selected_id: String = _config.get_value("profile", "selected", "forest")
	for index in Family.LEVELS.size():
		if Family.LEVELS[index].dragon_id == selected_id and is_available(index):
			return index
	return 0


func select_dragon(index: int) -> void:
	_config.set_value("profile", "selected", String(Family.LEVELS[index].dragon_id))
	save()


func stars(index: int) -> int:
	return maxi(0, int(_config.get_value(Family.LEVELS[index].dragon_id, "stars", 0)))


func is_available(index: int) -> bool:
	return index == 0 or god_mode or _config.get_value(Family.LEVELS[index].dragon_id, "unlocked", false)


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


func _update_unlocks() -> void:
	for index in range(1, Family.LEVELS.size()):
		if stars(index - 1) >= Family.LEVELS[index - 1].stars_to_unlock_next:
			_config.set_value(Family.LEVELS[index].dragon_id, "unlocked", true)


func reset_test_progress() -> void:
	if god_mode:
		_config.clear()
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
