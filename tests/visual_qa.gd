extends Node
## Renders the key screens at desktop and portrait sizes and writes PNGs to
## user://qa/. Read-only with respect to the save file.

const OUT := "user://qa"

var _menu: MainMenu
var _game: GameScreen


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _menu_shots()
	await _game_shots()
	for p in Snd._players:
		p.stop()
		p.stream = null
	await get_tree().process_frame
	get_tree().quit(0)


func _resize(w: int, h: int) -> void:
	get_window().size = Vector2i(w, h)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, name])
	print("shot: ", name, " ", img.get_size())


func _open_menu() -> void:
	_menu = MainMenu.new()
	add_child(_menu)
	await get_tree().process_frame
	await get_tree().process_frame


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
		await get_tree().process_frame


func _clear_overlays() -> void:
	for c in _menu.get_children():
		if c.has_meta("overlay"):
			c.queue_free()
	await get_tree().process_frame


func _menu_shots() -> void:
	await _resize(1280, 720)
	await _open_menu()
	await _shot("menu_1280")
	_menu._sound_popup.visible = true
	await _shot("menu_sound_1280")
	_menu._sound_popup.visible = false
	Dialogs.profile(_menu)
	await get_tree().process_frame
	await _shot("profile_1280")
	await _clear_overlays()
	Dialogs.leaderboard(_menu)
	await get_tree().process_frame
	await _shot("leaderboard_1280")
	await _clear_overlays()
	Dialogs.permanent_upgrades(_menu)
	await get_tree().process_frame
	await _shot("permanent_1280")
	await _clear_overlays()
	await _close_menu()

	await _resize(390, 844)
	await _open_menu()
	await _shot("menu_390")
	Dialogs.permanent_upgrades(_menu)
	await get_tree().process_frame
	await _shot("permanent_390")
	await _clear_overlays()
	Dialogs.profile(_menu)
	await get_tree().process_frame
	await _shot("profile_390")
	await _clear_overlays()
	await _close_menu()

	await _resize(430, 932)
	await _open_menu()
	await _shot("menu_430")
	await _close_menu()

	await _resize(960, 620)
	await _open_menu()
	await _shot("menu_960")
	await _close_menu()

	await _resize(1600, 900)
	await _open_menu()
	await _shot("menu_1600")
	await _close_menu()


func _game_shots() -> void:
	await _resize(1280, 720)
	_game = GameScreen.new()
	add_child(_game)
	_game.set_process(false)
	await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	await _shot("hud_1280")
	_game.pause_game()
	await get_tree().process_frame
	await _shot("pause_1280")
	_game.resume()
	_game.hud.show_game_over()
	await get_tree().process_frame
	await _shot("gameover_1280")
	_game.hud.close_overlays()

	await _resize(390, 844)
	await get_tree().process_frame
	_game.hud.sync()
	await get_tree().create_timer(0.2).timeout
	await _shot("hud_390")
	_game.pause_game()
	await get_tree().process_frame
	await _shot("pause_390")
	_game.resume()

	await _resize(430, 932)
	await get_tree().process_frame
	_game.hud.sync()
	await get_tree().create_timer(0.2).timeout
	await _shot("hud_430")

	await _resize(960, 620)
	await get_tree().process_frame
	_game.hud.sync()
	await get_tree().create_timer(0.2).timeout
	await _shot("hud_960")
