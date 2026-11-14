extends Control

@onready var palette = find_child("ComandContainer", true, false)
@onready var panel_knopki = find_child("PanelKnopki", true, false)
@onready var list_panel = find_child("CommandListPanel", true, false)
@onready var grid = find_child("GridContainer", true, false)
@onready var entities_layer = find_child("EntitiesLayer", true, false)

var robots_data = {}
var active_robot_id = 1

var sprite_red: Sprite2D
var sprite_green: Sprite2D
var sprite_yellow1: Sprite2D
var sprite_yellow2: Sprite2D
var sprite_stanok: Sprite2D

var positions = {
	"red": 10, "stanok": 17, "green": 3, "yellow1": 14, "yellow2": 21
}

var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")
var translate_cmd = {
	"Vpered": "Вперед", "Up": "Вверх", "Down": "Вниз", 
	"Left": "Влево", "Right": "Вправо", "Grab": "Взять", "Wait": "Ждать"
}

func _ready():
	# Инициализация данных
	robots_data[1] = {"name": "Изготовитель (Red)", "commands": []}
	robots_data[2] = {"name": "Перевозчик (Green)", "commands": []}
	
	# Связь UI
	if palette:
		palette.command_added_to_active_robot.connect(_on_command_added)
	if list_panel:
		list_panel.command_deleted.connect(_on_command_deleted)
		list_panel.commands_swapped.connect(_on_commands_swapped)
	
	# Подключение кнопок
	if panel_knopki:
		var btn_one = panel_knopki.find_child("ButtonOne", true, false)
		if btn_one: btn_one.pressed.connect(func(): switch_robot(1))
		
		var btn_two = panel_knopki.find_child("ButtonTwo", true, false)
		if btn_two: btn_two.pressed.connect(func(): switch_robot(2))
		
		var btn_sbros = panel_knopki.find_child("ButtonSbros", true, false)
		if btn_sbros: btn_sbros.pressed.connect(_on_reset_pressed)
	
	# Кнопка ПУСК
	var btn_start = find_child("ButtonStart", true, false) 
	if btn_start: 
		btn_start.pressed.connect(_on_start_pressed)
	
	update_ui()
	setup_sprites()

func switch_robot(robot_id: int):
	active_robot_id = robot_id
	update_ui()

func _on_command_added(cmd_name: String):
	robots_data[active_robot_id]["commands"].append(cmd_name)
	update_ui()

func _on_command_deleted(index: int):
	robots_data[active_robot_id]["commands"].remove_at(index)
	update_ui()

func _on_commands_swapped(from_idx: int, to_idx: int):
	var cmds = robots_data[active_robot_id]["commands"]
	var temp = cmds[from_idx]
	cmds[from_idx] = cmds[to_idx]
	cmds[to_idx] = temp
	update_ui()

func _on_reset_pressed():
	robots_data[active_robot_id]["commands"].clear()
	update_ui()

func update_ui():
	if list_panel:
		var cmds = robots_data[active_robot_id]["commands"]
		list_panel.draw_commands(cmds, translate_cmd, custom_font)

# ==========================================
# СПАВН РОБОТОВ
# ==========================================
func setup_sprites():
	if not entities_layer: return
	
	var tex_red = load("res://icons/red.png")
	var tex_green = load("res://icons/green.png")
	var tex_yellow = load("res://icons/yellow.png")
	var tex_stanok = load("res://icons/stanok.png")
	
	sprite_red = Sprite2D.new(); sprite_red.texture = tex_red; entities_layer.add_child(sprite_red)
	sprite_green = Sprite2D.new(); sprite_green.texture = tex_green; entities_layer.add_child(sprite_green)
	sprite_yellow1 = Sprite2D.new(); sprite_yellow1.texture = tex_yellow; entities_layer.add_child(sprite_yellow1)
	sprite_yellow2 = Sprite2D.new(); sprite_yellow2.texture = tex_yellow; entities_layer.add_child(sprite_yellow2)
	sprite_stanok = Sprite2D.new(); sprite_stanok.texture = tex_stanok; entities_layer.add_child(sprite_stanok)
	
	var scale_factor = 0.5 
	sprite_red.scale = Vector2(scale_factor, scale_factor)
	sprite_green.scale = Vector2(scale_factor, scale_factor)
	sprite_yellow1.scale = Vector2(scale_factor, scale_factor)
	sprite_yellow2.scale = Vector2(scale_factor, scale_factor)
	sprite_stanok.scale = Vector2(scale_factor, scale_factor)
	
	move_entity_to_cell(sprite_red, positions["red"])
	move_entity_to_cell(sprite_green, positions["green"])
	move_entity_to_cell(sprite_yellow1, positions["yellow1"])
	move_entity_to_cell(sprite_yellow2, positions["yellow2"])
	move_entity_to_cell(sprite_stanok, positions["stanok"])

func move_entity_to_cell(entity: Node2D, cell_index: int):
	if not grid: return
	if cell_index < 0 or cell_index >= grid.get_child_count(): return
	var cell = grid.get_child(cell_index)
	var cell_rect = cell.get_global_rect()
	entity.global_position = cell_rect.position + (cell_rect.size / 2)

# ==========================================
# СИМУЛЯЦИЯ (ТАКТЫ)
# ==========================================
func _on_start_pressed():
	print("--- ПУСК ---")
	positions["green"] = 3
	move_entity_to_cell(sprite_green, positions["green"])
	
	var commands = robots_data[2]["commands"]
	var current_tick = 0
	
	while current_tick < commands.size() and current_tick < 30:
		var cmd = commands[current_tick]
		move_guards(current_tick)
		execute_green_command(cmd)
		await get_tree().create_timer(0.5).timeout
		current_tick += 1
	print("--- КОНЕЦ ---")

func execute_green_command(cmd: String):
	var current_idx = positions["green"]
	var new_idx = current_idx
	
	match cmd:
		"Up": new_idx = current_idx - 7
		"Down": new_idx = current_idx + 7
		"Left": new_idx = current_idx - 1
		"Right": new_idx = current_idx + 1
		
	if new_idx >= 0 and new_idx < 28:
		positions["green"] = new_idx
		move_entity_to_cell(sprite_green, positions["green"])

func move_guards(tick: int):
	# Желтый 1
	var y1_idx = positions["yellow1"]
	if tick % 4 == 0: y1_idx = 14
	elif tick % 4 == 1: y1_idx = 21
	elif tick % 4 == 2: y1_idx = 28
	elif tick % 4 == 3: y1_idx = 21
	positions["yellow1"] = y1_idx
	move_entity_to_cell(sprite_yellow1, positions["yellow1"])
	
	# Желтый 2
	var y2_idx = positions["yellow2"]
	if tick % 2 == 0: y2_idx = 23
	else: y2_idx = 24
	positions["yellow2"] = y2_idx
	move_entity_to_cell(sprite_yellow2, positions["yellow2"])
