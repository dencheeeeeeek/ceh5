extends PanelContainer

var vbox: VBoxContainer
var slot_scene = preload("res://ui/CommandSlot.tscn") 

signal command_deleted(index: int)
signal commands_swapped(from_idx: int, to_idx: int) 

func _ready():
	if not has_node("ScrollContainer"):
		var scroll = ScrollContainer.new()
		scroll.name = "ScrollContainer"
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll.offset_left = 20
		scroll.offset_top = 10
		scroll.offset_right = -10
		scroll.offset_bottom = -10
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED 
		
		vbox = VBoxContainer.new()
		vbox.name = "VBoxContainer"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL 
		vbox.add_theme_constant_override("separation", 5) 
		
		scroll.add_child(vbox)
		add_child(scroll)

func clear_list():
	if has_node("ScrollContainer/VBoxContainer"):
		var container = get_node("ScrollContainer/VBoxContainer")
		for child in container.get_children():
			child.queue_free()

func draw_commands(commands_array: Array, translate_dict: Dictionary, custom_font: Font):
	clear_list()
	var vbox_container = get_node_or_null("ScrollContainer/VBoxContainer")
	if not vbox_container: return
	
	for i in range(commands_array.size()):
		var cmd_name = commands_array[i]
		var display_name = translate_dict.get(cmd_name, cmd_name)
		
		var slot = slot_scene.instantiate()
		if slot:
			slot.setup(i, display_name, custom_font)
			slot.delete_requested.connect(_on_slot_delete_requested)
			slot.swap_requested.connect(_on_slot_swap_requested)
			vbox_container.add_child(slot)

func _on_slot_delete_requested(index: int):
	command_deleted.emit(index)

func _on_slot_swap_requested(from_idx: int, to_idx: int):
	commands_swapped.emit(from_idx, to_idx)
