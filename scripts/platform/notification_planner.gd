class_name NotificationPlanner
extends RefCounted
## Planifie les rappels locaux (pur, testable) : au plus
## `notifications_max_per_day` par jour local.
## - « récompense du jour » à reminder_hour, demain (ou aujourd'hui si pas
##   encore réclamée et l'heure pas passée) ;
## - « série en danger » à streak_warning_hour, le premier jour où la
##   récompense n'est pas encore réclamée, si une série est en cours.
## Tout est replanifié à chaque lancement / réclamation.

const ID_REMINDER := 1
const ID_STREAK := 2
## V2-2 : coffre du village plein.
const ID_CHEST := 3


## Textes (V2-0) : clés de traduction, traduites dans la langue courante.
const TITLE_KEY := "NOTIF_TITLE"
const REMINDER_KEY := "NOTIF_REMINDER"
const STREAK_KEY := "NOTIF_STREAK"
const CHEST_TITLE_KEY := "NOTIF_CHEST_TITLE"
const CHEST_KEY := "NOTIF_CHEST_BODY"


## Renvoie [{id, delay (s), title, text}], trié par délai.
static func plan(clock: MetaClock, cfg: DailyRewardsConfig, claimed_today: bool,
		streak: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cfg.notifications_max_per_day <= 0:
		return out
	var today := clock.today()
	var day := today + 1 if claimed_today else today
	var reminder := clock.seconds_until(day, cfg.reminder_hour)
	if reminder <= 0:
		reminder = clock.seconds_until(day + 1, cfg.reminder_hour)
		day += 1
	out.append({"id": ID_REMINDER, "delay": reminder, "title": Loc.t(TITLE_KEY),
		"text": Loc.t(REMINDER_KEY)})
	if streak > 0 and cfg.notifications_max_per_day >= 2:
		var warn_day := today + 1 if claimed_today else today
		var warn := clock.seconds_until(warn_day, cfg.streak_warning_hour)
		if warn <= 0:
			warn = clock.seconds_until(warn_day + 1, cfg.streak_warning_hour)
		out.append({"id": ID_STREAK, "delay": warn, "title": Loc.t(TITLE_KEY),
			"text": Loc.t(STREAK_KEY)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["delay"] < b["delay"])
	return out

## Rappel « coffre plein » dans `seconds_to_full` s (-1 : rien à produire) :
## repoussé hors des heures calmes, au plus un, et jamais le même jour local que
## `max_per_day` autres rappels de `others` (résultat de plan()). {} : aucun.
static func plan_chest(clock: MetaClock, cfg: VillageConfig, seconds_to_full: int,
		others: Array[Dictionary], max_per_day: int) -> Dictionary:
	if seconds_to_full < 0:
		return {}
	var delay := maxi(seconds_to_full, int(cfg.notify_min_hours * 3600.0))
	var today := clock.today()
	for day in range(today, today + 8):
		var open := clock.seconds_until(day, cfg.notify_quiet_to)
		var close := clock.seconds_until(day, cfg.notify_quiet_from)
		if close <= delay:
			continue
		var at := maxi(delay, open)
		var midnight := clock.seconds_until(day, 0)
		var same_day := 0
		for n in others:
			same_day += int(int(n["delay"]) >= midnight and int(n["delay"]) < midnight + 86400)
		if same_day >= max_per_day:
			continue
		return {"id": ID_CHEST, "delay": at, "title": Loc.t(CHEST_TITLE_KEY), "text": Loc.t(CHEST_KEY)}
	return {}
