extends Node
class_name Main
## Root flow controller: swaps between the menu and a gameplay session.

var menu: MainMenu = null
var game: GameScreen = null


func _ready() -> void:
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


func _start_game() -> void:
	_clear()
	game = GameScreen.new()
	add_child(game)
	game.exit_to_menu.connect(show_menu)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if Save != null:
			Save.save_game()
