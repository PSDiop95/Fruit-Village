class_name TutorialHint
extends Control
## Première partie : le compagnon guide le joueur pas à pas depuis sa place sur
## le cadre. Une bulle à la fois, une main montre le geste. Rien ne bloque le
## jeu : chaque étape passe dès que le joueur l'a faite (ou après un délai).

enum Step { DRAG, MERGE, CHAIN, POWER, DONE }

const KEYS := {Step.DRAG: "TUTO_DRAG", Step.MERGE: "TUTO_MERGE", Step.CHAIN: "TUTO_CHAIN", Step.POWER: "TUTO_POWER"}
const CHAIN_TIME := 6.0
const POWER_TIME := 14.0
const LINE_TIME := 4.0
const BUBBLE_W := 620.0

var game: Game
var step: Step = Step.DRAG
## Bouton de la capacité (GameHud) : la main le montre.
var ability_button: Control
var bubble: SpeechBubble
var _swipe: TextureRect
var _pointer: HandPointer
var _time: float = 0.0
## Alerte de la ligne rouge, une fois, par-dessus l'étape en cours.
var _line_left: float = 0.0
var _line_shown: bool = false


static func wanted(g: Game) -> bool:
	return g.mode == Game.MODE_CLASSIC and SaveManager.games_played == 0


func bind(g: Game) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble = SpeechBubble.new(BUBBLE_W)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bubble)
	_swipe = HandPointer.new()
	add_child(_swipe)
	_swipe.set_process(false)  # déplacée ici, sans bouton visé
	_pointer = HandPointer.new()
	add_child(_pointer)
	game.dropped.connect(func(_f: Fruit) -> void:
		if step == Step.DRAG:
			_go(Step.MERGE))
	game.merged.connect(func(_r: int, _p: Vector3, _pts: int, _c: int) -> void:
		if step < Step.CHAIN:
			_cheer()
			_go(Step.CHAIN))
	game.danger_changed.connect(func(_r: float, state: DangerMonitor.State) -> void:
		if state != DangerMonitor.State.SAFE and not _line_shown and step != Step.DONE:
			_line_shown = true
			_line_left = LINE_TIME
			_say("TUTO_LINE"))
	game.powerups.ability_used.connect(func(_d: CompanionDef) -> void:
		if step != Step.DONE:
			_go(Step.DONE))
	game.game_over.connect(func(_s: int, _r: int, _b: bool) -> void: _go(Step.DONE))
	_go(Step.DRAG)


func _cheer() -> void:
	if game.mascot():
		game.mascot().react(Mascot.Mood.CHEER)


func _say(key: String) -> void:
	bubble.say(key)
	UiJuice.pop_in(bubble)


func _go(s: Step) -> void:
	step = s
	_time = 0.0
	_swipe.visible = s == Step.DRAG
	_pointer.point_at(ability_button if s == Step.POWER else null)
	visible = s != Step.DONE
	if visible and _line_left <= 0.0:
		_say(KEYS[s])


func _process(delta: float) -> void:
	if step == Step.DONE or game == null:
		return
	_time += delta
	if _line_left > 0.0:
		_line_left -= delta
		if _line_left <= 0.0:
			_say(KEYS[step])
	if step == Step.CHAIN and _time > CHAIN_TIME:
		_go(Step.POWER if game.powerups.can_use_ability() else Step.DONE)
	elif step == Step.POWER and _time > POWER_TIME:
		_go(Step.DONE)
	_place()


## Bulle à droite de la tête du compagnon ; sans lui, au centre.
func _place() -> void:
	var m := game.mascot()
	var at := Vector2((size.x - BUBBLE_W) * 0.5, size.y * 0.3)
	if m:
		var s := m.scale.x
		at = game.camera().unproject_position(m.global_position + Vector3(0.62, 0.95, 0) * s) - global_position
	bubble.position.x = minf(at.x + SpeechBubble.TAIL, size.x - BUBBLE_W - 24.0)
	bubble.center_on(at.y)
	var x := size.x * 0.5 + sin(_time * 1.8) * 250.0
	_swipe.position = Vector2(x - 60.0, size.y * 0.52 + 12.0 * sin(_time * 5.0))
