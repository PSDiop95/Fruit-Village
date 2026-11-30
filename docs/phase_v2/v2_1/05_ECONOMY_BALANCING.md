# V2-1 — Équilibrage économique (proposition, version 2)

> **Proposition, non appliquée.** Aucune valeur de `data/` ne change avant validation explicite du propriétaire.
> Simulation : `tools/sim_economy_v21.gd` (outil d'analyse, aucun code de jeu) — 1 000 joueurs, **90 jours**,
> vraies règles (WalletCore, MissionsCore, DailyRewardsCore, ProgressionCore) et vrais `data/*.tres`.
> Sorties : `docs/economy/v21_summary.csv`, `v21_daily.csv`, `v21_levels.csv`.
> Commande : `Godot --headless --path . -s tools/sim_economy_v21.gd -- 1000 90 res://docs/economy` (≈ 5 min).

## 1. Économie V1 (rappel)
Gain = score / 150 ; missions 3 × 20–70 ; calendrier 7 j ; +30 par niveau ; **seul puits : power-ups 200–300**.
Cible du cahier des charges : 1 power-up **acheté** toutes les **3 à 5 parties**.

## 2. Scénarios simulés
| Scénario | Défi (participation + paliers 3 000 / 5 000) | Commandes (pièces / étoile, paliers 1–4) | Succès |
|---|---|---|---|
| `v1` | — | — | — |
| `v21` (proposition initiale) | 30 + 20 + 30 (max 80) | 10 / 15 / 20 / 25 (1 050 au total) | 30 succès, 1 860 au total |
| `v21_ajuste` (garde-fou) | **20 + 15 + 20 (max 55)** | inchangé | inchangé |

Dans les trois : pas de power-up en Défi, pas de pièces de score en Commande, récompense Commande sur les étoiles
**nouvelles** seulement, succès versés une fois. Deux comportements : **dépensier** (veut un power-up dans 90 % des
parties, achète dès qu'il peut) et **modéré** (35 %). Profils : occasionnel 50 %, régulier 35 %, accro 15 %.

## 3. Résultats — rythme d'achat des power-ups (parties par power-up acheté ; cible 3–5)
| Profil (dépensier) | v1 J1-30 | v1 J1-90 | v21 J1-30 | v21 J1-90 | **ajusté J1-30** | **ajusté J1-90** |
|---|---|---|---|---|---|---|
| Occasionnel | 4,69 | 4,19 | 3,44 | 3,13 | 3,56 | 3,26 |
| Régulier | 3,69 | 3,43 | **2,91** ⚠ | **2,98** ⚠ | 3,04 | 3,12 |
| Accro | 3,67 | 3,60 | 3,43 | 3,31 | 3,50 | 3,39 |

`v21` fait passer le joueur régulier **sous la cible** (2,9–3,0). `v21_ajuste` la respecte partout (3,0–3,6).
Joueur modéré : 3,5–6,0 dans tous les scénarios (il dépense peu, donc toujours dans ou au-dessus de la cible).

## 4. Résultats — gains par jour actif (régulier, dépensier)
| Source | v1 J1-90 | v21 J1-30 | v21 J31-90 | ajusté J1-90 |
|---|---|---|---|---|
| Parties | 158 | 100 | 139 | 126 |
| Défi | — | 38 | 44 | 29 |
| Commandes | — | 29 | 6 | 14 |
| Succès | — | 45 | 7 | 20 |
| **Total** | **293** | **349** | **331** | **323 (+10 %)** |

Les Commandes et les succès sont **concentrés sur le premier mois** (stock unique), puis s'éteignent ; le Défi est la
seule source récurrente ajoutée. Une partie de Défi ou de Commande remplace une partie classique (temps constant).

## 5. Résultats — soldes cumulés (fin de fenêtre)
| Profil | Comportement | v1 J30 méd. | v1 J90 méd. / p90 | v21 J90 méd. / p90 | ajusté J90 méd. / p90 |
|---|---|---|---|---|---|
| Occasionnel | dépensier | 148 | 150 / 259 | 195 / 389 | 185 / 357 |
| Régulier | dépensier | 154 | 142 / 238 | 157 / 258 | 157 / 260 |
| Accro | dépensier | 148 | 145 / 225 | 146 / 226 | 153 / 227 |
| Occasionnel | modéré | 610 | 711 / 1 687 | **3 863** / 5 494 | 3 579 / 5 141 |
| Régulier | modéré | 1 210 | 2 680 / 4 787 | **9 104** / 11 798 | 8 045 / 10 915 |
| Accro | modéré | 628 | 490 / 1 526 | 4 119 / 7 985 | 3 058 / 5 987 |

**Lecture.** Le dépensier ne thésaurise pas (solde ≈ 150 quel que soit le scénario) : l'argent circule. Le modéré
thésaurisait **déjà en V1** (2 680 à J90 pour un régulier) ; V2-1 multiplie ce stock par ≈ 3. Ce n'est pas un
problème de rythme d'achat (il reste dans la cible) mais un **manque de puits** : au-delà de ≈ 1 000 pièces, une
pièce gagnée n'a plus de valeur perçue. Le scénario ajusté ne réduit ce stock que de 10–25 % : réduire les gains ne
règle pas un problème de puits.

Hypothèse pessimiste : joueurs « survivants » sur 90 j (aucun abandon) → les soldes réels seront plus bas.

## 6. Temps de progression réel → déblocage du Défi
| Profil | Niveau 2 (Commandes) | **Niveau 3 (Défi)** | Niveau 4 (calendrier V1) | Niveau 5 (album) |
|---|---|---|---|---|
| Occasionnel | J2 (p90 J4) | **J3 (p90 J7)** | J6 | J10 |
| Régulier | J1 (p90 J2) | **J1 (p90 J2)** | J2 | J3 |
| Accro | J1 | **J1** | J1 | J1 |

Niveau 3 = 240 XP ≈ **3 parties** (≈ 85 XP / partie). Le joueur connaît les règles et a reçu les cadeaux de
power-ups (niveau 3) : c'est l'équivalent pratique de « après le tutoriel ». 100 % des profils l'atteignent.
**Recommandation : Défi au niveau 3.** Le calendrier quotidien V1 (`DAILY`, niveau 4) reste indépendant et inchangé.

## 7. Garde-fous vérifiés
| Garde-fou | Résultat |
|---|---|
| Rythme d'achat 3–5 parties (dépensier) | `v21` ✗ (régulier 2,9) ; **`v21_ajuste` ✓ (3,0–3,6)** |
| Pas de farm des Commandes | ✓ pas de pièces de score, étoiles nouvelles seulement (gain J31-90 ≈ 1–12 / jour) |
| Récompense Défi unique / jour UTC | ✓ (modélisé : 1 partie Défi récompensée / jour) |
| Plafond `max_balance` 999 999 | ✓ jamais approché (p90 max ≈ 12 000 à J90) |
| Thésaurisation joueur modéré | ⚠ structurelle (V1 aussi) → puits nécessaire, hors périmètre V2-1 |

## 8. Recommandation finale
1. **Adopter `v21_ajuste`** : Défi **20** de participation, **+15** à 3 000 pts, **+20** à 5 000 pts (max 55) ;
   Commandes 10 / 15 / 20 / 25 par étoile nouvelle (1 050 au total) ; 30 succès 20 / 40 / 80 / 150 (1 860 au total).
2. Déblocages : `orders_level = 2`, `challenge_level = 3` ; calendrier V1 inchangé.
3. Ne **pas** baisser davantage les gains : la thésaurisation se traite par un **puits** (étals / skins / thèmes en
   pièces, §5.3 du cahier des charges) à planifier en **V2-2**. Sans puits, prévoir de communiquer l'achat de
   cosmétiques comme objectif à long terme.
4. Après implémentation : relancer la simulation avec les vraies classes V2-1 (au lieu de la modélisation actuelle)
   et vérifier l'écart < 10 % avec ce rapport.

## 9. À valider par le propriétaire
- [ ] Barème `v21_ajuste` (§8.1)
- [ ] Déblocages niveau 2 / niveau 3 (§6)
- [ ] Puits cosmétique reporté en V2-2 (§8.3)
