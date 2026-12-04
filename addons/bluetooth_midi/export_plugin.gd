@tool
extends EditorPlugin

var _android_export := AndroidExport.new()


func _enter_tree() -> void:
	add_export_plugin(_android_export)


func _exit_tree() -> void:
	remove_export_plugin(_android_export)


class AndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "NiksBluetoothMidi"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://addons/bluetooth_midi/bluetooth-midi.aar"])
