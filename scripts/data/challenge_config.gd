class_name ChallengeConfig
extends Resource
## Défi du jour (V2-1) : récompenses et essais. Équilibrage validé le
## 30/11/2026 (docs/phase_v2/v2_1/05_ECONOMY_BALANCING.md, barème « ajusté »).

## Pièces de participation (premier essai terminé du jour UTC).
@export var base_coins: int = 20
## Paliers de score (croissants) et pièces ajoutées pour chacun atteint.
@export var tier_scores: PackedInt32Array = PackedInt32Array([3000, 5000])
@export var tier_coins: PackedInt32Array = PackedInt32Array([15, 20])
## Le score de la partie rapporte aussi les pièces habituelles (score / diviseur).
@export var score_coins: bool = true
## Essais par jour UTC : gratuit(s), puis bonus via rewarded.
@export var free_attempts: int = 1
@export var ad_attempts: int = 1
## Jours conservés dans l'historique personnel.
@export var history_days: int = 30
## Sel de la graine quotidienne (changer = nouvelles séquences pour tous).
@export var seed_salt: int = 0x46564431


## Récompense en pièces (hors pièces de score) pour `score`.
func reward_for(score: int) -> int:
	var total := base_coins
	for i in mini(tier_scores.size(), tier_coins.size()):
		if score >= tier_scores[i]:
			total += tier_coins[i]
	return maxi(total, 0)
