# V2-3 : achats intégrés et boutique

État au 23/12/2026 : code et tests terminés avec un store simulé. **Aucun achat réel n'a été testé** : les plugins de store sont installés, mais les produits n'existent pas encore dans les consoles.

> 27/12/2026 : **aucun achat réel sur Android.** Le Sénégal n'a pas de compte marchand Google Play ([liste officielle](https://support.google.com/googleplay/android-developer/answer/9306917)). Le plugin est désactivé et `google_play = false` (`scripts/data/iap_config.gd`). Le code reste en place ; iPhone non concerné.

## Ce que voit le joueur
- Une boutique, ouverte par le bouton « Boutique » de l'écran titre ou par la pastille de pièces (« + ») du titre et du village.
- « Restaurer mes achats » dans la boutique et dans les réglages (exigé par Apple).
- Pas de compte à rebours, pas de pastille d'appel, pas de fausse promotion. Le prix affiché est toujours celui du store.
- Sans store (plugin absent), la boutique, le « + » et la restauration sont masqués. Hors ligne, les prix sont remplacés par « … » et l'achat est désactivé ; les droits déjà acquis restent actifs.

## Produits proposés (`data/iap.tres`) — à valider
| Identifiant (Play et App Store) | Type | Contenu | Prix conseillé |
|---|---|---|---|
| `fv_no_ads` | définitif | plus d'interstitiel ; vidéos avec cadeau conservées | 2,99 € |
| `fv_starter` | définitif | 1 500 pièces, 2 power-ups de chaque, panier indigo | 1,99 € |
| `fv_coins_s` | consommable | 1 200 pièces | 0,99 € |
| `fv_coins_m` | consommable | 4 000 pièces | 2,99 € |
| `fv_coins_l` | consommable | 9 000 pièces | 4,99 € |

Repères : une partie rapporte environ 80 pièces et le village entier coûte 46 460 pièces. Les identifiants ne pourront plus changer une fois créés dans les consoles. Le vrai prix se règle dans les consoles, pas dans le jeu.

## Règles techniques
- `IAP` (autoload) est la seule porte d'entrée. `IapCore` porte les règles pures. Fournisseurs : `MockIap`, `GoogleBillingIap`, `StoreKitIap`.
- Livraison : crédit → sauvegarde vérifiée (`SaveManager.last_write_ok`) → clôture auprès du store. Une coupure avant la clôture relivre l'achat, sans double crédit (journal d'empreintes de transactions).
- Section de sauvegarde ajoutée : `iap` = `{owned, credited}`. Aucune migration nécessaire. Le journal n'est volontairement pas reporté par `SaveRecovery.fence` : il doit rester cohérent avec le portefeuille restauré.
- Le store fait foi : un remboursement retire le droit à la synchronisation suivante. Les pièces déjà livrées ne sont pas reprises.
- Un build release sans plugin n'utilise jamais le store simulé.
- Achat refusé avant paiement si le plafond du portefeuille en mangerait une partie.

## Vérifié
- Suite complète : 372 tests sur 372.
- APK de test Android compilé avec Play Billing 9.1.0 : plugin, permission `BILLING` et activité de paiement présents, alignement 16 Ko correct.
- 100 achats rejoués avec rechargements : aucun double crédit.
- Annulation, échec, paiement en attente, coupure, écriture impossible, réinstallation, remboursement, hors ligne.
- Adaptateurs Google et Apple face à de faux plugins qui reprennent les méthodes et dictionnaires des vraies versions. Ce test a révélé et fait corriger une boucle de requêtes côté Apple.
- Captures FR et EN de la boutique, des réglages et du panier indigo.

- Galaxy A23 (23/12/2026, APK debug) : mise à jour par-dessus l'ancienne version sans perte de sauvegarde, démarrage à froid en 5,3 s, connexion à Google Play, boutique et restauration (« aucun achat ») correctes, dix lâchers mesurés par SurfaceFlinger : 48,7 images/s en moyenne au début de la partie, avec un à-coup de 167 ms, puis 58,5 images/s.

## Non vérifié
- Tout achat réel ou en bac à sable, Android et iOS.
- Compilation iOS avec le plugin : elle demande macOS, donc la CI (`ios.yml`) après un push.
- Feuille de paiement Google (produits à créer) ; partie longue et chargée sur le Galaxy A23.

## Reste à faire
1. Fait : plugins intégrés après accord du propriétaire, empreintes SHA-256 conformes à celles publiées par GitHub.
   - Android : `addons/GodotGooglePlayBilling` 3.3.0 (MIT), versionné.
   - iOS : `godot_ios_plugin_iap` 0.4.0 (MIT), téléchargé par `tools/ios/build_ios.sh` avec empreinte épinglée, activé dans le preset « iOS Release ».
2. **Propriétaire** : valider quantités et prix ; activer les contrats de paiement ; créer les cinq produits ; déclarer les achats intégrés dans les fiches des stores ; ajouter des testeurs.
3. Essais en bac à sable sur les deux plateformes (porte G2 de la feuille de route).

> 28/12/2026 : **aucun achat réel sur iPhone non plus** en 2.0.0 : aucun produit n'existe dans App Store Connect. Interrupteur `app_store` (`data/iap.tres`) et plugin du preset coupés ensemble.

## Limite connue (iOS)
La version 0.4.0 du plugin clôt la transaction avant de prévenir le jeu. Une coupure à cet instant précis ferait perdre un pack de pièces (les achats définitifs se restaurent). La version 0.5.0 corrige ce point mais demande Godot 4.8.
