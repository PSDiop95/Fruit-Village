# V2-1 — Rapport de tests

> Exécution : 30/11/2026, local (Windows 11, Godot 4.7.2, GUT, `--headless`).
> Commande : `Godot.exe --headless --path . -s addons/gut/gut_cmdln.gd -gexit -gjunit_xml_file=build/ci/junit.xml`
> Résultat : **307/307 tests verts, 7 541 assertions, 0 échec.**
> Non exécuté : CI distante (`.github/workflows/tests.yml`, rien n'est poussé) ; tests sur appareil (A23).

## 1. Résultat par fichier
| Fichier | Tests | Échecs | Origine |
|---|---|---|---|
| test_crashlytics.gd | 8 | 0 | V2-0 |
| test_fun.gd | 32 | 0 | V1 |
| test_game_physics.gd | 13 | 0 | V1 |
| test_juice.gd | 26 | 0 | V1 |
| test_locale.gd | 20 | 0 | V2-0 |
| test_logic.gd | 16 | 0 | V1 |
| test_meta.gd | 33 | 0 | V1 |
| test_meta_game.gd | 31 | 0 | V1 |
| test_models.gd | 8 | 0 | V1 |
| test_release.gd | 26 | 0 | V1 / V2-0 |
| test_save_recovery.gd | 23 | 0 | V2-0 |
| test_ui.gd | 8 | 0 | V1 |
| **Sous-total référence** | **244** | **0** | inchangés |
| test_challenge.gd | 25 | 0 | V2-1.1 |
| test_orders.gd | 16 | 0 | V2-1.2 |
| test_achievements.gd | 11 | 0 | V2-1.3 |
| test_v21_integration.gd | 11 | 0 | V2-1.4 / 1.5 |
| **Total** | **307** | **0** | |

Les 244 tests de référence sont **intacts** : aucun fichier de test existant n'a été modifié (`git diff -- tests/`
vide). Les 63 nouveaux tests sont dans 4 fichiers nouveaux.

## 2. Couverture des exigences V2-1
| Exigence | Tests |
|---|---|
| Défi : graine UTC reproductible, même partie pour tous | test_challenge (graine, séquence, changement de jour) |
| Défi : 1 essai gratuit + 1 rewarded, pas de récompense en double | test_challenge (essais, pub complète / fermée tôt, crash pendant un essai) |
| Défi : anti-triche horloge (ClockGuard V1 réutilisé) | test_challenge (recul d'horloge) |
| Commandes : 20 niveaux, objectifs, 3 étoiles, déblocage séquentiel | test_orders |
| Commandes : récompense au meilleur résultat seulement | test_orders (rejouer sans gain, amélioration d'étoiles) |
| Succès : 30, 7 catégories, barème 1 860 validé, FR/EN | test_achievements |
| Succès : rétroactif V1, réclamation unique après rechargement | test_achievements |
| Album : Baobab + tampons, format V1 conservé | test_v21_integration |
| Progression : ordre des déblocages, popup FR/EN | test_v21_integration |
| Analytics : 8 événements, paramètres autorisés seulement | test_v21_integration |
| Hors ligne / sans consentement : jeu et récompenses OK, aucun envoi | test_v21_integration (mode avion) |
| Sauvegardes V1 / V2-0 : chargement sans perte, sections inconnues préservées | test_save_recovery (23, inchangés), test_achievements (section étrangère), test_v21_integration |
| Écran titre : boutons dans le cadre du panier (3 formats d'écran) | test_achievements, test_challenge, test_orders |

## 3. Audit de non-régression (sous-phase 9)
| Contrôle | Méthode | Résultat |
|---|---|---|
| Gameplay V1 (physique, fruits, fusion, spawner, scènes) | `git diff` sur `data/physics.tres`, `fruits.tres`, `economy.tres`, `missions.tres`, `daily_rewards.tres`, `scripts/spawner.gd`, `scripts/merge_system.gd`, `scenes/` | **aucune modification** |
| Mode classique | lecture du diff `game.gd` (ajouts seulement, 0 ligne supprimée) et `game_meta.gd` : pièces de score, continuer, power-ups inchangés en mode classique ; `game_over` reçoit seulement un paramètre `mode` | **OK** |
| Données modifiées | `ads.tres` : placement `challenge_retry` ajouté ; `levels.tres` : `challenge_level`, `orders_level` ajoutés. Valeurs V1 inchangées | **OK (ajouts)** |
| Identité de l'application | `export_presets.cfg`, `android/`, `addons/` : aucune modification | **OK** |
| Dépendances natives | aucun plugin ni bibliothèque ajouté ; `project.godot` : 3 autoloads GDScript seulement | **OK** |
| Hors ligne | aucune API réseau (`HTTPRequest`, `StreamPeer`, `WebSocket`…) dans le code V2-1 ; horloge locale (`Time`) | **OK** |
| Traductions | `test_locale` (20) : aucune clé absente, aucun français visible en anglais ; 112 lignes ajoutées au CSV | **OK** |

## 4. Non testé / limites
- **Appareil (A23)** : rien n'a été joué sur téléphone (tactile, lisibilité de l'écran titre à 7 boutons, durée
  réelle d'un Défi et d'une Commande, temps de démarrage avec 3 autoloads de plus).
- **CI distante** : non lancée (branche non poussée).
- **Équilibrage des Commandes** : seuils d'étoiles et nombres de lâchers = valeurs de départ, à régler en jeu.
- **Firebase réel** : les événements sont vérifiés avec le backend mémoire ; leur arrivée dans la console
  Firebase n'est pas vérifiée.

## 5. Mise à jour du 30/11/2026 (menu principal)
315/315 : + `test_title_menu.gd` (8). Une assertion de disposition du test de référence `test_fun.gd` a été
adaptée à la nouvelle disposition demandée (Réglages en haut à gauche, hors du panier). Détail : `08_MENU_REDESIGN.md`.
