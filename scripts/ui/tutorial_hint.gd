class_name TutorialHint
extends Control
## Première partie : une main montre le geste, puis deux phrases au bon moment.
## Rien ne bloque le jeu ; disparaît dès que le joueur a compris.

enum Step { DRAG, MERGE, CHAIN, DONE }

const CHAIN_TIME := 5.0

var game: Game
var step: Step = Step.DRAG
var _hand: TextureRect
var _bubble: PanelContainer
var _label: Label
var _time: float = 0.0


static func wanted(g: Game) -> bool:
	return g.mode == Game.MODE_CLASSIC and SaveManager.games_played == 0


func bind(g: Game) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble = PanelContainer.new()
	_bubble.theme_type_variation = &"Pill"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble)
	_label = MetaUi.label("", 46, UiTheme.INK, true)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(700, 0)
	_bubble.add_child(_label)
	_hand = TextureRect.new()
	_hand.texture = load("res://assets/ui/icons/main.png")
	_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.size = Vector2(190, 190)
	add_child(_hand)
	game.dropped.connect(func(_f: Fruit) -> void:
		if step == Step.DRAG:
			_go(Step.MERGE))
	game.merged.connect(func(_r: int, _p: Vector3, _pts: int, _c: int) -> void:
		if step < Step.CHAIN:
			_go(Step.CHAIN))
	game.game_over.connect(func(_s: int, _r: int, _b: bool) -> void: _go(Step.DONE))
	_go(Step.DRAG)


func _go(s: Step) -> void:
	step = s
	_time = 0.0
	_hand.visible = s == Step.DRAG
	_bubble.visible = s != Step.DONE
	visible = s != Step.DONE
	match s:
		Step.DRAG: Loc.set_text(_label, "TUTO_DRAG")
		Step.MERGE: Loc.set_text(_label, "TUTO_MERGE")
		Step.CHAIN: Loc.set_text(_label, "TUTO_CHAIN")
	if visible:
		UiJuice.pop_in(_bubble)


func _process(delta: float) -> void:
	if step == Step.DONE or game == null:
		return
	_time += delta
	if step == Step.CHAIN and _time > CHAIN_TIME:
		_go(Step.DONE)
		return
	_bubble.position = Vector2((size.x - _bubble.size.x) * 0.5, size.y * 0.40)
	var x := size.x * 0.5 + sin(_time * 1.8) * 250.0
	_hand.position = Vector2(x - 60.0, size.y * 0.52 + 12.0 * sin(_time * 5.0))
