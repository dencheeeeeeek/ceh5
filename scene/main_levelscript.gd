extends Control

const COLOR_EARNED = Color("#4D6FC4")
const COLOR_EMPTY = Color("#333333")
var DEBUG := OS.is_debug_build()

func _ready():
	_setup_full_panel_buttons()
	load_levels_data()
	_check_final_challenge() # Проверка на финальный вызов

# --- ЛОГИКА ФИНАЛЬНОГО ВЫЗОВА (5 УРОВЕНЬ) ---
func _check_final_challenge():
	# 1. Читаем прогресс
	var stars_4 = SaveManager.get_stars(4)
	
	# 2. Если 4-й уровень пройден на 3 звезды
	if stars_4 == 3:
		# Проверяем, не показывали ли мы уже этот диалог
		# (можно использовать user:// флаг, но проще проверять, пройден ли 5-й)
		var stars_5 = SaveManager.get_stars(5)
		
		# Если 5-й уровень еще не начат (0 звезд), показываем диалог
		if stars_5 == 0:
			_show_final_challenge_dialog()

func _show_final_challenge_dialog():
	var dialog = AcceptDialog.new()
	dialog.title = "ФИНАЛЬНЫЙ ВЫЗОВ"
	dialog.dialog_text = "Поздравляем, инженер!\n\n" \
	+ "Ты прошел все 4 уровня на максимальный балл. Это было сложно, но ты справился.\n" \
	+ "Однако... мы приготовили для тебя кое-что особенное.\n\n" \
	+ "ФИНАЛЬНЫЙ ВЫЗОВ ждет тебя. Готов ли ты проверить свои силы на 5-м уровне?"
	dialog.ok_button_text = "В бой!"
	
	# Настраиваем размер и перенос текста
	dialog.min_size = Vector2(450, 250)
	add_child(dialog)
	dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	
	# В AcceptDialog нет кнопки отмены, поэтому просто прячем крестик закрытия окна (если он есть)
	# Чтобы игрок не мог просто закрыть окно и остаться в меню
	dialog.exclusive = true 
	
	# При нажатии на "В бой" переходим на 5-й уровень
	dialog.confirmed.connect(func():
		get_tree().change_scene_to_file("res://scene/Level5.tscn")
	)
	
	dialog.popup_centered()

# --- ОСТАЛЬНОЙ КОД (БЕЗ ИЗМЕНЕНИЙ) ---
func _setup_full_panel_buttons():
	for level_id in range(1, 6): 
		var panel := get_node_or_null("PanelMain" + str(level_id)) as Control
		if not panel:
			continue
		panel.visible = true

		for child in panel.find_children("*", "", true, false):
			if child is Label or child is RichTextLabel:
				(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

		var old_btn := panel.find_child("ButtonLevel" + str(level_id), true, false) as Control
		if old_btn:
			old_btn.visible = false
		var btn_container := panel.find_child("ContainerButton", true, false) as Control
		if btn_container:
			btn_container.visible = false

		var hit_btn := panel.get_node_or_null("FullPanelHitButton") as Button
		if not hit_btn:
			hit_btn = Button.new()
			hit_btn.name = "FullPanelHitButton"
			hit_btn.flat = true
			hit_btn.focus_mode = Control.FOCUS_NONE
			hit_btn.mouse_filter = Control.MOUSE_FILTER_STOP
			hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			panel.add_child(hit_btn)

		var target_scene := "res://scene/Level" + str(level_id) + ".tscn"
		if not hit_btn.pressed.is_connected(_on_level_panel_pressed):
			hit_btn.pressed.connect(_on_level_panel_pressed.bind(target_scene))

		_setup_button_hover(panel, hit_btn)

func _on_level_panel_pressed(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)

func _setup_button_hover(panel: Control, btn: Button):
	if not btn: return
	panel.pivot_offset = panel.size / 2
	btn.mouse_entered.connect(func(): _hover_panel(panel, true))
	btn.mouse_exited.connect(func(): _hover_panel(panel, false))
	btn.button_down.connect(func(): _press_panel(panel, true))
	btn.button_up.connect(func(): _press_panel(panel, false))

func _hover_panel(panel: Control, hover: bool):
	panel.pivot_offset = panel.size / 2
	var tween = create_tween()
	if hover: tween.tween_property(panel, "scale", Vector2(1.05, 1.05), 0.1)
	else: tween.tween_property(panel, "scale", Vector2.ONE, 0.1)

func _press_panel(panel: Control, pressed: bool):
	panel.pivot_offset = panel.size / 2
	var tween = create_tween()
	if pressed: tween.tween_property(panel, "scale", Vector2(0.95, 0.95), 0.05)
	else: tween.tween_property(panel, "scale", Vector2(1.05, 1.05), 0.05)

func _apply_stars_to_container(star_container: Node, stars_earned: int, stars_to_animate: Array) -> void:
	if not star_container: return
	star_container.visible = true
	if star_container is Control: star_container.clip_contents = true

	var hbox = star_container.get_node_or_null("HBoxContainer")
	if not hbox: return

	for i in range(min(3, hbox.get_child_count())):
		var star_root = hbox.get_child(i)
		var star_visual = star_root.find_child("*", true, false)
		if not star_visual and star_root is CanvasItem: star_visual = star_root

		if star_visual and star_visual is CanvasItem:
			if star_visual is TextureRect:
				star_visual.custom_minimum_size = Vector2(32, 32)
				star_visual.size = Vector2(32, 32)
				star_visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				star_visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

			if i < stars_earned: star_visual.modulate = COLOR_EARNED
			else: star_visual.modulate = COLOR_EMPTY

			stars_to_animate.append(star_visual)

func load_levels_data():
	var data = SaveManager.read_levels()
	if data.is_empty() or not "levels" in data: return

	var buttons_to_animate = []
	var stars_to_animate = []

	for level_data in data["levels"]:
		var level_id = int(level_data["id"])
		var stars_earned = int(level_data["stars_earned"])
		
		if level_id == 5: continue # 5-й уровень не показываем в обычном списке, он открывается через диалог

		var panel = get_node_or_null("PanelMain" + str(level_id))
		if panel:
			panel.visible = true
			buttons_to_animate.append(panel)

		var star_container = get_node_or_null("ZvzdContainer" + str(level_id))
		if not star_container: star_container = get_node_or_null("ZvezdContainer" + str(level_id))
			
		_apply_stars_to_container(star_container, stars_earned, stars_to_animate)

	await get_tree().process_frame
	_animate_buttons_appearance(buttons_to_animate)
	_animate_stars(stars_to_animate)
	_animate_title()

func _animate_buttons_appearance(buttons: Array):
	for i in range(buttons.size()):
		var btn = buttons[i]
		if btn is Control:
			btn.pivot_offset = btn.size / 2
			btn.modulate.a = 0.0
			var start_y = btn.position.y
			btn.position.y += 50
			var tween = create_tween().set_parallel(true)
			tween.tween_property(btn, "modulate:a", 1.0, 0.3).set_delay(i * 0.1)
			tween.tween_property(btn, "position:y", start_y, 0.3).set_delay(i * 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _animate_stars(stars: Array):
	for i in range(stars.size()):
		var star = stars[i]
		if star is Control:
			star.modulate.a = 0.0
			var tween = create_tween()
			tween.tween_property(star, "modulate:a", 1.0, 0.3).set_delay(i * 0.05)

func _animate_title():
	var title = find_child("Title", true, false)
	if title and title is Control:
		title.pivot_offset = title.size / 2
		title.modulate.a = 0.0
		title.scale = Vector2(0.8, 0.8)
		var tween = create_tween().set_parallel(true)
		tween.tween_property(title, "modulate:a", 1.0, 0.5)
		tween.tween_property(title, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_button_level_1_pressed() -> void: get_tree().change_scene_to_file("res://scene/Level1.tscn")
func _on_button_level_2_pressed() -> void: get_tree().change_scene_to_file("res://scene/Level2.tscn")
func _on_button_level_3_pressed() -> void: get_tree().change_scene_to_file("res://scene/Level3.tscn")
func _on_button_level_4_pressed() -> void: get_tree().change_scene_to_file("res://scene/Level4.tscn")
func _on_button_pressed() -> void: get_tree().change_scene_to_file("res://scene/mainScene.tscn")
