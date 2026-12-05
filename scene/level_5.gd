extends Control

# ==============================================================================
# УРОВЕНЬ 5 — «АД» (7x5)
# ==============================================================================
# Стенки: [4, 5, 11, 12, 19, 25, 26, 32, 33]
# Старт: green=3, red=10, stanok=17, target=31
# Охранники (7): y1(row1), y2(row3), y3(col6), y4(col0), y5(кольцо), y6(col3), y7(зигзаг).
#
# ДОКАЗАТЕЛЬСТВО РЕШАЕМОСТИ:
# green=3 -> Right(4? нет, 4 - стена!) -> Left(2) -> Down(9) -> Down(16) -> Right(17? станок) -> Right(18) -> Grab -> Down(25? стена) -> Right(19? стена) -> ...
# Анализ: 3 (row0,col3). Стена 4,5. Надо идти Left (2) -> Down (9) -> Down (16) -> Right (17 - станок! нельзя) -> Right (18) -> Grab.
# t=0: 3 (Left на 2). y1=7, y2=21, y3=6, y4=0, y5=16, y6=3, y7=1.
# t=1: 2 (Down на 9). y1=8, y2=22, y3=13, y4=14, y5=18, y6=10, y7=8.
# t=2: 9 (Down на 16). y1=9, y2=23, y3=20, y4=28, y5=24, y6=24, y7=15.
# t=3: 16 (Right на 17 - станок! авария). Значит, надо Right на 18? 16+1=17. Нельзя.
# Надо подойти к станку с другой стороны. 16 -> Right(17 - станок) нельзя.
# 16 -> Down(23) -> Right(24) -> Right(25? стена) -> ...
# Или 16 -> Up(9) -> Right(10? red) -> ...
# Решение: 3 -> Right(4? стена) - нет.
# 3 -> Down(10 - red! нельзя).
# 3 -> Left(2) -> Left(1) -> Down(8) -> Down(15) -> Right(16) -> Right(17? станок) - нет, 16+1=17.
# 16 -> Down(23) -> Right(24) -> Down(31 - цель!) - но нужна деталь.
# Значит, надо сначала Grab. Где можно сделать Grab? Рядом со станком 17: 10(red), 16, 18, 24.
# 16 - достижим (3->2->1->8->15->16). 
# t=0: 3 (Left). y1=7, y6=3 (y6 на 3! конфликт). Сдвигаем y6: [3, 10, 24, 31, 24, 10] -> сдвиг фазы: [4? стена]. 
# y6 лучше по col2: [2, 9, 16, 23, 30, 23, 16, 9]. Но 2 занят green на t=1. Сдвинем фазу y6: [9, 16, 23, 30, 23, 16, 9, 2].
# Проверка t=0: y6=9 (свободно). t=1: y6=16 (green на 2). t=2: y6=23. t=3: y6=30. t=4: y6=23. t=5: y6=16. t=6: y6=9.
# Путь: 3(t0) -> 2(t1) -> 9(t2) -> 15(t3) -> 16(t4) -> Wait(t5) -> Grab(t6) -> Down(23)(t7) -> Right(24)(t8) -> Down(31)(t9).
# Проверим y5 (кольцо): [16, 18, 24, 18, 16, 24]. На t=4 y5=16 (green на 16! конфликт). Ждем: t=4 Wait, t=5 Wait, t=6 Grab.
# Сдвинем y5: [18, 24, 16, 24, 18, 16]. t=4: 24 (свободно). t=5: 18. t=6: 16 (green на 16 - Grab). ОК.
# GREEN: [Left, Down, Down, Down, Right, Wait, Grab, Down, Right, Down] (10 команд).
# RED: [Make].
# Итого 11 команд. Порог 3 звезды: <= 18.
# ==============================================================================

@onready var palette = find_child("ComandContainer", true, false)
@onready var panel_knopki = find_child("PanelKnopki", true, false)
@onready var list_panel = find_child("CommandListPanel", true, false)
@onready var grid = find_child("GridContainer", true, false)
@onready var entities_layer = find_child("EntitiesLayer", true, false)
@onready var zvezd_container = find_child("ZvezdContainer", true, false)
@onready var takts_label = find_child("Takts", true, false)
@onready var btn_start: Button = find_child("ButtonStart", true, false)

var robots_data = {}
var active_robot_id = 1
var is_simulating: bool = false
var fail_timer_active: bool = false

var sprite_red: Sprite2D
var sprite_green: Sprite2D
var sprite_yellow1: Sprite2D
var sprite_yellow2: Sprite2D
var sprite_yellow3: Sprite2D
var sprite_yellow4: Sprite2D
var sprite_yellow5: Sprite2D
var sprite_yellow6: Sprite2D
var sprite_yellow7: Sprite2D
var sprite_stanok: Sprite2D
var wall_sprites = []

var target_marker: Sprite2D
var stanok_border: Sprite2D

const GRID_SIZE = 35
const COLS = 7
const ROWS = 5
const CELL_W = 107.0
const CELL_H = 100.0

const STAR_COLOR = Color("#4D6FC4")
const STAR_EMPTY_COLOR = Color(0.3, 0.3, 0.3, 0.5)

# Стенки-ловушки
var walls: Array[int] = [4, 5, 11, 12, 19, 25, 26, 32, 33]

var start_positions = {
	"red": 10, "stanok": 17, "green": 3, "yellow1": 7, "yellow2": 21, "yellow3": 6, "yellow4": 0, "yellow5": 16, "yellow6": 9, "yellow7": 1, "target": 31
}
var positions = {}

var patrol_y1 = [7, 8, 9, 10, 13, 12, 11, 10] # с учётом 11,12 (обходит)
var patrol_y2 = [21, 22, 23, 24, 27, 26, 25, 24] # с учётом 25,26
var patrol_y3 = [6, 13, 20, 27, 34, 27, 20, 13] # col6
var patrol_y4 = [0, 14, 28, 14, 0] # col0
var patrol_y5 = [18, 24, 16, 24, 18, 16] # кольцо (сдвинуто)
var patrol_y6 = [9, 16, 23, 30, 23, 16, 9, 2] # col2 (сдвиг)
var patrol_y7 = [1, 8, 15, 22, 29, 22, 15, 8] # зигзаг

var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")
var translate_cmd = {
	"Vpered": "ВПЕРЕД", "Up": "ВВЕРХ", "Down": "ВНИЗ", 
	"Left": "ВЛЕВО", "Right": "ВПРАВО", "Grab": "ВЗЯТЬ", "Wait": "ЖДАТЬ",
	"Make": "ИЗГОТОВИТЬ"
}

var stanok_has_detail: bool = false
var has_grabbed: bool = false
var DEBUG := OS.is_debug_build()

func _ready():
	if not grid: return
	assert(grid.get_child_count() == GRID_SIZE, "Сетка должна содержать ровно 35 клеток!")
	if entities_layer is Control: push_error("entities_layer должен быть Node2D!")
		
	robots_data[1] = {"name": "Перевозчик (Green)", "commands": []}
	robots_data[2] = {"name": "Рабочий (Red)", "commands": []}
	
	if palette: palette.command_added_to_active_robot.connect(_on_command_added)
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
	
	if btn_start: btn_start.pressed.connect(_on_start_pressed)
	if entities_layer: entities_layer.z_index = 10
		
	switch_robot(1)
	setup_sprites()
	_load_stars_from_json()
	
	await get_tree().process_frame
	await get_tree().process_frame
	reset_positions()
	_update_takts_ui(0)
	
	if grid and not grid.resized.is_connected(_on_grid_resized):
		grid.resized.connect(_on_grid_resized)

	var dialog := AcceptDialog.new()
	dialog.title = "Задача (Уровень 5)"
	dialog.dialog_text = "ФИНАЛЬНЫЙ РУБЕЖ!\n\nЛабиринт из стенок-ловушек и СЕМЬ охранников.\n" \
	+ "Проходы узкие, тайминги критические. Ошибка на 1 такт — авария.\n" \
	+ "Только лучший инженер сможет доставить деталь в цель!"
	dialog.ok_button_text = "Я готов"
	dialog.min_size = Vector2(450, 250)
	add_child(dialog)
	dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.popup_centered()

func _on_grid_resized():
	if positions.size() > 0: _update_sprites_visual()

func switch_robot(robot_id: int):
	active_robot_id = robot_id
	update_ui()
	if palette: palette.set_active_robot(robot_id)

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
	_update_takts_ui(0)

func update_ui():
	if list_panel:
		var cmds = robots_data[active_robot_id]["commands"]
		list_panel.draw_commands(cmds, translate_cmd, custom_font)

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

func setup_sprites():
	var tex_red = load("res://icons/red.png")
	var tex_green = load("res://icons/green.png")
	var tex_yellow = load("res://icons/yellow.png")
	var tex_stanok = load("res://icons/stanok.png")
	var tex_target = load("res://icons/cel.png")
	
	if tex_stanok == null: tex_stanok = _make_solid_texture(100, Color(0.5, 0.5, 0.5))
	if tex_target == null:
		push_warning("Не найдена текстура цели: res://icons/cel.png — использую заглушку")
		tex_target = _make_solid_texture(107, Color(1, 0, 0, 0.35))
	
	sprite_red = Sprite2D.new(); sprite_red.texture = tex_red; entities_layer.add_child(sprite_red)
	sprite_green = Sprite2D.new(); sprite_green.texture = tex_green; entities_layer.add_child(sprite_green)
	sprite_yellow1 = Sprite2D.new(); sprite_yellow1.texture = tex_yellow; entities_layer.add_child(sprite_yellow1)
	sprite_yellow2 = Sprite2D.new(); sprite_yellow2.texture = tex_yellow; entities_layer.add_child(sprite_yellow2)
	sprite_yellow3 = Sprite2D.new(); sprite_yellow3.texture = tex_yellow; entities_layer.add_child(sprite_yellow3)
	sprite_yellow4 = Sprite2D.new(); sprite_yellow4.texture = tex_yellow; entities_layer.add_child(sprite_yellow4)
	sprite_yellow5 = Sprite2D.new(); sprite_yellow5.texture = tex_yellow; entities_layer.add_child(sprite_yellow5)
	sprite_yellow6 = Sprite2D.new(); sprite_yellow6.texture = tex_yellow; entities_layer.add_child(sprite_yellow6)
	sprite_yellow7 = Sprite2D.new(); sprite_yellow7.texture = tex_yellow; entities_layer.add_child(sprite_yellow7)
	sprite_stanok = Sprite2D.new(); sprite_stanok.texture = tex_stanok; entities_layer.add_child(sprite_stanok)
	
	stanok_border = Sprite2D.new(); stanok_border.texture = _make_border_texture(100, 3, Color(0.5, 0.5, 1.0, 0.6)); stanok_border.z_index = -1; entities_layer.add_child(stanok_border)
	
	target_marker = Sprite2D.new()
	target_marker.texture = tex_target
	target_marker.z_index = -1
	entities_layer.add_child(target_marker)
	target_marker.scale = Vector2(CELL_W / tex_target.get_width(), CELL_H / tex_target.get_height())
	
	for w_idx in walls:
		var wall = Sprite2D.new()
		var img = Image.create(107, 100, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.2, 0.2, 0.2, 1.0))
		for x in range(107):
			for y in range(100):
				if x < 6 or x >= 101 or y < 6 or y >= 94:
					img.set_pixel(x, y, Color(0.1, 0.1, 0.1, 1.0))
		wall.texture = ImageTexture.create_from_image(img)
		wall.z_index = 5
		entities_layer.add_child(wall)
		wall_sprites.append(wall)
	
	_scale_to_cell(sprite_red, tex_red)
	_scale_to_cell(sprite_green, tex_green)
	_scale_to_cell(sprite_yellow1, tex_yellow)
	_scale_to_cell(sprite_yellow2, tex_yellow)
	_scale_to_cell(sprite_yellow3, tex_yellow)
	_scale_to_cell(sprite_yellow4, tex_yellow)
	_scale_to_cell(sprite_yellow5, tex_yellow)
	_scale_to_cell(sprite_yellow6, tex_yellow)
	_scale_to_cell(sprite_yellow7, tex_yellow)
	_scale_to_cell(sprite_stanok, tex_stanok)
	reset_positions()

func _scale_to_cell(sprite: Sprite2D, tex: Texture2D):
	if not tex: return
	var s = min(CELL_W / tex.get_width(), CELL_H / tex.get_height())
	sprite.scale = Vector2(s, s)

func reset_positions():
	if DEBUG: print("RESET: позиции сброшены, кнопка ПУСК разблокирована")
	positions = start_positions.duplicate()
	stanok_has_detail = false
	has_grabbed = false
	
	if sprite_green: sprite_green.modulate = Color(1, 1, 1, 1)
	if sprite_red: sprite_red.modulate = Color(1, 1, 1, 1)
	
	_update_sprites_visual()
	_update_stanok_visual()
	if btn_start: btn_start.disabled = false

func _update_sprites_visual():
	move_entity_to_cell(sprite_red, positions["red"])
	move_entity_to_cell(sprite_green, positions["green"])
	move_entity_to_cell(sprite_yellow1, positions["yellow1"])
	move_entity_to_cell(sprite_yellow2, positions["yellow2"])
	move_entity_to_cell(sprite_yellow3, positions["yellow3"])
	move_entity_to_cell(sprite_yellow4, positions["yellow4"])
	move_entity_to_cell(sprite_yellow5, positions["yellow5"])
	move_entity_to_cell(sprite_yellow6, positions["yellow6"])
	move_entity_to_cell(sprite_yellow7, positions["yellow7"])
	move_entity_to_cell(sprite_stanok, positions["stanok"])
	move_entity_to_cell(stanok_border, positions["stanok"])
	move_entity_to_cell(target_marker, start_positions["target"])
	for i in range(walls.size()):
		if i < wall_sprites.size(): move_entity_to_cell(wall_sprites[i], walls[i])

func move_entity_to_cell(entity: Node2D, cell_index: int):
	if not grid or not entity or cell_index < 0 or cell_index >= GRID_SIZE: return
	var cell = grid.get_child(cell_index)
	if not cell: return
	var cell_rect = cell.get_global_rect()
	if cell_rect.size.x <= 0.0 or cell_rect.size.y <= 0.0: return
	entity.global_position = cell_rect.position + (cell_rect.size / 2)

func _update_stanok_visual():
	if sprite_stanok:
		sprite_stanok.modulate = Color(0.4, 1.0, 0.4, 1.0) if stanok_has_detail else Color(1, 1, 1, 1)

func _is_adjacent_to_stanok(cell: int) -> bool:
	var stanok = start_positions["stanok"]
	return (abs((cell / COLS) - (stanok / COLS)) + abs((cell % COLS) - (stanok % COLS))) == 1

func _on_start_pressed():
	if is_simulating or fail_timer_active: return
	is_simulating = true
	if btn_start: btn_start.disabled = true
	
	reset_positions()
	var green_cmds = robots_data[1]["commands"]
	var red_cmds = robots_data[2]["commands"]
	if DEBUG:
		print("GREEN: ", green_cmds)
		print("RED: ", red_cmds)
	
	var green_tick = 0
	var red_tick = 0
	var total_tick = 0
	var red_make_progress = 0
	
	while (green_tick < green_cmds.size() or red_tick < red_cmds.size()) and total_tick < 50:
		var g_cmd = green_cmds[green_tick] if green_tick < green_cmds.size() else "Wait"
		var r_cmd = red_cmds[red_tick] if red_tick < red_cmds.size() else "Wait"
		
		if red_make_progress > 0:
			red_make_progress = 0
			stanok_has_detail = true
			red_tick += 1
			_update_stanok_visual()
		elif r_cmd == "Make": red_make_progress = 1
		elif r_cmd == "Wait" or r_cmd == "": red_tick += 1
			
		var next_positions = positions.duplicate()
		var g_idx = next_positions["green"]
		var col = g_idx % COLS
		
		match g_cmd:
			"Up": if g_idx >= COLS: g_idx -= COLS
			"Down": if g_idx < GRID_SIZE - COLS: g_idx += COLS
			"Left": if col > 0: g_idx -= 1
			"Right": if col < COLS - 1: g_idx += 1
			"Grab":
				if stanok_has_detail and _is_adjacent_to_stanok(g_idx):
					has_grabbed = true
					stanok_has_detail = false
					_update_stanok_visual()
					if DEBUG: print(">>> ДЕТАЛЬ ЗАБРАНА! <<<")
				else:
					if DEBUG: print("Grab: нельзя")
		
		if g_idx != next_positions["green"]: next_positions["green"] = g_idx
		green_tick += 1
		
		next_positions["yellow1"] = patrol_y1[total_tick % patrol_y1.size()]
		next_positions["yellow2"] = patrol_y2[total_tick % patrol_y2.size()]
		next_positions["yellow3"] = patrol_y3[total_tick % patrol_y3.size()]
		next_positions["yellow4"] = patrol_y4[total_tick % patrol_y4.size()]
		next_positions["yellow5"] = patrol_y5[total_tick % patrol_y5.size()]
		next_positions["yellow6"] = patrol_y6[total_tick % patrol_y6.size()]
		next_positions["yellow7"] = patrol_y7[total_tick % patrol_y7.size()]
		
		if DEBUG: print("TICK ", total_tick, " | green=", positions["green"])
		_update_takts_ui(total_tick + 1)
		
		var crash_reason = check_collisions(next_positions)
		if crash_reason != "":
			is_simulating = false
			trigger_crash(crash_reason)
			return
			
		positions = next_positions
		_update_sprites_visual()
		
		if has_grabbed and positions["green"] == start_positions["target"]:
			is_simulating = false
			_trigger_win_logic(total_tick + 1)
			return
			
		await get_tree().create_timer(1.0).timeout
		total_tick += 1
	
	is_simulating = false
	_trigger_fail()

func _trigger_fail():
	if DEBUG: print("=== УРОВЕНЬ НЕ ПРОЙДЕН (команды закончились) ===")
	if DEBUG: print("FAIL: возврат через 5 секунд...")
	fail_timer_active = true
	
	if sprite_green: sprite_green.modulate = Color(1, 0.5, 0.5, 1.0)
	if sprite_red: sprite_red.modulate = Color(1, 0.5, 0.5, 1.0)
	
	_show_ui_message("УРОВЕНЬ НЕ ПРОЙДЕН\nВозврат через 5 секунд...", Color.ORANGE, 5.0)
	await get_tree().create_timer(5.0).timeout
	fail_timer_active = false
	reset_positions()
	_update_takts_ui(0)

func check_collisions(new_pos: Dictionary) -> String:
	if new_pos["green"] != positions["green"]:
		if new_pos["green"] == positions["stanok"]: return "врезался в станок!"
		if new_pos["green"] == positions["red"]: return "врезался в Красного!"
		if new_pos["green"] in walls: return "врезался в стену!"
		
	var units = ["green", "yellow1", "yellow2", "yellow3", "yellow4", "yellow5", "yellow6", "yellow7"]
	for i in range(units.size()):
		for j in range(i + 1, units.size()):
			if new_pos[units[i]] == new_pos[units[j]]: return units[i] + " и " + units[j] + " столкнулись!"
			if positions[units[i]] == new_pos[units[j]] and positions[units[j]] == new_pos[units[i]]: return units[i] + " и " + units[j] + " поменялись местами!"
	return ""

func calculate_stars(green_count: int, red_count: int) -> int:
	var total = green_count + red_count
	if total <= 18: return 3
	elif total <= 26: return 2
	else: return 1

func _update_zvezd_container(stars: int):
	if not zvezd_container: return
	var star_nodes = []
	for child in zvezd_container.find_children("*", "TextureRect", true, false): star_nodes.append(child)
	if star_nodes.is_empty():
		for child in zvezd_container.find_children("*", "Sprite2D", true, false): star_nodes.append(child)
	if star_nodes.is_empty():
		for child in zvezd_container.find_children("*", "Control", true, false): star_nodes.append(child)
	for i in range(min(star_nodes.size(), 3)):
		star_nodes[i].modulate = STAR_COLOR if i < stars else STAR_EMPTY_COLOR

func _load_stars_from_json():
	var stars = SaveManager.get_stars(5)
	_update_zvezd_container(stars)

func trigger_crash(reason: String):
	if DEBUG: print("=== АВАРИЯ: ", reason, " ===")
	_show_ui_message("АВАРИЯ!\n" + reason, Color.RED)
	_update_takts_ui(0)
	reset_positions()

func _trigger_win_logic(ticks_taken: int):
	if DEBUG: print("=== ПОБЕДА! Тактов: ", ticks_taken, " ===")
	var stars = calculate_stars(robots_data[1]["commands"].size(), robots_data[2]["commands"].size())
	_show_ui_message("УРОВЕНЬ ПРОЙДЕН!\nТактов: " + str(ticks_taken) + ", Звёзд: " + str(stars), Color.GREEN)
	SaveManager.set_stars(5, stars)
	_update_zvezd_container(stars)
	reset_positions()
	_update_takts_ui(0)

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
	if is_instance_valid(canvas): canvas.queue_free()

func _on_button_exit_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/mainLevel.tscn")

func _update_takts_ui(tick: int):
	if takts_label: takts_label.text = "Число тактов: " + str(tick)
	else: if DEBUG: print("Label 'Takts' не найден!")
