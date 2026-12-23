# V2-1 — Menu principal modernisé et correctifs A23

> 30/11/2026, demandé par le propriétaire après le premier test sur Galaxy A23.
> Gameplay, économie et sauvegardes : **inchangés**.

## Correctifs
| Problème (A23) | Cause | Correction | Vérifié |
|---|---|---|---|
| Succès et Réglages débordent du panier | 4 boutons + rangée de 3 plus larges que l'intérieur du panier (823 px) | nouvelle disposition (ci-dessous) | tests 4 formats + capture A23 |
| Défilement bloqué dans Succès et Commandes | les lignes (panneaux, boutons) captent le toucher avant le `ScrollContainer` | `TouchScroll` (`scripts/ui/touch_scroll.gd`) : suit le doigt dans `_input`, zone morte 24 px, inertie ; un glisser n'active jamais le bouton touché, un tap oui | tests + glisser `adb` sur A23 |
| Commandes verrouillées presque illisibles | couleur de texte désactivé par défaut | `font_disabled_color` = encre douce | capture A23 |

## Disposition
| Zone | Contenu |
|---|---|
| Haut gauche | Réglages (bouton rond, icône engrenage) |
| Haut droite | pièces + niveau avec barre de progression |
| Ciel | logo (flotte doucement) |
| Panier | « Plus gros fruit », **JOUER** (720×256, plus grand élément, respire), **DÉFI** et **COMMANDES** (même largeur, icône 3D) |
| Bas gauche | Missions, Cadeau |
| Bas droite | Album, **Succès** (dans le coin) |

L'Album n'était pas listé dans la demande : il est conservé (fonction V1 existante) à côté de Succès.
Positions calculées depuis la zone sûre et le cadre du panier : testé en 1080×1920, 2160, 2340 et 2400, sans
débordement ni chevauchement.

## Finition
- **Icônes 3D** modélisées dans Blender 5.2 (`tools/blender/menu_icons.py`, rendu EEVEE, toon 3 tons + contour
  encre, comme les fruits) : `assets/ui/icons/` (7 PNG 320 px, ≈ 0,7 Mo). Le serveur MCP Blender était
  déconnecté : Blender a été piloté en ligne de commande avec le même code `bpy`.
- Boutons ronds crème en relief (ombre douce, bord épais en bas, état appuyé).
- Animations : entrée en cascade, JOUER respire, logo flotte, pastilles pulsent, bouton qui a une récompense se
  dandine toutes les 2,6 s. Tweens seulement (aucun shader, aucune particule) : coût négligeable sur A23.
- Pastilles conservées : Missions, Cadeau, Succès, Défi. Boutons verrouillés : icône grisée + « Niv. N ».
- FR / EN : clés existantes, aucune nouvelle chaîne.

## Tests
`tests/unit/test_title_menu.gd` (8) : défilement au glisser (Succès, Commandes), tap qui sélectionne, disposition
sur 4 formats, hiérarchie demandée, chaque bouton ouvre sa vraie fonction, pastilles, FR/EN, verrouillage.
Assertions de disposition mises à jour (l'ancienne règle « tout dans le panier » ne s'applique plus à Réglages et
aux icônes du bas) : `test_fun.gd` (1 assertion, test de référence V1), `test_challenge.gd`, `test_orders.gd`,
`test_achievements.gd`. Suite complète : **315/315**.

## Sur A23 (build AdMob test, mise à jour par-dessus)
Écran titre conforme, aucun débordement ; Succès et Commandes défilent ; aucun plantage ni erreur de script.
Démarrage à froid 7,1–8,3 s (build debug, 1er lancement après installation : non comparable aux 5,1 s
mesurés avant ; à remesurer à froid répété).
