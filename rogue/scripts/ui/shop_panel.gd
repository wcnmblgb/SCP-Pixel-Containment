extends CanvasLayer
## 局外钻石商店面板：永久升级 1/2 级武器护甲材质、购买并切换弓与重弩

signal shop_closed()

const BOW_TEX: Texture2D = preload("res://assets/textures/items/bow_standby.png")
const CROSSBOW_TEX: Texture2D = preload("res://assets/textures/items/crossbow_arrow.png")
const DIAMOND_TEX: Texture2D = preload("res://assets/textures/items/diamond.png")

@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var diamonds_lbl: Label = $Root/Center/Panel/VBox/HeaderRow/DiamondsLabel
@onready var items_list: VBoxContainer = $Root/Center/Panel/VBox/ItemsList
@onready var switch_box: PanelContainer = $Root/Center/Panel/VBox/RangedSwitchBox
@onready var bow_btn: Button = $Root/Center/Panel/VBox/RangedSwitchBox/SwitchRow/BowBtn
@onready var crossbow_btn: Button = $Root/Center/Panel/VBox/RangedSwitchBox/SwitchRow/CrossbowBtn
@onready var close_btn: Button = $Root/Center/Panel/VBox/CloseBtn


func _ready() -> void:
	visible = false
	main_panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.08, 0.10, 0.14, 0.97), Color(0.35, 0.88, 1.0)))
	switch_box.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.11, 0.13, 0.17, 0.95), Color(0.95, 0.78, 0.28)))
	McUiHelper.style_button(bow_btn)
	McUiHelper.style_button(crossbow_btn)
	McUiHelper.style_button(close_btn)

	bow_btn.pressed.connect(func() -> void: RogueState.set_equipped_ranged("bow"))
	crossbow_btn.pressed.connect(func() -> void: RogueState.set_equipped_ranged("crossbow"))
	close_btn.pressed.connect(close_shop)

	RogueState.diamonds_changed.connect(_on_diamonds_changed)
	RogueState.meta_changed.connect(_refresh_all)


func _on_diamonds_changed(_v: int) -> void:
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_shop()
		get_viewport().set_input_as_handled()


func open_shop() -> void:
	_refresh_all()
	visible = true
	close_btn.grab_focus()


func close_shop() -> void:
	visible = false
	shop_closed.emit()


func _refresh_all() -> void:
	diamonds_lbl.text = "%d 钻石" % RogueState.diamonds
	_rebuild_shop_rows()
	_refresh_ranged_switch()


func _rebuild_shop_rows() -> void:
	for c in items_list.get_children():
		items_list.remove_child(c)
		c.queue_free()

	for item: Dictionary in RogueState.SHOP_ITEMS:
		items_list.add_child(_build_item_row(item))


func _build_item_row(item: Dictionary) -> PanelContainer:
	var item_id: String = item["id"] as String
	var cost: int = int(item["cost"])
	var bought: bool = RogueState.has_shop_upgrade(item_id)
	var affordable: bool = RogueState.diamonds >= cost

	var row_panel := PanelContainer.new()
	var border_col: Color = Color(0.42, 0.92, 0.48) if bought else Color(0.32, 0.36, 0.44)
	row_panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.12, 0.14, 0.18, 0.96), border_col))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	row_panel.add_child(hbox)

	var icon := TextureRect.new()
	icon.texture = load(item["icon"] as String)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(38, 38)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(icon)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 2)
	hbox.add_child(info_box)

	var title_lbl := Label.new()
	title_lbl.text = "%s（%s）" % [item["name"], item["subtitle"]]
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55) if not bought else Color(0.55, 1.0, 0.65))
	info_box.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = item["desc"] as String
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	info_box.add_child(desc_lbl)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(150, 36)
	buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	McUiHelper.style_button(buy_btn)
	if bought:
		buy_btn.text = "✓ 已永久解锁"
		buy_btn.disabled = true
	else:
		buy_btn.icon = DIAMOND_TEX
		buy_btn.text = "%d 购买" % cost
		buy_btn.disabled = not affordable
		buy_btn.pressed.connect(func() -> void: RogueState.buy_shop_item(item_id))
	hbox.add_child(buy_btn)

	return row_panel


func _refresh_ranged_switch() -> void:
	var has_xbow: bool = RogueState.has_shop_upgrade("unlock_crossbow")
	var is_xbow: bool = (RogueState.equipped_ranged == "crossbow") and has_xbow

	bow_btn.icon = BOW_TEX
	bow_btn.text = ("✓ " if not is_xbow else "") + "猎手之弓（伤害/多箭）"
	bow_btn.modulate = Color(1.0, 0.96, 0.62) if not is_xbow else Color.WHITE

	crossbow_btn.icon = CROSSBOW_TEX
	if has_xbow:
		crossbow_btn.disabled = false
		crossbow_btn.text = ("✓ " if is_xbow else "") + "连发重弩（穿透/5级爆）"
		crossbow_btn.modulate = Color(1.0, 0.96, 0.62) if is_xbow else Color.WHITE
	else:
		crossbow_btn.disabled = true
		crossbow_btn.text = "连发重弩（请先购买）"
		crossbow_btn.modulate = Color(0.75, 0.75, 0.78)
