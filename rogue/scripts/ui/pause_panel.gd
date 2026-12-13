extends CanvasLayer
## 暂停菜单：Process Mode = Always，展示属性加成、实时全图概览与继续/重开/主菜单操作

const MAP_PX: float = 256.0

@onready var panel: PanelContainer = $Root/Center/Panel
@onready var stats_label: Label = $Root/Center/Panel/MainRow/LeftCol/StatsLabel
@onready var resume_btn: Button = $Root/Center/Panel/MainRow/LeftCol/ResumeButton
@onready var settings_btn: Button = $Root/Center/Panel/MainRow/LeftCol/SettingsButton
@onready var restart_btn: Button = $Root/Center/Panel/MainRow/LeftCol/RestartButton
@onready var menu_btn: Button = $Root/Center/Panel/MainRow/LeftCol/MenuButton
@onready var settings_panel: CanvasLayer = $SettingsPanel
@onready var map_frame: PanelContainer = $Root/Center/Panel/MainRow/RightCol/MapFrame
@onready var map_tex: TextureRect = $Root/Center/Panel/MainRow/RightCol/MapFrame/MapCanvas/MapTex
@onready var map_markers: Control = $Root/Center/Panel/MainRow/RightCol/MapFrame/MapCanvas/MapMarkers
@onready var map_info_label: Label = $Root/Center/Panel/MainRow/RightCol/MapInfoLabel
@onready var legend_row: HBoxContainer = $Root/Center/Panel/MainRow/RightCol/LegendRow


func _ready() -> void:
	visible = false
	panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.09, 0.10, 0.12, 0.95), Color(0.65, 0.68, 0.72)))
	var map_box := StyleBoxFlat.new()
	map_box.bg_color = Color(0.14, 0.12, 0.09, 1.0)
	map_box.border_color = Color(0.72, 0.58, 0.34)
	map_box.set_border_width_all(2)
	map_box.set_content_margin_all(6)
	map_frame.add_theme_stylebox_override("panel", map_box)

	McUiHelper.style_button(resume_btn)
	McUiHelper.style_button(settings_btn)
	McUiHelper.style_button(restart_btn)
	McUiHelper.style_button(menu_btn)

	resume_btn.pressed.connect(_close_pause)
	settings_btn.pressed.connect(_on_settings_pressed)
	restart_btn.pressed.connect(_on_restart)
	menu_btn.pressed.connect(_on_back_to_menu)
	settings_panel.settings_closed.connect(func() -> void: settings_btn.grab_focus())
	map_markers.draw.connect(_on_map_markers_draw)
	RogueState.game_finished.connect(_on_game_finished)
	_build_legend()


func _on_game_finished(_v: bool) -> void:
	settings_panel.visible = false
	visible = false


func _build_legend() -> void:
	for c in legend_row.get_children():
		legend_row.remove_child(c)
		c.queue_free()
	var items: Array[Array] = [
		["玩家", Color(0.32, 1.0, 0.42)],
		["怪物", Color(0.95, 0.25, 0.25)],
		["精英/魔王", Color(0.92, 0.40, 1.0)],
		["宝箱", Color(1.0, 0.86, 0.20)],
		["补给", Color(0.92, 0.64, 0.24)]
	]
	for entry: Array in items:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(9, 9)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.color = entry[1] as Color
		box.add_child(sw)
		var lbl := Label.new()
		lbl.text = entry[0] as String
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90))
		box.add_child(lbl)
		legend_row.add_child(box)


func _unhandled_input(event: InputEvent) -> void:
	if RogueState.is_game_over or settings_panel.visible:
		return
	if event.is_action_pressed("pause"):
		if visible:
			_close_pause()
			get_viewport().set_input_as_handled()
		elif not get_tree().paused and not RogueState.is_modal_open():
			open_pause()
			get_viewport().set_input_as_handled()


func open_pause() -> void:
	if RogueState.is_game_over or RogueState.is_modal_open() or get_tree().paused:
		return
	_refresh_summary()
	_refresh_minimap()
	get_tree().paused = true
	visible = true
	resume_btn.grab_focus()


func _close_pause() -> void:
	settings_panel.visible = false
	visible = false
	get_tree().paused = false


func _on_settings_pressed() -> void:
	settings_panel.open_settings(true)


func _on_restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_back_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://rogue/scenes/ui/main_menu.tscn")


func _refresh_summary() -> void:
	var cdef: Dictionary = RogueState.get_character_def()
	var dmg_pct: int = roundi(RogueState.damage_mult * 100.0)
	var spd_pct: int = roundi(RogueState.speed_mult * 100.0)
	var cd_pct: int = roundi(RogueState.cooldown_mult * 100.0)
	var mag_pct: int = roundi(RogueState.pickup_radius_mult * 100.0)
	var xp_pct: int = roundi(RogueState.xp_gain_mult * 100.0)
	stats_label.text = "出战角色：%s  |  等级：Lv.%d\n已击杀：%d  |  本局钻石：+%d\n伤害倍率：%d%%  |  移动速度：%d%%\n护甲减伤：%d  |  冷却倍率：%d%%\n磁吸范围：%d%%  |  经验倍率：%d%%" % [
		cdef["name"], RogueState.level, RogueState.kills, RogueState.run_diamonds, dmg_pct, spd_pct, RogueState.armor_reduction, cd_pct, mag_pct, xp_pct
	]


func _refresh_minimap() -> void:
	var gw := get_tree().get_first_node_in_group("game_world")
	if gw != null and gw.has_method("get_minimap_texture"):
		map_tex.texture = gw.get_minimap_texture()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var px: int = roundi(player.global_position.x / float(RogueState.TILE_SIZE)) if player != null else 0
	var py: int = roundi(player.global_position.y / float(RogueState.TILE_SIZE)) if player != null else 0
	var enemy_cnt: int = get_tree().get_nodes_in_group("enemy").size()
	var chest_cnt: int = get_tree().get_nodes_in_group("treasure_chest").size()
	map_info_label.text = "方块坐标: (%d, %d)  |  敌怪: %d  |  宝箱: %d" % [px, py, enemy_cnt, chest_cnt]
	map_markers.queue_redraw()


func _world_to_map(world_pos: Vector2) -> Vector2:
	var half_px: float = RogueState.MAP_HALF_PX
	var nx: float = clampf((world_pos.x + half_px) / (half_px * 2.0), 0.0, 1.0)
	var ny: float = clampf((world_pos.y + half_px) / (half_px * 2.0), 0.0, 1.0)
	return Vector2(nx * MAP_PX, ny * MAP_PX)


func _on_map_markers_draw() -> void:
	# 1. 可破坏补给物（木桶 / 火把）
	for prop in get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(prop) or prop.get("is_dead") == true:
			continue
		var mp: Vector2 = _world_to_map((prop as Node2D).global_position)
		var col: Color = Color(1.0, 0.80, 0.25, 0.90) if prop.get("prop_kind") == "torch" else Color(0.84, 0.56, 0.24, 0.90)
		map_markers.draw_rect(Rect2(mp - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), col)

	# 2. 敌怪分布：普通怪小点 -> 精英大圆 -> Boss 光环
	var elites_and_boss: Array[Node] = []
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		if enemy.get("is_boss") == true or enemy.get("is_elite") == true:
			elites_and_boss.append(enemy)
			continue
		var mp: Vector2 = _world_to_map((enemy as Node2D).global_position)
		map_markers.draw_circle(mp, 1.8, Color(0.96, 0.22, 0.22, 0.88))

	# 3. 秘境宝箱
	for chest in get_tree().get_nodes_in_group("treasure_chest"):
		if not is_instance_valid(chest):
			continue
		var mp: Vector2 = _world_to_map((chest as Node2D).global_position)
		map_markers.draw_rect(Rect2(mp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(0.12, 0.08, 0.02))
		map_markers.draw_rect(Rect2(mp - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(1.0, 0.88, 0.22))

	# 4. 精英与凋灵 Boss 高亮绘制
	for special in elites_and_boss:
		var mp: Vector2 = _world_to_map((special as Node2D).global_position)
		if special.get("is_boss") == true:
			if special.get("_is_enraged") == true:
				map_markers.draw_arc(mp, 6.2, 0.0, TAU, 16, Color(0.50, 0.88, 1.0, 0.92), 1.4)
			map_markers.draw_circle(mp, 4.5, Color.WHITE)
			map_markers.draw_circle(mp, 3.4, Color(0.86, 0.25, 1.0))
		else:
			var ecol: Color = Color(0.95, 0.42, 1.0)
			if special.get("elite_kind") == "iron_golem":
				ecol = Color(1.0, 0.35, 0.30) if special.get("is_provoked") == true else Color(0.82, 0.90, 0.96)
			map_markers.draw_circle(mp, 3.4, Color(0.08, 0.08, 0.10))
			map_markers.draw_circle(mp, 2.4, ecol)

	# 5. 玩家位置、朝向箭头与镜头视野指示框
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player):
		var pm: Vector2 = _world_to_map(player.global_position)
		var view_half: Vector2 = Vector2(213.3, 120.0) / (RogueState.MAP_HALF_PX * 2.0) * MAP_PX
		map_markers.draw_rect(Rect2(pm - view_half, view_half * 2.0), Color(0.88, 0.96, 1.0, 0.32), false, 1.0)

		var fdir: Vector2 = player.get("facing_dir") if player.get("facing_dir") != null else Vector2.RIGHT
		if fdir.length_squared() < 0.01:
			fdir = Vector2.RIGHT
		fdir = fdir.normalized()
		var perp := Vector2(-fdir.y, fdir.x)
		var pts := PackedVector2Array([
			pm + fdir * 5.2,
			pm - fdir * 3.4 + perp * 3.6,
			pm - fdir * 3.4 - perp * 3.6
		])
		map_markers.draw_colored_polygon(pts, Color.WHITE)
		var inner_pts := PackedVector2Array([
			pm + fdir * 3.8,
			pm - fdir * 2.4 + perp * 2.4,
			pm - fdir * 2.4 - perp * 2.4
		])
		map_markers.draw_colored_polygon(inner_pts, Color(0.32, 1.0, 0.42))
