class_name OrderDef
extends Resource
## V2-1.2 : une Commande du marché (niveau à objectifs). Ajouter une commande =
## ajouter un OrderDef dans data/orders.tres ; aucun code métier à modifier.
## Objectifs : listes parallèles (kind, target, rank), kinds = MissionDef.Kind
## (mêmes événements de jeu que les missions du jour).

## Identifiant stable (sauvegarde, analytics) : ne jamais le changer.
@export var id: StringName
## Palier de difficulté 1..4 (récompense par étoile : OrdersConfig.star_coins).
@export var tier: int = 1
## Nombre maximum de lâchers ; la partie se termine une fois tous joués.
@export var max_drops: int = 40
@export var objective_kinds: PackedInt32Array = PackedInt32Array()
@export var objective_targets: PackedInt32Array = PackedInt32Array()
## Rang concerné (CREATE_RANK), -1 sinon. 0-based.
@export var objective_ranks: PackedInt32Array = PackedInt32Array()
## Contraintes : power-ups désactivés ; échec si la ligne de danger s'allume.
@export var no_powerups: bool = false
@export var no_danger: bool = false
## Score pour 2 et 3 étoiles (1 étoile = objectifs remplis).
@export var star2_score: int = 1000
@export var star3_score: int = 2000


func objective_count() -> int:
	return mini(objective_kinds.size(), objective_targets.size())


func rank_of(i: int) -> int:
	return objective_ranks[i] if i < objective_ranks.size() else -1
