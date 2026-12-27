class_name SeasonModels
extends RefCounted
## Meshes de assets/models/saisons.glb, par nom (tools/blender/saisons.py) :
## <saison>_<1..3> (bâtiment souvenir), prop_<saison> (décor de la partie).

const PATH := "res://assets/models/saisons.glb"

static var _meshes: Dictionary = {}


static func mesh(id: String) -> Mesh:
	if _meshes.is_empty() and ResourceLoader.exists(PATH):
		var root := (load(PATH) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(n.name)] = (n as MeshInstance3D).mesh
		root.free()
	return _meshes.get(id)
