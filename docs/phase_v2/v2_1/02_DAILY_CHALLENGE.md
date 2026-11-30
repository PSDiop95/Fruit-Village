# V2-1.1 — Défi du jour

> État : **implémenté** (sous-phases 3–4). Barème validé le 30/11/2026 (`05_ECONOMY_BALANCING.md`, « ajusté »).

## Règles
| Règle | Implémentation |
|---|---|
| Graine commune, change à **minuit UTC** | `ChallengeCore.seed_for(jour_utc, sel)` : mélange entier 32 bits maison (pas `hash()` Godot, qui peut changer entre versions). Jour = `floor(unix / 86400)`. |
| Même séquence de fruits, mêmes conditions | `Game.seed_value` = graine du jour ; `Game.mode = MODE_CHALLENGE` |
| Aucun power-up / avantage | `PowerupController.is_unlocked()` faux, barre absente, stock intact ; « Continuer » refusé (`GameMeta.can_continue`) ; « Doubler » non proposé |
| 1 essai gratuit / jour UTC | `free_attempts = 1`, consommé au **premier lâcher** (quitter avant = essai conservé) |
| 1 essai bonus via rewarded | `ad_attempts = 1` ; bouton seulement si `AdsManager.is_rewarded_ready(challenge_retry)` ; accordé **dans le callback** ; jamais de pièces |
| Une seule participation récompensée | premier essai (gratuit) terminé ; `rewarded_day` posé avant `Wallet.earn` ; sauvegarde immédiate |
| Récompense | score / 150 (pièces habituelles) + 20, +15 à 3 000 pts, +20 à 5 000 pts (`data/challenge.tres`) |
| Hors ligne | essai gratuit toujours jouable ; aucune dépendance réseau |
| Déblocage | niveau **3** (`levels.tres: challenge_level`) ; calendrier V1 (niveau 4) indépendant |
| Historique | 30 jours : meilleur score, essais, récompense, essais interrompus |

Les scores ne sont **pas** présentés comme parfaitement comparables : texte « Mêmes fruits pour tous aujourd'hui »
(la physique Jolt n'est pas déterministe entre appareils). Aucun classement en V2-1.

## Robustesse
| Cas | Comportement | Test |
|---|---|---|
| App tuée pendant l'essai | essai consommé, noté « interrompu », pas de récompense | `test_crash_mid_game_consumes_attempt_without_reward`, `test_interrupted_attempt_consumed_without_reward` |
| Partie à cheval sur minuit UTC | se termine sur son jour de départ | `test_attempt_started_before_midnight_ends_on_its_day` |
| Horloge reculée | le jour effectif ne redescend pas | `test_clock_backwards_never_reopens_a_day` |
| Horloge incohérente (ClockGuard V1) | partie jouable, aucune récompense | `test_suspect_clock_plays_without_reward` |
| Double callback rewarded / double clôture | aucun second essai / aucun second versement | `test_bonus_attempt_only_from_rewarded_callback`, `test_challenge_game_rewards_once_and_saves_immediately` |
| Sauvegarde V1 / V2-0 sans section | état vierge, section ajoutée, rien d'autre ne change | `test_save_without_challenge_section_loads_fresh_and_keeps_unknown` |
| Fuseaux UTC−10 / UTC+14 | même jour UTC | `test_utc_day_changes_exactly_at_utc_midnight` |

## Fichiers
- Créés : `scripts/data/challenge_config.gd`, `data/challenge.tres`, `scripts/meta/challenge_core.gd`,
  `autoload/Challenge.gd`, `scripts/ui/meta/challenge_panel.gd`, `scripts/ui/meta/challenge_result_panel.gd`,
  `tests/unit/test_challenge.gd` (25 tests).
- Modifiés (ajouts, mode classique inchangé) : `project.godot` (autoload), `scripts/game.gd` (mode),
  `scripts/main.gd` (lancement / rejouer), `scripts/meta/game_meta.gd`, `scripts/powerup_controller.gd`,
  `scripts/game_hud.gd`, `scripts/ui/title_screen.gd` (bouton Défi à côté de Réglages),
  `scripts/meta/meta_clock.gd` (`utc_day`), `scripts/meta/progression_core.gd`, `scripts/data/levels_config.gd`,
  `data/levels.tres`, `scripts/data/ads_config.gd`, `data/ads.tres` (placement `challenge_retry`),
  `scripts/ui/meta/meta_ui.gd`, `localization/translations.csv` (18 clés FR/EN).

## Analytics
`daily_challenge_started` (mode, day, attempt, level) · `daily_challenge_completed` (mode, day, score, attempt,
result, level) · `daily_challenge_rewarded` (mode, day, score, reward) · `game_over` reçoit `mode`.
`day` = numéro de jour UTC (aucune donnée personnelle). Consentement V2-0 inchangé ; file hors ligne du SDK Firebase.

## Sauvegarde
Section `systems.challenge` : `day, max_day_seen, attempts_used, ad_attempts_granted, best_today, rewarded_day,
active, history, best_ever, days_completed, today_*`. Aucune migration (`SaveCodec.VERSION` = 2).
