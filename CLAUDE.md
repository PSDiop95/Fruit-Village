# Fruit Village

Jeu mobile de fusion de fruits (Godot 4.7.2, GDScript typé), jouable à 100 % hors ligne, financé par la pub avec récompense.

## Où chercher
- [`docs/CAHIER_DES_CHARGES.md`](docs/CAHIER_DES_CHARGES.md) : cahier des charges complet. Lire la section concernée avant de toucher au gameplay, à l'économie, à la pub ou au visuel. Un ancien renvoi « CLAUDE.md §N » vise sa section N.
- `docs/phase_v2/` : état réel et décisions V2. En cas d'écart avec le cahier (Godot 4.4, `locale/*.po`, `physics.tres`, wolof), l'état réel prime.
- Lot en cours et points bloquants : le `RELEASE_READINESS` le plus récent de `docs/phase_v2/`.

## Travailler
- Répondre en français.
- Faire ce qui est demandé. Lister en fin de réponse les autres défauts repérés, sans les corriger.
- Annoncer en une phrase toute commande longue avant de la lancer.
- Jalon par jalon : ne pas commencer le suivant sans validation du propriétaire.
- Vérifier `git status -sb` et préserver les changements locaux.
- Toute valeur d'équilibrage vit dans `data/`, jamais en dur. Un changement de valeur économique attend la validation du propriétaire.
- Signaux plutôt que couplage direct. Logique pure (`*_core.gd`) testée avant son interface.
- Placeholders tant que les assets finaux ne sont pas fournis.

## À ne pas casser
- Fusions : file traitée une fois par frame physique, fruit marqué `merging`. Tirage aléatoire à graine (le défi du jour en dépend).
- Sauvegardes : suivre `docs/phase_v2/v2_0/04_SAVE_SYSTEM_RULES.md` (clés stables, sections inconnues préservées, aucune suppression sans migration).
- Textes : clé dans `localization/translations.csv` (FR et EN), affichée par `Loc.set_text` ou `Loc.t`. `tests/unit/test_locale.gd` refuse une clé absente.
- Ne modifier ni la signature, ni l'identifiant d'application, et ne rien publier sur les stores sans demande explicite.

## Vérifier
Après la dernière modification, lancer une fois les tests du périmètre touché. Ne pas relancer des tests verts sans nouveau changement. Suite complète : à la clôture d'un lot ou sur demande, la CI (`.github/workflows/tests.yml`) la lance aussi. Bug difficile à reproduire ou changement risqué : vérifier autant que nécessaire.

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

Pour un seul fichier, ajouter `-gselect=<nom_du_fichier>` (par exemple `test_locale`). `-gtest` ne suffit pas : `.gutconfig.json` relance toute la suite. Rapporter les résultats réels et ce qui n'a pas été testé, notamment sur téléphone (Galaxy A23).
