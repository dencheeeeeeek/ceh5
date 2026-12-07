extends PanelContainer

signal delete_requested(index: int)
signal swap_requested(from_index: int, to_index: int)

var my_index: int = -1

func _ready():
	mouse_filter = Control.MOUSE_FILTER_PASS
	var hbox = get_node_or_null("HBoxContainer") as Control
	if hbox:
		hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	var label = get_node_or_null("HBoxContainer/CmdLabel") as Control
	if label:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var del_btn = get_node_or_null("HBoxContainer/DeleteBtn") as Control
	if del_btn:
		del_btn.mouse_filter = Control.MOUSE_FILTER_PASS

func setup(index: int, text: String, font: Font):
	my_index = index
	var label = $HBoxContainer/CmdLabel
	label.text = str(index + 1) + ". " + text
	if font:
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 20)

	var del_btn = $HBoxContainer/DeleteBtn
	if not del_btn.pressed.is_connected(_on_delete_pressed):
		del_btn.pressed.connect(_on_delete_pressed)

func _on_delete_pressed():
	delete_requested.emit(my_index)

func _is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

# ==========================================
# ЛОГИКА DRAG-AND-DROP (ПЕРЕТАСКИВАНИЕ)
# ==========================================

func _get_drag_data(at_position: Vector2) -> Variant:
	if _is_touch_device():
		return null

	var preview = PanelContainer.new()
	preview.custom_minimum_size = Vector2(150, 40)
	preview.modulate = Color(1, 1, 1, 0.7)

	if has_theme_stylebox_override("panel"):
		preview.add_theme_stylebox_override("panel", get_theme_stylebox("panel"))

	var preview_label = Label.new()
	preview_label.text = "Тащим: " + str(my_index + 1)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.add_child(preview_label)

	set_drag_preview(preview)

	return {"type": "command_slot", "index": my_index}

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if _is_touch_device():
		return false
	if typeof(data) == TYPE_DICTIONARY and data.has("type") and data["type"] == "command_slot":
		return true
	return false

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _is_touch_device():
		return
	if data["index"] != my_index:
		swap_requested.emit(data["index"], my_index)
