extends Node
## 动态 20 分钟 / 10 分钟快节奏波次刷怪器：14 阶怪物替换链与 5 大时间节点精英调度

const ZOMBIE_SCENE: PackedScene = preload("res://rogue/scenes/enemies/zombie.tscn")
const SPIDER_SCENE: PackedScene = preload("res://rogue/scenes/enemies/spider.tscn")
const SKELETON_SCENE: PackedScene = preload("res://rogue/scenes/enemies/skeleton.tscn")
const CREEPER_SCENE: PackedScene = preload("res://rogue/scenes/enemies/creeper.tscn")
const ENDERMAN_SCENE: PackedScene = preload("res://rogue/scenes/enemies/enderman.tscn")
const IRON_GOLEM_SCENE: PackedScene = preload("res://rogue/scenes/enemies/iron_golem.tscn")
const WITCH_SCENE: PackedScene = preload("res://rogue/scenes/enemies/witch.tscn")
const WITHER_BOSS_SCENE: PackedScene = preload("res://rogue/scenes/enemies/wither_boss.tscn")
const TREASURE_CHEST_SCENE: PackedScene = preload("res://rogue/scenes/pickups/treasure_chest.tscn")

const SPAWN_RING_MIN: float = 225.0
const SPAWN_RING_MAX: float = 275.0
const ARENA_BOUND: float = RogueState.ARENA_PLAYABLE_BOUND

const VARIANT_SPECS: Dictionary = {
	"zombie": {"scene": "zombie", "sheet": "res://assets/textures/entities/zombie_sheet.png", "max_hp": 22, "move_speed": 36.0, "contact_damage": 2, "xp_drop": 2, "burns_in_daylight": true},
	"zombie_leather": {"scene": "zombie", "sheet": "res://assets/textures/entities/zombie_leather_sheet.png", "max_hp": 48, "move_speed": 39.0, "contact_damage": 3, "xp_drop": 3, "burns_in_daylight": false},
	"zombie_gold": {"scene": "zombie", "sheet": "res://assets/textures/entities/zombie_gold_sheet.png", "max_hp": 85, "move_speed": 42.0, "contact_damage": 4, "xp_drop": 4, "burns_in_daylight": false},
	"zombie_iron": {"scene": "zombie", "sheet": "res://assets/textures/entities/zombie_iron_sheet.png", "max_hp": 140, "move_speed": 44.0, "contact_damage": 5, "xp_drop": 5, "burns_in_daylight": false},
	"zombie_diamond": {"scene": "zombie", "sheet": "res://assets/textures/entities/zombie_diamond_sheet.png", "max_hp": 225, "move_speed": 46.0, "contact_damage": 6, "xp_drop": 7, "burns_in_daylight": false},

	"skeleton": {"scene": "skeleton", "sheet": "res://assets/textures/entities/skeleton_sheet.png", "max_hp": 18, "move_speed": 40.0, "contact_damage": 2, "arrow_damage": 2, "fire_interval": 2.3, "xp_drop": 3, "burns_in_daylight": true},
	"skeleton_leather": {"scene": "skeleton", "sheet": "res://assets/textures/entities/skeleton_leather_sheet.png", "max_hp": 38, "move_speed": 42.0, "contact_damage": 2, "arrow_damage": 3, "fire_interval": 2.1, "xp_drop": 4, "burns_in_daylight": false},
	"skeleton_gold": {"scene": "skeleton", "sheet": "res://assets/textures/entities/skeleton_gold_sheet.png", "max_hp": 68, "move_speed": 44.0, "contact_damage": 3, "arrow_damage": 4, "fire_interval": 1.85, "xp_drop": 5, "burns_in_daylight": false},
	"skeleton_iron": {"scene": "skeleton", "sheet": "res://assets/textures/entities/skeleton_iron_sheet.png", "max_hp": 112, "move_speed": 46.0, "contact_damage": 4, "arrow_damage": 5, "fire_interval": 1.7, "xp_drop": 6, "burns_in_daylight": false},
	"skeleton_diamond": {"scene": "skeleton", "sheet": "res://assets/textures/entities/skeleton_diamond_sheet.png", "max_hp": 178, "move_speed": 48.0, "contact_damage": 5, "arrow_damage": 6, "fire_interval": 1.55, "xp_drop": 8, "burns_in_daylight": false},

	"spider": {"scene": "spider", "sheet": "res://assets/textures/entities/spider_sheet.png", "max_hp": 16, "move_speed": 55.0, "contact_damage": 2, "xp_drop": 2, "applies_poison": false, "is_cave_spider": false},
	"cave_spider": {"scene": "spider", "sheet": "res://assets/textures/entities/cave_spider_sheet.png", "max_hp": 78, "move_speed": 66.0, "contact_damage": 3, "xp_drop": 5, "applies_poison": true, "poison_duration": 4.0, "poison_damage": 1, "is_cave_spider": true},
	"creeper": {"scene": "creeper", "max_hp": 44, "move_speed": 34.0, "contact_damage": 2, "xp_drop": 4},
	"enderman": {"scene": "enderman", "max_hp": 115, "move_speed": 62.0, "contact_damage": 5, "xp_drop": 6},
}

var _spawn_timer: float = 0.8
var _spawned_1m_golem: bool = false
var _spawned_5m_creepers: bool = false
var _spawned_10m_witch: bool = false
var _spawned_15m_endermen: bool = false
var _spawned_boss: bool = false
var _announced_phase: int = 0

var _creeper_squad_left: int = 0
var _enderman_squad_left: int = 0

var _player: Node2D = null
var _enemies_container: Node = null


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_enemies_container = get_tree().get_first_node_in_group("enemies_container")


func _process(delta: float) -> void:
	if RogueState.is_game_over or RogueState.boss_victory_pending:
		return
	if RogueState.enemy_freeze_timer > 0.0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	if _enemies_container == null:
		_enemies_container = get_tree().get_first_node_in_group("enemies_container")
		return

	var mc_t: float = RogueState.get_mc_elapsed_time()
	var cfg: Dictionary = _get_wave_config(mc_t)
	_check_phase_announcement(cfg["phase"] as int)

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var raw_interval: float = cfg["interval"] as float
		if RogueState.is_fast_mode():
			raw_interval *= 0.72
		_spawn_timer = 1.05 if RogueState.boss_active else raw_interval
		var current_count: int = get_tree().get_nodes_in_group("enemy").size()
		var cap: int = 38 if RogueState.boss_active else (cfg["cap"] as int)
		if current_count < cap:
			var raw_batch: int = 1 if RogueState.boss_active else (cfg["batch"] as int)
			var batch: int = mini(raw_batch, cap - current_count)
			for i in range(batch):
				_spawn_weighted(cfg["weights"] as Dictionary, cfg["hp_mult"] as float)

	# 5 大精英 / Boss 时间节点（按标准 20 分钟轴，快速模式自动按 2x 映射触发）
	if not _spawned_1m_golem and mc_t >= 60.0:
		_spawned_1m_golem = true
		_spawn_iron_golem_elite(cfg["hp_mult"] as float)

	if not _spawned_5m_creepers and mc_t >= 300.0:
		_spawned_5m_creepers = true
		_spawn_creeper_squad(cfg["hp_mult"] as float)

	if not _spawned_10m_witch and mc_t >= 600.0:
		_spawned_10m_witch = true
		_spawn_witch_elite(cfg["hp_mult"] as float)

	if not _spawned_15m_endermen and mc_t >= 900.0:
		_spawned_15m_endermen = true
		_spawn_enderman_squad(cfg["hp_mult"] as float)

	if not _spawned_boss and mc_t >= RogueState.NORMAL_DURATION:
		_spawned_boss = true
		_spawn_wither_boss()


func _get_wave_config(mc_t: float) -> Dictionary:
	if mc_t < 60.0:
		return {"phase": 1, "interval": 1.02, "batch": 1, "cap": 24, "hp_mult": 1.0, "weights": {"zombie": 1.0}}
	elif mc_t < 180.0:
		return {"phase": 2, "interval": 0.88, "batch": 1, "cap": 34, "hp_mult": 1.15, "weights": {"zombie": 0.68, "spider": 0.32}}
	elif mc_t < 300.0:
		return {"phase": 3, "interval": 0.78, "batch": 1, "cap": 46, "hp_mult": 1.32, "weights": {"zombie": 0.48, "spider": 0.28, "skeleton": 0.24}}
	elif mc_t < 420.0:
		return {"phase": 4, "interval": 0.76, "batch": 2, "cap": 58, "hp_mult": 1.48, "weights": {"zombie": 0.38, "spider": 0.24, "skeleton": 0.20, "creeper": 0.18}}
	elif mc_t < 540.0:
		return {"phase": 5, "interval": 0.70, "batch": 2, "cap": 68, "hp_mult": 1.62, "weights": {"zombie_leather": 0.38, "spider": 0.24, "skeleton_leather": 0.20, "creeper": 0.18}}
	elif mc_t < 660.0:
		return {"phase": 6, "interval": 0.64, "batch": 2, "cap": 78, "hp_mult": 1.78, "weights": {"zombie_leather": 0.32, "spider": 0.22, "skeleton_leather": 0.18, "creeper": 0.16, "enderman": 0.12}}
	elif mc_t < 780.0:
		return {"phase": 7, "interval": 0.58, "batch": 2, "cap": 88, "hp_mult": 1.94, "weights": {"zombie_gold": 0.32, "spider": 0.22, "skeleton_gold": 0.18, "creeper": 0.16, "enderman": 0.12}}
	elif mc_t < 900.0:
		return {"phase": 8, "interval": 0.52, "batch": 2, "cap": 98, "hp_mult": 2.12, "weights": {"zombie_gold": 0.30, "cave_spider": 0.24, "skeleton_gold": 0.18, "creeper": 0.15, "enderman": 0.13}}
	elif mc_t < 1020.0:
		return {"phase": 9, "interval": 0.60, "batch": 3, "cap": 108, "hp_mult": 2.32, "weights": {"zombie_iron": 0.30, "cave_spider": 0.22, "skeleton_iron": 0.18, "creeper": 0.15, "enderman": 0.15}}
	else:
		return {"phase": 10, "interval": 0.54, "batch": 3, "cap": 118, "hp_mult": 2.55, "weights": {"zombie_diamond": 0.30, "cave_spider": 0.20, "skeleton_diamond": 0.18, "creeper": 0.15, "enderman": 0.17}}


func _check_phase_announcement(phase: int) -> void:
	if phase <= _announced_phase:
		return
	_announced_phase = phase
	var msgs: Dictionary = {
		2: ["蜘蛛群加入围猎!", Color(0.95, 0.45, 0.45), ""],
		3: ["骷髅射手加入战场!", Color(0.95, 0.95, 0.75), "res://assets/textures/items/bow_standby.png"],
		4: ["警告：苦力怕出没!", Color(0.45, 1.0, 0.45), "res://assets/textures/items/gunpowder.png"],
		5: ["晨曦降临！皮护甲僵尸与皮骷髅登场!", Color(0.86, 0.65, 0.42), "res://assets/textures/items/leather_chestplate.png"],
		6: ["危险：末影人现身战场!", Color(0.85, 0.42, 1.0), "res://assets/textures/items/ender_pearl.png"],
		7: ["正午过后！金护甲亡灵全军强化!", Color(1.0, 0.88, 0.35), "res://assets/textures/items/gold_chestplate.png"],
		8: ["剧毒警告：洞穴蜘蛛替换普通蜘蛛!", Color(0.38, 0.95, 0.55), "res://assets/textures/items/splash_potion_poison.png"],
		9: ["铁甲僵尸与铁骷髅重装突进!", Color(0.85, 0.92, 1.0), "res://assets/textures/items/iron_chestplate.png"],
		10: ["终极钻石尸潮压境！迎战午夜黎明!", Color(0.35, 0.95, 1.0), "res://assets/textures/items/diamond_chestplate.png"],
	}
	if msgs.has(phase):
		var info: Array = msgs[phase]
		var icon_path: String = info[2] as String
		if icon_path.is_empty():
			RogueState.spawn_floating_text.emit(_player.global_position + Vector2(0, -24), info[0] as String, info[1] as Color)
		else:
			RogueState.spawn_floating_notice.emit(_player.global_position + Vector2(0, -24), info[0] as String, info[1] as Color, icon_path)


func _spawn_weighted(weights: Dictionary, hp_mult: float) -> void:
	var key: String = _pick_weight_key(weights)
	var spec: Dictionary = VARIANT_SPECS.get(key, VARIANT_SPECS["zombie"])
	var scene: PackedScene = _scene_by_type(spec.get("scene", "zombie") as String)
	var enemy: EnemyBase = scene.instantiate() as EnemyBase
	enemy.global_position = _pick_ring_pos()
	_enemies_container.add_child(enemy)
	enemy.configure_variant(spec)
	enemy.apply_wave_scaling(hp_mult)


func _spawn_iron_golem_elite(hp_mult: float) -> void:
	var golem: EnemyBase = IRON_GOLEM_SCENE.instantiate() as EnemyBase
	golem.global_position = _pick_ring_pos()
	_enemies_container.add_child(golem)
	golem.apply_wave_scaling(hp_mult)
	RogueState.spawn_floating_notice.emit(_player.global_position + Vector2(0, -24), "铁傀儡现身巡逻（打伤将激怒 · 击败掉宝箱）", Color(0.88, 0.92, 0.98), "res://assets/textures/items/iron_ingot.png")


func _spawn_creeper_squad(hp_mult: float) -> void:
	const SQUAD_COUNT: int = 5
	_creeper_squad_left = SQUAD_COUNT
	var base_ang: float = randf() * TAU
	for i in range(SQUAD_COUNT):
		var c: EnemyBase = CREEPER_SCENE.instantiate() as EnemyBase
		var pos: Vector2 = _player.global_position + Vector2.from_angle(base_ang + float(i) * (TAU / float(SQUAD_COUNT))) * randf_range(185.0, 230.0)
		c.global_position = Vector2(clampf(pos.x, -ARENA_BOUND, ARENA_BOUND), clampf(pos.y, -ARENA_BOUND, ARENA_BOUND))
		_enemies_container.add_child(c)
		c.configure_variant({
			"max_hp": 170,
			"move_speed": 38.0,
			"xp_drop": 7,
			"scale_mult": 1.24,
			"is_elite": true,
			"elite_kind": "creeper_squad",
			"drops_chest": false,
			"elite_diamond_reward": 0,
			"show_hp_bar": true,
		})
		c.apply_wave_scaling(hp_mult)
		c.died.connect(_on_creeper_squad_member_died)
	RogueState.spawn_floating_notice.emit(_player.global_position + Vector2(0, -26), "苦力怕精英小队（5只）来袭！全灭必掉宝箱", Color(0.45, 1.0, 0.45), "res://assets/textures/items/gunpowder.png")


func _on_creeper_squad_member_died(_enemy: EnemyBase, death_pos: Vector2, _cause: String) -> void:
	_creeper_squad_left = maxi(0, _creeper_squad_left - 1)
	if _creeper_squad_left == 0:
		_grant_squad_chest(death_pos, "苦力怕小队全灭！宝箱已掉落！", "res://assets/textures/items/chest.png")
	else:
		RogueState.spawn_floating_notice.emit(death_pos + Vector2(0, -16), "苦力怕小队剩余 %d 只" % _creeper_squad_left, Color(0.55, 1.0, 0.55), "res://assets/textures/items/gunpowder.png")


func _spawn_witch_elite(hp_mult: float) -> void:
	var witch: EnemyBase = WITCH_SCENE.instantiate() as EnemyBase
	witch.global_position = _pick_ring_pos()
	_enemies_container.add_child(witch)
	witch.apply_wave_scaling(maxf(1.0, hp_mult * 0.85))
	RogueState.spawn_floating_notice.emit(_player.global_position + Vector2(0, -26), "正午强敌【女巫】降临！小心范围毒药水", Color(0.90, 0.45, 1.0), "res://assets/textures/items/splash_potion_poison.png")


func _spawn_enderman_squad(hp_mult: float) -> void:
	const SQUAD_COUNT: int = 5
	_enderman_squad_left = SQUAD_COUNT
	var base_ang: float = randf() * TAU
	for i in range(SQUAD_COUNT):
		var em: EnemyBase = ENDERMAN_SCENE.instantiate() as EnemyBase
		var pos: Vector2 = _player.global_position + Vector2.from_angle(base_ang + float(i) * (TAU / float(SQUAD_COUNT))) * randf_range(195.0, 240.0)
		em.global_position = Vector2(clampf(pos.x, -ARENA_BOUND, ARENA_BOUND), clampf(pos.y, -ARENA_BOUND, ARENA_BOUND))
		_enemies_container.add_child(em)
		em.configure_variant({
			"max_hp": 660,
			"move_speed": 68.0,
			"contact_damage": 6,
			"xp_drop": 9,
			"scale_mult": 1.18,
			"is_elite": true,
			"elite_kind": "enderman_squad",
			"drops_chest": false,
			"elite_diamond_reward": 0,
			"show_hp_bar": true,
		})
		em.apply_wave_scaling(maxf(1.0, hp_mult * 0.85))
		em.died.connect(_on_enderman_squad_member_died)
	RogueState.spawn_floating_notice.emit(_player.global_position + Vector2(0, -26), "末影人精英小队（5只）来袭！全灭必掉宝箱", Color(0.85, 0.42, 1.0), "res://assets/textures/items/ender_pearl.png")


func _on_enderman_squad_member_died(_enemy: EnemyBase, death_pos: Vector2, _cause: String) -> void:
	_enderman_squad_left = maxi(0, _enderman_squad_left - 1)
	if _enderman_squad_left == 0:
		_grant_squad_chest(death_pos, "末影人小队全灭！宝箱已掉落！", "res://assets/textures/items/chest.png")
	else:
		RogueState.spawn_floating_notice.emit(death_pos + Vector2(0, -16), "末影人小队剩余 %d 只" % _enderman_squad_left, Color(0.85, 0.52, 1.0), "res://assets/textures/items/ender_pearl.png")


func _grant_squad_chest(drop_pos: Vector2, banner: String, icon_path: String) -> void:
	var dia_reward: int = RogueState.get_elite_diamond_reward()
	RogueState.add_diamonds(dia_reward)
	RogueAudio.play("twinkle", -4.0, 1.15, 0.04)
	RogueState.spawn_floating_notice.emit(drop_pos + Vector2(0, -22), "%s +%d 钻石" % [banner, dia_reward], Color(1.0, 0.88, 0.32), icon_path)
	var pickups := get_tree().get_first_node_in_group("pickups_container")
	if pickups == null:
		pickups = get_tree().current_scene
	if pickups != null:
		var chest: Area2D = TREASURE_CHEST_SCENE.instantiate()
		chest.global_position = Vector2(clampf(drop_pos.x, -ARENA_BOUND, ARENA_BOUND), clampf(drop_pos.y, -ARENA_BOUND, ARENA_BOUND))
		pickups.call_deferred("add_child", chest)


func _spawn_wither_boss() -> void:
	var boss: CharacterBody2D = WITHER_BOSS_SCENE.instantiate() as CharacterBody2D
	boss.global_position = _pick_ring_pos()
	_enemies_container.add_child(boss)
	RogueState.boss_active = true
	RogueState.boss_spawned.emit(boss)
	RogueAudio.play("wither_spawn", -4.0, 1.0, 0.02)
	RogueState.trigger_camera_shake.emit(8.5)
	RogueState.spawn_floating_notice.emit(_player.global_position + Vector2(0, -28), "午夜降临！最终 BOSS【凋灵魔王】登场！", Color(0.95, 0.35, 1.0), "res://assets/textures/items/wither_skull.png")


func _scene_by_type(kind: String) -> PackedScene:
	match kind:
		"spider": return SPIDER_SCENE
		"skeleton": return SKELETON_SCENE
		"creeper": return CREEPER_SCENE
		"enderman": return ENDERMAN_SCENE
		_: return ZOMBIE_SCENE


func _pick_weight_key(weights: Dictionary) -> String:
	var total_weight: float = 0.0
	for k: String in weights.keys():
		total_weight += maxf(0.0, float(weights[k]))
	if total_weight <= 0.0:
		return "zombie"
	var roll: float = randf() * total_weight
	var acc: float = 0.0
	for k: String in weights.keys():
		acc += maxf(0.0, float(weights[k]))
		if roll <= acc:
			return k
	return "zombie"


func _pick_ring_pos() -> Vector2:
	var ang: float = randf() * TAU
	var dist: float = randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)
	var raw: Vector2 = _player.global_position + Vector2.from_angle(ang) * dist
	return Vector2(clampf(raw.x, -ARENA_BOUND, ARENA_BOUND), clampf(raw.y, -ARENA_BOUND, ARENA_BOUND))
