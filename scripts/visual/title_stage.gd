class_name TitleStage
extends Node3D
## Scène 3D du menu : la mascotte assise sur son djembé, entourée des fruits
## déjà obtenus, devant l'illustration du marché. Purement visuel. La place de
## chaque élément suit TitleScreen.layout (mêmes repères que l'interface).

const DJEMBE := "res://assets/models/djembe_menu.glb"
const BACKDROP := "res://assets/ui/background_marche.png"
## Hauteur de l'illustration, en part de l'écran.
const BACKDROP_COVER := 0.93
## Hauteur du groupe (chapeau → pied du djembé), dans l'unité du modèle.
const GROUP_H := 3.42
const MASCOT_SCALE := 1.22
const DRUM_BASE := 1.42
## Fruits au pied du djembé : x, y (depuis le sol), taille, profondeur.
const FRUITS: Array[Vector4] = [Vector4(1.14, 0.24, 0.46, 1.2), Vector4(-0.9, 0.2, 0.31, 1.2),
	Vector4(-0.52, 0.0, 0.22, 1.6), Vector4(0.6, 0.0, 0.24, 1.6), Vector4(1.6, 0.03, 0.23, 1.7)]
const FRUITS_MIN_BEST := 4

var mascot: Mascot
var backdrop: PaintedBackdrop
var fruits: Array[FruitVisual] = []
var lights: FestiveLights
var camera: Camera3D
var _env: Environment
var _sun: DirectionalLight3D
var _group: Node3D
var _season: SeasonDecor


func setup(vc: VisualConfig, gc: GameConfig) -> void:
	name = "TitleStage"
	var vp := get_viewport()
	var view := vp.get_visible_rect().size
	var safe := ScreenFit.safe_rect(vp)
	var world_w := gc.basket_inner_width + gc.wall_thickness * 2.0 + gc.camera_side_margin
	var ppm := view.x / world_w
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = world_w
	camera.position = Vector3(0, Game.camera_y(gc, vp), 20)
	add_child(camera)
	camera.current = true
	var top := camera.position.y + view.y * 0.5 / ppm

	_build_light(vc)
	backdrop = PaintedBackdrop.new()
	add_child(backdrop)
	var tex: Texture2D = load(BACKDROP)
	var h := view.y * BACKDROP_COVER / ppm
	backdrop.setup(tex, h * tex.get_width() / tex.get_height(), top, -40.0, h * 0.1, 0.006)

	var hero := TitleScreen.layout(safe.size)["hero"] as Rect2
	var k := hero.size.y / ppm / GROUP_H
	_group = Node3D.new()
	_group.position = Vector3((hero.get_center().x + safe.position.x - view.x * 0.5) / ppm,
		top - (hero.end.y + safe.position.y) / ppm, -4.0)
	_group.scale = Vector3.ONE * k
	add_child(_group)
	_build_group(vc)
	_apply_ambiance(vc, Ambiances.load_default().current())
	_build_season(vc)
	SaveManager.setting_changed.connect(_on_setting_changed)


func _build_light(vc: VisualConfig) -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.glow_enabled = vc.glow_enabled and FruitModels.quality >= vc.glow_min_quality
	_env.glow_strength = vc.glow_strength
	_env.glow_hdr_threshold = vc.glow_hdr_threshold
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	add_child(_sun)


func _build_group(vc: VisualConfig) -> void:
	_shadow(Vector3(0, -0.02, -1.6), Vector2(4.6, 0.75))
	var drum := MeshInstance3D.new()
	drum.name = "Djembe"
	drum.mesh = MarketScene._load_mesh(DJEMBE)
	drum.material_override = FruitModels.prop_material()
	drum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drum.position = Vector3(0, DRUM_BASE, 0)
	# Un peu penché vers la caméra : le dessus de la peau se voit.
	drum.rotation_degrees.x = 11.0
	_group.add_child(drum)
	mascot = Mascot.create(vc, load("res://data/juice.tres"))
	if mascot:
		mascot.hero = true
		mascot.position = Vector3(0, DRUM_BASE + 0.02, 0.35)
		mascot.scale = Vector3.ONE * MASCOT_SCALE
		_group.add_child(mascot)
	var cfg := (load("res://data/juice.tres") as JuiceConfig).duplicate() as JuiceConfig
	cfg.show_rank_numbers = false
	var catalog: FruitCatalog = load("res://data/fruits.tres")
	var best := maxi(SaveManager.best_rank, FRUITS_MIN_BEST)
	for i in FRUITS.size():
		var spot := FRUITS[i]
		var rank := maxi(best - i, 0)
		var f := FruitVisual.new()
		f.setup(cfg, i * 7 + 3)
		_group.add_child(f)
		f.apply_def(rank, catalog.get_def(rank))
		f.hide_halo()
		f.position = Vector3(spot.x, spot.y + spot.z, spot.w)
		f.scale = Vector3.ONE * spot.z / catalog.get_def(rank).radius
		f.rotation_degrees.z = -10.0 * signf(spot.x)
		fruits.append(f)
		_shadow(Vector3(spot.x, spot.y + 0.02, spot.w - 0.6), Vector2(spot.z * 2.7, spot.z * 0.75))


func _shadow(pos: Vector3, size: Vector2) -> void:
	var s := MeshInstance3D.new()
	s.mesh = FruitModels.blob_mesh()
	s.position = pos
	s.scale = Vector3(size.x, size.y, 1.0)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_group.add_child(s)


func _build_season(vc: VisualConfig) -> void:
	var def := Seasons.current()
	if def == null:
		return
	_season = SeasonDecor.create(def, vc)
	add_child(_season)
	# L'objet de la fête se pose à côté du djembé (dans la partie : sur le cadre).
	var prop := _season.get_node_or_null(^"Prop") as Node3D
	if prop:
		prop.reparent(_group, false)
		prop.position = Vector3(-1.05, 0.62, -0.8)
		prop.scale = Vector3.ONE * 0.62


func _apply_ambiance(vc: VisualConfig, amb: AmbianceDef) -> void:
	_env.background_color = amb.background_color
	_env.ambient_light_color = amb.ambient_color
	# Le héros reste lumineux la nuit : il est éclairé par la fête.
	_env.ambient_light_energy = maxf(amb.ambient_energy, vc.ambient_energy)
	_env.glow_intensity = amb.glow_intensity
	_sun.light_color = amb.sun_color.lerp(Color.WHITE, 0.4)
	_sun.light_energy = maxf(amb.sun_energy, vc.sun_energy * 0.9)
	_sun.rotation_degrees = vc.sun_rotation_degrees
	FruitModels.set_rim_color(amb.rim_color)
	backdrop.apply_ambiance(amb)
	if lights == null:
		lights = FestiveLights.new()
		add_child(lights)
	lights.build(vc, amb)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"ambiance":
		_apply_ambiance(load("res://data/visual.tres"), Ambiances.load_default().current())


func greet() -> void:
	if mascot:
		mascot.react(Mascot.Mood.WAVE)


## Le joueur touche la mascotte : elle fait la fête et les fruits sautent.
func celebrate() -> void:
	if mascot:
		mascot.react(Mascot.Mood.CHEER, 1.0)
	for f in fruits:
		f.pop(0.8, 1.16, 0.3)
