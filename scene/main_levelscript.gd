extends Control

const COLOR_EARNED = Color("#4D6FC4")
const COLOR_EMPTY = Color("#333333")

func _ready():
	load_levels_data()

func load_levels_data():
	if not FileAccess.file_exists("res://levels.json"):
		print("Ошибка: levels.json не найден!")
		return
		
	var file = FileAccess.open("res://levels.json", FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	
	if data == null:
		print("Ошибка в JSON!")
		return
		
	for level_data in data["levels"]:
		# Округляем ID до целого числа (1, 2, 3...)
		var level_id = int(level_data["id"]) 
		var stars_earned = int(level_data["stars_earned"])
		
		# Твой новый формат: ZvzdContainer1, ZvzdContainer2 и т.д.
		var star_container = get_node_or_null("ZvzdContainer" + str(level_id))
		
		if star_container:
			var hbox = star_container.get_node_or_null("HBoxContainer")
			if hbox:
				# Проходим по всем звездам в контейнере (индексы 0, 1, 2)
				for i in range(min(3, hbox.get_child_count())):
					var star_root = hbox.get_child(i) # Это узел "Zvezda"
					
					# Ищем картинку внутри "Zvezda" (TextureRect)
					var texture = star_root.find_child("*", true, false)
					
					if texture and texture is TextureRect:
						if i < stars_earned:
							texture.modulate = COLOR_EARNED
						else:
							texture.modulate = COLOR_EMPTY
		else:
			print("Не найден контейнер: ZvzdContainer", level_id)


func _on_button_level_1_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level1.tscn") # Replace with function body.


func _on_button_level_2_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level2.tscn")# Replace with function body.


func _on_button_level_3_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level3.tscn") # Replace with function body.
	


func _on_button_level_4_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level4.tscn") # Replace with function body.


func _on_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/mainScene.tscn") # Replace with function body.
