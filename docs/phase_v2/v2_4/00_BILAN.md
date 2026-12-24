# V2-4 : classement de la semaine et sauvegarde en ligne

État au 23/12/2026 : code et tests terminés avec un service simulé. **Rien n'a été testé avec les vrais Play Jeux, Game Center ou iCloud** : leurs plugins ne sont pas installés et les identifiants n'existent pas encore.

## Ce que voit le joueur
- **Classement** (bouton à côté des Réglages) : meilleur score de la semaine, temps restant, semaines passées. Cette partie marche hors ligne et sans compte.
- Une fois connecté : les 10 premiers de la semaine et sa propre place, puis « Monde et amis » qui ouvre la fenêtre du service.
- **Sauvegarde en ligne** (depuis le Classement ou les Réglages) : état, date, « Synchroniser », « Se déconnecter ».
- Si deux téléphones ont chacun avancé, le jeu montre les deux parties et demande laquelle garder.
- En fin de partie : « Meilleur score de ta semaine ! » quand ce n'est pas déjà un record absolu.
- La connexion est toujours demandée par le joueur. Aucune récompense n'est liée au classement.
- Version publiée sans plugin : boutons de connexion et de sauvegarde masqués ; seule la semaine personnelle reste.

## Règles
### Classement
- Seules les parties classiques comptent. Le Rush, le Défi et les Commandes n'y entrent pas.
- La semaine change le dimanche à minuit UTC−7 (7 h à Dakar) : c'est le rythme imposé par Google Play.
- Hors ligne, le meilleur score attend et part au retour du réseau. Si la semaine est finie, il ne part pas : Google le compterait dans la nouvelle.
- Android et iOS ont chacun leur classement. Un classement commun demanderait un serveur, des comptes et une protection contre la triche.

### Sauvegarde en ligne (`SaveMerge`, `CloudSave`)
- Toujours lire avant d'écrire. Une erreur, ou un silence de 20 s, n'écrit jamais rien.
- Chaque envoi porte un numéro et la liste de ses ancêtres : on sait qui descend de qui sans comparer des dates.
- Un seul appareil a joué : on le suit sans question. Les deux ont joué : le joueur choisit.
- Pièces et village viennent de la partie choisie (les additionner créerait des pièces). Niveau, records, album, étoiles et succès : le meilleur des deux.
- Un achat payé sur l'autre téléphone est toujours reversé, une seule fois.
- Une sauvegarde en ligne écrite par une version plus récente du jeu n'est jamais remplacée. Une sauvegarde abîmée ne l'est qu'à la demande du joueur.
- La partie locale n'est remplacée qu'à l'écran titre, après copie dans `save.json.before-cloud` (deux copies gardées).
- Langue, sons, qualité et compteurs de pub restent propres au téléphone.

## Technique
- Autoloads : `Social` (compte), `Leaderboards`, `CloudSave`. Fournisseurs : `MockSocial` (debug), `PlayGamesSocial`, `AppleSocial`.
- Réglages et identifiants : `data/social.tres`.
- Sections de sauvegarde ajoutées : `social`, `leaderboard_queue`, `cloud`. Champ ajouté : `iap.paid` (contenu de chaque livraison). Aucune migration nécessaire.

## Vérifié
- Suite complète : 411 tests sur 411 (23 fichiers), relancée après la dernière modification.
- 600 histoires aléatoires à deux téléphones (parties, dépenses, achats, envois perdus) : aucune pièce créée, aucun achat perdu, les deux téléphones finissent identiques.
- Ces tests ont fait corriger deux défauts avant livraison : achats perdus quand une des deux parties n'avait jamais rien acheté ; deux achats identiques sur deux téléphones pris pour une seule partie.
- Adaptateurs Google et Apple face à de faux plugins (mêmes méthodes et messages que les sources lues).
- Un test a aussi révélé une erreur de la boutique (V2-3) : le minuteur de reconnexion gardait un service déjà libéré. Corrigé dans `autoload/IAP.gd`.
- Captures : FR en 9:16 et 9:20, EN en 9:16.

## Non vérifié
- Tout échange réel avec Play Jeux, Game Center ou iCloud ; deux vrais téléphones ; Galaxy A23.
- Compilation Android et iOS avec ces plugins.
- Godot s'est fermé deux fois sur une erreur mémoire pendant des exécutions de tests déjà en échec. Cause non trouvée ; aucun cas sur 25 relances ciblées ni sur la suite finale.

## Pour activer
### Android
1. **Propriétaire**, Play Console : créer le projet « Services de jeux Play », activer les parties enregistrées, créer un classement (plus grand score en tête), ajouter des testeurs, puis donner l'identifiant du projet et celui du classement.
2. Plugin `godot-play-game-services` 3.4.0 (MIT, `addons.zip`, 204 Ko, GitHub godot-sdk-integrations). À savoir : sans identifiant de projet, son export casse la compilation ; et il réécrit `android/build/res/values/strings.xml` à chaque export, à surveiller.
3. Compiler, contrôler les permissions et l'alignement 16 Ko, essayer sur le Galaxy A23.

### iOS
1. Les plugins `GameCenter` et `iCloud` de `godot-ios-plugins` (MIT) n'ont pas de version compilée pour Godot 4 : il faudra les compiler dans la CI macOS à partir d'une version figée.
2. **Propriétaire**, App Store Connect : créer un classement récurrent de 7 jours, premier départ un dimanche à 07:00 UTC.
3. iCloud ajoute un droit à l'application, donc modifie la signature : **accord explicite nécessaire**.
4. Limites : Game Center ne donne pas la liste des scores (sa fenêtre l'affiche) et iCloud ne dit pas s'il est désactivé sur le téléphone.

### Avant publication
Mettre à jour la politique de confidentialité et la déclaration de sécurité des données (compte de jeu, pseudo, sauvegarde en ligne).
