# V2-1.3 — Succès

> État : **implémenté** (sous-phase 7). Barème validé le 30/11/2026 (`05_ECONOMY_BALANCING.md` §4) : 30 succès,
> 1 860 pièces au total.

## Modèle
Chaque succès (`AchievementDef`, `data/achievements.tres`) définit :
| Exigence | Champ |
|---|---|
| Identifiant stable | `id` (jamais renommé ; sauvegarde et analytics) |
| Nom / description traduisibles | clés `ACH_<ID>_NAME` / `ACH_<ID>_DESC` (FR + EN) |
| Condition de déblocage | `stat` ≥ `target` |
| Récompense | `reward` (pièces, à la réclamation) |
| État de progression | `AchievementsCore.progress()` (barre dans l'écran) |
| Date de déblocage | `unlocked[id] = unix` |

## Statistiques (aucune donnée dupliquée)
| Stat | Source |
|---|---|
| `best_score`, `best_rank`, `games` | SaveManager (V1) |
| `level` | Progression |
| `album` | Collection |
| `challenges`, `challenge_best` | Challenge (`days_completed`, `best_ever`) |
| `orders_done`, `stars`, `stamps` (commandes à 3 étoiles) | Orders |
| `merges`, `total_score`, `best_combo`, `baobabs`, `best_streak` | compteurs à vie d'AchievementsCore (nouveaux, partent de 0 ; `best_streak` suit aussi la série du calendrier V1) |

Événements : `GameMeta` appelle `Achievements.on_merge` (fusion, combo, baobab = fusion de rang −1) et
`on_game_end` (score cumulé) ; `Progression.level_up`, `Collection.fruit_unlocked`, `Challenge.changed`,
`Orders.changed`, `DailyRewards.claimed` déclenchent une évaluation.

## Les 30 succès
| Catégorie | Succès (récompense) |
|---|---|
| Fusion | merge_1 (20) · merge_1000 (40) · merge_10000 (80) · combo_4 (40) · combo_6 (80) |
| Score | score_2500 (20) · score_5000 (40) · score_8000 (80) · score_12000 (150) · score_total_1m (80) |
| Progression | reach_mango (20) · reach_pineapple (40) · reach_coconut (80) · baobab_1 (150) · level_10 (40) |
| Défi du jour | challenge_1 (20) · challenge_7 (40) · challenge_30 (80) · challenge_5000 (40) |
| Commandes | order_1 (20) · order_10 (40) · stars_30 (80) · orders_all (150) |
| Collection | album_6 (20) · album_11 (80) · stamps_10 (40) |
| Fidélité | games_50 (20) · games_500 (80) · streak_7 (40) · streak_30 (150) |

## Règles de robustesse
- Déblocage automatique et définitif, daté ; rétroactif au chargement (un joueur V1 débloque ce qu'il a déjà
  mérité : record, plus gros fruit, parties, album, niveau). Les compteurs à vie (fusions, score cumulé, combo,
  baobabs) n'existaient pas en V1 : ils partent de 0.
- Section de sauvegarde **`achievements_v21`** : le nom `achievements` existe déjà, avec un autre format, dans les
  fixtures V2-0 (module futur). Cette section est conservée telle quelle, jamais réinterprétée ni écrasée
  (régression trouvée par la suite complète, corrigée, testée : `test_foreign_achievements_section_untouched`).
- Réclamation : id ajouté à `claimed` **avant** `Wallet.earn`, puis `save_data()` immédiat (même écriture).
  Une réclamation sans déblocage dans le fichier est ignorée ; ids inconnus conservés.

## Écran
Écran titre : 4e bouton « Succès » dans la rangée Missions · Cadeau · Album · Succès (pastille si un succès est
à réclamer). Écran : compteur débloqués / total, succès par catégorie (nom, description, barre, récompense,
« Récupérer » ou ✓ + date).

## Analytics
`achievement_unlocked` (achievement_id, category, reward).

## Fichiers
Créés : `scripts/data/achievement_def.gd`, `scripts/data/achievements_config.gd`, `data/achievements.tres`,
`scripts/meta/achievements_core.gd`, `autoload/Achievements.gd`, `scripts/ui/meta/achievements_panel.gd`,
`tests/unit/test_achievements.gd` (11 tests).
Modifiés : `project.godot`, `scripts/meta/game_meta.gd`, `scripts/ui/title_screen.gd` (rangée de 4 boutons),
`scripts/meta/progression_core.gd` (constante `ACHIEVEMENTS`, niveau 1), `scripts/ui/meta/meta_ui.gd`,
`localization/translations.csv` (71 clés).
