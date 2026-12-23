class_name FeverConfig
extends Resource
## Fièvre du Sabar (V2-2) : jauge remplie par les fusions ; pleine, les points
## sont multipliés, les lâchers s'accélèrent et les combos traversent les lâchers.

## Charge d'une fusion = base + par_rang × rang créé, amplifiée par le combo.
@export var charge_base: float = 3.0
@export var charge_per_rank: float = 1.5
@export var charge_per_combo: float = 0.5
## Première jauge, puis × growth à chaque Fièvre de la même partie.
@export var gauge_first: float = 130.0
@export var gauge_growth: float = 1.6
@export var duration: float = 9.0
@export var points_multiplier: int = 2
## Combo maximal pendant la Fièvre (il traverse les lâchers : sans plafond, ×2
## s'ajouterait au combo ×8 et les scores, donc les pièces, s'envoleraient).
@export var combo_cap: int = 4
@export var drop_cooldown: float = 0.22
## Hauteur (vitesse) de la musique pendant la Fièvre.
@export var music_pitch: float = 1.12
