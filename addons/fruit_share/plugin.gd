@tool
extends EditorPlugin
## Ajoute FruitShare.aar aux exports Android compilés avec Gradle.
## Source Java : android/src ; compilation : tools/build_share_plugin.sh.

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = ShareExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class ShareExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "FruitShare"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["fruit_share/bin/FruitShare.aar"])
