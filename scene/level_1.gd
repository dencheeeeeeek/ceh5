extends Control

# --- ССЫЛКИ НА УЗЛЫ ---
@onready var palette = find_child("ComandContainer", true, false)
@onready var panel_knopki = find_child("PanelKnopki", true, false)
@onready var list_panel = find_child("CommandListPanel", true, false)
@onready var grid = find_child("GridContainer", true, false)
@onready var entities_layer = find_child("EntitiesLayer", true, false)

# --- ДАННЫЕ ---
var robots_data = {}
var active_robot_id = 1

# --- СУЩНОСТИ ---
var sprite_red: Sprite2D
var sprite_green: Sprite2D
var sprite_yellow1: Sprite2D
var sprite_yellow2: Sprite2D
var sprite_stanok: Sprite2D

# --- МАРКЕРЫ ---
var target_marker: Sprite2D
var target_border: Sprite2D
var stanok_border: Sprite2D
var target_label: Label

# --- ПОЗИЦИИ И СЕТКА (7 колонок, 4 строки) ---
const GRID_SIZE = 28
const COLS = 7
const CELL_SIZE = 100.0

var start_positions = {
	"red": 10,
	"stanok": 17,
	"green": 3,
	"yellow1": 7,
	"yellow2": 21,
	"target": 24
}
var positions = {}

# --- ПАТРУЛИ ---
var patrol_y1 = [7, 8, 9, 10, 11, 12, 13, 12, 11, 10, 9, 8] 
var patrol_y2 = [21, 22, 23, 24, 25, 26, 27, 26, 25, 24, 23, 22]

# --- ШРИФТЫ ---
var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")
var translate_cmd = {
	"Vpered": "Вперед", "Up": "Вверх", "Down": "Вниз", 
	"Left": "Влево", "Right": "Вправо", "Grab": "Взять", "Wait": "Ждать",
	"Make": "Изготовить"
}

# --- СИМУЛЯЦИЯ ---
var stanok_has_detail: bool = false
var has_grabbed: bool = false

func _ready():
	if not grid: return
	assert(grid.get_child_count() == GRID_SIZE, "Сетка должна содержать ровно 28 клеток!")
	
	if entities_layer is Control:
		push_error("ВНИМАНИЕ: entities_layer должен быть Node2D, иначе позиционирование спрайтов сломается!")
		
	print("Размер клетки: ", grid.get_child(0).get_global_rect().size)
	print("Целевая клетка: ", start_positions["target"], " (row=", start_positions["target"] / COLS, ", col=", start_positions["target"] % COLS, ")")

	for key in start_positions.keys():
		if key != "target" and start_positions[key] == start_positions["target"]:
			push_error("ОШИБКА: Цель совпадает со стартом " + key)
	
	robots_data[1] = {"name": "Перевозчик (Green)", "commands": []}
	robots_data[2] = {"name": "Рабочий (Red)", "commands": []}
	
	# UI
	if palette:
		palette.command_added_to_active_robot.connect(_on_command_added)
	if list_panel:
		list_panel.command_deleted.connect(_on_command_deleted)
		list_panel.commands_swapped.connect(_on_commands_swapped)
	
	if panel_knopki:
		var btn_one = panel_knopki.find_child("ButtonOne", true, false)
		if btn_one: btn_one.pressed.connect(func(): switch_robot(1))
		var btn_two = panel_knopki.find_child("ButtonTwo", true, false)
		if btn_two: btn_two.pressed.connect(func(): switch_robot(2))
		var btn_sbros = panel_knopki.find_child("ButtonSbros", true, false)
		if btn_sbros: btn_sbros.pressed.connect(_on_reset_pressed)
	
	var btn_start = find_child("ButtonStart", true, false) 
	if btn_start: btn_start.pressed.connect(_on_start_pressed)
	
	if entities_layer: entities_layer.z_index = 10
		
	switch_robot(1)
	setup_sprites()
	
	# --- БАГ 1: ОТЛОЖЕННАЯ РАССТАНОВКА ---
	# Ждем, пока GridContainer посчитает layout (2 кадра для надежности)
	await get_tree().process_frame
	await get_tree().process_frame
	
	reset_positions()
	
	if grid and not grid.resized.is_connected(_on_grid_resized):
		grid.resized.connect(_on_grid_resized)

	# Подсказка при старте
	_show_ui_message("Задача: изготовить деталь (красный),\nзабрать её (зелёный на клетке станка)\nи привезти в красную клетку", Color.WHITE, 4.0)

func _on_grid_resized():
	if positions.size() > 0:
		_update_sprites_visual()

func switch_robot(robot_id: int):
	active_robot_id = robot_id
	update_ui()
	if palette:
		palette.set_active_robot(robot_id)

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
	reset_positions()
	update_ui()

func update_ui():
	if list_panel:
		var cmds = robots_data[active_robot_id]["commands"]
		list_panel.draw_commands(cmds, translate_cmd, custom_font)

# ==========================================
# ГЕНЕРАЦИЯ ТЕКСТУР
# ==========================================
func _make_solid_texture(size: int, color: Color) -> ImageTexture:
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)

func _make_border_texture(size: int, thickness: int, color: Color) -> ImageTexture:
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in range(size):
		for y in range(size):
			if x < thickness or x >= size - thickness or y < thickness or y >= size - thickness:
				img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)

# ==========================================
# СПАВН И ПОЗИЦИОНИРОВАНИЕ
# ==========================================
func setup_sprites():
	var tex_red = load("res://icons/red.png")
	var tex_green = load("res://icons/green.png")
	var tex_yellow = load("res://icons/yellow.png")
	var tex_stanok = load("res://icons/stanok.png")
	
	if tex_stanok == null:
		tex_stanok = _make_solid_texture(100, Color(0.5, 0.5, 0.5))
	
	sprite_red = Sprite2D.new(); sprite_red.texture = tex_red; entities_layer.add_child(sprite_red)
	sprite_green = Sprite2D.new(); sprite_green.texture = tex_green; entities_layer.add_child(sprite_green)
	sprite_yellow1 = Sprite2D.new(); sprite_yellow1.texture = tex_yellow; entities_layer.add_child(sprite_yellow1)
	sprite_yellow2 = Sprite2D.new(); sprite_yellow2.texture = tex_yellow; entities_layer.add_child(sprite_yellow2)
	sprite_stanok = Sprite2D.new(); sprite_stanok.texture = tex_stanok; entities_layer.add_child(sprite_stanok)
	
	stanok_border = Sprite2D.new()
	stanok_border.texture = _make_border_texture(100, 3, Color(0.5, 0.5, 1.0, 0.6))
	stanok_border.z_index = -1
	entities_layer.add_child(stanok_border)
	
	target_marker = Sprite2D.new()
	target_marker.texture = _make_solid_texture(100, Color(1, 0, 0, 0.35))
	target_marker.z_index = -1
	entities_layer.add_child(target_marker)
	
	target_border = Sprite2D.new()
	target_border.texture = _make_border_texture(100, 4, Color(1, 0, 0, 0.9))
	target_border.z_index = -1
	entities_layer.add_child(target_border)
	
	# Оставляем только подпись ЦЕЛЬ, станок без текста (Баг 2)
	target_label = Label.new()
	target_label.text = "ЦЕЛЬ"
	target_label.add_theme_font_override("font", custom_font)
	target_label.add_theme_font_size_override("font_size", 14)
	target_label.add_theme_color_override("font_color", Color.RED)
	target_label.position = Vector2(-30, -60)
	target_label.custom_minimum_size = Vector2(60, 20)
	target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_marker.add_child(target_label)
	
	_scale_to_100(sprite_red, tex_red)
	_scale_to_100(sprite_green, tex_green)
	_scale_to_100(sprite_yellow1, tex_yellow)
	_scale_to_100(sprite_yellow2, tex_yellow)
	_scale_to_100(sprite_stanok, tex_stanok)
	
	# Первичная расстановка (может упасть в 0,0, но затем _ready пересчитает)
	reset_positions()

func _scale_to_100(sprite: Sprite2D, tex: Texture2D):
	if tex:
		sprite.scale = Vector2(CELL_SIZE / tex.get_width(), CELL_SIZE / tex.get_height())

func reset_positions():
	positions = start_positions.duplicate()
	stanok_has_detail = false
	has_grabbed = false
	_update_sprites_visual()
	_update_stanok_visual()

func _update_sprites_visual():
	move_entity_to_cell(sprite_red, positions["red"])
	move_entity_to_cell(sprite_green, positions["green"])
	move_entity_to_cell(sprite_yellow1, positions["yellow1"])
	move_entity_to_cell(sprite_yellow2, positions["yellow2"])
	move_entity_to_cell(sprite_stanok, positions["stanok"])
	
	move_entity_to_cell(stanok_border, positions["stanok"])
	move_entity_to_cell(target_marker, start_positions["target"])
	move_entity_to_cell(target_border, start_positions["target"])

func move_entity_to_cell(entity: Node2D, cell_index: int):
	# --- БАГ 1: ЗАЩИТА ОТ НУЛЕВОГО LAYOUT ---
	if not grid or not entity or cell_index < 0 or cell_index >= GRID_SIZE: return
	var cell = grid.get_child(cell_index)
	if not cell: return
	var cell_rect = cell.get_global_rect()
	if cell_rect.size.x <= 0.0 or cell_rect.size.y <= 0.0:
		return # Контейнер еще не посчитал размеры
	entity.global_position = cell_rect.position + (cell_rect.size / 2)

# --- БАГ 2: ВИЗУАЛЬНОЕ СОСТОЯНИЕ СТАНКА (БЕЗ ТЕКСТА) ---
func _update_stanok_visual():
	if sprite_stanok:
		if stanok_has_detail:
			sprite_stanok.modulate = Color(0.4, 1.0, 0.4, 1.0) # Зеленоватый
		else:
			sprite_stanok.modulate = Color(1, 1, 1, 1) # Обычный

# ==========================================
# СИМУЛЯЦИЯ (ТАКТЫ)
# ==========================================
func _on_start_pressed():
	reset_positions()
	
	var green_cmds = robots_data[1]["commands"]
	var red_cmds = robots_data[2]["commands"]
	
	print("GREEN: ", green_cmds)
	print("RED: ", red_cmds)
	
	var green_tick = 0
	var red_tick = 0
	var total_tick = 0
	var red_make_progress = 0
	
	while (green_tick < green_cmds.size() or red_tick < red_cmds.size()) and total_tick < 50:
		
		var g_cmd = green_cmds[green_tick] if green_tick < green_cmds.size() else "Wait"
		var r_cmd = red_cmds[red_tick] if red_tick < red_cmds.size() else "Wait"
		
		# --- ЛОГИКА КРАСНОГО ---
		if red_make_progress > 0:
			red_make_progress = 0
			stanok_has_detail = true
			red_tick += 1
			_update_stanok_visual()
		elif r_cmd == "Make":
			red_make_progress = 1
		elif r_cmd == "Wait" or r_cmd == "":
			red_tick += 1
			
		# --- ЛОГИКА ЗЕЛЕНОГО ---
		var next_positions = positions.duplicate()
		var g_idx = next_positions["green"]
		var col = g_idx % COLS
		
		match g_cmd:
			"Up": 
				if g_idx >= COLS: g_idx -= COLS
			"Down": 
				if g_idx < GRID_SIZE - COLS: g_idx += COLS
			"Left": 
				if col > 0: g_idx -= 1
			"Right": 
				if col < COLS - 1: g_idx += 1
			"Grab":
				# --- БАГ 3: ОТЛАДКА И ПРОВЕРКА GRAB ---
				print("Grab: g_idx=", g_idx, " stanok=", positions["stanok"], " has_detail=", stanok_has_detail)
				if g_idx == positions["stanok"]:
					if stanok_has_detail:
						has_grabbed = true
						stanok_has_detail = false
						_update_stanok_visual()
						print(">>> ДЕТАЛЬ ЗАБРАНА! <<<")
					else:
						print("Grab: деталь ещё не готова")
				else:
					print("Grab: зелёный не на клетке станка! g_idx=", g_idx, " stanok=", positions["stanok"])
		
		if g_idx != next_positions["green"]:
			next_positions["green"] = g_idx
			
		green_tick += 1
		
		# --- ПАТРУЛИ ---
		next_positions["yellow1"] = patrol_y1[total_tick % patrol_y1.size()]
		next_positions["yellow2"] = patrol_y2[total_tick % patrol_y2.size()]
		
		print("TICK ", total_tick, " | green=", positions["green"], " | red=", positions["red"], " | detail=", stanok_has_detail, " | grabbed=", has_grabbed)
		
		# --- ПРОВЕРКА КОЛЛИЗИЙ (БАГ 3: ТОЛЬКО ПРИ ВХОДЕ) ---
		var crash_reason = check_collisions(next_positions)
		if crash_reason != "":
			trigger_crash(crash_reason)
			return
			
		positions = next_positions
		_update_sprites_visual()
		
		# Проверка победы
		if has_grabbed and positions["green"] == start_positions["target"]:
			trigger_win(total_tick + 1)
			return
			
		await get_tree().create_timer(0.5).timeout
		total_tick += 1
		
	print("--- Конец симуляции. Деталь не доставлена. ---")

func check_collisions(new_pos: Dictionary) -> String:
	# --- БАГ 3: ПРОВЕРКА ТОЛЬКО ПРИ ПЕРЕХОДЕ (ВХОДЕ) ---
	if new_pos["green"] != positions["green"]:
		if new_pos["green"] == positions["red"]:
			return "врезался в Красного!"
		if new_pos["green"] == positions["stanok"] and not has_grabbed:
			return "врезался в станок (нет команды Grab)!"
		
	var units = ["green", "yellow1", "yellow2"]
	for i in range(units.size()):
		for j in range(i + 1, units.size()):
			var u1 = units[i]
			var u2 = units[j]
			if new_pos[u1] == new_pos[u2]:
				return u1 + " и " + u2 + " столкнулись!"
			if positions[u1] == new_pos[u2] and positions[u2] == new_pos[u1]:
				return u1 + " и " + u2 + " поменялись местами!"
				
	return ""

# ==========================================
# UI, СОБЫТИЯ И JSON
# ==========================================
func trigger_crash(reason: String):
	print("=== АВАРИЯ: ", reason, " ===")
	_show_ui_message("АВАРИЯ!\n" + reason, Color.RED)
	reset_positions()

func trigger_win(ticks_taken: int):
	print("=== ПОБЕДА! Тактов: ", ticks_taken, " ===")
	
	var stars = 1
	if ticks_taken <= 8: stars = 3
	elif ticks_taken <= 14: stars = 2
	
	_show_ui_message("УРОВЕНЬ ПРОЙДЕН!\nТактов: " + str(ticks_taken) + ", Звёзд: " + str(stars), Color.GREEN)
	save_stars(1, stars) 
	reset_positions()

func _show_ui_message(text: String, color: Color, duration: float = 2.5):
	var canvas = CanvasLayer.new()
	add_child(canvas)
	
	var label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_override("font", custom_font)
	label.add_theme_font_size_override("font_size", 24 if duration > 3.0 else 40)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	
	canvas.add_child(label)
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(canvas):
		canvas.queue_free()

func save_stars(level_id: int, stars: int):
	var path = "res://levels.json"
	if not OS.has_feature("editor"):
		path = "user://levels.json"
	if not FileAccess.file_exists(path): return
		
	var file = FileAccess.open(path, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	
	if data and "levels" in data:
		for level in data["levels"]:
			if int(level["id"]) == level_id:
				var current_stars = int(level.get("stars_earned", 0))
				if stars > current_stars:
					level["stars_earned"] = stars
					var save_file = FileAccess.open(path, FileAccess.WRITE)
					save_file.store_string(JSON.stringify(data, "\t"))
				break
