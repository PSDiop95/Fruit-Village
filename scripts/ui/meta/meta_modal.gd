class_name MetaModal
extends Control
## Fenêtre modale des écrans méta : voile flou, carte « étal » (auvent coloré
## propre à la fonctionnalité, icône, titre centré), bouton fermer. Le contenu
## va dans `body`. Fonctionne jeu en pause.

signal closed

const TITLE_PX := 66
const HEAD_H := 108.0
## Couleur de l'auvent et icône par titre (clé de traduction).
const LOOK := {
	"FEATURE_MISSIONS": [Awning.GREEN, "missions"],
	"FEATURE_DAILY": [Awning.PINK, "gift"],
	"FEATURE_ALBUM": [Awning.TEAL, "album"],
	"FEATURE_ACHIEVEMENTS": [Awning.GOLD, "trophy"],
	"FEATURE_CHALLENGE": [Awning.BLUE, "challenge"],
	"FEATURE_ORDERS": [Awning.ORANGE, "orders"],
	"FEATURE_RUSH": [Awning.RED, "rush"],
	"FEATURE_RANKING": [Awning.INDIGO, "ranking"],
	"FEATURE_SHOP": [Awning.RED, "shop"],
	"FEATURE_COMPANIONS": [Awning.TEAL, "comp_singe"],
	"FEATURE_POWERUPS": [Awning.INDIGO, "pu_grow"],
	"CLOUD_TITLE": [Awning.BLUE, "cloud"],
	"TITLE_MODES": [Awning.BLUE, "challenge"],
	"TITLE_GIFTS": [Awning.PINK, "gift"],
	"SHARE_TITLE": [Awning.GREEN, ""],
	"LEVELUP_TITLE": [Awning.GREEN, ""],
}

var card: PanelContainer
var body: VBoxContainer
var title_label: Label
var close_button: Button
var icon: TextureRect
var _blur: BlurBackdrop
var _head: HBoxContainer


## `p_look` : [couleur, icône] imposés (fenêtre de saison).
func _init(title: String, width: float = 960.0, p_look: Array = []) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.get_theme()
	_blur = BlurBackdrop.new()
	add_child(_blur)
	_blur.fade_in(0.25)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	card = PanelContainer.new()
	card.theme_type_variation = &"PanelStall"
	card.custom_minimum_size = Vector2(width, 0)
	center.add_child(card)
	var look: Array = p_look if not p_look.is_empty() else LOOK.get(title, [Awning.ORANGE, ""])
	Awning.attach(card, look[0])
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 62)
	card.add_child(outer)
	_head = HBoxContainer.new()
	_head.custom_minimum_size = Vector2(0, HEAD_H)
	outer.add_child(_head)
	# Icône à gauche, fermer à droite, même largeur : le titre reste centré.
	icon = TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(HEAD_H, HEAD_H)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_icon(look[1])
	_head.add_child(icon)
	title_label = Label.new()
	# `title` : clé de traduction (un texte sans clé s'affiche tel quel).
	Loc.set_text(title_label, title)
	title_label.theme_type_variation = &"LabelStall"
	title_label.add_theme_font_size_override("font_size", TITLE_PX)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	title_label.resized.connect(_fit_title)
	_head.add_child(title_label)
	close_button = Awning.close_button(HEAD_H - 8.0)
	close_button.pressed.connect(close)
	_head.add_child(close_button)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	outer.add_child(body)


func set_icon(id: String) -> void:
	var path := "res://assets/ui/icons/%s.png" % id
	icon.texture = load(path) if id != "" and ResourceLoader.exists(path) else null


func _ready() -> void:
	UiJuice.pop_in(card)
	UiJuice.bounce_all(self)
	Locale.changed.connect(func(_l: String) -> void: _fit_title.call_deferred())


func _fit_title() -> void:
	if title_label.size.x > 1.0:
		Awning.fit_title(title_label, title_label.size.x, TITLE_PX)


func close() -> void:
	closed.emit()
	queue_free()
