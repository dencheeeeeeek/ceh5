extends Control

var DEBUG := OS.is_debug_build()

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
var green_facing: Vector2i = Vector2i.RIGHT

var sprite_red: Sprite2D
var sprite_green: Sprite2D
var sprite_yellow1: Sprite2D
var sprite_yellow2: Sprite2D
var sprite_yellow3: Sprite2D
var sprite_yellow4: Sprite2D
var sprite_stanok: Sprite2D
var wall_sprites = []

var target_marker: Sprite2D
var stanok_border: Sprite2D

const GRID_SIZE = 35
const COLS = 7
const ROWS = 5
const CELL_W = 107.0
const CELL_H = 100.0
const TICK_DURATION = 0.85

const STAR_COLOR = Color("#4D6FC4")
const STAR_EMPTY_COLOR = Color(0.3, 0.3, 0.3, 0.5)

var walls: Array[int] = [15, 29, 33]

var start_positions = {
	"red": 10, "stanok": 17, "green": 3, "yellow1": 7, "yellow2": 21, "yellow3": 13, "yellow4": 28, "target": 31
}
var positions = {}

var patrol_y1 = [7, 8, 9, 10, 11, 12, 13, 12, 11, 10, 9, 8]
var patrol_y2 = [21, 22, 23, 24, 25, 26, 27, 26, 25, 24, 23, 22]
var patrol_y3 = [6, 13, 20, 27, 34, 27, 20, 13]
var patrol_y4 = [28, 29, 28, 29, 28, 29, 28, 29, 28, 29, 28, 29]

var custom_font = preload("res://fonts/Onest/static/Onest-Regular.ttf")
var translate_cmd = {
	"Vpered": "ВПЕРЕД", "Up": "ВВЕРХ", "Down": "ВНИЗ",
	"Left": "ВЛЕВО", "Right": "ВПРАВО", "Grab": "ВЗЯТЬ", "Wait": "ЖДАТЬ",
	"Make": "ИЗГОТОВИТЬ"
}

var stanok_has_detail: bool = false
var has_grabbed: bool = false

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
	reset_positions(false)
	_update_takts_ui(0)
	_start_ambient_animations()

	if grid and not grid.resized.is_connected(_on_grid_resized):
		grid.resized.connect(_on_grid_resized)

	var dialog := AcceptDialog.new()
	dialog.title = "Задача (Уровень 3)"
	dialog.dialog_text = "Внимание! На поле появились темные СТЕНКИ.\n\n" \
	+ "Зеленый робот не может проходить сквозь них. Если он врежется в стену — симуляция прервется.\n" \
	+ "Станок и цель на прежних местах, но путь к ним теперь извилистый.\n" \
	+ "Придется искать обходные пути и следить за патрулями."
	dialog.ok_button_text = "Принять вызов"
	dialog.min_size = Vector2(450, 250)
	add_child(dialog)
	dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.popup_centered()

func _start_ambient_animations():
	if target_marker:
		var t_target = create_tween().set_loops()
		var base_scale = target_marker.scale
		t_target.tween_property(target_marker, "scale", base_scale * 1.08, 0.7).set_trans(Tween.TRANS_SINE)
		t_target.tween_property(target_marker, "scale", base_scale * 0.96, 0.7).set_trans(Tween.TRANS_SINE)
	if stanok_border:
		var t_border = create_tween().set_loops()
		t_border.tween_property(stanok_border, "modulate:a", 0.25, 0.8)
		t_border.tween_property(stanok_border, "modulate:a", 0.9, 0.8)

func _get_cell_center(cell_index: int) -> Vector2:
	if not grid or cell_index < 0 or cell_index >= GRID_SIZE: return Vector2.ZERO
	var cell = grid.get_child(cell_index)
	if not cell: return Vector2.ZERO
	var rect = cell.get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0: return Vector2.ZERO
	return rect.position + (rect.size * 0.5)

func _animate_move_to_cell(entity: Node2D, cell_index: int, duration: float = 0.25):
	if not entity: return
	var pos = _get_cell_center(cell_index)
	if pos == Vector2.ZERO: return
	var tween = create_tween().set_parallel(true)
	tween.tween_property(entity, "global_position", pos, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var orig_scale = entity.scale
	tween.tween_property(entity, "scale", orig_scale * 1.07, duration * 0.5).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_property(entity, "scale", orig_scale, duration * 0.5).set_trans(Tween.TRANS_SINE)

func _animate_action_pulse(entity: Node2D, pulse_color: Color):
	if not entity: return
	var orig_scale = entity.scale
	var orig_mod = entity.modulate
	var tween = create_tween()
	tween.tween_property(entity, "scale", orig_scale * 1.22, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(entity, "modulate", pulse_color, 0.14)
	tween.tween_property(entity, "scale", orig_scale, 0.16).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(entity, "modulate", orig_mod, 0.16)

func _animate_crash_effect():
	for spr in [sprite_green, sprite_red]:
		if not spr: continue
		var base_pos = spr.global_position
		var tween = create_tween()
		tween.tween_property(spr, "modulate", Color(1.0, 0.2, 0.2, 1.0), 0.1)
		for i in range(4):
			var ox = 8.0 if i % 2 == 0 else -8.0
			tween.tween_property(spr, "global_position", base_pos + Vector2(ox, 0), 0.05)
		tween.tween_property(spr, "global_position", base_pos, 0.05)
		tween.tween_property(spr, "modulate", Color.WHITE, 0.15)
	await get_tree().create_timer(0.45).timeout

func _animate_win_effect():
	if not sprite_green: return
	var orig_scale = sprite_green.scale
	var tween = create_tween()
	tween.tween_property(sprite_green, "scale", orig_scale * 1.3, 0.2).set_trans(Tween.TRANS_BACK)
	tween.tween_property(sprite_green, "rotation", deg_to_rad(360.0), 0.35).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(sprite_green, "scale", orig_scale, 0.2)
	tween.tween_property(sprite_green, "rotation", 0.0, 0.0)
	await get_tree().create_timer(0.55).timeout

func _on_grid_resized():
	if positions.size() > 0: _update_sprites_visual(false)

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
	if is_simulating: return
	robots_data[active_robot_id]["commands"].clear()
	reset_positions(true)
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
	_scale_to_cell(sprite_stanok, tex_stanok)
	reset_positions(false)

func _scale_to_cell(sprite: Sprite2D, tex: Texture2D):
	if not tex: return
	var s = min(CELL_W / tex.get_width(), CELL_H / tex.get_height())
	sprite.scale = Vector2(s, s)

func reset_positions(animate: bool = false):
	if DEBUG: print("RESET: позиции сброшены, кнопка ПУСК разблокирована")
	positions = start_positions.duplicate()
	stanok_has_detail = false
	has_grabbed = false
	green_facing = Vector2i.RIGHT

	if sprite_green: sprite_green.modulate = Color(1, 1, 1, 1)
	if sprite_red: sprite_red.modulate = Color(1, 1, 1, 1)

	_update_sprites_visual(animate)
	_update_stanok_visual()

	if btn_start: btn_start.disabled = false

func _update_sprites_visual(animate: bool = true, duration: float = 0.25):
	var map = {
		sprite_red: positions["red"],
		sprite_green: positions["green"],
		sprite_yellow1: positions["yellow1"],
		sprite_yellow2: positions["yellow2"],
		sprite_yellow3: positions["yellow3"],
		sprite_yellow4: positions["yellow4"],
		sprite_stanok: positions["stanok"],
		stanok_border: positions["stanok"],
		target_marker: start_positions["target"]
	}
	for spr in map:
		if animate: _animate_move_to_cell(spr, map[spr], duration)
		else: move_entity_to_cell(spr, map[spr])

	for i in range(walls.size()):
		if i < wall_sprites.size(): move_entity_to_cell(wall_sprites[i], walls[i])

func move_entity_to_cell(entity: Node2D, cell_index: int):
	var pos = _get_cell_center(cell_index)
	if entity and pos != Vector2.ZERO:
		entity.global_position = pos

func _update_stanok_visual():
	if sprite_stanok:
		var target_col = Color(0.4, 1.0, 0.4, 1.0) if stanok_has_detail else Color(1, 1, 1, 1)
		var tween = create_tween()
		tween.tween_property(sprite_stanok, "modulate", target_col, 0.2)

func _is_adjacent_to_stanok(cell: int) -> bool:
	var stanok = start_positions["stanok"]
	return (abs((cell / COLS) - (stanok / COLS)) + abs((cell % COLS) - (stanok % COLS))) == 1

func _on_start_pressed():
	if is_simulating or fail_timer_active: return
	is_simulating = true
	if btn_start: btn_start.disabled = true

	reset_positions(false)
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
			_animate_action_pulse(sprite_stanok, Color(0.5, 1.0, 0.5))
		elif r_cmd == "Make":
			red_make_progress = 1
			_animate_action_pulse(sprite_red, Color(1.0, 0.85, 0.3))
		elif r_cmd == "Wait" or r_cmd == "":
			red_tick += 1

		var next_positions = positions.duplicate()
		var cur_idx = positions["green"]
		var cur_col = cur_idx % COLS
		var cur_row = cur_idx / COLS
		var intended_green = cur_idx
		var hit_wall_or_border = false

		match g_cmd:
			"Up":
				green_facing = Vector2i.UP
				if cur_row > 0: intended_green = cur_idx - COLS
				else: hit_wall_or_border = true
			"Down":
				green_facing = Vector2i.DOWN
				if cur_row < ROWS - 1: intended_green = cur_idx + COLS
				else: hit_wall_or_border = true
			"Left":
				green_facing = Vector2i.LEFT
				if cur_col > 0: intended_green = cur_idx - 1
				else: hit_wall_or_border = true
			"Right":
				green_facing = Vector2i.RIGHT
				if cur_col < COLS - 1: intended_green = cur_idx + 1
				else: hit_wall_or_border = true
			"Vpered":
				var tc = cur_col + green_facing.x
				var tr = cur_row + green_facing.y
				if tc >= 0 and tc < COLS and tr >= 0 and tr < ROWS:
					intended_green = tr * COLS + tc
				else:
					hit_wall_or_border = true
			"Grab":
				if stanok_has_detail and _is_adjacent_to_stanok(cur_idx):
					has_grabbed = true
					stanok_has_detail = false
					_update_stanok_visual()
					_animate_action_pulse(sprite_green, Color(0.4, 1.0, 0.6))
					if DEBUG: print(">>> ДЕТАЛЬ ЗАБРАНА! <<<")
				else:
					_animate_action_pulse(sprite_green, Color(1.0, 0.6, 0.2))
					if DEBUG: print("Grab: нельзя")

		green_tick += 1
		next_positions["yellow1"] = patrol_y1[total_tick % patrol_y1.size()]
		next_positions["yellow2"] = patrol_y2[total_tick % patrol_y2.size()]
		next_positions["yellow3"] = patrol_y3[total_tick % patrol_y3.size()]
		next_positions["yellow4"] = patrol_y4[total_tick % patrol_y4.size()]

		if DEBUG: print("TICK ", total_tick, " | green=", positions["green"])
		_update_takts_ui(total_tick + 1)

		if hit_wall_or_border or (intended_green in walls):
			is_simulating = false
			await trigger_crash("врезался в стену!")
			return

		next_positions["green"] = intended_green
		var crash_reason = check_collisions(next_positions)
		if crash_reason != "":
			is_simulating = false
			await trigger_crash(crash_reason)
			return

		positions = next_positions
		_update_sprites_visual(true, 0.25)

		if has_grabbed and positions["green"] == start_positions["target"]:
			is_simulating = false
			await get_tree().create_timer(0.2).timeout
			await _trigger_win_logic(total_tick + 1)
			return

		await get_tree().create_timer(TICK_DURATION).timeout
		total_tick += 1

	is_simulating = false
	await _trigger_fail()

func _trigger_fail():
	if DEBUG: print("=== УРОВЕНЬ НЕ ПРОЙДЕН (команды закончились) ===")
	fail_timer_active = true

	if sprite_green: sprite_green.modulate = Color(1, 0.5, 0.5, 1.0)
	if sprite_red: sprite_red.modulate = Color(1, 0.5, 0.5, 1.0)

	_show_ui_message("УРОВЕНЬ НЕ ПРОЙДЕН\nВозврат через 3 секунд...", Color.ORANGE, 3.0)
	await get_tree().create_timer(3.0).timeout
	fail_timer_active = false
	reset_positions(true)
	_update_takts_ui(0)

func check_collisions(new_pos: Dictionary) -> String:
	if new_pos["green"] in walls: return "врезался в стену!"
	if new_pos["green"] == positions["stanok"]: return "врезался в станок!"
	if new_pos["green"] == positions["red"]: return "врезался в Красного!"

	var units = ["green", "yellow1", "yellow2", "yellow3", "yellow4"]
	for i in range(units.size()):
		for j in range(i + 1, units.size()):
			if new_pos[units[i]] == new_pos[units[j]]: return units[i] + " и " + units[j] + " столкнулись!"
			if positions[units[i]] == new_pos[units[j]] and positions[units[j]] == new_pos[units[i]]: return units[i] + " и " + units[j] + " поменялись местами!"
	return ""

func calculate_stars(green_count: int, red_count: int) -> int:
	var total = green_count + red_count
	if total <= 15: return 3
	elif total <= 22: return 2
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
	var stars = SaveManager.get_stars(3)
	_update_zvezd_container(stars)

func trigger_crash(reason: String):
	if DEBUG: print("=== АВАРИЯ: ", reason, " ===")
	await _animate_crash_effect()
	_show_ui_message("АВАРИЯ!\n" + reason, Color.RED)
	_update_takts_ui(0)
	reset_positions(true)

func _trigger_win_logic(ticks_taken: int):
	if DEBUG: print("=== ПОБЕДА! Тактов: ", ticks_taken, " ===")
	var stars = calculate_stars(robots_data[1]["commands"].size(), robots_data[2]["commands"].size())
	await _animate_win_effect()
	_show_ui_message("УРОВЕНЬ ПРОЙДЕН!\nТактов: " + str(ticks_taken) + ", Звёзд: " + str(stars), Color.GREEN)
	SaveManager.set_stars(3, stars)
	_update_zvezd_container(stars)
	reset_positions(true)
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
	label.modulate.a = 0.0
	canvas.add_child(label)

	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.18)
	tween.tween_interval(max(0.1, duration - 0.36))
	tween.tween_property(label, "modulate:a", 0.0, 0.18)

	await get_tree().create_timer(duration).timeout
	if is_instance_valid(canvas): canvas.queue_free()

func _on_button_exit_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/mainLevel.tscn")

func _update_takts_ui(tick: int):
	if takts_label: takts_label.text = "Число тактов: " + str(tick)
	elif DEBUG: print("Label 'Takts' не найден!")
