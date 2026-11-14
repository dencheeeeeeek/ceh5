extends PanelContainer

@export var target_panel: PanelContainer
var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")

var translate_cmd = {
	"Vpered": "Вперед", "Up": "Вверх", "Down": "Вниз", 
	"Left": "Влево", "Right": "Вправо", "Grab": "Взять", "Wait": "Ждать"
}

signal command_added_to_active_robot(cmd_name: String)

func _ready():
	var button_names = ["Vpered", "Up", "Down", "Left", "Right", "Grab", "Wait"] 
	for b_name in button_names:
		var btn = find_child(b_name, true, false)
		if btn and btn is Button:
			btn.pressed.connect(func(): command_added_to_active_robot.emit(b_name))

func draw_robot_commands(commands_array: Array):
	if not target_panel: return
	target_panel.draw_commands(commands_array, translate_cmd, custom_font)

func clear_screen():
	if target_panel:
		target_panel.clear_list()
