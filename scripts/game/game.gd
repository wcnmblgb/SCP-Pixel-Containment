extends Node2D
class_name GameController
## 游戏主控：区域加载/切换、实体生成、死亡与结局调度

const REGION_SCENE := preload("res://scenes/world/region.tscn")
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const ENTITY_SCENE := preload("res://scenes/enemies/entity.tscn")
const PICKUP_SCENE := preload("res://scenes/props/pickup.tscn")
const SCP173_SCENE := preload("res://scenes/enemies/scp_173.tscn")
const HALLUCINATION_SHADER := preload("res://shaders/hallucination.gdshader")

const ENTITY_SCENES := {
	"scp_173": preload("res://scenes/enemies/scp_173.tscn"),
	"scp_096": preload("res://scenes/enemies/scp_096.tscn"),
	"scp_106": preload("res://scenes/enemies/scp_106.tscn"),
	"scp_049": preload("res://scenes/enemies/scp_049.tscn"),
	"scp_939": preload("res://scenes/enemies/scp_939.tscn"),
	"mtf": preload("res://scenes/enemies/mtf.tscn"),
	"scp_131": preload("res://scenes/enemies/scp_131.tscn"),
}

@onready var _region_host: Node2D = $RegionHost
@onready var _entities: Node2D = $Entities
@onready var _player: Player = $Player
@onready var _overlay: CanvasLayer = $Overlay
@onready var _hud: CanvasLayer = $HUD
@onready var _canvas_modulate: CanvasModulate = $CanvasModulate

var regions_def: Dictionary = {}
var entities_def: Dictionary = {}
var current_region: GameRegion = null
var current_id := ""

var _hallucination_time := 0.0
var _overlay_rect: ColorRect = null
# 当前正在进行的收容失效 Boss 战（同一时间只允许一个）
var active_breach: Dictionary = {}
var _active_boss: Entity = null


func _ready() -> void:
	add_to_group("game_controller")
	_load_definitions()
	_build_overlay()
	_connect_signals()
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.breach_zone_entered.connect(_on_breach_zone_entered)
	EventBus.breach_cleared.connect(_on_breach_cleared)
	enter_region(str(GameState.current_region) if GameState.current_region != "" else "dorm")


func _load_definitions() -> void:
	regions_def = _load_json("res://data/regions.json").get("regions", {})
	entities_def = _load_json("res://data/entities.json").get("entities", {})


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _connect_signals() -> void:
	EventBus.player_died.connect(_on_player_died)
	EventBus.region_breached.connect(_on_region_breached)
	EventBus.hallucination_triggered.connect(_on_hallucination)
	EventBus.ending_triggered.connect(_on_ending)
	EventBus.item_dropped.connect(_on_item_dropped)


func _on_item_dropped(item_id: String, count: int) -> void:
	spawn_drop(item_id, count)


func spawn_drop(item_id: String, count := 1, at_position := Vector2.INF) -> void:
	# 丢弃物落在玩家面前；目标格若是墙，则落在脚下
	var target := at_position
	if target == Vector2.INF:
		target = _player.global_position + _player.aim_dir * 22.0
		if current_region != null and not current_region.is_walkable_at(target):
			target = _player.global_position
	var pickup := PICKUP_SCENE.instantiate()
	if current_region != null:
		current_region.get_node("Props").add_child(pickup)
	else:
		_entities.add_child(pickup)
	pickup.global_position = target
	pickup.setup(item_id, count)


func _build_overlay() -> void:
	_overlay_rect = ColorRect.new()
	_overlay_rect.color = Color(0.05, 0.05, 0.08)
	_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_rect.visible = true
	_overlay_rect.material = ShaderMaterial.new()
	_overlay_rect.material.shader = HALLUCINATION_SHADER
	_overlay_rect.material.set_shader_parameter("intensity", 0.0)
	_overlay.add_child(_overlay_rect)

func enter_region(region_id: String) -> void:
	if not regions_def.has(region_id):
		return
	if current_region != null:
		current_region.queue_free()
	current_id = region_id
	GameState.current_region = region_id
	current_region = REGION_SCENE.instantiate() as GameRegion
	_region_host.add_child(current_region)
	current_region.build(region_id, regions_def[region_id])
	# 下潜一层：物品栏容量 +1（死亡后扩容失效）
	GameState.enter_depth(region_id)
	_player.global_position = current_region.spawn_position
	# 相机限制在地图范围内，避免镜头看到地图外太空区域
	var camera := _player.get_node("Camera2D") as Camera2D
	if camera != null:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = current_region.map_width() * GameRegion.TILE
		camera.limit_bottom = current_region.map_height() * GameRegion.TILE
	_clear_entities()
	active_breach = {}
	_active_boss = null
	GameState.flags["breach_active"] = false
	_spawn_region_entities(region_id)
	_attach_doors()
	_restore_containment_states(region_id)
	EventBus.region_entered.emit(region_id, str(regions_def[region_id].get("name", region_id)))
	EventBus.objective_changed.emit(_objective_for(region_id))
	var entry_text := str(regions_def[region_id].get("entry_text", ""))
	if entry_text != "":
		EventBus.broadcast_received.emit(entry_text, false)
	var state := GameState.region_state(region_id)
	EventBus.containment_changed.emit(region_id, float(state.get("containment", 100.0)))
	# 区域环境色调（伪 3D 打光基础）
	var ambient := str(regions_def[region_id].get("ambient", "#3A4050"))
	if _canvas_modulate != null:
		_canvas_modulate.color = Color(ambient)
	# 进入区域即自动存档
	GameState.save_game()


func is_vent_at(world_position: Vector2) -> bool:
	# 玩家站在通风口格子上时切换为爬行速度
	if current_region == null:
		return false
	return current_region.cell_at(current_region.world_to_cell(world_position)) == "V"


func _clear_entities() -> void:
	for child in _entities.get_children():
		child.queue_free()


func _spawn_region_entities(region_id: String) -> void:
	var region: Dictionary = regions_def.get(region_id, {})
	var spawns: Dictionary = region.get("entities", {})
	for entity_key in spawns:
		var cells: Array = spawns[entity_key]
		for cell_text in cells:
			var parts := str(cell_text).split(",")
			if parts.size() != 2:
				continue
			var world := current_region.cell_to_world(Vector2i(int(parts[0]), int(parts[1])))
			spawn_entity_at(str(entity_key), world)


func spawn_entity_at(entity_id: String, world_position: Vector2) -> void:
	var def: Dictionary = entities_def.get(entity_id, {})
	if def.is_empty():
		return
	var scene: PackedScene = ENTITY_SCENES.get(entity_id, ENTITY_SCENE)
	var entity: Entity = scene.instantiate()
	_entities.add_child(entity)
	entity.global_position = world_position
	entity.setup(entity_id, def)
	_attach_doors()


func _attach_doors() -> void:
	if current_region == null:
		return
	for child in current_region.get_node("Props").get_children():
		if child is Door and not child.entered.is_connected(enter_region):
			child.entered.connect(enter_region)


# --- 收容舱 / 收容失效 Boss 战 ---

func _breach_key(region_id: String, containment_id: String) -> String:
	return "breach_%s_%s" % [region_id, containment_id]


func is_containment_cleared(region_id: String, containment_id: String) -> bool:
	return str(GameState.flags.get(_breach_key(region_id, containment_id), "")) == "cleared"


func _restore_containment_states(region_id: String) -> void:
	# 重新进入区域时按存档标志还原闸门状态
	if current_region == null:
		return
	var defs: Array = regions_def.get(region_id, {}).get("containments", [])
	for c in defs:
		var cid := str(c.get("id", ""))
		var gate = current_region.gate_for(cid)
		if gate == null:
			continue
		if is_containment_cleared(region_id, cid):
			gate.open_gate()
		else:
			gate.close_gate()


func _on_breach_zone_entered(region_id: String, containment: Dictionary) -> void:
	if region_id != current_id:
		return
	var cid := str(containment.get("id", ""))
	if cid == "" or is_containment_cleared(region_id, cid):
		return
	if not active_breach.is_empty():
		# 一次只会有一个收容失效
		EventBus.emit_toast("另一处收容失效尚未解决，先解决眼前的敌人！")
		return
	_start_breach.call_deferred(containment)


func _start_breach(containment: Dictionary) -> void:
	var cid := str(containment.get("id", ""))
	var entity_id := str(containment.get("entity", "scp_173"))
	var display := str(containment.get("name", entities_def.get(entity_id, {}).get("name", entity_id)))
	active_breach = containment
	GameState.flags["breach_active"] = true
	GameState.flags[_breach_key(current_id, cid)] = "active"
	# 强制开门（门禁失效）
	var door := current_region.door_near(current_region.containment_door_world(containment))
	if door != null and door.has_method("force_open"):
		door.force_open()
	AudioManager.play("creeper_fuse", -4, 0.7)
	# 生成 Boss 实体
	var base_def: Dictionary = entities_def.get(entity_id, {}).duplicate(true)
	if base_def.is_empty():
		base_def = {"name": display, "grade": "A", "hp": float(containment.get("hp", 200))}
	var entity := ENTITY_SCENE.instantiate() as Entity
	_entities.add_child(entity)
	entity.global_position = current_region.containment_anchor(containment)
	entity.setup(entity_id, base_def)
	var boss_data := containment.duplicate(true)
	boss_data["id"] = cid
	boss_data["name"] = display
	entity.make_boss(boss_data)
	_active_boss = entity
	EventBus.breach_started.emit(current_id, cid, display, entity.max_hp)
	EventBus.broadcast_received.emit(
		"[站点警报] %s 收容舱失效！收容门已强制开启，走廊封锁闸门落下。" % display, true
	)
	EventBus.emit_toast("收容失效：击败 %s 才能继续前进" % display)


func _on_breach_cleared(region_id: String, containment_id: String, display_name: String) -> void:
	if region_id != current_id:
		return
	GameState.flags[_breach_key(region_id, containment_id)] = "cleared"
	GameState.flags["breach_active"] = false
	if current_region != null:
		var gate = current_region.gate_for(containment_id)
		if gate != null:
			gate.open_gate()
	active_breach = {}
	_active_boss = null
	EventBus.broadcast_received.emit(
		"[Site-19广播] %s 重新收容成功，封锁闸门已开启。" % display_name, false
	)
	# 全部收容舱清理完毕
	var defs: Array = regions_def.get(region_id, {}).get("containments", [])
	var all_done := true
	for c in defs:
		if not is_containment_cleared(region_id, str(c.get("id", ""))):
			all_done = false
			break
	if all_done:
		EventBus.broadcast_received.emit(
			"[Site-19广播] 本层全部收容舱已恢复，前往下一层的通道畅通。", false
		)
	GameState.save_game()


func _objective_for(region_id: String) -> String:
	match region_id:
		"dorm": return "目标：从左侧走廊一路向右，逐个压下 5 个收容舱的收容失效"
		"light": return "目标：突破轻收容区 5 个收容舱，取得研究员门禁卡"
		"heavy": return "目标：突破重收容区 5 个收容舱，取得 MTF 队长卡"
		"power": return "目标：清理供能层 5 个收容舱，修复发电机并拿到 O5 卡"
		"o5": return "目标：打下最后 5 个收容舱，使用协议终端做出抉择"
		_: return ""


func _on_player_died(cause: String) -> void:
	# 死亡原因由死亡界面展示，这里只处理 049 转化
	if cause.contains("SCP-049"):
		_convert_into_049_2()


func _convert_into_049_2() -> void:
	# 被 049 击杀的玩家在 10 秒后转化为 049-2
	var region := current_id
	var position := _player.global_position
	await get_tree().create_timer(10.0).timeout
	if current_id != region:
		return
	spawn_entity_at("scp_049_2", position)


func _on_ending(ending_id: String) -> void:
	if not GameState.unlocked_endings.has(ending_id):
		GameState.unlocked_endings.append(ending_id)
	GameState.save_game()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_ending"):
		hud.show_ending(ending_id)


func _on_region_breached(region_id: String) -> void:
	GameState.set_alarm(2, region_id)
	_spawn_breach_entities(region_id)


func _spawn_breach_entities(region_id: String) -> void:
	# 收容失效后区域会持续涌出实体
	var counts := {"light": "scp_131", "heavy": "scp_049", "power": "scp_939"}
	var entity_id := str(counts.get(region_id, ""))
	if entity_id == "" or current_id != region_id:
		return
	spawn_entity_at(entity_id, current_region.spawn_position + Vector2(60, 0))


func _on_hallucination() -> void:
	if _overlay_rect != null:
		_overlay_rect.visible = true
		_hallucination_time = 6.0


func _process(delta: float) -> void:
	if _hallucination_time > 0.0:
		_hallucination_time -= delta
	if _overlay_rect != null and _overlay_rect.material is ShaderMaterial:
		var target := 1.0 if _hallucination_time > 0.0 else 0.0
		var material := _overlay_rect.material as ShaderMaterial
		var current := float(material.get_shader_parameter("intensity"))
		material.set_shader_parameter("intensity", lerpf(current, target, delta * 3.0))


func _on_player_respawned() -> void:
	enter_region("dorm")
