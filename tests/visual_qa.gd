extends Node
## Renders the key screens at desktop and portrait sizes and writes PNGs to
## user://qa/. Read-only with respect to the save file: Save.test_mode blocks
## writes and the live data is restored afterwards.

const OUT := "user://qa"

var _menu: MainMenu
var _game: GameScreen


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var snapshot: Dictionary = Save.data.duplicate(true)
	Save.test_mode = true
	await _menu_shots()
	await _game_shots()
	Save.data = snapshot
	Save.test_mode = false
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
	OS.low_processor_usage_mode = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("shot skipped (no image): ", name)
		return
	img.save_png("%s/%s.png" % [OUT, name])
	print("shot: ", name, " ", img.get_size())


func _open_menu() -> void:
	Save.data["name_confirmed"] = true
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
	Save.data["settings"]["muted"] = false
	Snd.set_muted(false)
	_menu._toggle_mute()
	await get_tree().process_frame
	await _shot("menu_muted_1280")
	_menu._toggle_mute()
	await get_tree().process_frame
	Dialogs.profile(_menu)
	await get_tree().process_frame
	await _shot("profile_1280")
	await _clear_overlays()
	Dialogs.leaderboard(_menu)
	await get_tree().process_frame
	await _shot("leaderboard_1280")
	await _clear_overlays()
	Dialogs.settings(_menu, func(): pass)
	await get_tree().process_frame
	await _shot("settings_1280")
	await _clear_overlays()
	Dialogs.about_us(_menu)
	await get_tree().process_frame
	await _shot("about_1280")
	await _clear_overlays()
	Dialogs.permanent_upgrades(_menu, null, Callable(), true)
	await get_tree().process_frame
	await _shot("permanent_1280")
	await _clear_overlays()
	await _close_menu()

	Save.unlock_endless()
	await _open_menu()
	await _shot("menu_endless_1280")
	await _close_menu()
	Save.data["endless_unlocked"] = false

	await _resize(390, 844)
	await _open_menu()
	await _shot("menu_390")
	Dialogs.permanent_upgrades(_menu, null, Callable(), true)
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


func _cards() -> CardPanel:
	_game.hud.show_cards(1, func(): pass)
	await get_tree().process_frame
	await get_tree().process_frame
	for c in _game.hud.overlays.get_children():
		if c is CardPanel:
			return c
	return null


func _game_shots() -> void:
	# First capture the opening delivery cutscene, then fresh Day-1 HUD + tutorial
	Save.data = Save.defaults()
	await _resize(1280, 720)
	_game = GameScreen.new()
	add_child(_game)
	await get_tree().process_frame
	if _game.intro_playing and _game.cutscene != null:
		_game.cutscene.set_process(false)
		_game.cutscene._process(3.95)
		_game._process(0.01)
		await get_tree().process_frame
		await _shot("cutscene_1280")
		_game.cutscene.finish_now()
		await get_tree().create_timer(1.05).timeout
	_game.set_process(false)
	await get_tree().process_frame
	await _shot("fresh_hud_1280")
	_game._start_tutorial("intro_upgrade")
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot("fresh_intro_1280")
	_game._end_tutorial()

	await _resize(390, 844)
	_game.hud.sync()
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	await _shot("fresh_hud_390")
	_game._start_tutorial("intro_upgrade")
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot("fresh_intro_390")
	_game._end_tutorial()
	await _resize(844, 390)
	_game.hud.sync()
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	await _shot("fresh_hud_landscape")
	_game.queue_free()
	await get_tree().process_frame

	for k in ["defense", "thorns_regen", "hit_charge", "crit", "utility", "emp"]:
		Save.unlock(k)
	Save.mark_intro_seen()
	await _resize(1280, 720)
	_game = GameScreen.new()
	add_child(_game)
	_game.set_process(false)
	await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	await _shot("hud_1280")

	var cp: CardPanel = await _cards()
	await _shot("cards_1280")
	if cp != null and cp.offered.size() > 0:
		cp._pick(str(cp.offered[0]))
		await get_tree().create_timer(0.35).timeout
		await _shot("card_flight_1280")
		await get_tree().create_timer(1.4).timeout
	_game.hud.close_overlays()
	await get_tree().process_frame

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
	cp = await _cards()
	await _shot("cards_390")
	if cp != null and cp.offered.size() > 0:
		cp._pick(str(cp.offered[0]))
		await get_tree().create_timer(1.6).timeout
	_game.hud.close_overlays()
	await get_tree().process_frame
	_game.pause_game()
	await get_tree().process_frame
	await _shot("pause_390")
	_game.resume()
	_game.hud.show_game_over()
	await get_tree().process_frame
	await _shot("gameover_390")
	_game.hud.close_overlays()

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

	await _resize(1600, 900)
	await get_tree().process_frame
	_game.hud.sync()
	await get_tree().create_timer(0.2).timeout
	await _shot("hud_1600")
	_game.queue_free()
	await get_tree().process_frame
