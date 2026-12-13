extends CanvasLayer
## 手机/触屏端虚拟摇杆与按键：位置、大小可在设置里拖动调整并保存

signal action_requested(action: String)

const BASE_RADIUS := 52.0

var _pads: Dictionary = {}
var _save_button: Button
var _edit_hint: Label
var _inventory_open := false


class TouchPad extends Control:
	signal action_pressed(action: String)
	signal layout_dragged(key: String, normalized: Vector2)

	var pad_key := ""
	var caption := ""
	var is_joystick := false
	var action := ""
	var radius := 40.0
	var base_radius := 40.0
	var editing := false

	var _hover := false
	var _pressing := false
	var _drag_start := Vector2.ZERO
	var _knob := Vector2.ZERO
	var _touch_index := -1
	var _fired_button := false
	var _touch_mode := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hover = false; queue_redraw())

	func _draw() -> void:
		var center := size * 0.5
		var base_color := Color(0.1, 0.85, 0.72, 0.22 if not editing else 0.32)
		if _hover:
			base_color.a += 0.08
		draw_circle(center, radius, base_color)
		var border := Color(0.63, 0.9, 0.8, 0.85) if not editing else Color(1.0, 0.78, 0.3, 0.95)
		draw_arc(center, radius, 0.0, TAU, 40, border, 2.0, true)
		if is_joystick:
			draw_circle(center + _knob, radius * 0.42, Color(1, 1, 1, 0.35))
			draw_arc(center + _knob, radius * 0.42, 0.0, TAU, 24, Color(1, 1, 1, 0.7), 1.5, true)
		if caption != "":
			var font := ThemeDB.fallback_font
			var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, center - Vector2(w * 0.5, -radius - 6.0), caption,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))
		if editing:
			draw_string(ThemeDB.fallback_font, center + Vector2(-radius * 0.5, radius + 16.0),
				"拖动", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.4, 0.9))

	func _gui_input(event: InputEvent) -> void:
		# 触屏设备（或用过真实触摸）上只走 _input 的触摸路径，避免模拟鼠标继续写向量
		if (DisplayServer.is_touchscreen_available() or _touch_mode) and not editing:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressing = true
				_drag_start = event.position
				if editing:
					accept_event()
					return
				if is_joystick:
					_update_joystick(event.position)
				elif not _fired_button:
					_fired_button = true
					action_pressed.emit(action)
			else:
				_pressing = false
				if is_joystick and not editing:
					# 必须同时清掉 Settings 里的向量：触摸松手时模拟鼠标的 release 也会走到这里，
					# 只清视觉 knob 会让旧方向继续生效，人物就一直走
					release()
				else:
					_fired_button = false
			accept_event()
		elif event is InputEventMouseMotion and _pressing:
			if editing:
				var delta: Vector2 = event.position - _drag_start
				position += delta
				_drag_start = event.position
				var vp := get_viewport_rect().size
				layout_dragged.emit(pad_key, (position + size * 0.5) / vp)
				accept_event()
				return
			if is_joystick:
				_update_joystick(event.position)
				accept_event()

	func _update_joystick(local_pos: Vector2) -> void:
		var center := size * 0.5
		var offset := (local_pos - center).limit_length(radius)
		_knob = offset
		queue_redraw()
		Settings.set_joystick_vector(offset / radius)

	func release() -> void:
		_pressing = false
		_fired_button = false
		_knob = Vector2.ZERO
		queue_redraw()
		if is_joystick:
			Settings.set_joystick_vector(Vector2.ZERO)

	func reset_input() -> void:
		_touch_index = -1
		release()

	## 触摸路径：用真实触摸事件按手指 index 跟踪。
	## 只用 GUI 的模拟鼠标会在双指（摇杆 + 攻击键）时串味，手指滑出控件后又收不到 release，
	## 于是 joystick_vector 卡在最后的方向上，人物就会一直走。
	func _input(event: InputEvent) -> void:
		if editing or not is_visible_in_tree() or Settings.touch_editing:
			return
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			_touch_mode = true
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed:
				if _touch_index == -1 and _hit_test(touch.position):
					_touch_index = touch.index
					_pressing = true
					_on_press(touch.position)
					get_viewport().set_input_as_handled()
			elif touch.index == _touch_index:
				_touch_index = -1
				release()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == _touch_index:
				_on_press(drag.position)
				get_viewport().set_input_as_handled()

	func _hit_test(screen_pos: Vector2) -> bool:
		return get_global_rect().grow(radius * 0.35).has_point(screen_pos)

	func _on_press(screen_pos: Vector2) -> void:
		var local := screen_pos - get_global_rect().position
		if is_joystick:
			_update_joystick(local)
		elif not _fired_button:
			_fired_button = true
			action_pressed.emit(action)

	func _exit_tree() -> void:
		if is_joystick:
			Settings.set_joystick_vector(Vector2.ZERO)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	Settings.touch_layout_changed.connect(_apply_layout)
	Settings.bindings_changed.connect(_refresh_captions)
	Settings.settings_changed.connect(_refresh_captions)
	EventBus.inventory_toggled.connect(_on_inventory_toggled)
	_apply_layout()
	_update_visibility()


func _pad_defs() -> Array:
	return [
		{"key": "joystick", "caption": "移动", "joystick": true, "action": "", "radius": BASE_RADIUS},
		{"key": "attack", "caption": "攻击", "joystick": false, "action": "attack", "radius": 42.0},
		{"key": "interact", "caption": "交互", "joystick": false, "action": "interact", "radius": 34.0},
		{"key": "inventory", "caption": "背包", "joystick": false, "action": "inventory", "radius": 30.0},
		{"key": "drop", "caption": "丢弃", "joystick": false, "action": "drop", "radius": 26.0},
		{"key": "pause", "caption": "暂停", "joystick": false, "action": "pause", "radius": 26.0},
	]


func _build() -> void:
	for def in _pad_defs():
		var pad := TouchPad.new()
		pad.pad_key = str(def["key"])
		pad.caption = str(def["caption"])
		pad.is_joystick = bool(def["joystick"])
		pad.action = str(def["action"])
		pad.radius = float(def["radius"])
		pad.base_radius = float(def["radius"])
		pad.action_pressed.connect(_on_pad_action)
		pad.layout_dragged.connect(_on_pad_dragged)
		add_child(pad)
		_pads[pad.pad_key] = pad

	_save_button = Button.new()
	_save_button.text = "保存布局"
	_save_button.add_theme_font_size_override("font_size", 16)
	_save_button.position = Vector2(0, 0)
	_save_button.visible = false
	_save_button.pressed.connect(_on_save_layout)
	add_child(_save_button)

	_edit_hint = Label.new()
	_edit_hint.text = "拖动虚拟按键调整位置，完成后点右上角「保存布局」"
	_edit_hint.add_theme_font_size_override("font_size", 15)
	_edit_hint.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	_edit_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_edit_hint.add_theme_constant_override("shadow_offset_x", 1)
	_edit_hint.add_theme_constant_override("shadow_offset_y", 1)
	_edit_hint.visible = false
	add_child(_edit_hint)


func _on_pad_action(action: String) -> void:
	if action == "":
		return
	# 背包打开时游戏是暂停的：只允许「背包」键继续生效用来关闭面板，
	# 否则暂停期间按攻击/交互会往 InputMap 里塞动作
	if get_tree().paused and not (action == "inventory" and _inventory_open):
		return
	Input.action_press(action)
	await get_tree().create_timer(0.09).timeout
	Input.action_release(action)


func _on_inventory_toggled(open: bool) -> void:
	_inventory_open = open
	_update_visibility()


func _on_pad_dragged(key: String, normalized: Vector2) -> void:
	Settings.move_touch_control(key, normalized.x, normalized.y)


## 触控层是否显示：除背包面板打开（此时需要「背包」键关面板）外，暂停一律收起
func _should_show() -> bool:
	if not Settings.touch_enabled or GameState.dead:
		return false
	return not get_tree().paused or _inventory_open


## 单个按键是否显示：暂停中（背包开着）只保留能关面板的「背包」键
func _pad_should_show(pad: TouchPad) -> bool:
	if not _should_show():
		return false
	if get_tree().paused:
		return pad.action == "inventory"
	return true


func _apply_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0:
		vp = Vector2(1280, 720)
	for key in _pads:
		var pad: TouchPad = _pads[key]
		var entry: Dictionary = Settings.touch_layout.get(key, {"x": 0.5, "y": 0.5, "scale": 1.0})
		var scale := float(entry.get("scale", 1.0))
		var diameter := pad.base_radius * 2.0 * scale
		pad.size = Vector2(diameter, diameter)
		pad.radius = diameter * 0.5
		pad.position = Vector2(float(entry["x"]) * vp.x - diameter * 0.5, float(entry["y"]) * vp.y - diameter * 0.5)
		pad.queue_redraw()
	_update_visibility()


func _update_visibility() -> void:
	var show := _should_show()
	visible = show
	for key in _pads:
		var pad: TouchPad = _pads[key]
		pad.visible = _pad_should_show(pad)
		pad.editing = Settings.touch_editing
		pad.queue_redraw()
	if _save_button != null:
		_save_button.visible = show and Settings.touch_editing
		var vp := get_viewport().get_visible_rect().size
		_save_button.position = Vector2(vp.x - 190, 18)
	if _edit_hint != null:
		_edit_hint.visible = show and Settings.touch_editing
		_edit_hint.position = Vector2(24, 18)


func _on_save_layout() -> void:
	Settings.touch_editing = false
	Settings.save_settings()
	_update_visibility()
	EventBus.emit_toast("虚拟按键布局已保存")


func _refresh_captions() -> void:
	# 按键改名后只需重绘提示文字
	for key in _pads:
		(_pads[key] as TouchPad).queue_redraw()


func _process(_delta: float) -> void:
	# 设置里切换开关/编辑模式/打开背包或暂停时实时同步
	var want := _should_show()
	var editing := Settings.touch_editing
	if visible != want:
		visible = want
	# 隐藏 / 编辑布局 / 暂停时摇杆必须归零，否则人物会带着旧方向一直走
	if not want or editing or get_tree().paused:
		Settings.set_joystick_vector(Vector2.ZERO)
		for key in _pads:
			var pad: TouchPad = _pads[key]
			if pad._touch_index != -1 or pad._pressing:
				pad.reset_input()
	for key in _pads:
		var pad: TouchPad = _pads[key]
		var pad_visible := _pad_should_show(pad)
		if pad.visible != pad_visible:
			pad.visible = pad_visible
			if not pad_visible:
				pad.reset_input()
		if pad.editing != editing:
			pad.editing = editing
			pad.queue_redraw()
	if _save_button != null:
		var show_save := want and editing
		if _save_button.visible != show_save:
			_save_button.visible = show_save
			var vp := get_viewport().get_visible_rect().size
			_save_button.position = Vector2(vp.x * 0.5 - 70.0, 116.0)
	if _edit_hint != null:
		var show_hint := want and editing
		if _edit_hint.visible != show_hint:
			_edit_hint.visible = show_hint
			var vp2 := get_viewport().get_visible_rect().size
			_edit_hint.position = Vector2(24.0, vp2.y - 46.0)
