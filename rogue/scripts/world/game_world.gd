extends Node2D
## 主游戏世界：负责通过双层 TileMapLayer 生成 MC 像素竞技场、管理计时与飘字特效

const MAP_HALF_TILES: int = RogueState.MAP_HALF_TILES  # 64 -> 128x128 方块竞技场（[-1024, 1024] px）
const TILE_SIZE: int = RogueState.TILE_SIZE
const FLOATING_TEXT_SCENE: PackedScene = preload("res://rogue/scenes/effects/floating_text.tscn")
const DESTRUCTIBLE_SCENE: PackedScene = preload("res://rogue/scenes/world/destructible_prop.tscn")
const MAX_FLOATING_TEXTS: int = 45
const MAX_PROPS: int = 26

# TileSet Source ID 常量
const SRC_GRASS: int = 0
const SRC_PATH: int = 1
const SRC_DIRT: int = 2
const SRC_STONEBRICK: int = 3
const SRC_MOSSY_BRICK: int = 4
const SRC_COBBLE: int = 5
const SRC_COBBLE_MOSSY: int = 6
const SRC_LOG: int = 7
const SRC_LEAVES: int = 8
const SRC_TALLGRASS: int = 9
const SRC_ROSE: int = 10
const SRC_DANDELION: int = 11

@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var decor_layer: TileMapLayer = $DecorLayer
@onready var obstacle_layer: TileMapLayer = $ObstacleLayer
@onready var canopy_layer: TileMapLayer = $CanopyLayer
@onready var day_night_modulate: CanvasModulate = $DayNightModulate
@onready var effects_container: Node2D = $Effects
@onready var hud: CanvasLayer = $HUD
@onready var pause_panel: CanvasLayer = $PausePanel

var _prop_respawn_timer: float = 40.0
var _minimap_tex: Texture2D = null


func _enter_tree() -> void:
	RogueState.reset_run()


func _ready() -> void:
	add_to_group("game_world")
	$YSortRoot/Enemies.add_to_group("enemies_container")
	$YSortRoot/Pickups.add_to_group("pickups_container")
	$YSortRoot/Projectiles.add_to_group("projectiles_container")
	effects_container.add_to_group("effects_container")

	RogueState.spawn_floating_text.connect(_on_spawn_floating_text)
	RogueState.spawn_floating_notice.connect(_on_spawn_floating_notice)
	hud.pause_button_pressed.connect(pause_panel.open_pause)
	_setup_tilemaps()
	_build_mc_arena()
	_spawn_initial_props()
	_update_day_night_lighting()


func _process(delta: float) -> void:
	RogueState.update_time(delta)
	_update_day_night_lighting()
	_prop_respawn_timer -= delta
	if _prop_respawn_timer <= 0.0:
		_prop_respawn_timer = 40.0
		_replenish_props()


func _update_day_night_lighting() -> void:
	var h: float = RogueState.get_mc_day_hours()
	var c_midnight := Color(0.45, 0.50, 0.74, 1.0)
	var c_dawn := Color(0.95, 0.74, 0.58, 1.0)
	var c_noon := Color(1.0, 0.99, 0.96, 1.0)
	var c_dusk := Color(0.92, 0.58, 0.46, 1.0)
	var c_late_night := Color(0.38, 0.42, 0.68, 1.0)

	var col: Color = c_midnight
	if h < 4.5:
		col = c_midnight
	elif h < 6.5:
		col = c_midnight.lerp(c_dawn, (h - 4.5) / 2.0)
	elif h < 8.5:
		col = c_dawn.lerp(c_noon, (h - 6.5) / 2.0)
	elif h < 16.0:
		col = c_noon
	elif h < 18.5:
		col = c_noon.lerp(c_dusk, (h - 16.0) / 2.5)
	elif h < 20.5:
		col = c_dusk.lerp(c_midnight, (h - 18.5) / 2.0)
	else:
		col = c_midnight.lerp(c_late_night, (h - 20.5) / 3.5)
	day_night_modulate.color = col


func _setup_tilemaps() -> void:
	var ts: TileSet = _create_mc_tileset()
	ground_layer.tile_set = ts
	decor_layer.tile_set = ts
	obstacle_layer.tile_set = ts
	canopy_layer.tile_set = ts


func _create_mc_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, RogueState.LAYER_WORLD)
	ts.set_physics_layer_collision_mask(0, 0)

	var entries: Array[Array] = [
		["res://assets/textures/blocks/grass_top.png", false],         # 0
		["res://assets/textures/blocks/grass_path_top.png", false],    # 1
		["res://assets/textures/blocks/coarse_dirt.png", false],       # 2
		["res://assets/textures/blocks/stonebrick.png", false],        # 3
		["res://assets/textures/blocks/stonebrick_mossy.png", false],  # 4
		["res://assets/textures/blocks/cobblestone.png", true],        # 5
		["res://assets/textures/blocks/cobblestone_mossy.png", true],  # 6
		["res://assets/textures/blocks/log_oak.png", true],            # 7
		["res://assets/textures/blocks/leaves_oak.png", false],        # 8
		["res://assets/textures/blocks/tallgrass.png", false],         # 9
		["res://assets/textures/blocks/flower_rose.png", false],       # 10
		["res://assets/textures/blocks/flower_dandelion.png", false]   # 11
	]

	for entry: Array in entries:
		_add_tile_source(ts, entry[0] as String, entry[1] as bool)
	return ts


func _add_tile_source(ts: TileSet, tex_path: String, has_collision: bool) -> int:
	var src := TileSetAtlasSource.new()
	src.texture = load(tex_path)
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	var source_id: int = ts.add_source(src)
	src.create_tile(Vector2i.ZERO)
	if has_collision:
		var td: TileData = src.get_tile_data(Vector2i.ZERO, 0)
		var poly := PackedVector2Array([
			Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
		])
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, poly)
	return source_id


func _build_mc_arena() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203

	for y in range(-MAP_HALF_TILES, MAP_HALF_TILES):
		for x in range(-MAP_HALF_TILES, MAP_HALF_TILES):
			var cell := Vector2i(x, y)
			var is_border: bool = (
				x <= -MAP_HALF_TILES + 1 or x >= MAP_HALF_TILES - 2
				or y <= -MAP_HALF_TILES + 1 or y >= MAP_HALF_TILES - 2
			)

			# 地面铺设：中央出生祭坛 + 十字泥土路 + 草地纹理变化
			var dist_center: int = maxi(absi(x), absi(y))
			if dist_center <= 3:
				var brick: int = SRC_MOSSY_BRICK if rng.randf() < 0.3 else SRC_STONEBRICK
				ground_layer.set_cell(cell, brick, Vector2i.ZERO)
			elif absi(x) <= 1 or absi(y) <= 1:
				var path_id: int = SRC_PATH if rng.randf() < 0.96 else SRC_DIRT
				ground_layer.set_cell(cell, path_id, Vector2i.ZERO)
			else:
				var ground_id: int = SRC_DIRT if rng.randf() < 0.012 else SRC_GRASS
				ground_layer.set_cell(cell, ground_id, Vector2i.ZERO)

			# 外圈两格圆石围墙（带碰撞）
			if is_border:
				var wall_id: int = SRC_COBBLE_MOSSY if rng.randf() < 0.32 else SRC_COBBLE
				obstacle_layer.set_cell(cell, wall_id, Vector2i.ZERO)
				continue

			# 非道路、非中心区域随机生长花草装饰（无碰撞）
			if dist_center > 4 and absi(x) > 2 and absi(y) > 2:
				var roll: float = rng.randf()
				if roll < 0.03:
					decor_layer.set_cell(cell, SRC_TALLGRASS, Vector2i.ZERO)
				elif roll < 0.042:
					decor_layer.set_cell(cell, SRC_ROSE, Vector2i.ZERO)
				elif roll < 0.054:
					decor_layer.set_cell(cell, SRC_DANDELION, Vector2i.ZERO)

	# 点缀 16 棵基准地标橡树，并在全图草地区域按安全间距再自然生成更多橡树
	var tree_spots: Array[Vector2i] = [
		Vector2i(-14, -12), Vector2i(14, -13), Vector2i(-16, 13), Vector2i(15, 14),
		Vector2i(-26, -4), Vector2i(26, 5), Vector2i(5, -25), Vector2i(-6, 25),
		Vector2i(-42, -38), Vector2i(42, -40), Vector2i(-44, 40), Vector2i(44, 42),
		Vector2i(-50, -14), Vector2i(50, 15), Vector2i(16, -48), Vector2i(-16, 49)
	]
	var extra_target: int = 90
	var span_limit: int = MAP_HALF_TILES - 5
	for _attempt in range(1600):
		if tree_spots.size() >= 16 + extra_target:
			break
		var tx: int = rng.randi_range(-span_limit, span_limit)
		var ty: int = rng.randi_range(-span_limit, span_limit)
		# 避开中央出生祭坛与十字草径主路（连同 3x3 树冠不压主路）
		if maxi(absi(tx), absi(ty)) <= 7 or absi(tx) <= 3 or absi(ty) <= 3:
			continue
		var cand := Vector2i(tx, ty)
		# 确保只种在纯草地方块上，且与其他橡树保持足够绕行间距
		if ground_layer.get_cell_source_id(cand) != SRC_GRASS:
			continue
		var too_close: bool = false
		for existing: Vector2i in tree_spots:
			var dx: int = existing.x - tx
			var dy: int = existing.y - ty
			if dx * dx + dy * dy < 36:
				too_close = true
				break
		if not too_close:
			tree_spots.append(cand)

	for trunk in tree_spots:
		decor_layer.erase_cell(trunk)
		obstacle_layer.set_cell(trunk, SRC_LOG, Vector2i.ZERO)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				canopy_layer.set_cell(trunk + Vector2i(dx, dy), SRC_LEAVES, Vector2i.ZERO)


func get_minimap_texture() -> Texture2D:
	if _minimap_tex != null:
		return _minimap_tex
	var size: int = MAP_HALF_TILES * 2
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(-MAP_HALF_TILES, MAP_HALF_TILES):
		for x in range(-MAP_HALF_TILES, MAP_HALF_TILES):
			var cell := Vector2i(x, y)
			var col := Color(0.34, 0.56, 0.25)
			var gid: int = ground_layer.get_cell_source_id(cell)
			if gid == SRC_PATH:
				col = Color(0.62, 0.50, 0.32)
			elif gid == SRC_DIRT:
				col = Color(0.46, 0.34, 0.23)
			elif gid == SRC_STONEBRICK:
				col = Color(0.47, 0.50, 0.54)
			elif gid == SRC_MOSSY_BRICK:
				col = Color(0.41, 0.48, 0.43)
			elif (x + y) & 1 == 0:
				col = Color(0.36, 0.59, 0.27)

			var oid: int = obstacle_layer.get_cell_source_id(cell)
			if oid == SRC_COBBLE:
				col = Color(0.24, 0.25, 0.29)
			elif oid == SRC_COBBLE_MOSSY:
				col = Color(0.22, 0.28, 0.24)
			elif oid == SRC_LOG:
				col = Color(0.32, 0.20, 0.11)
			elif canopy_layer.get_cell_source_id(cell) == SRC_LEAVES:
				col = col.lerp(Color(0.16, 0.35, 0.14), 0.72)

			img.set_pixel(x + MAP_HALF_TILES, y + MAP_HALF_TILES, col)
	_minimap_tex = ImageTexture.create_from_image(img)
	return _minimap_tex


func _spawn_initial_props() -> void:
	for i in range(MAX_PROPS):
		_spawn_one_prop(i % 2 == 0)


func _replenish_props() -> void:
	var cur: int = get_tree().get_nodes_in_group("destructible").size()
	var missing: int = mini(4, MAX_PROPS - cur)
	for i in range(missing):
		_spawn_one_prop(randf() < 0.55)


func _spawn_one_prop(is_barrel: bool) -> void:
	var props_parent: Node = $YSortRoot/Pickups
	for _attempt in range(12):
		var span: int = MAP_HALF_TILES - 6
		var tx: int = randi_range(-span, span - 1)
		var ty: int = randi_range(-span, span - 1)
		# 避开中央出生祭坛和橡树树干
		if maxi(absi(tx), absi(ty)) <= 5:
			continue
		if obstacle_layer.get_cell_source_id(Vector2i(tx, ty)) != -1:
			continue
		var prop: StaticBody2D = DESTRUCTIBLE_SCENE.instantiate()
		prop.global_position = Vector2(float(tx) * TILE_SIZE + 8.0, float(ty) * TILE_SIZE + 8.0)
		props_parent.add_child(prop)
		prop.setup("barrel" if is_barrel else "torch")
		return


func _on_spawn_floating_text(world_pos: Vector2, text: String, color: Color) -> void:
	if effects_container.get_child_count() >= MAX_FLOATING_TEXTS:
		return
	_spawn_floating_text_node(world_pos, text, color, "")


func _on_spawn_floating_notice(world_pos: Vector2, text: String, color: Color, icon_path: String) -> void:
	_spawn_floating_text_node(world_pos, text, color, icon_path)


func _spawn_floating_text_node(world_pos: Vector2, text: String, color: Color, icon_path: String) -> void:
	var ft: Node = FLOATING_TEXT_SCENE.instantiate()
	ft.global_position = world_pos
	effects_container.add_child(ft)
	ft.setup(text, color, 1.0, icon_path)
