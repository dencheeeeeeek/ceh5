extends PanelContainer

@export var target_panel: PanelContainer
var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")

# --- НАСТРОЙКА ШРИФТА ДЛЯ КНОПОК ---
var btn_font = load("res://fonts/Unbounded/static/Unbounded-Bold.ttf") # Впиши свой путь, если нужно другой
var btn_font_size = 20 # Размер шрифта на кнопках

var translate_cmd = {
	"Vpered": "Вперед", "Up": "Вверх", "Down": "Вниз", 
	"Left": "Влево", "Right": "Вправо", "Grab": "Взять", "Wait": "Ждать",
	"Make": "Изготовить"
}

signal command_added_to_active_robot(cmd_name: String)

var buttons_dict = {}

func _ready():
	var wait_btn = find_child("Wait", true, false)
	var btn_parent = wait_btn.get_parent() if wait_btn else self
	
	if btn_parent is BoxContainer:
		btn_parent.add_theme_constant_override("separation", 15)
	
	var green_buttons = ["Vpered", "Up", "Down", "Left", "Right", "Grab", "Wait"]
	
	for b_name in green_buttons:
		var btn = find_child(b_name, true, false)
		if btn and btn is Button:
			buttons_dict[b_name] = btn
			btn.pressed.connect(func(): command_added_to_active_robot.emit(b_name))
			_apply_font_to_button(btn) # Применяем шрифт
			
	var make_btn = find_child("Make", true, false)
	if not make_btn:
		make_btn = Button.new()
		make_btn.name = "Make"
		make_btn.custom_minimum_size = Vector2(120, 60)
		make_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		make_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn_parent.add_child(make_btn)
	
	if make_btn and make_btn is Button:
		buttons_dict["Make"] = make_btn
		make_btn.pressed.connect(func(): command_added_to_active_robot.emit("Make"))
		_apply_font_to_button(make_btn)

# Функция применения шрифта
func _apply_font_to_button(btn: Button):
	if btn_font:
		btn.add_theme_font_override("font", btn_font)
		btn.add_theme_font_size_override("font_size", btn_font_size)

func set_active_robot(robot_id: int):
	if robot_id == 1:
		_restore_wait_button()
		for key in buttons_dict.keys():
			var btn = buttons_dict[key]
			btn.visible = (key != "Make")
			if btn.visible:
				btn.text = translate_cmd.get(key, key)
				btn.custom_minimum_size = Vector2(100, 60)
				_apply_font_to_button(btn) # Обновляем шрифт на всякий случай
	elif robot_id == 2:
		var wait_btn = buttons_dict.get("Wait")
		var make_btn = buttons_dict.get("Make")
		if wait_btn and make_btn:
			for key in buttons_dict.keys():
				var btn = buttons_dict[key]
				if key == "Wait":
					btn.visible = true
					btn.text = translate_cmd["Make"]
					btn.custom_minimum_size = Vector2(150, 60)
					_apply_font_to_button(btn)
					for conn in btn.pressed.get_connections():
						btn.pressed.disconnect(conn["callable"])
					btn.pressed.connect(_emit_make)
				else:
					btn.visible = false

func _emit_make():
	command_added_to_active_robot.emit("Make")

func _restore_wait_button():
	var wait_btn = buttons_dict.get("Wait")
	if wait_btn:
		for conn in wait_btn.pressed.get_connections():
			wait_btn.pressed.disconnect(conn["callable"])
		wait_btn.pressed.connect(func(): command_added_to_active_robot.emit("Wait"))
		_apply_font_to_button(wait_btn)

func draw_robot_commands(commands_array: Array):
	if not target_panel: return
	target_panel.draw_commands(commands_array, translate_cmd, custom_font)

func clear_screen():
	if target_panel:
		target_panel.clear_list()
