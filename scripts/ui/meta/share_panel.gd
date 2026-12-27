class_name SharePanel
extends MetaModal
## V2-6 : aperçu de l'image de la partie, « Partager l'image », et « Partager
## le clip » quand un Moment Baobab a été filmé.

const PREVIEW_H := 780.0

var game: Game
var moment: String
var image: Image
var image_button: Button
var clip_button: Button
var status: Label
var _preview: TextureRect


func _init(p_game: Game, p_moment: String) -> void:
	super("SHARE_TITLE", 880.0)
	game = p_game
	moment = p_moment


func _ready() -> void:
	super()
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(0, minf(PREVIEW_H, get_viewport_rect().size.y - 1000.0))
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.add_child(_preview)
	image_button = MetaUi.button("SHARE_IMAGE", &"ButtonGreen", Vector2(620, 128), share_image, 50)
	image_button.disabled = true
	body.add_child(image_button)
	clip_button = MetaUi.button("SHARE_CLIP", &"ButtonOrange", Vector2(620, 128), share_clip, 50)
	body.add_child(clip_button)
	status = MetaUi.tlabel("%s", [""], 34, UiTheme.INK_SOFT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.visible = false
	body.add_child(status)
	UiJuice.bounce_all(body)
	if game.clip:
		game.clip.changed.connect(_refresh_clip)
	_refresh_clip()
	image = await SharePicture.of_game(game, moment, self)
	_preview.texture = ImageTexture.create_from_image(image)
	image_button.disabled = false


func _refresh_clip() -> void:
	var c := game.clip
	var s: ClipRecorder.State = c.state if c else ClipRecorder.State.IDLE
	clip_button.visible = s in [ClipRecorder.State.RECORDING, ClipRecorder.State.ENCODING, ClipRecorder.State.READY]
	clip_button.disabled = s != ClipRecorder.State.READY
	Loc.set_text(clip_button, "SHARE_CLIP" if s == ClipRecorder.State.READY else "SHARE_CLIP_WAIT")


func share_image() -> void:
	if image:
		_show(ShareService.share_image(image, ShareText.message(moment, game.score),
			"fruit_village", "game_" + moment.to_lower()))


func share_clip() -> void:
	if game.clip and game.clip.has_clip():
		_show(ShareService.share_file(game.clip.path(), "video/mp4",
			ShareText.message("BAOBAB", game.score), "clip"))


func _show(result: StringName) -> void:
	var key := ShareService.status_key(result)
	status.visible = key != ""
	if key != "":
		Loc.set_text(status, key)
