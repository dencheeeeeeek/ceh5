extends PanelContainer

@export var target_panel: PanelContainer
var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")

# Добавили Make
var translate_cmd = {
	"Vpered": "Вперед", "Up": "Вверх", "Down": "Вниз", 
	"Left": "Влево", "Right": "Вправо", "Grab": "Взять", "Wait": "Ждать",
	"Make": "Изготовить"
}

signal command_added_to_active_robot(cmd_name: String)

var buttons_dict = {} # Сюда сохраним ссылки на все кнопки

func _ready():
	var green_buttons = ["Vpered", "Up", "Down", "Left", "Right", "Grab", "Wait"]
	
	# Ищем кнопки зеленого
	for b_name in green_buttons:
		var btn = find_child(b_name, true, false)
		if btn and btn is Button:
			buttons_dict[b_name] = btn
			btn.pressed.connect(func(): command_added_to_active_robot.emit(b_name))
			
	# Ищем или создаем кнопку Make
	var make_btn = find_child("Make", true, false)
	if not make_btn:
		# Если кнопки нет на сцене, создаем её программно
		make_btn = Button.new()
		make_btn.name = "Make"
		make_btn.text = translate_cmd["Make"]
		make_btn.custom_minimum_size = Vector2(100, 60)
		
		# Ищем родителя любой существующей кнопки и кидаем туда
		if buttons_dict.size() > 0:
			var parent = buttons_dict["Wait"].get_parent()
			parent.add_child(make_btn)
	
	# Подключаем Make
	if make_btn and make_btn is Button:
		buttons_dict["Make"] = make_btn
		make_btn.pressed.connect(func(): command_added_to_active_robot.emit("Make"))

# Функция для переключения набора кнопок в зависимости от робота
func set_active_robot(robot_id: int):
	if robot_id == 1: # Зеленый
		for key in buttons_dict.keys():
			buttons_dict[key].visible = (key != "Make") # Скрываем Make
	elif robot_id == 2: # Красный
		for key in buttons_dict.keys():
			# Показываем ТОЛЬКО Wait и Make
			buttons_dict[key].visible = (key == "Wait" or key == "Make")

func draw_robot_commands(commands_array: Array):
	if not target_panel: return
	target_panel.draw_commands(commands_array, translate_cmd, custom_font)

func clear_screen():
	if target_panel:
		target_panel.clear_list()
