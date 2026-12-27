# V2-7 : menu allégé, réglages à distance et tests A/B

État au 24/12/2026. Le menu et les réglages à distance sont terminés, et le module Firebase est dans l'APK de test. **Rien n'a encore été essayé sur téléphone, ni avec la console Firebase.**

## Menu principal
> Remplacé le 26/12/2026 par la [refonte premium](01_REFONTE_PREMIUM.md). Ce paragraphe décrit la version intermédiaire.

[Comparaison en images](menu.jpg). Le menu reprend la composition de la version publiée : ciel libre, tout dans le panier.
- **Reste à l'écran** : pièces et niveau, plus gros fruit, Jouer, Mon Village, Modes, Cadeaux, Album, et un petit bouton Réglages en haut.
- **Modes** : Défi du jour, Commandes, Rush, Classement.
- **Cadeaux** : Cadeau du jour, Missions, Succès, Saison.
- **Boutique** : par le « + » des pièces. Elle est donc moins visible qu'avant.
- **Retirés** : comptoir du bas, icônes du ciel, tas de fruits.
- Rien n'est à plus de deux touches. Une pastille rouge signale une nouveauté.

## Réglages à distance
Changer certaines valeurs du jeu depuis la console Firebase, sans publier de mise à jour. Un test A/B donne une valeur différente à deux groupes de joueurs ; Firebase compare les résultats.
- **Liste blanche** : 22 valeurs (`data/remote.tres`). Tout le reste est hors de portée, dont la physique, les scores, le Défi et le Rush : le classement reste équitable.
- **Limites** : une valeur hors limites est ignorée. Les pubs peuvent être espacées, jamais plus fréquentes qu'aujourd'hui.
- **Au lancement suivant** : rien ne change pendant une session. Un nouveau joueur garde les valeurs du jeu à sa première ouverture.
- **Hors ligne** : le jeu garde les dernières valeurs reçues, ou les siennes.
- **Consentement** : aucune demande sans accord aux statistiques. Un refus efface les valeurs gardées.
- **iPhone** : non branché, il garde les valeurs du jeu. Le module natif demande un Mac.
- Aucune valeur du jeu n'a changé. **Les limites ci-dessous sont une proposition à valider.**

| Clé | Rôle | Valeur du jeu | Limites |
|---|---|---|---|
| `ads_interstitial_enabled` | Pub entre deux parties | oui | oui / non |
| `ads_games_between` | Parties entre deux pubs | 3 | 3 à 20 |
| `ads_seconds_between` | Secondes entre deux pubs | 180 | 180 à 1800 |
| `ads_lifetime_games` | Aucune pub avant cette partie | 5 | 5 à 50 |
| `ads_after_rewarded_seconds` | Pause après une vidéo avec cadeau | 90 | 90 à 900 |
| `ads_session_grace_seconds` | Aucune pub en début de session | 120 | 120 à 900 |
| `coins_score_divisor` | Points pour gagner une pièce | 150 | 100 à 250 |
| `coins_double_multiplier` | Effet du bouton Doubler | 2 | 2 à 3 |
| `level_up_coins` | Pièces par niveau gagné | 30 | 0 à 150 |
| `xp_per_game` | XP par partie | 20 | 5 à 60 |
| `xp_per_100_points` | XP pour 100 points | 1.5 | 0.5 à 4 |
| `price_shake` | Prix de Secouer | 200 | 20 à 600 |
| `price_pestle` | Prix du Pilon | 250 | 20 à 600 |
| `price_swap` | Prix d'Échange | 200 | 20 à 600 |
| `price_grow` | Prix d'Agrandir | 300 | 20 à 600 |
| `village_chest_hours` | Heures pour remplir le coffre | 4 | 2 à 12 |
| `reminder_hour` | Heure du rappel du cadeau | 12 | 8 à 20 |
| `shop_enabled` | Boutique ouverte | oui | oui / non |
| `leaderboard_enabled` | Classement visible | oui | oui / non |
| `cloud_enabled` | Sauvegarde en ligne | oui | oui / non |
| `clip_enabled` | Clip du Moment Baobab | oui | oui / non |
| `app_store_url` | Lien iPhone des messages partagés | vide | adresse `apps.apple.com` |

## Mise en service
1. Fait : SDK `com.google.firebase:firebase-config:23.1.0` téléchargé depuis le dépôt Maven de Google (107 Ko, empreinte SHA-1 vérifiée), avec `firebase-abt` 21.1.1 pour les tests A/B.
2. Fait : module compilé contre ce SDK (`tools/build_remote_plugin.sh`) et activé dans `project.godot`.
3. Fait par le propriétaire (26/12/2026) : import de [remote_config_template.json](remote_config_template.json) dans la console Firebase. Il crée les clés sans changer aucune valeur. L'import remplace les réglages déjà présents.
4. À faire : essayer sur le Galaxy A23 avant toute publication.

Premier test conseillé : `ads_games_between` à 3 contre 5, en regardant le retour au 7e jour et le revenu.

## Corrigé au passage
- **Clip du Moment Baobab (V2-6)** : il ne se serait jamais lancé sur Android. Le code interrogeait le module par `has_method()`, qui répond toujours faux pour un module Java (déjà constaté sur le Galaxy A23).

## Vérifié
- Suite complète : 467 tests sur 467 (27 fichiers), dont 15 pour les réglages à distance. Deux limites pub ont été relevées ensuite ; seuls ces 15 tests ont été relancés.
- Menu : FR et EN, de 9:16 à 20:9, sans chevauchement ; chaque fonctionnalité ouverte depuis le menu.
- Module activé ensuite : 70 tests sur 70 dans les 4 fichiers concernés, dont un nouveau sur le module livré. La suite complète n'a pas été relancée après.
- APK de test recompilé : modules `FruitRemote` et `FruitShare` présents, signature valide, aucune nouvelle permission, alignement 16 Ko correct, 0,14 Mo de plus.

## Non vérifié
- Réception réelle depuis Firebase et test A/B réel.
- Menu, partage et clip sur téléphone.
- AAB de publication : non compilé avec ce module.
- Fiche « Sécurité des données » de Google Play : à relire avant publication, Remote Config utilise l'identifiant d'installation Firebase.

## Repéré, non modifié
- Godot a planté une fois en se fermant, après avoir écrit et signé l'APK. Non reproduit en six exports partiels, sans Gradle (trois avec le module, trois sans). Cause inconnue ; `build_release.sh` tolère ce cas.
