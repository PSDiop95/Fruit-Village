class_name RushConfig
extends Resource
## Mode Rush (V2-2) : partie contre la montre, record séparé.

@export var seconds: float = 90.0
## Secondes gagnées par fusion à partir de ce niveau de combo.
@export var bonus_min_combo: int = 3
@export var bonus_seconds: float = 1.0
## Grosse fusion (rang créé) : bonus fixe.
@export var bonus_big_rank: int = 6
@export var bonus_big_seconds: float = 3.0
## Plafond du temps gagné dans une partie.
@export var bonus_max: float = 45.0
## Alerte des dernières secondes.
@export var warn_seconds: float = 10.0
