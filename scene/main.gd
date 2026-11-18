extends Control

@export_file("*.tscn") var scene_path_1: String = "res://scene/mainLevel.tscn"

@onready var button_1: Button = $ButtonGame
@onready var button_2: Button = $ButtonExit


func _input(event: InputEvent):
	var pos = Vector2.ZERO
	
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	else:
		return

	if button_1.get_global_rect().has_point(pos):
		get_viewport().set_input_as_handled()
		change_scene(scene_path_1)
	elif button_2.get_global_rect().has_point(pos):
		get_viewport().set_input_as_handled()
		quit_game()

func change_scene(path: String):
	if path != "" and ResourceLoader.exists(path):
		get_tree().change_scene_to_file(path)
	else:
		print("Ошибка: Сцена не найдена по пути: ", path)

func quit_game():
	get_tree().quit()
