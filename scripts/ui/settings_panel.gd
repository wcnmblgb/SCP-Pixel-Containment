extends CanvasLayer
## 设置面板：音量 / 灵敏度 / 触屏布局 / 按键绑定（每一项独立成行，暂停时也能调）

signal closed()

const ACCENT := Color("#63E6C4")
const WARN := Color("#F2C14E")

var _root: Control
var _capture_action := ""
var _capture_button: Button = null
var _layout_button: Button
var _touch_check: CheckBox

var _list: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	_build()
	visible = true


func open() -> void:
	visible = true
	_refresh_all()
	if _root != null:
		_root.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(_root, "modulate:a", 1.0, 0.15)


func close() -> void:
	_capture_action = ""
	if _capture_button != null:
		_capture_button.text = Settings.binding_text(str(_capture_action_label))
	visible = false
	closed.emit()


var _capture_action_label := ""


func _style(bg: Color, border: Color, radius := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _label(text: String, size := 14, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, width := 150.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 34)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _style(Color(0.1, 0.16, 0.2, 0.95), Color(0.4, 0.7, 0.65)))
	button.add_theme_stylebox_override("hover", _style(Color(0.16, 0.26, 0.28, 0.98), Color.WHITE))
	button.add_theme_stylebox_override("pressed", _style(Color(0.08, 0.12, 0.14, 1.0), ACCENT))
	return button


func _divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.12)
	line.custom_minimum_size = Vector2(0, 1)
	return line


func _slider_row(title: String, hint: String, value: float, min_value: float, max_value: float, step: float, on_change: Callable, as_percent := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := _label(title, 14)
	label.custom_minimum_size = Vector2(150, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(300, 26)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value_label := _label("%d%%" % int(round(value * 100.0)) if as_percent else "x%.2f" % value, 13, WARN)
	value_label.custom_minimum_size = Vector2(60, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%d%%" % int(round(v * 100.0)) if as_percent else "x%.2f" % v
		on_change.call(v)
	)
	if hint != "":
		row.tooltip_text = hint
	return row


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 660)
	panel.add_theme_stylebox_override("panel", _style(Color(0.06, 0.08, 0.1, 0.98), Color(0.4, 0.55, 0.6), 10))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := _label("设置", 22, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := _button("关闭（Esc）", 120)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 540)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 9)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	# 1. 音量（三项独立）
	_list.add_child(_label("声音", 16, Color(0.8, 0.9, 0.95)))
	_list.add_child(_slider_row("主音量", "整体音量（暂停时也能实时调整）", Settings.master_volume, 0.0, 1.0, 0.01, Settings.set_master_volume))
	_list.add_child(_slider_row("背景音乐", "肉鸽模式 BGM 音量", Settings.bgm_volume, 0.0, 1.0, 0.01, Settings.set_bgm_volume))
	_list.add_child(_slider_row("音效", "攻击 / 受击 / 交互音效", Settings.sfx_volume, 0.0, 1.0, 0.01, Settings.set_sfx_volume))
	_list.add_child(_divider())

	# 2. 灵敏度
	_list.add_child(_label("灵敏度", 16, Color(0.8, 0.9, 0.95)))
	_list.add_child(_slider_row("鼠标灵敏度", "镜头随准星前探的距离（1.00 = 默认）", Settings.mouse_sensitivity, 0.4, 2.0, 0.05, Settings.set_mouse_sensitivity, false))
	_list.add_child(_slider_row("摇杆灵敏度", "手机虚拟摇杆的转向倍率", Settings.touch_sensitivity, 0.5, 2.0, 0.05, Settings.set_touch_sensitivity, false))
	_list.add_child(_divider())

	# 3. 触屏虚拟按键
	_list.add_child(_label("触屏 / 虚拟按键", 16, Color(0.8, 0.9, 0.95)))
	var touch_row := HBoxContainer.new()
	touch_row.add_theme_constant_override("separation", 12)
	var touch_label := _label("启用虚拟摇杆与按键", 14)
	touch_label.custom_minimum_size = Vector2(220, 0)
	touch_row.add_child(touch_label)
	_touch_check = CheckBox.new()
	_touch_check.button_pressed = Settings.touch_enabled
	_touch_check.text = "开启" if Settings.touch_enabled else "关闭"
	_touch_check.toggled.connect(func(on: bool) -> void:
		Settings.set_touch_enabled(on)
		_touch_check.text = "开启" if on else "关闭"
	)
	touch_row.add_child(_touch_check)
	_layout_button = _button("编辑按键位置", 140)
	_layout_button.pressed.connect(_on_edit_layout)
	touch_row.add_child(_layout_button)
	_list.add_child(touch_row)
	var layout_hint := _label("进入游戏后点「编辑按键位置」，可拖动摇杆与按钮到顺手的位置，再点「保存布局」。", 12, Color(0.65, 0.72, 0.78))
	layout_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(layout_hint)
	var reset_layout := _button("恢复默认布局", 140)
	reset_layout.pressed.connect(func() -> void:
		Settings.reset_touch_layout()
	)
	_list.add_child(reset_layout)
	_list.add_child(_divider())

	# 4. 按键绑定
	_list.add_child(_label("按键绑定（点击按钮后按下新键，Esc 取消）", 16, Color(0.8, 0.9, 0.95)))
	for action in Settings.DEFAULT_BINDINGS:
		var b := _button(Settings.binding_text(str(action)), 170)
		b.set_meta("action", str(action))
		b.pressed.connect(_on_bind_pressed.bind(str(action), b))
		var action_row := HBoxContainer.new()
		action_row.add_theme_constant_override("separation", 10)
		var action_label := _label(str(Settings.ACTION_LABELS.get(action, action)), 14)
		action_label.custom_minimum_size = Vector2(180, 0)
		action_row.add_child(action_label)
		action_row.add_child(b)
		_list.add_child(action_row)
	var reset_row := HBoxContainer.new()
	var reset_bindings := _button("恢复默认按键", 160)
	reset_bindings.pressed.connect(func() -> void:
		Settings.reset_bindings()
		_refresh_bind_buttons()
	)
	reset_row.add_child(reset_bindings)
	_list.add_child(reset_row)

	vbox.add_child(_label("提示：设置会自动保存，下次启动仍然生效。", 12, Color(0.6, 0.68, 0.72)))


func _refresh_all() -> void:
	if _touch_check != null:
		_touch_check.button_pressed = Settings.touch_enabled
		_touch_check.text = "开启" if Settings.touch_enabled else "关闭"
	_refresh_bind_buttons()


func _refresh_bind_buttons() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		if child is HBoxContainer:
			for sub in child.get_children():
				if sub is Button and sub.has_meta("action"):
					var action := str(sub.get_meta("action"))
					sub.text = Settings.binding_text(action)


func _on_bind_pressed(action: String, button: Button) -> void:
	_capture_action = action
	_capture_action_label = action
	_capture_button = button
	button.text = "按下新按键…"


func _on_edit_layout() -> void:
	Settings.touch_editing = true
	Settings.set_touch_enabled(true)
	if _touch_check != null:
		_touch_check.button_pressed = true
		_touch_check.text = "开启"
	close()


func _input(event: InputEvent) -> void:
	if not visible:
		if Settings.touch_editing and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			Settings.touch_editing = false
		return
	if _capture_action == "":
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_capture_action = ""
			if _capture_button != null:
				_capture_button.text = Settings.binding_text(_capture_action_label)
			return
		Settings.set_binding(_capture_action, "key", event.physical_keycode)
		_capture_action = ""
		if _capture_button != null:
			_capture_button.text = Settings.binding_text(_capture_action_label)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		Settings.set_binding(_capture_action, "mouse", event.button_index)
		_capture_action = ""
		if _capture_button != null:
			_capture_button.text = Settings.binding_text(_capture_action_label)
		get_viewport().set_input_as_handled()
