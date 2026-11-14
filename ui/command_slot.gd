extends PanelContainer

signal delete_requested(index: int)
signal swap_requested(from_index: int, to_index: int) 

var my_index: int = -1

func setup(index: int, text: String, font: Font):
	my_index = index
	var label = $HBoxContainer/CmdLabel
	label.text = str(index + 1) + ". " + text
	if font:
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 20)
		
	$HBoxContainer/DeleteBtn.pressed.connect(_on_delete_pressed)

func _on_delete_pressed():
	delete_requested.emit(my_index)

# ==========================================
# ЛОГИКА DRAG-AND-DROP (ПЕРЕТАСКИВАНИЕ)
# ==========================================

func _get_drag_data(at_position: Vector2) -> Variant:
	# Создаем визуальную копию для перетаскивания
	var preview = PanelContainer.new()
	preview.custom_minimum_size = Vector2(150, 40) 
	preview.modulate = Color(1, 1, 1, 0.7) # Полупрозрачность
	
	# Копируем стиль (фон) текущей кнопки
	if has_theme_stylebox_override("panel"):
		preview.add_theme_stylebox_override("panel", get_theme_stylebox("panel"))
		
	# Копируем текст
	var preview_label = Label.new()
	preview_label.text = "Тащим: " + str(my_index + 1)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.add_child(preview_label)
	
	# Отправляем как превью
	set_drag_preview(preview)
	
	return {"type": "command_slot", "index": my_index}

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	# Разрешаем бросать только если это такая же кнопка
	if typeof(data) == TYPE_DICTIONARY and data.has("type") and data["type"] == "command_slot":
		return true
	return false

func _drop_data(at_position: Vector2, data: Variant) -> void:
	# Если бросили на другую кнопку, меняем их местами
	if data["index"] != my_index:
		swap_requested.emit(data["index"], my_index)
