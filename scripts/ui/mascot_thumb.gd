class_name MascotThumb
extends SubViewportContainer
## Portrait animé de la mascotte pour l'UI (écran de fin). SubViewport à monde
## propre, dessiné seulement quand il est visible.

var mascot: Mascot
## Compagnon et tenue montrés (vides : ceux du joueur).
var companion: StringName = &""
var outfit: StringName = &""
var _vp: SubViewport


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	# Téléphones modestes : pas de lissage (le portrait est petit).
	_vp.msaa_3d = Viewport.MSAA_2X if FruitModels.quality > JuiceConfig.Quality.LOW else Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	var vc := FruitModels.get_config()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = vc.sun_rotation_degrees
	sun.light_color = vc.sun_color
	sun.light_energy = vc.sun_energy
	_vp.add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = vc.ambient_color
	e.ambient_light_energy = vc.ambient_energy + 0.1
	var env := WorldEnvironment.new()
	env.environment = e
	_vp.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.74
	cam.position = Vector3(0, 0.9, 10)
	_vp.add_child(cam)
	mascot = Mascot.create(vc, load("res://data/juice.tres"), companion, outfit)
	if mascot:
		mascot.position = Vector3.ZERO
		mascot.scale = Vector3.ONE
		_vp.add_child(mascot)


func react(m: Mascot.Mood) -> void:
	if mascot:
		mascot.react(m)
