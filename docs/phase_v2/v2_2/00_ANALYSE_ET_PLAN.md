# V2-2 « Le Village » — analyse et plan

> 23/12/2026. Le propriétaire a donné carte blanche sur le code et les règles.
> Aucune publication, aucun changement de signature ni d'identifiant d'application.

## 1. Diagnostic
| Constat | Preuve | Effet sur le joueur |
|---|---|---|
| Le jeu s'appelle Fruit **Village**, mais il n'y a pas de village | aucun écran ni système | promesse non tenue, pas d'attachement |
| Les pièces ne servent qu'aux power-ups | `v2_1/05` §5 : jusqu'à 9 104 pièces dormantes à J90 | gagner ne procure plus rien |
| Rien ne se passe quand le joueur est absent | aucune production hors ligne | aucune raison de revenir 3 fois par jour |
| Partie au rythme plat | seuls les combos varient l'intensité | pas de « encore une » |
| Moment Baobab = cylindre + sphères vertes | `juice.gd` `_build_baobab` | le sommet du jeu déçoit |
| Aucun apprentissage | aucun tutoriel dans le code | pertes à la première partie |
| L'écran de fin ne relance pas | pas de « presque », pas d'objectif | sortie naturelle du jeu |
| Une seule durée de partie | classique, sans limite | pas de session de 90 s |

## 2. Boucle visée
**Partie → pièces → bâtiment → bonus de partie et production → coffre plein → retour → partie.**

## 3. Liste priorisée
### Lot V2-2 (développé ici)
| # | Sujet | Type | But |
|---|---|---|---|
| 1 | **Mon Village** : 6 bâtiments × 5 niveaux en 3D, habitants, baobab qui grandit | créer | long terme, puits de pièces |
| 2 | Coffre du village (production hors ligne plafonnée) + rappel local | créer | retour quotidien |
| 3 | **Fièvre du Sabar** : jauge, puis points doublés et combos qui s'enchaînent | créer | pic d'euphorie |
| 4 | **Fruits magiques** : doré (pièces), carambole (fusionne avec tout), piment (explose) | créer | surprise, sauvetages |
| 5 | **Rush** 90 s avec temps bonus et record séparé | créer | session courte |
| 6 | Moment Baobab avec un vrai arbre | améliorer | moment à partager |
| 7 | Tutoriel de première partie (main animée) | créer | J1 |
| 8 | Fin de partie : « plus que N points », bouton vers le village | améliorer | relance |
| 9 | Voile rouge du danger allégé | améliorer | lisibilité |

Défi du jour et Commandes restent **sans** Fièvre, fruits magiques ni bonus de village : conditions identiques pour tous.

### Lots suivants (non commencés)
| Lot | Contenu | Dépend de |
|---|---|---|
| V2-3 | Retirer les pubs, pack de démarrage, packs de pièces | comptes Play / App Store, plugins d'achat |
| V2-4 | Classement hebdomadaire, sauvegarde cloud (code fait, activation à venir : `v2_4/00_BILAN.md`) | Game Center, Play Games |
| V2-5 | Saisons (Tabaski, Magal, mangues) : décor, fruit et bâtiment limités, et refonte du design | code terminé, essai sur téléphone à faire : [bilan](../v2_5/00_BILAN.md) |
| V2-6 | Partage en image et clip du Moment Baobab vers WhatsApp | code terminé, essai sur téléphone à faire : [bilan](../v2_6/00_BILAN.md) |
| V2-7 | Réglages à distance, tests A/B et refonte premium | code terminé, essai sur téléphone à faire : [bilan](../v2_7/00_BILAN.md), [refonte](../v2_7/01_REFONTE_PREMIUM.md), [compagnons et village](../v2_7/02_COMPAGNONS_VILLAGE.md) |
| V2-8 | Second village (Treichville) quand le premier est terminé | données de progression |
