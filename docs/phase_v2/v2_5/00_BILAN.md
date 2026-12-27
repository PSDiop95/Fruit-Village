# V2-5 : saisons et refonte du design

> Le menu principal décrit ici a été remplacé dans le lot V2-7 par une version allégée : [bilan V2-7](../v2_7/00_BILAN.md).

État au 24/12/2026 : code et tests terminés sur PC. **Rien n'a été essayé sur téléphone.**
Images : [avant / après](avant_apres.jpg) et [les trois saisons](saisons.jpg).

## Saisons
| Saison | Fruit | Bâtiment souvenir | Dates |
|---|---|---|---|
| Tabaski | Pastèque | L'enclos en fête | 14 jours autour de la fête, de 2027 à 2031 |
| Magal | Datte | La tente du partage | environ deux semaines, de 2027 à 2031 |
| Mangues | Mangue dorée | La cabane aux mangues | du 1er juin au 31 juillet, chaque année |

- Le fruit de saison remplace la carambole : même taille, même fréquence, même règle (il fusionne avec tout). La suite des fruits d'une partie ne change pas.
- Chaque fruit de saison fusionné en fait gagner un. Il sert seulement à monter le bâtiment (3 niveaux : 3, 8 puis 15 fruits). Aucune pièce n'entre ni ne sort, et le bâtiment ne donne aucun bonus.
- Le bâtiment reste pour toujours. Il se construit seulement pendant sa saison ; les fruits non dépensés attendent l'année suivante.
- Parties classiques et Rush seulement. Rien ne change dans le Défi et les Commandes.
- Décor : fanions et petit groupe sur le cadre, au menu et en partie. Bouton « Saison » sous la Boutique, absent hors saison.
- Le Magal montre l'hospitalité (nattes, plats, café Touba), sans personne ni lieu religieux.
- Téléphone reculé dans le temps : aucune saison, comme pour le cadeau du jour.

### Dates
- La Tabaski et le Magal dépendent de la lune. Les dates de la Tabaski viennent de calendriers publics ; le Magal est annoncé vers le 23 juillet 2027. **Le Magal de 2028 à 2031 est calculé (Tabaski + 67 ou 68 jours) et reste à confirmer.**
- Si le Magal tombe pendant les mangues, il passe devant.
- La table s'arrête en 2031. Elle se modifie dans `data/seasons.tres`.
- Aucune saison avant le 7 mai 2027. Pour voir une saison en debug : `-- --season=tabaski` (ou `magal`, `mangues`).

### Technique
- `SeasonCore` (logique), autoload `Seasons`, `SeasonPanel`, `SeasonDecor`, `SeasonModels`. Modèles : `tools/blender/fruits_saison.py` et `saisons.py`.
- Section de sauvegarde ajoutée : `seasons` (`earned`, `levels`, `seen`). Aucune migration. Une saison inconnue est conservée.
- Sauvegarde en ligne : le meilleur des deux téléphones est gardé, sans créer de fruits.

## Refonte du design
- Langage commun « étal du marché » : fenêtres à auvent rayé (une couleur et une icône par rubrique), croix rouge, socle de bois en bas.
- Menu : tas de fruits dans le panier, tuiles Défi (bleue) et Commandes (orange), cadenas lisibles.
- Partie : pause à gauche, score au centre, fruit suivant à droite ; échelle des 11 fruits à la place du texte d'objectif ; visée en pointillés ; power-ups redessinés.
- Pause, fin de partie, réglages, album et commandes dans le même style.
- Village : vue reculée sur écran court, pour que rien ne passe sous la fiche du coffre.
- Aucune valeur économique ni règle modifiée par la refonte.

## Vérifié
- Suite complète : 433 tests sur 434 (25 fichiers). L'échec, `test_orders`, mesurait les boutons pendant leur rebond d'entrée ; le test attend maintenant la fin du rebond et passe (16 sur 16). Même correction dans `test_challenge` et `test_title_menu`. Aucun code du jeu n'a changé depuis la suite.
- `test_fun` attend désormais le nouveau style de carte : changement voulu.
- 23 nouveaux tests pour ce lot (`test_v25_core`, `test_v25_game`).
- Captures en 9:20 et 9:16, en français et en anglais.

## Corrigé au passage
- La fenêtre Missions affichait sa liste deux fois au changement de jour.

## Non vérifié
- Galaxy A23 et iPhone : fluidité du tas de fruits du menu, du décor et du village ; lisibilité au doigt.
- Compilation Android et iOS de ce lot.
- Rythme réel de la récolte : combien de parties pour les 26 fruits d'un bâtiment.

## À valider par le propriétaire
1. Prix des bâtiments : 3, 8 et 15 fruits.
2. Dates des saisons, surtout le Magal à partir de 2028.

## Repéré, non modifié
- Les anciennes icônes `assets/ui/hud/pu_*.png` ne servent plus.
- En 9:16, les libellés des power-ups sont serrés contre le bas de l'écran.
- En fin de partie, « Marque 4000 points en une partie » est coupé par sa barre.
