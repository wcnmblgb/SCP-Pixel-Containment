extends CanvasLayer
## 肉鸽模式触屏虚拟摇杆：手机端只能靠它移动（攻击/拾取是全自动的）
## 开关、灵敏度、位置复用 SCP 模式的 Settings（设置 → 触屏 / 编辑按键位置 里调），
## 摇杆向量写进 Settings.joystick_vector，由 rogue/scripts/player/player.gd 读取。

const PAD_SIZE := 160.0


class Joystick extends Control:
	var radius := 52.0
	var _knob := Vector2.ZERO
	var _pressing := false
	var _touch_index := -1
	var _touch_mode := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, radius, Color(0.1, 0.85, 0.72, 0.22))
		draw_arc(center, radius, 0.0, TAU, 40, Color(0.63, 0.9, 0.8, 0.85), 2.0, true)
		draw_circle(center + _knob, radius * 0.42, Color(1, 1, 1, 0.35))
		draw_arc(center + _knob, radius * 0.42, 0.0, TAU, 24, Color(1, 1, 1, 0.7), 1.5, true)
		var font := ThemeDB.fallback_font
		var w := font.get_string_size("移动", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, center - Vector2(w * 0.5, -radius - 6.0), "移动",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))

	## 触摸路径：按手指 index 跟踪，手指滑出控件范围也能收到 release。
	## 只用 GUI 模拟鼠标时会因为第二根手指 / 滑出范围而丢 release，导致人物一直朝一个方向走。
	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			_touch_mode = true
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed:
				if _touch_index == -1 and _hit_test(touch.position):
					_touch_index = touch.index
					_pressing = true
					_update_knob(touch.position - get_global_rect().position)
					get_viewport().set_input_as_handled()
			elif touch.index == _touch_index:
				_touch_index = -1
				_release()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == _touch_index:
				_update_knob(drag.position - get_global_rect().position)
				get_viewport().set_input_as_handled()

	func _hit_test(screen_pos: Vector2) -> bool:
		return get_global_rect().grow(radius * 0.35).has_point(screen_pos)

	func _gui_input(event: InputEvent) -> void:
		# 触屏设备（或用过真实触摸）走 _input 的触摸路径，这里只保留桌面鼠标
		if DisplayServer.is_touchscreen_available() or _touch_mode:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressing = true
				_update_knob(event.position)
			else:
				_release()
			accept_event()
		elif event is InputEventMouseMotion and _pressing:
			_update_knob(event.position)
			accept_event()

	func _update_knob(local_pos: Vector2) -> void:
		var offset := (local_pos - size * 0.5).limit_length(radius)
		_knob = offset
		queue_redraw()
		Settings.set_joystick_vector(offset / radius)

	func _release() -> void:
		_pressing = false
		_knob = Vector2.ZERO
		queue_redraw()
		Settings.set_joystick_vector(Vector2.ZERO)

	func reset_input() -> void:
		_touch_index = -1
		_release()


var _pad: Joystick


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Joystick.new()
	_pad.size = Vector2(PAD_SIZE, PAD_SIZE)
	add_child(_pad)
	Settings.touch_layout_changed.connect(_apply_layout)
	Settings.settings_changed.connect(_apply_layout)
	_apply_layout()
	_update_visibility()


func _apply_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var entry: Dictionary = Settings.touch_layout.get("joystick", {"x": 0.14, "y": 0.78, "scale": 1.0})
	var scale_factor := clampf(float(entry.get("scale", 1.0)), 0.6, 1.6)
	var center := Vector2(clampf(float(entry.get("x", 0.14)), 0.05, 0.98) * vp.x,
		clampf(float(entry.get("y", 0.78)), 0.05, 0.98) * vp.y)
	_pad.size = Vector2(PAD_SIZE, PAD_SIZE) * scale_factor
	_pad.radius = 52.0 * scale_factor
	_pad.position = center - _pad.size * 0.5
	_pad.queue_redraw()


func _update_visibility() -> void:
	visible = Settings.touch_enabled and not get_tree().paused
	_pad.visible = visible
	if not visible:
		_pad.reset_input()


func _process(_delta: float) -> void:
	var want := Settings.touch_enabled and not get_tree().paused
	if visible != want:
		visible = want
		_update_visibility()
	# 暂停/隐藏时归零，避免松开的手指没被收到导致一直走
	if not want:
		Settings.set_joystick_vector(Vector2.ZERO)
		if _pad._touch_index != -1 or _pad._pressing:
			_pad.reset_input()


func _exit_tree() -> void:
	Settings.set_joystick_vector(Vector2.ZERO)
