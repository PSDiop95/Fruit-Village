# V2-7 : compagnons, guide et village embelli

État au 27/12/2026. Installé sur le Galaxy A23 le 27/12/2026, par-dessus la version précédente, sauvegarde conservée. **Lancé et mesuré, mais pas encore joué au doigt.** [Images](compagnons.jpg).

## Compagnons (prix et capacités validés par le propriétaire le 27/12/2026)
Achat en pièces du jeu. Capacité utilisable une fois par partie, en mode classique seulement (ni Défi, ni Rush, ni Commandes). « Continuer » ne la rend pas. Valeurs dans `data/companions.tres`.

| Compagnon | Prix | Capacité |
|---|---|---|
| Singe | offert | Cueillette : retire le fruit le plus haut |
| Perroquet | 1 500 | Imitation : le fruit tenu copie le plus gros du panier, 6e rang au plus |
| Tortue | 2 500 | Carapace : pas de débordement pendant 12 s |
| Lion | 4 000 | Rugissement : secoue le panier |
| Éléphant | 6 000 | Grand ménage : retire les 5 plus petits fruits |

Tenues, valables pour tous les animaux : berger (offerte), pêcheur 600, indigo 1 000, lutteur 1 500, griot 2 500, roi 5 000.

Section de sauvegarde `companions` : un identifiant inconnu est conservé. Elle suit la sauvegarde en ligne.

## Boutique
L'onglet reste visible même sans boutique Google ou Apple. Il ne montre alors que les compagnons et tenues.

## Guide du nouveau joueur
- Première partie : viser, fusionner, enchaîner, puis utiliser la capacité. Une alerte unique à l'approche de la ligne rouge.
- Ensuite : le menu mène au Village, puis au premier terrain et au bouton Construire.

## Village
Sol peint (`tools/paint_village_ground.py`), mer et écume refaites, buissons, rochers, fanions, mouettes. Friche fleurie sur les parcelles fermées ; le pourtour des bâtiments s'enrichit aux niveaux 3 et 5.

## Fluidité
En qualité Bas (celle du Galaxy A23) : modèles simplifiés automatiquement, mer allégée, quatre habitants au plus.

| Village terminé, sur PC | Dessins | Triangles |
|---|---|---|
| Qualité Haut | 132 | 66 790 |
| Qualité Bas | 102 | 43 536 |

Le village embelli affiche donc plus de triangles qu'avant (environ 20 000 lors de la refonte, pour un village moins avancé).

Galaxy A23, une seule mesure de 4 s par ligne (`PerfProbe`) :

| Écran | Qualité | Images/s |
|---|---|---|
| Menu (nuit) | Haut | 48,7 |
| Village niveau 8 | Haut | 56,1 |
| Partie, 16 fruits | Haut | 40,4 |
| Partie, 16 fruits | Moyen | 56,5 |
| Partie, 16 fruits | Bas | 53,7 |

Ce téléphone est réglé à la main sur Haut. En réglage Auto, il passe en Bas : menu et village n'y ont pas été mesurés. L'écart Moyen / Bas n'est pas significatif (mesure unique, téléphone qui chauffe).

## Défaut trouvé sur le téléphone, corrigé
`export_presets.cfg` excluait `background_marche.png`, devenue nécessaire avec la refonte : écran gris au lancement, dans les quatre exports. Exclusion retirée ; `test_exports_do_not_exclude_used_assets` empêche son retour. Après correction : aucune erreur dans le journal du téléphone.

## Vérifié
Suite complète : 490 tests sur 490, puis `test_release` seul (28 sur 28) après la correction de l'export. Écrans relus en images, en français, en 19,5:9 et pour partie en 16:9.

## Non vérifié
Confort tactile et partie complète sur téléphone, fluidité du village terminé (niveau 30), disposition des nouveaux écrans en anglais, rythme de gain des pièces face aux prix.
