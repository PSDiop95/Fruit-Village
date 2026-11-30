# V2-1 — Rapport d'implémentation

> État : **V2-1 terminée (sous-phases 1–10)** : Défi du jour (02), Commandes (03), Succès (04), Album / Progression /
> Analytics (§4) ; 307/307 tests verts, référence 244 intacte (`06_TEST_REPORT.md`).
> Décision : **GO V2-2 SOUS CONDITIONS** (`07_RELEASE_READINESS.md` §4) : test A23, CI verte, réglage des Commandes.
> Précondition : V2-0 validée le 28/11/2026 (voir `../v2_0/08_V2_0_RELEASE_READINESS.md`).

## 1. Audit ciblé de l'existant

| Système | Fichiers | Ce qu'il offre à V2-1 | Limite constatée |
|---|---|---|---|
| Spawner seedé | `scripts/spawner.gd` | même graine = même séquence ; `replace_current` n'avance pas le tirage | aucune |
| Graine de partie | `scripts/game.gd:38,79-82` | `@export seed_value` (0 = horloge) ; RNG power-ups dérivé de la graine | il suffit de fixer `seed_value` avant `_ready` |
| GameMeta | `scripts/meta/game_meta.gd` | pont partie → méta : fusions, combos, lâchers, power-ups, `finalize` idempotent, `summary` | pièces de score versées sans condition de mode |
| MissionsCore / Missions | `scripts/meta/missions_core.gd`, `autoload/Missions.gd` | moteur d'objectifs `MissionDef.Kind` (MERGES, COMBOS, CREATE_RANK, SCORE_SINGLE, GAMES, POWERUPS) | lié aux 3 missions du jour |
| ProgressionCore / Progression | `scripts/meta/progression_core.gd` | XP, niveau, déblocages `MISSIONS(2) POWERUPS(3) DAILY(4) ALBUM(5)` | `DAILY` = **calendrier de connexion**, pas le Défi ; liste des fonctionnalités en dur |
| CollectionCore / Collection | `scripts/meta/collection_core.gd` | 11 fruits, récompense album complet unique | pas d'autres familles d'entrées |
| WalletCore / Wallet | `scripts/meta/wallet_core.gd` | `earn(amount, reason)`, plafond 999 999, stocks de power-ups | aucune trace des récompenses déjà versées (à faire côté Core appelant) |
| MetaClock / ClockGuard | `scripts/meta/meta_clock.gd`, `clock_guard.gd` | heure unix UTC, jour **local**, anti-recul d'horloge ; FakeClock pour les tests | aucun « jour UTC » : à ajouter (`utc_day()`) |
| SaveManager | `autoload/SaveManager.gd`, `save_codec.gd` (VERSION 2, HMAC) | `register_system(key, owner)` ; sections inconnues préservées ; `.bak`, quarantaine | aucune |
| Analytics | `autoload/Analytics.gd` | façade + backends (Firebase, console, mémoire) ; consentement | événements perdus sans consentement (voulu) ; le SDK Firebase met en file hors ligne lui-même |
| RewardedSession / AdsManager | `scripts/meta/rewarded_session.gd` | récompense versée seulement au callback | — |
| Locale | `scripts/locale/`, `localization/translations.csv` | clés FR/EN + test anti-clé manquante | — |

**Écarts entre le prompt V2-1 et le code :**
1. **Pas de tutoriel** dans le jeu (aucune occurrence). Le déblocage du Défi « après le tutoriel » n'a pas de point d'ancrage → proposition : niveau joueur **3** (nouvelle clé `challenge_level` dans `levels.tres`), voir 05.
2. Le prompt cite **236 tests** ; le dépôt en compte **244** (193 V1 + 51 V2-0). Référence retenue : 244.
3. Le niveau 2 débloque déjà les missions ; les Commandes au niveau 2 ajoutent deux écrans au même moment → accepté (le prompt l'impose), signalé.

## 2. Architecture proposée

Règle : **Core pur (RefCounted, testable avec FakeClock) + Autoload mince + `.tres`**. Pas de nouveau manager
de pièces, d'XP ou de sauvegarde : tout passe par Wallet, Progression, Collection, SaveManager.

```
scripts/meta/
  game_mode.gd            enum Mode {CLASSIC, CHALLENGE, ORDER} + règles (power-ups autorisés, pièces de score)
  challenge_core.gd       graine du jour UTC, essais, historique, récompense unique par jour UTC
  orders_core.gd          progression des commandes, étoiles max, récompenses par étoile nouvelle
  order_evaluator.gd      évalue les objectifs d'UNE partie à partir des événements GameMeta
  achievements_core.gd    compteurs à vie, conditions, déblocage daté, réclamation unique
scripts/data/
  challenge_config.gd     → data/challenge.tres
  order_def.gd, orders_config.gd → data/orders.tres   (catalogue extensible, aucun code par niveau)
  achievement_def.gd, achievements_config.gd → data/achievements.tres
autoload/
  Challenge.gd  Orders.gd  Achievements.gd   (sauvegarde via SaveManager.register_system)
scripts/ui/meta/
  challenge_panel.gd, challenge_result.gd, orders_panel.gd, order_result.gd, achievements_panel.gd
```

### Points d'intégration (modifications minimales)
- **Game** : nouvelle propriété `mode` + `seed_value` fixés par l'appelant avant `_ready`. En mode CLASSIC :
  code inchangé (valeur par défaut). En CHALLENGE : barre de power-ups masquée et `powerups.use()` refusé.
- **GameMeta** : relaie ses événements (`merged`, `dropped`, `powerup_used`, `finalize`) vers
  `OrderEvaluator` et `Achievements` ; `finalize` lit le mode pour choisir la règle de pièces.
  Le chemin CLASSIC reste identique (tests V1 = garde-fou).
- **MetaClock** : ajout de `utc_day(unix)` (le jour local existant ne change pas).
- **ProgressionCore** : ajout de `CHALLENGE` et `ORDERS` dans `unlock_level`/`unlocks_at` (clés `challenge_level`,
  `orders_level` dans `LevelsConfig`, valeurs par défaut = comportement actuel inchangé pour les autres).
- **Collection** : extension par familles (`fruits` existante + `orders` « tampons du marché » débloqués par les
  commandes 3 étoiles), même section de sauvegarde, clé `found` conservée.

### Défi du jour (détail en 02)
- Graine = `hash(["fv-daily", utc_day])` → identique pour tous, change à **minuit UTC**.
- Essais : 1 gratuit / jour UTC + 1 via rewarded **si `AdsManager.is_rewarded_ready`** ; hors ligne : l'essai
  gratuit reste toujours jouable.
- Récompense : versée **une fois par jour UTC**, à la clôture du **premier** essai terminé (`rewarded_day` sauvegardé
  avant le versement). L'essai rewarded ne donne que le meilleur score / historique.
- Partie interrompue (app tuée) : l'essai est consommé au premier lâcher ; pas de récompense. Évite le « tuer
  l'appli pour rejouer ».
- Horloge incohérente (ClockGuard) : partie jouable, aucune récompense.
- Pas de « Continuer » rewarded en Défi (avantage) ; historique des 30 derniers jours.
- Libellé : « Même fruits pour tous aujourd'hui » — jamais « classement équitable » (physique non déterministe
  entre appareils).

### Commandes du marché (détail en 03)
`OrderDef` : `id` stable, `tier`, `max_drops` (0 = illimité), `objectives` (liste de `{kind, target, rank}` réutilisant
`MissionDef.Kind`), `constraints` (`no_powerups`, `no_danger` = jamais d'alerte de ligne), `star_thresholds` (score
pour 2 et 3 étoiles, 1 étoile = objectifs remplis). Une commande se débloque quand la précédente a ≥ 1 étoile.
Partie terminée quand objectifs remplis + bocal stable, ou `max_drops` atteint, ou game over.

### Succès (détail en 04)
`AchievementDef` : `id` stable, `category`, clés `name_key`/`desc_key`, `stat` + `target` (compteur à vie ou valeur
max), `reward`. `AchievementsCore` garde `{stats, unlocked: {id: unix}, claimed: [id]}` ; déblocage automatique,
récompense à la réclamation, une seule fois. Les compteurs sont alimentés par GameMeta, Challenge, Orders,
Collection, DailyRewards (série). Les stats rétroactives V1 (`best_score`, `best_rank`, `games_played`, album, niveau)
sont relues au premier chargement → un joueur V1 débloque immédiatement ce qu'il a déjà mérité.

### Sauvegarde
Nouvelles sections `challenge`, `orders`, `achievements` via `register_system` ; aucune migration de format
(`SaveCodec.VERSION` reste 2, sections absentes = état vierge). Collection : champ ajouté `found_orders`, `found`
inchangé. Tests : fixtures V1 et V2-0 rechargées sans perte.

### Sécurisation des récompenses (crash, perte, duplication)
Constat V2-0 : `SaveManager.save_data()` écrit **tout l'état en un seul fichier** via `SaveCodec.write_atomic`
(+ `.bak`, HMAC). Le solde (section `wallet`) et la trace des récompenses (sections `challenge`, `orders`,
`achievements`) sont donc toujours écrits **ensemble** : jamais l'un sans l'autre.

**Registre de récompenses** : chaque récompense a un identifiant stable, calculé par le Core métier :
`challenge:<jour_utc>`, `order:<id>:star<n>`, `ach:<id>`, `album:complete`. Le Core garde l'ensemble des
identifiants déjà versés dans sa propre section.

Protocole unique `grant(id, amount)` (dans chaque Core, jamais dans l'UI) :
1. si `id` déjà présent → **0**, rien d'autre (duplication impossible, y compris double tap, double callback
   rewarded, re-finalize) ;
2. ajouter `id` au registre, puis `Wallet.earn(amount, reason)` (en mémoire, même frame) ;
3. `SaveManager.save_data()` **immédiat** (pas `request_save` différé).

| Incident | Résultat |
|---|---|
| Crash avant l'étape 3 | ni marque ni pièces sur disque → condition réévaluée au relancement (succès, étoiles) ; Défi : voir ci-dessous |
| Crash pendant l'écriture | `write_atomic` : ancien fichier intact ou `.bak` → état cohérent antérieur |
| Crash après l'étape 3 | marque + pièces enregistrées ; aucun second versement possible |
| Restauration depuis `.bak` ancien | instantané cohérent (marques et solde de la même date) : perte possible d'une récompense récente, **jamais** de doublon |
| Fichier modifié (TAMPERED) | règles V2-0 inchangées (solde légitime, quarantaine) |

**Défi — cycle d'un essai** (états sauvegardés immédiatement) : `none → started(jour, essai)` au **premier lâcher**
→ `finished(score)` → `rewarded`. Un essai `started` non terminé au relancement est **consommé sans récompense**
(empêche « tuer l'appli pour rejouer ») ; il est noté `interrupted` dans l'historique. L'essai rewarded est
accordé **dans le callback** de la pub (`RewardedSession`), sauvegardé aussitôt, et n'ouvre jamais droit à la
récompense en pièces (identifiant `challenge:<jour>` déjà utilisé ou réservé au premier essai terminé).

**Jour UTC et horloge** : jour = `floor(unix / 86400)` (UTC, indépendant du fuseau). `ClockGuard` incohérent →
partie jouable, aucune récompense. Le Core mémorise le plus grand jour UTC vu : reculer l'horloge ne rouvre pas
un essai d'un jour déjà joué.

**Succès** : déblocage (avec date) et récompense passent par `grant`. Rétroactif V1 : évalué une fois au chargement,
mêmes identifiants → jamais deux fois.

Tests prévus : double `grant`, crash simulé (état mémoire jeté avant `save_data`), rechargement `.bak`, double callback
rewarded, essai interrompu, changement de jour UTC à 23:59:59 → 00:00:00, recul d'horloge, fuseaux UTC−10 / UTC+14.

### Analytics (§7 du prompt)
8 événements ajoutés via `Analytics.log_event`, paramètres : `mode`, `level`/`order_id`, `score`, `stars`,
`reward`, `result`, `attempt` (`free`/`rewarded`), `achievement_id`, `item_id`. Aucun identifiant personnel.
Hors ligne : file interne du SDK Firebase (pas de file maison, conformément à la règle V2-0 « événements refusés
perdus »).

## 3. Ordre de développement (après validation)
1. MetaClock UTC + ChallengeCore + tests → UI Défi → tests intégration.
2. OrdersCore / OrderEvaluator + 20 commandes `.tres` + tests → UI.
3. AchievementsCore + 30 succès + tests → UI.
4. Album / Progression / Analytics + non-régression + rapports 02–07.

## 4. Sous-phase 8 — Album, Progression, Analytics
**Album** (`CollectionCore.specials`, `Collection.discover_special`, `album_panel.gd`)
- Entrée spéciale **Baobab** : débloquée par la 1re fusion de deux Pains de singe (`GameMeta`, rang −1). Hors des
  11 fruits : la complétion V1 et sa récompense ne changent pas. Carte grisée tant qu'inconnue, fiche FR/EN.
- **Tampons du marché** : un tampon par commande livrée la 1re fois (20). Compte lu dans `Orders` (aucune donnée
  dupliquée) ; seul l'événement analytics est émis par Collection.
- Sauvegarde : champ `specials` ajouté à la section `collection`, **omis tant qu'il est vide** (format V1 identique).

**Progression** — déblocages : niv. 2 Missions + Commandes · niv. 3 Power-ups + Défi · niv. 4 Calendrier (V1,
inchangé) · niv. 5 Album · Succès dès le niv. 1. La popup de niveau annonce les nouvelles fonctions (FR/EN).

**Analytics** — 8 événements V2-1, paramètres limités (aucune donnée personnelle, aucun identifiant joueur) :
| Événement | Paramètres |
|---|---|
| `daily_challenge_started` / `_completed` / `_rewarded` | mode, day, attempt, score, result, reward, tier |
| `market_order_started` / `_completed` / `_failed` | mode, order_id, level, score, stars, reward |
| `achievement_unlocked` | achievement_id, category, reward |
| `collection_item_unlocked` | family (fruits / specials / stamps), item_id |
Sans consentement ou hors ligne : rien n'est envoyé, le jeu et les récompenses fonctionnent (test « mode avion »).
Avec consentement, la mise en file hors ligne est celle du SDK Firebase (inchangée depuis V2-0).

Tests : `tests/unit/test_v21_integration.gd` (11).

## 5. Décisions
- 28/11/2026 — Architecture **validée sous réserve** par le propriétaire. Réserves traitées :
  1. Référence de non-régression : **244 tests**.
  2. Défi au niveau 3 : vérifié par simulation (J3 médian pour un occasionnel, ≈ 3 parties) — `05` §6. Calendrier V1
     indépendant.
  3. Récompenses sécurisées : section « Sécurisation des récompenses » ci-dessus.
  4–5. Simulation 30 / 90 j et garde-fous : `05` §3–8.
- 30/11/2026 — Barème `v21_ajuste` **validé** et implémentation autorisée.
- 30/11/2026 — Défi du jour livré (`02_DAILY_CHALLENGE.md`) ; suite complète 269/269 (local, Windows, Godot 4.7.2).
  Non fait : test sur appareil (A23), CI distante (rien n'est poussé).
- 30/11/2026 — Commandes du marché livrées (`03_MARKET_ORDERS.md`) ; suite complète 285/285. Seuils d'étoiles
  et lâchers des 20 commandes : valeurs de départ à régler en test de jeu.
- 30/11/2026 — Succès livrés (`04_ACHIEVEMENTS.md`) ; suite complète 296/296. Section de sauvegarde
  `achievements_v21` (le nom `achievements` est déjà occupé par un autre format dans les fixtures V2-0).
- 30/11/2026 — Sous-phase 8 livrée (§4) ; suite complète 307/307 (local, Windows, Godot 4.7.2).
- 30/11/2026 — Sous-phase 9 : audit de non-régression (gameplay V1, données, identité, hors ligne) sans écart (`06` §3).
- 30/11/2026 — Sous-phase 10 : rapports 06 et 07 ; décision **GO V2-2 SOUS CONDITIONS**. V2-2 et toute publication store restent soumises à la validation explicite du propriétaire.
