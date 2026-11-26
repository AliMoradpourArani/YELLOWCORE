extends Node
class_name Main
## Root flow controller: swaps between the menu and a gameplay session.

var menu: MainMenu = null
var game: GameScreen = null


func _ready() -> void:
	# First-time players start directly in gameplay (no menu wall before experiencing
	# the core loop); subsequent sessions open on the main menu after their first run.
	if Save != null and not Save.is_first_run_done():
		_start_game()
	else:
		show_menu()


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	menu = null
	game = null


func show_menu() -> void:
	_clear()
	menu = MainMenu.new()
	add_child(menu)
	menu.start_game.connect(_start_game)
	menu.reset_to_intro.connect(func(): _start_game(false))


func _start_game(endless := false) -> void:
	_clear()
	game = GameScreen.new()
	add_child(game)
	game.exit_to_menu.connect(show_menu)
	if endless and not game.intro_playing:
		game.start_endless()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if Save != null:
			Save.save_game()
