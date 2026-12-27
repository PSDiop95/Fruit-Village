class_name ShareConfig
extends Resource
## Réglages du partage (data/share.tres) : liens et clip du Moment Baobab.

## Lien iPhone (App Store). Vide : le message part sans lien.
@export var ios_store_url: String = ""

@export_group("Clip")
@export var clip_enabled: bool = true
## Durée totale, dont `clip_before` avant la fusion.
@export var clip_seconds: float = 5.0
@export var clip_before: float = 1.5
@export var clip_fps: int = 15
## Largeur en pixels (multiple de 16) ; la hauteur suit l'écran.
@export var clip_width: int = 400
@export var clip_bitrate: int = 1_800_000
@export_range(0.3, 1.0) var clip_jpeg_quality: float = 0.85
