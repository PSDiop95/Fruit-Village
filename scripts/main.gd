class_name Main
extends Node
## Point d'entrée : écran titre ↔ partie. Le titre s'affiche sur le décor du
## marché (sans partie) ; « Jouer » instancie Game, « Menu » revient au titre.

const GAME_SCENE := "res://scenes/Game.tscn"

var title: TitleScreen
var game: Game
var village: VillageScreen
var _backdrop: Node3D
var curtain := UiJuice.Curtain.new()


func _ready() -> void:
	await ScreenFit.wait_until_portrait(get_window())
	ScreenFit.apply(get_window())
	add_child(curtain)
	Wallet.coins_changed.connect(_on_coins_changed)
	CloudSave.restored.connect(_on_cloud_restored, CONNECT_DEFERRED)
	if _needs_loading_screen():
		var loading := LoadingScreen.new()
		add_child(loading)
		loading.finished.connect(func() -> void:
			loading.queue_free()
			show_title(), CONNECT_ONE_SHOT)
	else:
		show_title()


## Écran de chargement au premier démarrage du jeu (pas en headless — tests —
## ni sous un script SceneTree d'outil — captures —, ni au retour au menu).
static var _loaded_once: bool = false


func _needs_loading_screen() -> bool:
	if _loaded_once or DisplayServer.get_name() == "headless" \
			or Engine.get_main_loop().get_script() != null:
		return false
	_loaded_once = true
	return true


## Pièces gagnées (fin de partie, Doubler, missions, cadeau, niveau) : son.
func _on_coins_changed(_coins: int, delta: int, reason: StringName) -> void:
	if delta <= 0 or reason == &"load":
		return
	var cfg: JuiceConfig = load("res://data/juice.tres")
	if cfg.sounds and cfg.sounds.coins:
		Audio.play_limited(&"coins", cfg.coins_max_per_second, cfg.sounds.coins, cfg.coins_volume_db)


func show_title() -> void:
	AdsManager.begin()
	IAP.begin()
	Social.begin()
	CloudSave.at_title = true
	CloudSave.autosync()
	_free_game()
	_free_village()
	_backdrop = _make_backdrop()
	add_child(_backdrop)
	title = TitleScreen.new()
	add_child(title)
	title.play_pressed.connect(_on_play_pressed, CONNECT_ONE_SHOT)
	title.challenge_pressed.connect(_on_challenge_pressed)
	title.order_pressed.connect(_on_order_pressed)
	title.rush_pressed.connect(_on_rush_pressed)
	title.village_pressed.connect(_on_village_pressed)
	curtain.reveal()
	# Musique dès l'écran titre ; la partie la reprend sans coupure.
	Audio.start_game_music(load("res://data/juice.tres"))
	Audio.set_tension(false)
	Audio.set_danger_filter(0.0)


## V2-4 : partie remplacée par la sauvegarde en ligne : titre reconstruit.
func _on_cloud_restored() -> void:
	if title == null:
		return
	_free_title()
	show_title()
	title.open_account(true)


## « Jouer » : rideau fermé PUIS construction de la partie (lourde sur
## téléphone) : l'attente passe pour la transition, pas pour un gel.
func _on_play_pressed() -> void:
	await curtain.cover()
	await get_tree().process_frame  # une image entièrement couverte à l'écran
	start_game()


## V2-1 : Défi du jour (graine commune du jour UTC, aucun power-up).
func start_challenge() -> void:
	if not Challenge.can_play():
		return
	start_game(Game.MODE_CHALLENGE)


func _on_challenge_pressed() -> void:
	if not Challenge.can_play():
		return
	await curtain.cover()
	await get_tree().process_frame
	start_challenge()


## V2-1 : Commande du marché `index` (déblocage séquentiel).
func start_order(index: int) -> void:
	if not Orders.can_play(index):
		return
	start_game(Game.MODE_ORDER, index)


func _on_order_pressed(index: int) -> void:
	if not Orders.can_play(index):
		return
	await curtain.cover()
	await get_tree().process_frame
	start_order(index)


## V2-2 : Rush du marché (contre la montre).
func start_rush() -> void:
	if Rush.is_unlocked():
		start_game(Game.MODE_RUSH)


func _on_rush_pressed() -> void:
	if not Rush.is_unlocked():
		return
	await curtain.cover()
	await get_tree().process_frame
	start_rush()


func _on_village_pressed() -> void:
	await curtain.cover()
	await get_tree().process_frame
	show_village()


## V2-2 : Mon Village. Remplace le titre (une seule scène 3D à la fois).
func show_village() -> void:
	CloudSave.at_title = false
	_free_title()
	_free_game()
	_free_village()
	village = VillageScreen.new()
	add_child(village)
	village.back_pressed.connect(_leave_village.bind(show_title))
	village.play_pressed.connect(_leave_village.bind(start_game))
	Audio.start_game_music(load("res://data/juice.tres"))
	Audio.set_tension(false)
	Audio.set_danger_filter(0.0)
	curtain.reveal()


func _leave_village(next: Callable) -> void:
	await curtain.cover()
	await get_tree().process_frame
	next.call()


func _free_village() -> void:
	if village:
		village.queue_free()
		village = null


func _free_title() -> void:
	if title:
		title.queue_free()
		title = null
	if _backdrop:
		_backdrop.queue_free()
		_backdrop = null


func start_game(mode: StringName = Game.MODE_CLASSIC, order_index: int = -1) -> void:
	CloudSave.at_title = false
	_free_title()
	_free_village()
	_free_game()
	var cfg: JuiceConfig = load("res://data/juice.tres")
	if cfg.sounds and cfg.sounds.play:
		Audio.play(cfg.sounds.play, cfg.play_volume_db)
	game = (load(GAME_SCENE) as PackedScene).instantiate()
	game.mode = mode
	if mode == Game.MODE_CHALLENGE:
		game.seed_value = Challenge.seed()
	elif mode == Game.MODE_ORDER:
		game.order = Orders.get_def(order_index)
		game.order_index = order_index
	game.order_requested.connect(func(i: int) -> void:
		if Orders.can_play(i):
			_free_and_start_order.call_deferred(i)
		else:
			show_title.call_deferred())
	game.restart_requested.connect(_replay, CONNECT_DEFERRED)
	game.menu_requested.connect(show_title, CONNECT_DEFERRED)
	game.village_requested.connect(show_village, CONNECT_DEFERRED)
	add_child(game)
	curtain.reveal()


## Rejouer : seul moment où un interstitiel peut passer (entre deux parties),
## si InterstitialPolicy l'autorise. La partie suivante démarre à sa fermeture.
func _free_and_start_order(index: int) -> void:
	if not AdsManager.try_interstitial(start_order.bind(index)):
		start_order(index)


func _replay() -> void:
	var next := start_game
	if game and game.is_challenge():
		next = start_challenge if Challenge.can_play() else show_title
	elif game and game.is_order():
		next = start_order.bind(game.order_index)
	elif game and game.is_rush():
		next = start_rush
	if not AdsManager.try_interstitial(next):
		next.call()


func _free_game() -> void:
	get_tree().paused = false
	if game:
		game.queue_free()
		game = null


## Décor du titre : marché + panier vide, caméra du jeu.
func _make_backdrop() -> Node3D:
	var root := Node3D.new()
	root.name = "TitleBackdrop"
	var cfg: GameConfig = load("res://data/game_config.tres")
	var market := MarketScene.new()
	root.add_child(market)
	var vc: VisualConfig = load("res://data/visual.tres")
	# Même qualité qu'en partie (détection auto ou réglage joueur).
	var q := VisualQuality.resolve(int(SaveManager.get_setting(&"quality")))
	FruitModels.set_quality(q)
	VisualQuality.apply_viewport(get_viewport(), q, vc)
	market.setup(vc, cfg)
	market.follow_ambiance_setting()
	# La mascotte attend sur le cadre et salue à l'arrivée.
	var mascot := Mascot.create(load("res://data/visual.tres"), load("res://data/juice.tres"))
	if mascot:
		root.add_child(mascot)
		# Méthode liée (pas de lambda) : déconnectée si la mascotte est libérée.
		get_tree().create_timer(0.6).timeout.connect(mascot.react.bind(Mascot.Mood.CHEER, 1.0))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = cfg.basket_inner_width + cfg.wall_thickness * 2.0 + cfg.camera_side_margin
	cam.position = Vector3(0, Game.camera_y(cfg, get_viewport()), 20)
	root.add_child(cam)
	cam.current = true
	return root
