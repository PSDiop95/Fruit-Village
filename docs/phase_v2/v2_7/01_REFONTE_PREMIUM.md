# V2-7 : refonte premium

État au 26/12/2026. Terminé sur PC, en qualité Haut. Mesures sur le Galaxy A23 : [la suite](02_COMPAGNONS_VILLAGE.md). [Images](refonte.jpg).

## Ce qui change
- **Singe** (`tools/blender/mascot_singe.py`) : grosse tête, chapeau de paille, gilet wax, collier de cauris. Regard mobile, paupières, sourcils et trois bouches. Il salue, fait la fête, s'inquiète et boude.
- **Menu** (`TitleScreen`, `TitleStage`) : le panneau de bois disparaît. Le singe est assis sur un djembé, entouré des fruits déjà obtenus, devant l'illustration du marché. Niveau, pièces et Réglages en haut ; Jouer en grand ; cinq onglets en bas (Boutique, Album, Village, Modes, Cadeaux).
- **Bulle du singe** (`HeroTips`) : un seul conseil à la fois, le plus utile. Elle n'annonce que ce qui est disponible, et la toucher y mène.
- **Partie** : illustration du marché en fond, étalonnée jour, coucher et nuit. Elle remplace le décor 3D et ses passants. Pour revenir en arrière : vider `backdrop` dans `data/visual.tres`.
- **Fin de partie** : le singe réagit à côté du fruit. Deux missions au plus, les plus proches du but. La carte ne dépasse plus de l'écran.
- **Village et niveau gagné** : le singe est présent et fait la fête.

Aucune valeur économique, aucune fréquence de pub et aucune sauvegarde n'a changé.

## Vérifié
- Suite complète après la dernière modification : 472 tests sur 473. L'échec, la durée de la séquence Baobab (3 s réelles), vient des six suites lancées ensemble : ce fichier passe ensuite 3 fois sur 3. La suite précédente était à 473 sur 473.
- Disposition du menu : FR et EN, de 9:16 à 20:9, sans chevauchement.
- Coût de rendu sur PC, interface comprise : menu 148 dessins et 31 000 triangles, partie 157 et 28 000, village 68 et 20 000. Pas de mesure équivalente d'avant la refonte.

## Non vérifié
- Fluidité sur le Galaxy A23, surtout au menu.
- Effet sur la rétention et le revenu : seuls de vrais joueurs le diront.

## Repéré, non modifié
- Godot plante parfois en se fermant, une fois le travail fini : une fois à l'export, une fois après des tests réussis. Non reproduit en 8 relances. Cause inconnue.
- Les images des fiches des stores et la vidéo montrent l'ancien singe et l'ancien menu.
- Sur les écrans 16:9, les libellés des power-ups touchent le bas de l'écran.
- Le village 3D était moins détaillé que le reste du jeu : traité dans [la suite](02_COMPAGNONS_VILLAGE.md).
