class_name ShineSweep
extends Control
## Reflet qui traverse un bouton de temps en temps (Jouer). Coupé par le
## réglage « effets réduits ».

const PERIOD := 3.6
const SWEEP := 0.7
const INSET := 16.0

var _t: float = 1.4


func _init() -> void:
	name = "Shine"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	var p := get_parent_control().size
	position = Vector2(INSET, INSET)
	size = Vector2(p.x - INSET * 2.0, p.y * 0.72 - INSET)
	set_process(not bool(SaveManager.get_setting(&"reduced_effects")))


func _process(delta: float) -> void:
	var before := _t
	_t = fmod(_t + delta, PERIOD)
	if _t < SWEEP or before < SWEEP:
		queue_redraw()


func _draw() -> void:
	if _t >= SWEEP:
		return
	var x := lerpf(-160.0, size.x + 160.0, _t / SWEEP)
	for band in [[0.0, 70.0, 0.28], [92.0, 22.0, 0.2]]:
		var l: float = x + band[0]
		draw_colored_polygon(PackedVector2Array([Vector2(l + 60, 0), Vector2(l + 60 + band[1], 0),
			Vector2(l + band[1] - 20, size.y), Vector2(l - 20, size.y)]), Color(1, 1, 1, band[2]))
