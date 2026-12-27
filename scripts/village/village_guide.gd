class_name VillageGuide
extends Control
## Premier passage au village : le compagnon guide jusqu'au premier bâtiment
## (toucher la parcelle, construire), puis explique la récolte. Aucune donnée
## sauvegardée : le guide dure tant que rien n'est construit.

const BUBBLE_W := 410.0
const DONE_TIME := 6.0

var screen: VillageScreen
var bubble: SpeechBubble
var _pointer: HandPointer
var _key: String = ""
var _done_left: float = -1.0


static func wanted() -> bool:
	return Village.core.total() == 0 and SaveManager.games_played > 0


func bind(s: VillageScreen) -> void:
	screen = s
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bubble = SpeechBubble.new(BUBBLE_W)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bubble)
	_pointer = HandPointer.new()
	add_child(_pointer)
	Village.built.connect(_on_built)
	_refresh()


func _on_built(_id: StringName, _level: int) -> void:
	_done_left = DONE_TIME
	_pointer.point_at(null)
	_say("GUIDE_DONE")


func _say(key: String) -> void:
	if key == _key:
		return
	_key = key
	bubble.say(key)
	UiJuice.pop_in(bubble)


func _refresh() -> void:
	var first := Village.core.affordable(Wallet.coins())
	bubble.visible = first != null or _done_left > 0.0
	if _done_left > 0.0:
		return
	if first == null:
		_pointer.point_at(null)
	elif screen.selected == first.id:
		_pointer.point_at(screen.build_button)
		_say("GUIDE_BUILD")
	else:
		_pointer.point_at(screen.tags[first.id])
		_say("GUIDE_PICK")


func _process(delta: float) -> void:
	if _done_left > 0.0:
		_done_left -= delta
		if _done_left <= 0.0:
			queue_free()
			return
	_refresh()
	var m := screen.scene.mascot
	var at := size * Vector2(0.5, 0.45)
	if m:
		at = screen.scene.camera.unproject_position(m.global_position + m.global_basis.y * 0.9) - global_position
	# Vue rapprochée d'un bâtiment : au-dessus de la fiche, pas sur le compagnon.
	if screen.selected != &"":
		at = Vector2(size.x, size.y - VillageScreen.EDGE - VillageScreen.CARD_H - 170.0)
	bubble.position.x = minf(at.x + 110.0, size.x - BUBBLE_W - 20.0)
	bubble.center_on(at.y)
