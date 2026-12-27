class_name ShareText
extends RefCounted
## Ce que dit un partage de partie : titre de l'image et message envoyé.

## Du plus fort au plus simple : Baobab, Défi du jour, record, Rush, partie.
static func moment(mode: StringName, baobabs: int, is_record: bool) -> String:
	if baobabs > 0:
		return "BAOBAB"
	if mode == Game.MODE_CHALLENGE:
		return "CHALLENGE"
	if mode == Game.MODE_RUSH:
		return "RUSH"
	return "RECORD" if is_record else "SCORE"


static func headline_key(m: String) -> String:
	return "SHARE_HEAD_" + m


static func message(m: String, score: int) -> String:
	return with_link(Loc.f("SHARE_TEXT_" + m, [MetaUi.format_int(score)]))


static func with_link(text: String) -> String:
	var link := store_link(OS.get_name())
	return text if link.is_empty() else "%s %s" % [text, link]


## Sur iPhone : jamais le lien Google Play (règle 2.3.10 de l'App Store).
static func store_link(os: String) -> String:
	if os == "iOS":
		return (load("res://data/share.tres") as ShareConfig).ios_store_url
	return Collection.lore.store_url
