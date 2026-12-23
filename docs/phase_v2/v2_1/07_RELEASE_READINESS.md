# V2-1 — Préparation à la sortie et décision

> Date : 30/11/2026. Branche : `feature/fruit-village-v2-0` (travail V2-1 **non commité, non poussé**).
> Aucune publication sur les stores, aucun changement de signature ni d'identifiant d'application.

## 1. Livrables du master prompt V2-1
| Lot | Livré | Spécification | Tests |
|---|---|---|---|
| V2-1.1 Défi du jour | ✅ graine UTC commune, 1 essai gratuit + 1 rewarded, paliers 3 000 / 5 000, historique 30 j, déblocage niv. 3 | `02_DAILY_CHALLENGE.md` | 25 |
| V2-1.2 Commandes du marché | ✅ 20 commandes, objectifs, 3 étoiles, déblocage séquentiel, niv. 2 | `03_MARKET_ORDERS.md` | 16 |
| V2-1.3 Succès | ✅ 30 succès, 7 catégories, 1 860 pièces, rétroactifs V1 | `04_ACHIEVEMENTS.md` | 11 |
| V2-1.4 Album et Progression | ✅ entrée spéciale Baobab, 20 tampons, ordre de déblocage | `01` §4 | 11 (intégration) |
| V2-1.5 Analytics | ✅ 8 événements, paramètres limités, rien sans consentement | `01` §4 | inclus ci-dessus |
| Économie | ✅ barème `v21_ajuste` validé le 30/11/2026, simulé sur 30 / 90 j | `05_ECONOMY_BALANCING.md` | outil `tools/sim_economy_v21.gd` |
| Tests et non-régression | ✅ 307/307, référence 244 intacte | `06_TEST_REPORT.md` | — |

## 2. Règles non négociables
| Règle | État | Preuve |
|---|---|---|
| Gameplay V1 préservé | ✅ | données et scripts de physique / fusion / spawner non modifiés ; mode classique inchangé (`06` §3) |
| 244 tests existants conservés | ✅ | fichiers inchangés, 244/244 verts |
| Aucune dépendance native | ✅ | 3 autoloads GDScript seulement |
| 100 % hors ligne | ✅ | aucune API réseau ; test « mode avion » |
| Sauvegardes V1 / V2-0 compatibles | ✅ | sections ajoutées (`challenge`, `orders`, `achievements_v21`, champ `specials` omis si vide) ; sections inconnues préservées ; fixtures V2-0 chargées |
| Réutilisation des systèmes (Collection, Progression, Analytics, Missions, GameMeta, SaveManager) | ✅ | aucun manager concurrent ; stats lues à la source |
| Core pur + Autoload + `.tres` | ✅ | `ChallengeCore` / `OrdersCore` / `AchievementsCore` + `challenge.tres` / `orders.tres` / `achievements.tres` |
| Signature / identifiant inchangés | ✅ | `export_presets.cfg`, `android/` non modifiés |
| Aucun déploiement store | ✅ | aucun build publié |
| Valeurs économiques après validation seulement | ✅ | barème appliqué après « Valider, implémenter » |

## 3. Points ouverts
| # | Point | Gravité | Action |
|---|---|---|---|
| R1 | Test sur appareil (A23) **partiel** : installation, écran titre, défilement OK (`08`). Reste : jouer un Défi, une Commande, réclamer un succès, mode avion, démarrage à froid répété | **Bloquant pour une sortie** | session de jeu sur A23 |
| R2 | CI distante | **Levé** | workflow Tests vert sur `5128fa7` (30/11/2026) ; à relancer après la refonte du menu |
| R3 | Seuils d'étoiles et lâchers des 20 Commandes non réglés en jeu | Moyenne | ajuster `data/orders.tres` après R1 (valeurs = équilibrage → validation du propriétaire) |
| R4 | Événements V2-1 non vérifiés dans la console Firebase (DebugView) | Faible | vérification lors de R1 |
| R5 | Crashlytics reporté (G0-08, option 3) et démarrage A23 non mesuré (G0-10, risque accepté) — hérités de V2-0 | Faible | inchangé, suivi V2-0 |

## 4. Décision

**GO V2-2 SOUS CONDITIONS.**

Le code V2-1 est complet, testé (307/307) et respecte toutes les règles du master prompt. Les conditions ne
concernent ni l'architecture ni le code ; elles portent sur la vérification réelle :
1. **R1** — session de jeu sur A23 sans anomalie bloquante (Défi, une Commande jusqu'à 3 étoiles, réclamation d'un
   succès, album, mode avion) ;
2. **R2** — branche commitée, poussée et CI verte ;
3. **R3** — réglage des Commandes validé par le propriétaire si des valeurs changent.

La V2-2 ne démarre pas sans la validation explicite du propriétaire. Aucune publication store n'est autorisée par
ce document.

> 30/11/2026 — Refonte du menu principal et correctifs A23 : `08_MENU_REDESIGN.md`. Suite 315/315.
