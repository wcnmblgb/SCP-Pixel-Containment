extends Node2D
class_name GameRegion
## 区域构建器：按 ASCII 地图生成地板、墙体、碰撞、门、箱子与固定拾取物

const TILE := 16
const DOOR_SCENE := preload("res://scenes/props/door.tscn")
const CHEST_SCENE := preload("res://scenes/props/chest.tscn")
const PICKUP_SCENE := preload("res://scenes/props/pickup.tscn")
const TERMINAL_SCENE := preload("res://scenes/props/terminal.tscn")
const VENT_SCENE := preload("res://scenes/props/vent.tscn")
const CRAFT_SCENE := preload("res://scenes/props/crafting.tscn")
const GATE_SCENE := preload("res://scenes/world/seal_gate.tscn")
const TRIGGER_SCENE := preload("res://scenes/world/breach_trigger.tscn")

const WALL_CHARS := "#="
const WALKABLE_CHARS := ".,CDXTPVKY"   # 地图中可站立/铺地板的字符

# 伪 3D 装饰：按区域主题随机放置家具贴图
const DECOR_POOLS := {
	"dorm": ["res://assets/textures/blocks/bookshelf.png", "res://assets/textures/blocks/wooden_barrel.png"],
	"light": ["res://assets/textures/blocks/bookshelf.png", "res://assets/textures/blocks/planks_oak.png"],
	"heavy": ["res://assets/textures/blocks/wooden_barrel.png", "res://assets/textures/blocks/cobblestone_mossy.png"],
	"power": ["res://assets/textures/blocks/wooden_barrel.png", "res://assets/textures/blocks/log_oak.png"],
	"o5": ["res://assets/textures/blocks/bookshelf.png", "res://assets/textures/blocks/torch_on.png"],
}

@onready var _floor: TileMapLayer = $Floor
@onready var _walls: TileMapLayer = $Walls
@onready var _colliders: StaticBody2D = $Colliders
@onready var _props: Node2D = $Props
@onready var _shadows: Node2D = $Shadows

var region_id := ""
var definition: Dictionary = {}
var rows: PackedStringArray = []
var spawn_position := Vector2.ZERO

var _door_defs: Dictionary = {}
var _tile_sets: Dictionary = {}

# 收容舱：cid -> 封锁闸门节点；triggers 为走廊上的触发区
var gates: Dictionary = {}
var triggers: Array = []
var containment_defs: Array = []


func build(id: String, def: Dictionary) -> void:
	region_id = id
	definition = def
	rows = PackedStringArray(def.get("map", []))
	_door_defs = def.get("doors", {})
	containment_defs = def.get("containments", [])
	tile_size_guard()
	_build_tiles()
	_build_walls_and_colliders()
	_build_props()
	_build_containments()


func _build_containments() -> void:
	for i in containment_defs.size():
		var c: Dictionary = containment_defs[i]
		var cid := str(c.get("id", "c%d" % (i + 1)))
		var gate_cell := cell_from_array(c.get("gate", []))
		if gate_cell.x >= 0:
			var gate := GATE_SCENE.instantiate()
			gate.position = cell_to_world(gate_cell)
			_props.add_child(gate)
			gate.setup(region_id, cid)
			gates[cid] = gate
		var trigger_cell := cell_from_array(c.get("trigger", []))
		if trigger_cell.x >= 0:
			var trigger := TRIGGER_SCENE.instantiate()
			trigger.position = cell_to_world(trigger_cell)
			trigger.setup(c)
			trigger.player_entered.connect(_on_trigger_entered)
			_props.add_child(trigger)
			triggers.append(trigger)


func _on_trigger_entered(containment: Dictionary) -> void:
	EventBus.breach_zone_entered.emit(region_id, containment)


func cell_from_array(arr: Variant) -> Vector2i:
	if typeof(arr) == TYPE_ARRAY and arr.size() >= 2:
		return Vector2i(int(arr[0]), int(arr[1]))
	return Vector2i(-1, -1)


func containment_anchor(containment: Dictionary) -> Vector2:
	var cell := cell_from_array(containment.get("anchor", []))
	if cell.x < 0:
		return spawn_position
	return cell_to_world(cell)


func containment_door_world(containment: Dictionary) -> Vector2:
	return cell_to_world(cell_from_array(containment.get("door", [])))


func gate_for(containment_id: String) -> Node:
	return gates.get(containment_id, null)


func door_near(world: Vector2, radius := 12.0) -> Node:
	for child in _props.get_children():
		if child is Door and child.global_position.distance_to(world) <= radius:
			return child
	return null


func tile_size_guard() -> void:
	pass


func map_width() -> int:
	if rows.is_empty():
		return 0
	return rows[0].length()


func map_height() -> int:
	return rows.size()


func cell_at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "#"
	if cell.x < 0 or cell.x >= rows[cell.y].length():
		return "#"
	return rows[cell.y][cell.x]


func is_walkable_cell(cell: Vector2i) -> bool:
	return not WALL_CHARS.contains(cell_at(cell))


func cell_to_world(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE


func world_to_cell(world: Vector2) -> Vector2i:
	return Vector2i(floori(world.x / TILE), floori(world.y / TILE))


func is_walkable_at(world: Vector2) -> bool:
	return is_walkable_cell(world_to_cell(world))


func _build_tiles() -> void:
	_floor.tile_set = _tileset_for("floor", str(definition.get("floor_texture", "")))
	_walls.tile_set = _tileset_for("wall", str(definition.get("wall_texture", "")))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if WALL_CHARS.contains(ch):
				_walls.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
			else:
				_floor.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
			if ch == "P":
				spawn_position = cell_to_world(Vector2i(x, y))


func _tileset_for(key: String, texture_path: String) -> TileSet:
	if _tile_sets.has(key):
		return _tile_sets[key]
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE, TILE)
	if texture_path != "" and ResourceLoader.exists(texture_path):
		var source := TileSetAtlasSource.new()
		source.texture = load(texture_path) as Texture2D
		source.texture_region_size = Vector2i(TILE, TILE)
		source.create_tile(Vector2i(0, 0))
		tileset.add_source(source, 0)
	_tile_sets[key] = tileset
	return tileset


func _build_walls_and_colliders() -> void:
	# 同一行连续墙格合并成一个碰撞矩形，减少物理体数量
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			if not WALL_CHARS.contains(row[x]):
				x += 1
				continue
			var start := x
			while x < row.length() and WALL_CHARS.contains(row[x]):
				x += 1
			_add_wall_collider(start, x - 1, y)


func _add_wall_collider(x0: int, x1: int, y: int) -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2((x1 - x0 + 1) * TILE, TILE)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = Vector2((x0 + x1 + 1) * 0.5 * TILE, (y + 0.5) * TILE)
	_colliders.add_child(collider)


func _build_props() -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var cell := Vector2i(x, y)
			var ch := row[x]
			match ch:
				"D", "X":
					_spawn_door(cell)
				"C":
					_spawn_chest(cell)
				"T":
					_spawn_terminal(cell)
				"V":
					_spawn_vent(cell)
				"K":
					_spawn_crafting(cell)
				"Y":
					_spawn_snake_mark(cell)
	_spawn_fixed_items()
	_build_wall_shadows()
	_scatter_decor()


func _spawn_door(cell: Vector2i) -> void:
	var key := "%d,%d" % [cell.x, cell.y]
	var def: Dictionary = _door_defs.get(key, {})
	var door := DOOR_SCENE.instantiate()
	door.position = cell_to_world(cell)
	_props.add_child(door)
	door.setup(def)
	door.region_id = region_id


func _spawn_chest(cell: Vector2i) -> void:
	var loot: Array = definition.get("loot", [])
	if loot.is_empty():
		return
	var chest := CHEST_SCENE.instantiate()
	chest.position = cell_to_world(cell)
	_props.add_child(chest)
	chest.setup(loot)


func _spawn_terminal(cell: Vector2i) -> void:
	var key := "%d,%d" % [cell.x, cell.y]
	var def: Dictionary = definition.get("terminals", {}).get(key, {})
	var terminal := TERMINAL_SCENE.instantiate()
	terminal.position = cell_to_world(cell)
	_props.add_child(terminal)
	terminal.setup(region_id, def)


func _spawn_vent(cell: Vector2i) -> void:
	var vent := VENT_SCENE.instantiate()
	vent.position = cell_to_world(cell)
	_props.add_child(vent)


func _spawn_crafting(cell: Vector2i) -> void:
	var station := CRAFT_SCENE.instantiate()
	station.position = cell_to_world(cell)
	_props.add_child(station)


func _spawn_snake_mark(cell: Vector2i) -> void:
	var mark := TERMINAL_SCENE.instantiate()
	mark.position = cell_to_world(cell)
	_props.add_child(mark)
	mark.setup(region_id, {"kind": "snake", "label": "蛇之手涂鸦", "text": "墙上画着一条衔尾蛇。加入蛇之手？"})


func _spawn_fixed_items() -> void:
	var items: Dictionary = definition.get("items", {})
	for key in items:
		var parts := str(key).split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var pickup := PICKUP_SCENE.instantiate()
		pickup.position = cell_to_world(cell)
		_props.add_child(pickup)
		pickup.setup(str(items[key]))


func _build_wall_shadows() -> void:
	# 在墙体下缘叠加渐变阴影，制造伪 3D 的立体投影
	var texture := _make_shadow_texture()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if not WALL_CHARS.contains(row[x]):
				continue
			var below := cell_at(Vector2i(x, y + 1))
			if WALL_CHARS.contains(below):
				continue
			var shadow := Sprite2D.new()
			shadow.texture = texture
			shadow.position = Vector2((x + 0.5) * TILE, (y + 1) * TILE + 3.0)
			shadow.z_index = -9
			_shadows.add_child(shadow)


func _make_shadow_texture() -> ImageTexture:
	var image := Image.create(TILE, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		var alpha := 0.6 * (1.0 - float(y) / 7.0)
		for x in TILE:
			image.set_pixel(x, y, Color(0, 0, 0, alpha))
	return ImageTexture.create_from_image(image)


func _scatter_decor() -> void:
	var pool: Array = DECOR_POOLS.get(region_id, [])
	if pool.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(region_id)
	var placed := 0
	var attempts := 0
	while placed < 10 and attempts < 400:
		attempts += 1
		var cell := Vector2i(
			rng.randi_range(1, map_width() - 2),
			rng.randi_range(1, map_height() - 2)
		)
		var ch := cell_at(cell)
		if ch != "." and ch != ",":
			continue
		var decor := Sprite2D.new()
		var path := str(pool[rng.randi() % pool.size()])
		if ResourceLoader.exists(path):
			decor.texture = load(path) as Texture2D
		decor.position = cell_to_world(cell)
		decor.modulate = Color(0.85, 0.85, 0.9)
		decor.z_index = -2
		_props.add_child(decor)
		placed += 1
