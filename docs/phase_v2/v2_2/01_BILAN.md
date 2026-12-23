# V2-2 « Le Village » — bilan du développement

> 23/12/2026. Rien n'est commité, publié ni signé. Aucun essai sur téléphone.

## Ce que le joueur découvre
| Sujet | Où | Règle |
|---|---|---|
| Mon Village | gros bouton en bas du menu | 6 bâtiments × 5 niveaux, chacun donne un bonus de partie et des pièces hors ligne |
| Fièvre du Sabar | jauge tambour en partie | points ×2, lâchers rapides, combo conservé entre les lâchers (plafond ×4) |
| Fruit doré | 5 % des lâchers | rapporte des pièces à la fusion |
| Carambole | combo ×5 ou 14 combos | fusionne avec tous les fruits |
| Piment | panier presque plein | explose et enlève les petits fruits |
| Rush du marché | menu, niveau 4 | 90 s, temps bonus plafonné à 45 s, record séparé |
| Tutoriel | première partie | main animée en 3 étapes |
| Fin de partie | écran de fin | « plus que N points », bouton « Construire » |
| Rappel « coffre plein » | notification locale | 9 h à 22 h, 2 rappels par jour au plus, tous types confondus |

Le Défi du jour et les Commandes n'ont ni Fièvre, ni fruits magiques, ni bonus de village.

## Valeurs à valider par le propriétaire
Toutes dans `data/` : `fever.tres`, `specials.tres`, `rush.tres`, `village.tres`, `ads.tres` (`village_chest`).

| Mesure (robot, 180 lâchers) | Avant | Après |
|---|---|---|
| Score moyen, classique | 3 300 (4 parties) | 6 700 (10 parties) |
| Pièces du score (÷ 150) | 22 | 44 |
| Pièces des fruits dorés | 0 | 36 |

- Le village complet coûte 46 460 pièces. Estimation : environ 2 mois à 5 parties par jour. C'est un calcul, pas une mesure sur de vrais joueurs.
- Les records actuels des joueurs seront plus faciles à battre, comme les succès « score 2 500 » et « 5 000 ».
- Le robot vise mieux qu'un joueur moyen : l'écart avant/après est plus fiable que les valeurs.

Refaire la mesure : `Godot --headless --fixed-fps 60 --path . -s tools/sim_v22.gd -- classic 1 1 45`.

## Technique
- Logique pure : `scripts/fever_core.gd`, `specials_core.gd`, `rush_clock.gd`, `meta/village_core.gd`.
- Sauvegarde : deux sections nouvelles, `village` et `rush`. Aucune clé existante modifiée.
- Modèles 3D générés par `tools/blender/village.py` et `fruits_magiques.py`, sons par `tools/gen_sounds_v22.py`.
- Captures : `tools/capture_village.gd`, `tools/capture_v22.gd`.

## À vérifier sur le Galaxy A23
1. Fluidité de Mon Village complet : 108 à 117 appels de dessin, contre 52 à 71 en partie.
2. Fluidité pendant une Fièvre avec un panier plein.
3. Réception du rappel « coffre plein » et bouton retour d'Android dans le village.
4. Vidéo avec récompense du coffre (emplacement `village_chest`).
5. Volume et hauteur de la musique pendant la Fièvre.
