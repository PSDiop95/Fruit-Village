@tool
extends EditorPlugin
## Ajoute FruitRemote.aar et Firebase Remote Config aux exports Android compilés
## avec Gradle. Source Java : android/src ; compilation : tools/build_remote_plugin.sh.

## Même génération que firebase-common 22.1.0 (addons/godotx_firebase).
const FIREBASE := "com.google.firebase:firebase-config:23.1.0"
const AAR := "fruit_remote/bin/FruitRemote.aar"

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = RemoteExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class RemoteExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "FruitRemote"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	## Seulement si le preset embarque Firebase : sinon le SDK resterait inerte.
	func _uses_firebase() -> bool:
		var preset := get_export_preset()
		return preset != null and bool(preset.get_or_env("firebase/enable_core", ""))

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([FIREBASE]) if _uses_firebase() else PackedStringArray()

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not _uses_firebase() or not FileAccess.file_exists("res://addons/" + AAR):
			return PackedStringArray()
		return PackedStringArray([AAR])
