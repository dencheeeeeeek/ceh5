extends PanelContainer

var vbox: VBoxContainer
var scroll_container: ScrollContainer
var slot_scene = preload("res://ui/CommandSlot.tscn")

signal command_deleted(index: int)
signal commands_swapped(from_idx: int, to_idx: int)

var _tracking_touch := false
var _scrolling := false
var _touch_start_pos := Vector2.ZERO
var _scroll_start_val := 0.0
const SCROLL_THRESHOLD := 14.0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_PASS

	if not has_node("ScrollContainer"):
		scroll_container = ScrollContainer.new()
		scroll_container.name = "ScrollContainer"
		scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scroll_container.offset_left = 20
		scroll_container.offset_top = 10
		scroll_container.offset_right = -74
		scroll_container.offset_bottom = -10

		scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		scroll_container.clip_contents = true
		scroll_container.mouse_filter = Control.MOUSE_FILTER_PASS

		vbox = VBoxContainer.new()
		vbox.name = "VBoxContainer"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.mouse_filter = Control.MOUSE_FILTER_PASS
		vbox.add_theme_constant_override("separation", 5)

		scroll_container.add_child(vbox)
		add_child(scroll_container)
	else:
		scroll_container = get_node("ScrollContainer")
		scroll_container.offset_right = -74
		scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		scroll_container.mouse_filter = Control.MOUSE_FILTER_PASS
		vbox = scroll_container.get_node_or_null("VBoxContainer")
		if vbox:
			vbox.mouse_filter = Control.MOUSE_FILTER_PASS

	_setup_scrollbar()

func _setup_scrollbar() -> void:
	if not scroll_container:
		return
	var vbar := scroll_container.get_v_scroll_bar()
	if not vbar:
		return

	# Очень широкая полоса и ползунок для удобного хвата пальцем
	vbar.custom_minimum_size = Vector2(68, 120)
	vbar.size_flags_horizontal = Control.SIZE_SHRINK_END

	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05, 0.08, 0.12, 0.5)
	track.corner_radius_top_left = 16
	track.corner_radius_top_right = 16
	track.corner_radius_bottom_left = 16
	track.corner_radius_bottom_right = 16
	track.content_margin_left = 4
	track.content_margin_right = 4

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.92, 0.95, 1.0, 0.9)
	grabber.corner_radius_top_left = 16
	grabber.corner_radius_top_right = 16
	grabber.corner_radius_bottom_left = 16
	grabber.corner_radius_bottom_right = 16
	grabber.content_margin_left = 8
	grabber.content_margin_right = 8
	grabber.content_margin_top = 18
	grabber.content_margin_bottom = 18

	var grabber_hover := grabber.duplicate()
	grabber_hover.bg_color = Color(1.0, 1.0, 1.0, 0.98)

	var grabber_pressed := StyleBoxFlat.new()
	grabber_pressed.bg_color = Color(0.35, 0.78, 1.0, 1.0)
	grabber_pressed.corner_radius_top_left = 16
	grabber_pressed.corner_radius_top_right = 16
	grabber_pressed.corner_radius_bottom_left = 16
	grabber_pressed.corner_radius_bottom_right = 16
	grabber_pressed.content_margin_left = 8
	grabber_pressed.content_margin_right = 8
	grabber_pressed.content_margin_top = 18
	grabber_pressed.content_margin_bottom = 18

	vbar.add_theme_stylebox_override("scroll", track)
	vbar.add_theme_stylebox_override("scroll_focus", track)
	vbar.add_theme_stylebox_override("grabber", grabber)
	vbar.add_theme_stylebox_override("grabber_highlight", grabber_hover)
	vbar.add_theme_stylebox_override("grabber_pressed", grabber_pressed)

func _input(event: InputEvent) -> void:
	if not scroll_container or not is_visible_in_tree():
		return

	var rect := scroll_container.get_global_rect()

	if event is InputEventScreenTouch:
		if event.pressed:
			if rect.has_point(event.position):
				_tracking_touch = true
				_scrolling = false
				_touch_start_pos = event.position
				_scroll_start_val = float(scroll_container.scroll_vertical)
		else:
			_tracking_touch = false
			_scrolling = false

	elif event is InputEventScreenDrag and _tracking_touch:
		var dy: float = event.position.y - _touch_start_pos.y
		var dx: float = event.position.x - _touch_start_pos.x

		if not _scrolling and abs(dy) > SCROLL_THRESHOLD and abs(dy) > abs(dx):
			_scrolling = true

		if _scrolling:
			scroll_container.scroll_vertical = int(_scroll_start_val - dy)
			get_viewport().set_input_as_handled()

func clear_list():
	if vbox:
		for child in vbox.get_children():
			child.queue_free()

func draw_commands(commands_array: Array, translate_dict: Dictionary, custom_font: Font):
	clear_list()
	if not vbox:
		return

	for i in range(commands_array.size()):
		var cmd_name = commands_array[i]
		var display_name = translate_dict.get(cmd_name, cmd_name)

		var slot = slot_scene.instantiate()
		if slot:
			slot.mouse_filter = Control.MOUSE_FILTER_PASS
			slot.setup(i, display_name, custom_font)
			slot.delete_requested.connect(_on_slot_delete_requested)
			slot.swap_requested.connect(_on_slot_swap_requested)
			vbox.add_child(slot)

			var del_btn = slot.get_node_or_null("HBoxContainer/DeleteBtn") as Control
			if del_btn:
				del_btn.mouse_filter = Control.MOUSE_FILTER_PASS

			var hbox = slot.get_node_or_null("HBoxContainer")
			if hbox:
				hbox.mouse_filter = Control.MOUSE_FILTER_PASS
				hbox.add_theme_constant_override("separation", 8)

				var btn_up = Button.new()
				btn_up.text = "▲"
				btn_up.custom_minimum_size = Vector2(40, 40)
				btn_up.add_theme_font_size_override("font_size", 20)
				btn_up.tooltip_text = "Вверх"
				btn_up.mouse_filter = Control.MOUSE_FILTER_PASS
				btn_up.disabled = (i == 0)
				btn_up.pressed.connect(func(): commands_swapped.emit(i, i - 1))

				var btn_down = Button.new()
				btn_down.text = "▼"
				btn_down.custom_minimum_size = Vector2(40, 40)
				btn_down.add_theme_font_size_override("font_size", 20)
				btn_down.tooltip_text = "Вниз"
				btn_down.mouse_filter = Control.MOUSE_FILTER_PASS
				btn_down.disabled = (i == commands_array.size() - 1)
				btn_down.pressed.connect(func(): commands_swapped.emit(i, i + 1))

				hbox.add_child(btn_up)
				hbox.add_child(btn_down)

func _on_slot_delete_requested(index: int):
	command_deleted.emit(index)

func _on_slot_swap_requested(from_idx: int, to_idx: int):
	commands_swapped.emit(from_idx, to_idx)
