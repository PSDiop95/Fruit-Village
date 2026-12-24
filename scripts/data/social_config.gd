class_name SocialConfig
extends Resource
## V2-4 : classement hebdomadaire et sauvegarde en ligne (Play Games, Game
## Center, iCloud). Identifiants vides = fonction en ligne masquée ; la semaine
## personnelle reste jouable hors ligne.

@export var leaderboard_enabled: bool = true
@export var cloud_enabled: bool = true

@export_group("Identifiants des consoles")
## Play Console > Services de jeux Play > Classements.
@export var play_games_board: String = ""
## App Store Connect > Game Center > Classements (récurrent, 7 jours).
@export var game_center_board: String = ""
## Nom de la sauvegarde en ligne. Jamais renommé (sinon elle serait perdue).
@export var cloud_slot: String = "fruit_village"

@export_group("Semaine")
## Début de semaine : 0 = dimanche, à minuit UTC + `week_utc_offset_hours`.
## Valeurs de Google Play (non modifiables chez Google) : dimanche, UTC-7.
@export_range(0, 6) var week_start_weekday: int = 0
@export var week_utc_offset_hours: int = -7
## Semaines passées gardées dans l'historique.
@export var history_weeks: int = 8

@export_group("Affichage")
@export var top_count: int = 10

@export_group("Réseau")
## Connexion après l'écran titre (jamais au chargement).
@export var start_delay: float = 4.0
## Une demande sans réponse après ce délai est abandonnée (le plugin Android
## ne signale pas toutes les erreurs).
@export var request_timeout: float = 20.0
## Synchronisation automatique au plus toutes les N s.
@export var sync_interval: float = 60.0
## iCloud : attente de la première copie avant de conclure « rien en ligne ».
@export var icloud_first_wait: float = 8.0
