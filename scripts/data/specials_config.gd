class_name SpecialsConfig
extends Resource
## Fruits magiques (V2-2) : doré (pièces), carambole (fusionne avec tout),
## piment (explose). Classique et Rush seulement.

## Parties terminées avant l'apparition des fruits magiques (première partie : les bases).
@export var min_games_played: int = 1
## Lâchers ordinaires en début de partie.
@export var min_drops: int = 6

@export_group("Fruit doré")
@export_range(0.0, 1.0) var gold_chance: float = 0.05
## Pièces à la fusion = base + par_rang × rang créé, par fruit doré.
@export var gold_coins_base: int = 2
@export var gold_coins_per_rank: float = 1.0

@export_group("Carambole magique")
@export var joker_def: FruitDef
## Gagnée d'un coup par un combo de ce niveau…
@export var joker_combo: int = 5
## … ou tous les N combos (x2 et plus).
@export var joker_every: int = 14
@export var joker_every_min: int = 7
@export var joker_max_pending: int = 2

@export_group("Piment")
@export var bomb_def: FruitDef
## Coup de pouce : panier rempli au-delà de cette part de la ligne de danger.
@export_range(0.0, 1.5) var bomb_fill: float = 0.82
@export_range(0.0, 1.0) var bomb_chance: float = 0.25
## Lâchers minimum entre deux piments.
@export var bomb_min_gap: int = 18
@export var bomb_fuse: float = 0.45
## Portée de l'explosion (m, du bord du piment au bord du fruit).
@export var bomb_radius: float = 1.15
## Les fruits plus gros résistent.
@export var bomb_max_rank: int = 5
@export var bomb_push: float = 5.0
