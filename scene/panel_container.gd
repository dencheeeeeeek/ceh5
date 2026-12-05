extends PanelContainer

var vbox: VBoxContainer
var scroll_container: ScrollContainer
var slot_scene = preload("res://ui/CommandSlot.tscn") 

signal command_deleted(index: int)
signal commands_swapped(from_idx: int, to_idx: int) 

# Переменные для ручной обработки свайпа (сохранено с прошлых правок)
var _is_dragging_scroll = false
var _drag_start_pos = Vector2.ZERO
var _drag_start_scroll = 0.0
const SCROLL_DEADZONE = 15.0

func _ready():
	if not has_node("ScrollContainer"):
		scroll_container = ScrollContainer.new()
		scroll_container.name = "ScrollContainer"
		scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll_container.offset_left = 20
		scroll_container.offset_top = 10
		scroll_container.offset_right = -10
		scroll_container.offset_bottom = -10
		
		scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED 
		scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll_container.clip_contents = true
		
		vbox = VBoxContainer.new()
		vbox.name = "VBoxContainer"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL 
		vbox.add_theme_constant_override("separation", 5) 
		
		scroll_container.add_child(vbox)
		add_child(scroll_container)
	else:
		scroll_container = get_node("ScrollContainer")
		vbox = scroll_container.get_node_or_null("VBoxContainer")
		
		var vbar = scroll_container.get_v_scroll_bar()
		if vbar:
			vbar.custom_minimum_size = Vector2(20, 0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_is_dragging_scroll = false
			_drag_start_pos = event.position
			_drag_start_scroll = scroll_container.scroll_vertical
		else:
			_is_dragging_scroll = false

	elif event is InputEventScreenDrag:
		if not _is_dragging_scroll:
			if abs(event.position.y - _drag_start_pos.y) > SCROLL_DEADZONE:
				_is_dragging_scroll = true
		
		if _is_dragging_scroll:
			scroll_container.scroll_vertical = int(_drag_start_scroll - (event.position.y - _drag_start_pos.y))
			accept_event()

func clear_list():
	if vbox:
		for child in vbox.get_children():
			child.queue_free()

# ==========================================
# ОБНОВЛЕННЫЙ draw_commands (со стрелками)
# ==========================================
func draw_commands(commands_array: Array, translate_dict: Dictionary, custom_font: Font):
	clear_list()
	if not vbox: return
	
	for i in range(commands_array.size()):
		var cmd_name = commands_array[i]
		var display_name = translate_dict.get(cmd_name, cmd_name)
		
		# Если хочешь сохранить drag-and-drop, используем слот, 
		# но переделываем его под кнопки.
		var slot = slot_scene.instantiate()
		if slot:
			slot.setup(i, display_name, custom_font)
			slot.delete_requested.connect(_on_slot_delete_requested)
			slot.swap_requested.connect(_on_slot_swap_requested)
			vbox.add_child(slot)
			
			# --- ДОБАВЛЯЕМ СТРЕЛКИ В СЛОТ ---
			# Находим HBoxContainer внутри слота, куда мы добавим кнопки
			var hbox = slot.get_node_or_null("HBoxContainer")
			if hbox:
				# Настраиваем отступы
				hbox.add_theme_constant_override("separation", 8)
				
				# Кнопка ВВЕРХ
				var btn_up = Button.new()
				btn_up.text = "▲"
				btn_up.custom_minimum_size = Vector2(40, 40)
				btn_up.add_theme_font_size_override("font_size", 20)
				btn_up.tooltip_text = "Вверх"
				btn_up.disabled = (i == 0) # Первую нельзя поднять
				btn_up.pressed.connect(func(): commands_swapped.emit(i, i - 1))
				
				# Кнопка ВНИЗ
				var btn_down = Button.new()
				btn_down.text = "▼"
				btn_down.custom_minimum_size = Vector2(40, 40)
				btn_down.add_theme_font_size_override("font_size", 20)
				btn_down.tooltip_text = "Вниз"
				btn_down.disabled = (i == commands_array.size() - 1) # Последнюю нельзя опустить
				btn_down.pressed.connect(func(): commands_swapped.emit(i, i + 1))
				
				# Вставляем кнопки перед кнопкой удаления (предполагаем, что она уже есть)
				# Если удаление тоже в hbox, добавим перед ней.
				hbox.add_child(btn_up)
				hbox.add_child(btn_down)

func _on_slot_delete_requested(index: int):
	command_deleted.emit(index)

func _on_slot_swap_requested(from_idx: int, to_idx: int):
	commands_swapped.emit(from_idx, to_idx)
