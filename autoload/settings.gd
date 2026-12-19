extends Node
## 全局设置：音量（主/BGM/音效）、灵敏度、按键绑定、触屏虚拟摇杆布局
## 所有设置立即生效并写入 user://settings.json

signal audio_changed()
signal bindings_changed()
signal touch_layout_changed()
signal settings_changed()

const SETTINGS_PATH := "user://settings.json"

const ACTION_LABELS := {
	"move_up": "向上移动", "move_down": "向下移动", "move_left": "向左移动", "move_right": "向右移动",
	"interact": "交互 / 使用", "attack": "近战攻击", "inventory": "打开背包", "pause": "暂停",
	"drop": "丢弃物品", "flashlight": "手电筒", "dash": "翻滚 / 冲刺（肉鸽）",
	"use_1": "使用第 1 格", "use_2": "使用第 2 格", "use_3": "使用第 3 格", "use_4": "使用第 4 格",
	"use_5": "使用第 5 格", "use_6": "使用第 6 格", "use_7": "使用第 7 格", "use_8": "使用第 8 格",
	"use_9": "使用第 9 格",
}

const DEFAULT_BINDINGS := {
	"move_up": [{"t": "key", "c": 87}, {"t": "key", "c": 4194320}],
	"move_down": [{"t": "key", "c": 83}, {"t": "key", "c": 4194322}],
	"move_left": [{"t": "key", "c": 65}, {"t": "key", "c": 4194319}],
	"move_right": [{"t": "key", "c": 68}, {"t": "key", "c": 4194321}],
	"interact": [{"t": "key", "c": 69}],
	"attack": [{"t": "key", "c": 74}, {"t": "mouse", "c": 1}],
	"inventory": [{"t": "key", "c": 4194306}, {"t": "key", "c": 73}],
	"pause": [{"t": "key", "c": 4194305}],
	"drop": [{"t": "key", "c": 81}],
	"flashlight": [{"t": "key", "c": 70}],
	"dash": [{"t": "key", "c": 4194325}],
	"use_1": [{"t": "key", "c": 49}], "use_2": [{"t": "key", "c": 50}], "use_3": [{"t": "key", "c": 51}],
	"use_4": [{"t": "key", "c": 52}], "use_5": [{"t": "key", "c": 53}], "use_6": [{"t": "key", "c": 54}],
	"use_7": [{"t": "key", "c": 55}], "use_8": [{"t": "key", "c": 56}], "use_9": [{"t": "key", "c": 57}],
}

const DEFAULT_TOUCH_LAYOUT := {
	"joystick": {"x": 0.14, "y": 0.78, "scale": 1.0},
	"attack": {"x": 0.84, "y": 0.80, "scale": 1.0},
	"interact": {"x": 0.92, "y": 0.66, "scale": 1.0},
	"inventory": {"x": 0.76, "y": 0.62, "scale": 0.85},
	"drop": {"x": 0.68, "y": 0.86, "scale": 0.8},
	"pause": {"x": 0.96, "y": 0.08, "scale": 0.8},
	"dash": {"x": 0.72, "y": 0.70, "scale": 0.9},
}

# --- 音量（0..1）---
var master_volume := 0.9
var bgm_volume := 0.6
var sfx_volume := 0.85

# --- 灵敏度 ---
var mouse_sensitivity := 1.0     # 镜头跟随/注视灵敏度 0.4~2.0
var touch_sensitivity := 1.0     # 虚拟摇杆灵敏度 0.5~2.0

# --- 触屏 ---
var touch_enabled := false
var touch_layout: Dictionary = {}
var touch_editing := false
var joystick_vector := Vector2.ZERO

# --- 按键绑定 ---
var bindings: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	touch_layout = _duplicate_layout(DEFAULT_TOUCH_LAYOUT)
	bindings = DEFAULT_BINDINGS.duplicate(true)
	touch_enabled = DisplayServer.is_touchscreen_available()
	load_settings()
	apply_audio()
	apply_bindings()


func _ensure_buses() -> void:
	for bus_name in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _duplicate_layout(src: Dictionary) -> Dictionary:
	var out := {}
	for key in src:
		out[key] = (src[key] as Dictionary).duplicate()
	return out


# --- 音量 ---

func apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("BGM", bgm_volume)
	_set_bus_volume("SFX", sfx_volume)
	audio_changed.emit()


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var value := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	save_settings()


func set_bgm_volume(value: float) -> void:
	bgm_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	save_settings()


# --- 灵敏度 ---

func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.4, 2.0)
	save_settings()
	settings_changed.emit()


func set_touch_sensitivity(value: float) -> void:
	touch_sensitivity = clampf(value, 0.5, 2.0)
	save_settings()
	settings_changed.emit()


# --- 触屏布局 ---

func set_touch_enabled(value: bool) -> void:
	touch_enabled = value
	save_settings()
	touch_layout_changed.emit()


func set_touch_layout(key: String, x: float, y: float, scale: float) -> void:
	touch_layout[key] = {
		"x": clampf(x, 0.02, 0.98),
		"y": clampf(y, 0.05, 0.98),
		"scale": clampf(scale, 0.6, 1.6),
	}
	touch_layout_changed.emit()


func move_touch_control(key: String, x: float, y: float) -> void:
	if not touch_layout.has(key):
		return
	var entry: Dictionary = touch_layout[key]
	entry["x"] = clampf(x, 0.02, 0.98)
	entry["y"] = clampf(y, 0.05, 0.98)
	touch_layout_changed.emit()


func reset_touch_layout() -> void:
	touch_layout = _duplicate_layout(DEFAULT_TOUCH_LAYOUT)
	touch_layout_changed.emit()
	save_settings()


# --- 按键绑定 ---

func binding_for(action: String) -> Array:
	return bindings.get(action, [])


func binding_text(action: String) -> String:
	var parts: Array[String] = []
	for entry in binding_for(action):
		parts.append(_event_text(str(entry.get("t", "key")), int(entry.get("c", 0))))
	return " / ".join(parts) if not parts.is_empty() else "未绑定"


func _event_text(kind: String, code: int) -> String:
	if kind == "mouse":
		match code:
			MOUSE_BUTTON_LEFT: return "鼠标左键"
			MOUSE_BUTTON_RIGHT: return "鼠标右键"
			MOUSE_BUTTON_MIDDLE: return "鼠标中键"
			_: return "鼠标%d" % code
	var key := OS.get_keycode_string(code)
	if key == "":
		return "键%d" % code
	return key


func set_binding(action: String, kind: String, code: int) -> void:
	bindings[action] = [{"t": kind, "c": code}]
	apply_bindings()
	save_settings()
	bindings_changed.emit()


func reset_bindings() -> void:
	bindings = DEFAULT_BINDINGS.duplicate(true)
	apply_bindings()
	save_settings()
	bindings_changed.emit()


func apply_bindings() -> void:
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		InputMap.action_erase_events(action)
		for entry in binding_for(action):
			var kind := str(entry.get("t", "key"))
			var code := int(entry.get("c", 0))
			if kind == "mouse":
				var mouse_event := InputEventMouseButton.new()
				mouse_event.button_index = code
				mouse_event.device = -1
				InputMap.action_add_event(action, mouse_event)
			else:
				var key_event := InputEventKey.new()
				key_event.physical_keycode = code
				key_event.device = -1
				InputMap.action_add_event(action, key_event)
	bindings_changed.emit()


# --- 存档 ---

func save_settings() -> void:
	var data := {
		"version": 1,
		"master": master_volume,
		"bgm": bgm_volume,
		"sfx": sfx_volume,
		"mouse_sensitivity": mouse_sensitivity,
		"touch_sensitivity": touch_sensitivity,
		"touch_enabled": touch_enabled,
		"touch_layout": touch_layout,
		"bindings": bindings,
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	master_volume = clampf(float(data.get("master", master_volume)), 0.0, 1.0)
	bgm_volume = clampf(float(data.get("bgm", bgm_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx", sfx_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(data.get("mouse_sensitivity", 1.0)), 0.4, 2.0)
	touch_sensitivity = clampf(float(data.get("touch_sensitivity", 1.0)), 0.5, 2.0)
	touch_enabled = bool(data.get("touch_enabled", touch_enabled))
	var layout: Variant = data.get("touch_layout", {})
	if typeof(layout) == TYPE_DICTIONARY:
		for key in layout:
			if DEFAULT_TOUCH_LAYOUT.has(key) and typeof(layout[key]) == TYPE_DICTIONARY:
				var entry: Dictionary = layout[key]
				touch_layout[key] = {
					"x": clampf(float(entry.get("x", 0.5)), 0.02, 0.98),
					"y": clampf(float(entry.get("y", 0.5)), 0.05, 0.98),
					"scale": clampf(float(entry.get("scale", 1.0)), 0.6, 1.6),
				}
	var saved_bindings: Variant = data.get("bindings", {})
	if typeof(saved_bindings) == TYPE_DICTIONARY:
		for action in saved_bindings:
			if not DEFAULT_BINDINGS.has(str(action)):
				continue
			var list: Array = saved_bindings[action]
			var clean: Array = []
			for entry in list:
				if typeof(entry) == TYPE_DICTIONARY and entry.has("c"):
					clean.append({"t": str(entry.get("t", "key")), "c": int(entry["c"])})
			if not clean.is_empty():
				bindings[str(action)] = clean


# --- 触屏摇杆 ---

func get_joystick_vector() -> Vector2:
	if not touch_enabled:
		return Vector2.ZERO
	return joystick_vector * touch_sensitivity


func set_joystick_vector(value: Vector2) -> void:
	joystick_vector = value.limit_length(1.0)
