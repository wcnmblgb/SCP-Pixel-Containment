class_name InventorySlot
extends Control
## MC 风格物品槽：图标 + 数量，支持鼠标拖拽在物品栏/背包之间移动

const SLOT_SIZE := Vector2(46, 46)
const ICON_SIZE := 32.0
const BG := Color(0.13, 0.13, 0.15, 0.96)
const BG_HOVER := Color(0.24, 0.24, 0.27, 0.98)
const BORDER := Color(0.45, 0.45, 0.48, 1.0)
const BORDER_HOVER := Color(1.0, 1.0, 0.85)

var item_id := ""
var in_hotbar := false
var hud: Node = null
var slot_index := 0

var _icon: TextureRect
var _count: Label
var _hover := false


func _ready() -> void:
	custom_minimum_size = SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func setup(id: String, hotbar: bool, owner_hud: Node, index: int) -> void:
	item_id = id
	in_hotbar = hotbar
	hud = owner_hud
	slot_index = index
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_icon)
	_count = Label.new()
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count.add_theme_font_size_override("font_size", 11)
	_count.add_theme_color_override("font_color", Color.WHITE)
	_count.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_count.add_theme_constant_override("shadow_offset_x", 1)
	_count.add_theme_constant_override("shadow_offset_y", 1)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_count)
	_refresh()
	_layout()
	queue_redraw()


func _on_hover(state: bool) -> void:
	_hover = state
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _refresh() -> void:
	if _icon == null or _count == null:
		return
	if item_id == "":
		_icon.texture = null
		_count.text = ""
		tooltip_text = ""
		return
	var def := GameState.item_definition(item_id)
	var icon_path := str(def.get("icon", ""))
	if icon_path != "" and ResourceLoader.exists(icon_path):
		_icon.texture = load(icon_path) as Texture2D
	_icon.modulate = Color(str(def.get("tint", "#ffffff")))
	var n := GameState.item_count(item_id)
	_count.text = str(n) if n > 1 else ""
	tooltip_text = "%s\n%s" % [str(def.get("name", item_id)), str(def.get("desc", ""))]


func _layout() -> void:
	if _icon == null or _count == null:
		return
	_icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	_icon.position = (size - Vector2(ICON_SIZE, ICON_SIZE)) * 0.5
	_count.size = Vector2(26, 14)
	_count.position = Vector2(size.x - 28, size.y - 16)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG_HOVER if _hover else BG)
	draw_rect(Rect2(Vector2.ZERO, size), BORDER_HOVER if _hover else BORDER, false, 2.0)
	if in_hotbar:
		# 物品栏槽位左上角标出对应的数字键
		var key := str(slot_index + 1)
		draw_string(ThemeDB.fallback_font, Vector2(4, 13), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.75, 0.85, 0.9, 0.85))


func _gui_input(event: InputEvent) -> void:
	# 点击拾起 / 点击放下；按住拖动 = 拖拽（由 HUD 在松开时判定悬停槽位）
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hud != null:
			hud._on_slot_pressed(item_id, in_hotbar, slot_index)
		accept_event()
