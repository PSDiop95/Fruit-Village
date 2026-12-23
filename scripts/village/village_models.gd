class_name VillageModels
extends RefCounted
## Meshes de assets/models/village.glb, par nom (tools/blender/village.py).
## Chargés une fois ; matériau toon des props partagé.

const PATH := "res://assets/models/village.glb"

static var _meshes: Dictionary = {}


static func mesh(id: String) -> Mesh:
	if _meshes.is_empty():
		_load()
	return _meshes.get(id)


static func building_id(id: StringName, level: int) -> String:
	return "%s_%d" % [id, level] if level > 0 else "sign"


static func instance(id: String, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh(id)
	mi.material_override = mat if mat else FruitModels.prop_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _load() -> void:
	if not ResourceLoader.exists(PATH):
		return
	var root := (load(PATH) as PackedScene).instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(n.name)] = (n as MeshInstance3D).mesh
	root.free()
