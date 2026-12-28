# V2-6 : partage de l'image et du clip

État au 24/12/2026 : code et tests terminés sur PC. **Rien n'a été envoyé depuis un vrai téléphone** : ni la feuille de partage, ni l'encodage de la vidéo.
Images : [partage](partage.jpg) et [clip](clip.jpg).

## Ce que voit le joueur
- **Fin de partie et résultat du Défi** : bouton « Partager ». Une fenêtre montre l'image avant l'envoi : photo du panier, plus gros fruit, score, invitation à jouer.
- Le titre suit le moment : Baobab, Défi du jour, Rush, nouveau record ou belle récolte.
- **Moment Baobab** : un clip d'environ 5 secondes est préparé tout seul. « Partager le clip » apparaît dans la même fenêtre.
- **Album** : la fiche d'un fruit envoie une vraie image. Avant, le bouton « Partager » ne faisait que copier un texte, sans rien dire.
- Le partage est toujours demandé par le joueur. Aucune récompense, aucune donnée personnelle dans l'image, le message ou les statistiques.
- Les Commandes n'ont pas de bouton de partage.

## Selon le téléphone
| | Image | Clip | Texte et lien |
|---|---|---|---|
| Android | oui, feuille de partage (WhatsApp, SMS…) | oui, MP4 sans son | oui |
| iPhone | oui, feuille de partage (module `addons/fruit_share/ios`, 28/12/2026) | non | oui, sans lien pour l'instant |

- iPhone : module natif compilé par `tools/ios/build_ios.sh`. Il ferme aussi l'app sans démonter le moteur, ce qui plantait à la fermeture.
- Le lien App Store se règle dans `data/share.tres` (`ios_store_url`). Le lien Google Play n'est jamais montré sur iPhone (règle 2.3.10 d'Apple).

## Technique
- **Module maison `addons/fruit_share`** (Java, 7 Ko) : feuille de partage et encodage H.264. Aucune permission, aucun réseau, rien de téléchargé. Il utilise le `FileProvider` déjà fourni par Godot. Compilation : `tools/build_share_plugin.sh`.
- **`ClipRecorder`** : ne filme que si deux Pains de singe sont dans le panier. Petites images (400 px, 15 par seconde), lues sans attendre la carte graphique, compressées et écrites hors du fil du jeu.
- Chaque image garde son heure réelle : si des images sautent, le clip passe quand même à la bonne vitesse.
- `ClipCore` et `ShareText` : logique pure. `SharePicture` : image 1080 × 1440 dessinée à la demande. `MockShare` : faux module pour les tests.
- Réglages : `data/share.tres`. Aucune section de sauvegarde ajoutée.

## Corrigé au passage
- **Le lien Google Play était mort depuis la V1** : il visait `com.fruitvillage.game` (réponse 404) au lieu de `com.smartiaservices.fruitvillage`. Un test compare maintenant le lien à l'identifiant exporté.
- La miniature du Pain de singe avait un fond noir en fin de partie.

## Vérifié
- Suite complète : 452 tests sur 452 (26 fichiers). Ensuite, seuls le lien Google Play et son test ont changé ; les fichiers touchés ont été relancés (97 sur 97).
- 19 tests pour ce lot (`test_v26_share`).
- Un vrai Moment Baobab filmé sur PC, en 9:20 et 9:16 : 60 images, heures correctes. Seul l'encodage MP4 est simulé.
- Un premier essai bloquait le jeu à la fin du clip (écriture du fichier) : corrigé, puis remesuré.
- APK de test compilé : module présent, aucune nouvelle permission, alignement 16 Ko correct.

## Correction du 24/12 (lot V2-7)
L'APK de test compilé pour ce lot contient un défaut : le clip ne s'y lance jamais sur Android. Corrigé, et l'APK de test a été recompilé.

## Non vérifié
- Galaxy A23 : ouverture de WhatsApp, lecture du MP4, fluidité pendant l'enregistrement.
- iPhone : feuille de partage avec l'image (WhatsApp, Messages, « Enregistrer l'image ») et fermeture de l'app.
- Contenu de la fiche Google Play : la page répond, mais son texte n'a pas pu être lu.

## Repéré, non modifié
- Le premier affichage du baobab bloque le jeu environ une demi-seconde sur ce PC, avec ou sans clip. À mesurer sur le Galaxy A23.
