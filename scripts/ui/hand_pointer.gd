class_name HandPointer
extends TextureRect
## Main qui tapote un bouton : montre au nouveau joueur où toucher. Ne bloque
## jamais les touches.

const PX := 180.0

var target: Control
var _time: float = 0.0


func _init() -> void:
	texture = load("res://assets/ui/icons/main.png")
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(PX, PX)
	visible = false


func point_at(c: Control) -> void:
	target = c
	visible = c != null


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		visible = false
		return
	visible = target.is_visible_in_tree()
	_time += delta
	var at := target.get_global_rect().get_center()
	global_position = at + Vector2(-PX * 0.3, 4.0 + 16.0 * absf(sin(_time * 4.0)))
