class_name SeasonDef
extends Resource
## Une saison (V2-5) : dates, fruit limité, bâtiment souvenir, décor.
## Textes : SEASON_<ID>_NAME / _DESC / _FRUIT / _BUILDING.

@export var id: StringName = &""
@export var icon: Texture2D
## Fêtes à date variable : « AAAA-MM-JJ:AAAA-MM-JJ », bornes comprises.
@export var windows: PackedStringArray = PackedStringArray()
## Saison à dates fixes, chaque année : « MM-JJ:MM-JJ » (vide sinon).
@export var yearly: String = ""
## Fruit limité : prend la place de la carambole (même rayon, même règle).
@export var fruit: FruitDef
## Fruits de saison à fusionner pour chaque niveau du bâtiment.
@export var costs: PackedInt32Array = PackedInt32Array()

@export_group("Village")
@export var plot: Vector2 = Vector2.ZERO
@export var yaw_degrees: float = 0.0

@export_group("Décor")
## Auvent de la fenêtre et bouton du menu.
@export var accent: Color = Color("d2477f")
@export var pennants: PackedColorArray = PackedColorArray([Color("f28c28")])


func max_level() -> int:
	return costs.size()
