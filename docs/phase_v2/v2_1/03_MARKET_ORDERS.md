# V2-1.2 — Commandes du marché

> État : **implémenté** (sous-phases 5–6). Barème validé le 30/11/2026 (`05_ECONOMY_BALANCING.md` §3).

## Règles
| Règle | Implémentation |
|---|---|
| Catalogue configurable, extensible sans code | `data/orders.tres` (`OrdersConfig` + 20 `OrderDef`). Ajouter une commande = ajouter un `OrderDef` ; ordre du tableau = ordre de déblocage |
| Objectifs score / fusion | listes parallèles `objective_kinds / targets / ranks`, kinds = `MissionDef.Kind` (COMBOS, CREATE_RANK, SCORE_SINGLE, MERGES) : mêmes événements que les missions du jour |
| Conditions par niveau | `max_drops` (toujours > 0 : partie bornée), `no_powerups` (barre absente, power-ups refusés), `no_danger` (échec dès l'alerte de ligne) |
| 3 étoiles | 0 = échec ; 1 = objectifs remplis ; 2 / 3 = `star2_score` / `star3_score` |
| Fin de partie | dernier lâcher autorisé + `settle_seconds` (2,5 s, fusions en cours), ou panier qui déborde, ou Menu |
| Récompense | pièces par étoile **nouvelle** : 10 / 15 / 20 / 25 selon le palier (1 050 au total) ; **aucune pièce de score** ; XP habituelle |
| Déblocage | mode au niveau **2** (`orders_level`) ; commande *i* jouable si *i−1* a ≥ 1 étoile |
| Mode infini | inchangé : `Game.mode = classic` par défaut ; « Continuer » réservé au mode classique |

## Catalogue (difficulté progressive)
| # | Palier | Objectif(s) | Lâchers | Contraintes | ★★ / ★★★ |
|---|---|---|---|---|---|
| 1 | 1 | 2 Goyaves | 40 | — | 1 200 / 1 800 |
| 2 | 1 | 30 fusions | 35 | — | 1 000 / 1 500 |
| 3 | 1 | 3 combos | 40 | — | 1 200 / 1 800 |
| 4 | 1 | 1 Mangue | 50 | — | 1 500 / 2 200 |
| 5 | 1 | 1 500 pts | 45 | — | 1 800 / 2 400 |
| 6 | 2 | 4 Goyaves | 50 | — | 1 800 / 2 600 |
| 7 | 2 | 1 Papaye | 60 | — | 2 000 / 2 800 |
| 8 | 2 | 5 combos | 50 | sans power-up | 1 800 / 2 500 |
| 9 | 2 | 2 000 pts | 50 | sans alerte | 2 400 / 3 000 |
| 10 | 2 | 3 combos + 2 Goyaves | 45 | sans power-up | 1 600 / 2 300 |
| 11 | 3 | 2 Mangues | 60 | — | 2 400 / 3 200 |
| 12 | 3 | 60 fusions | 55 | — | 2 200 / 3 000 |
| 13 | 3 | 1 Papaye | 65 | sans alerte | 2 600 / 3 400 |
| 14 | 3 | 3 000 pts | 60 | sans power-up | 3 500 / 4 200 |
| 15 | 3 | 4 000 pts | 75 | sans alerte | 4 500 / 5 200 |
| 16 | 4 | 1 Ananas | 90 | — | 4 000 / 5 000 |
| 17 | 4 | 2 Papayes | 80 | sans power-up | 3 800 / 4 600 |
| 18 | 4 | 8 combos | 70 | — | 3 500 / 4 300 |
| 19 | 4 | 1 Ananas | 100 | sans alerte | 4 500 / 5 500 |
| 20 | 4 | 1 Ananas | 70 | sans power-up | 4 200 / 5 000 |

Valeurs de départ, **à régler en test de jeu** (seuils d'étoiles et nombre de lâchers) : la simulation
économique modélise la réussite, pas la physique réelle de chaque commande.

## Robustesse
- Registre : les étoiles max par identifiant stable sont enregistrées **avant** le versement, puis
  `SaveManager.save_data()` immédiat (même écriture que le solde). Rejouer ne paie que les étoiles nouvelles.
- Identifiants inconnus dans la sauvegarde (commande retirée) **conservés** ; valeurs bornées 0..3.
- App tuée pendant une commande : rien n'est enregistré (ni étoile, ni pièce) ; la commande reste rejouable.

## Écrans
Écran titre : bouton « Commandes » (rangée Défi · Commandes · Réglages). Sélection : liste défilante
(objectifs, contraintes, étoiles dessinées, verrou). En partie : la jauge d'objectif du HUD affiche la
progression (« 1/2 Goyave · 32 lâchers »). Fin : écran dédié (livrée / ratée, étoiles, objectifs ✓ / –,
seuils, pièces) avec Rejouer / Suivante / Menu.

## Analytics
`market_order_started` (mode, order_id, tier, level) · `market_order_completed` / `market_order_failed`
(mode, order_id, tier, score, stars, reward, result = success / objectives / danger, level).

## Fichiers
Créés : `scripts/data/order_def.gd`, `scripts/data/orders_config.gd`, `data/orders.tres`,
`scripts/meta/order_run.gd`, `scripts/meta/orders_core.gd`, `autoload/Orders.gd`,
`scripts/ui/meta/orders_panel.gd`, `scripts/ui/meta/order_result_panel.gd`, `tests/unit/test_orders.gd` (16 tests).
Modifiés : `project.godot`, `scripts/game.gd` (MODE_ORDER, limite de lâchers), `scripts/meta/game_meta.gd`,
`scripts/game_hud.gd`, `scripts/main.gd`, `scripts/ui/title_screen.gd`, `scripts/meta/progression_core.gd`,
`scripts/data/levels_config.gd`, `data/levels.tres`, `scripts/ui/meta/meta_ui.gd`, `localization/translations.csv` (20 clés).
