class_name GamePerks
extends RefCounted
## Bonus de partie apportés par le village. Neutres par défaut (Défi du jour et
## Commandes : mêmes conditions pour tous).

## Part de pièces en plus en fin de partie (0,1 = +10 %).
var coins_pct: float = 0.0
var gold_chance: float = 0.0
var fever_time: float = 0.0
var rush_time: float = 0.0
## Combos en moins à enchaîner pour gagner une carambole.
var joker_every: int = 0
