extends PanelContainer

var vbox: VBoxContainer
var scroll_container: ScrollContainer
var slot_scene = preload("res://ui/CommandSlot.tscn") 

signal command_deleted(index: int)
signal commands_swapped(from_idx: int, to_idx: int) 

# Переменные для ручной обработки свайпа
var _is_dragging_scroll = false
var _drag_start_pos = Vector2.ZERO
var _drag_start_scroll = 0.0
const SCROLL_DEADZONE = 15.0 # Если палец сдвинулся меньше чем на 15px, это клик, а не скролл

func _ready():
	if not has_node("ScrollContainer"):
		scroll_container = ScrollContainer.new()
		scroll_container.name = "ScrollContainer"
		scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll_container.offset_left = 20
		scroll_container.offset_top = 10
		scroll_container.offset_right = -10
		scroll_container.offset_bottom = -10
		
		# Настройки для тача
		scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED 
		scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll_container.scroll_deadzone = 0 # Мы обрабатываем деадзону вручную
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
		
		# Увеличиваем полоску прокрутки для пальца
		var vbar = scroll_container.get_v_scroll_bar()
		if vbar:
			vbar.custom_minimum_size = Vector2(20, 0)

# ==========================================
# РУЧНАЯ ОБРАБОТКА СВАЙПА (Тач)
# ==========================================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_is_dragging_scroll = false
			_drag_start_pos = event.position
			_drag_start_scroll = scroll_container.scroll_vertical
		else:
			_is_dragging_scroll = false

	elif event is InputEventScreenDrag:
		# Если палец сдвинулся достаточно далеко, начинаем скроллить
		if not _is_dragging_scroll:
			if abs(event.position.y - _drag_start_pos.y) > SCROLL_DEADZONE:
				_is_dragging_scroll = true
		
		if _is_dragging_scroll:
			# Скроллим контейнер вручную (инвертируем, так как палец вниз = скролл вверх)
			scroll_container.scroll_vertical = int(_drag_start_scroll - (event.position.y - _drag_start_pos.y))
			accept_event() # Поглощаем событие, чтобы оно не улетало в drag-and-drop команд

# ==========================================
# ОСТАЛЬНАЯ ЛОГИКА (Без изменений)
# ==========================================
func clear_list():
	if vbox:
		for child in vbox.get_children():
			child.queue_free()

func draw_commands(commands_array: Array, translate_dict: Dictionary, custom_font: Font):
	clear_list()
	if not vbox: return
	
	for i in range(commands_array.size()):
		var cmd_name = commands_array[i]
		var display_name = translate_dict.get(cmd_name, cmd_name)
		
		var slot = slot_scene.instantiate()
		if slot:
			slot.setup(i, display_name, custom_font)
			slot.delete_requested.connect(_on_slot_delete_requested)
			slot.swap_requested.connect(_on_slot_swap_requested)
			vbox.add_child(slot)

func _on_slot_delete_requested(index: int):
	command_deleted.emit(index)

func _on_slot_swap_requested(from_idx: int, to_idx: int):
	commands_swapped.emit(from_idx, to_idx)
