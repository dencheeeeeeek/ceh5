extends Control

const COLOR_EARNED = Color("#4D6FC4")
const COLOR_EMPTY = Color("#333333")
var DEBUG := OS.is_debug_build()

func _ready():
	# Показываем 4-й уровень (и его звёзды), если они есть на сцене
	var p4 = get_node_or_null("PanelMain4")
	if p4: p4.visible = true
	var z4 = get_node_or_null("ZvzdContainer4")
	if z4: z4.visible = true
	load_levels_data()

func load_levels_data():
	var data = SaveManager.read_levels()
	if data.is_empty() or not "levels" in data: return
	
	var buttons_to_animate = []
	var stars_to_animate = []
	var found_level_4 := false
	
	for level_data in data["levels"]:
		var level_id = int(level_data["id"])
		if level_id == 4:
			found_level_4 = true
		var stars_earned = int(level_data["stars_earned"])
		
		# Собираем панели уровней (PanelMain1..4)
		var panel = get_node_or_null("PanelMain" + str(level_id))
		if panel:
			panel.visible = true
			buttons_to_animate.append(panel)
			_setup_button_hover(panel)
			
		# Собираем контейнеры звезд
		var star_container = get_node_or_null("ZvzdContainer" + str(level_id))
		if star_container:
			star_container.visible = true
			star_container.clip_contents = true 
			
			var hbox = star_container.get_node_or_null("HBoxContainer")
			if hbox:
				for i in range(min(3, hbox.get_child_count())):
					var star_root = hbox.get_child(i)
					var texture = star_root.find_child("*", true, false)
					if texture and texture is TextureRect:
						texture.custom_minimum_size = Vector2(32, 32)
						texture.size = Vector2(32, 32)
						texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						
						if i < stars_earned:
							texture.modulate = COLOR_EARNED
						else:
							texture.modulate = COLOR_EMPTY
							
						stars_to_animate.append(texture)

	# Если в SaveManager ещё нет записи для 4-го уровня — всё равно подключаем панель и звёзды
	if not found_level_4:
		var p4 = get_node_or_null("PanelMain4")
		if p4:
			p4.visible = true
			buttons_to_animate.append(p4)
			_setup_button_hover(p4)
		var z4 = get_node_or_null("ZvzdContainer4")
		if z4:
			z4.visible = true
			var hbox4 = z4.get_node_or_null("HBoxContainer")
			if hbox4:
				for i in range(min(3, hbox4.get_child_count())):
					var star_root = hbox4.get_child(i)
					var texture = star_root.find_child("*", true, false)
					if texture and texture is TextureRect:
						texture.custom_minimum_size = Vector2(32, 32)
						texture.size = Vector2(32, 32)
						texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						texture.modulate = COLOR_EMPTY
						stars_to_animate.append(texture)
	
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
			var start_y = star.position.y
			star.position.y += 10
			
			var tween = create_tween().set_parallel(true)
			tween.tween_property(star, "modulate:a", 1.0, 0.3).set_delay(i * 0.1)
			tween.tween_property(star, "position:y", start_y, 0.3).set_delay(i * 0.1)

func _animate_title():
	var title = find_child("Title", true, false)
	if title and title is Control:
		title.pivot_offset = title.size / 2
		title.modulate.a = 0.0
		title.scale = Vector2(0.8, 0.8)
		var tween = create_tween().set_parallel(true)
		tween.tween_property(title, "modulate:a", 1.0, 0.5)
		tween.tween_property(title, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _setup_button_hover(panel: Control):
	var btn = panel.find_child("ButtonLevel*", true, false)
	if not btn or not btn is Button: return
	btn.pivot_offset = btn.size / 2
	btn.mouse_entered.connect(func(): _hover_btn(btn, true))
	btn.mouse_exited.connect(func(): _hover_btn(btn, false))
	btn.button_down.connect(func(): _press_btn(btn, true))
	btn.button_up.connect(func(): _press_btn(btn, false))

func _hover_btn(btn: Button, hover: bool):
	var tween = create_tween()
	if hover: tween.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.1)
	else: tween.tween_property(btn, "scale", Vector2.ONE, 0.1)

func _press_btn(btn: Button, pressed: bool):
	var tween = create_tween()
	if pressed: tween.tween_property(btn, "scale", Vector2(0.95, 0.95), 0.05)
	else: tween.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.05)

func _on_button_level_1_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level1.tscn")

func _on_button_level_2_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level2.tscn")

func _on_button_level_3_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level3.tscn")

func _on_button_level_4_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Level4.tscn")

func _on_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/mainScene.tscn")
