extends Node
## 游戏状态单例：玩家数值、背包、门禁、区域收容强度、剧情标志与存档

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2

# 物品栏（hotbar）与背包：功能类进物品栏，道具/合成类进背包
# 物品栏初始 5 格，每下潜一层区域 +1 格（最多 9 格），死亡重生后扩容失效
const HOTBAR_BASE := 5
const HOTBAR_MAX := 9
const BACKPACK_SIZE := 27
const HOTBAR_TYPES := ["keycard", "tool", "taser", "chains", "hat", "ring", "helmet", "protocol"]

# 玩家基础数值（设定：生命 100，近战 10，奔跑 5 m/s，爬管 3 m/s）
const DEFAULT_MAX_HP := 100.0
const WALK_SPEED := 80.0        # 5 m/s，按 16 px = 1 m 换算
const VENT_SPEED := 48.0        # 3 m/s
const MELEE_DAMAGE := 10.0
const CONTAMINATION_MAX := 100.0
const REGION_CONTAINMENT_MAX := 100.0

# 物品数据库由物品系统在 _ready 注入（id -> 定义字典）
var item_db: Dictionary = {}

var max_hp := DEFAULT_MAX_HP
var hp := DEFAULT_MAX_HP
var contamination := 0.0
var poison_dps := 0.0
var stun_time := 0.0
var slow_time := 0.0
var slow_ratio := 1.0
var invisibility_time := 0.0
var immunity_time := 0.0          # SCP-500 全免疫剩余时间
var painkiller_time := 0.0        # 忽略减速
var cognitive_immunity := false   # SCP-714 / SCP-148 头盔
var speed_multiplier := 1.0
var dead := false
var death_cause := ""
var deaths := 0
var play_time := 0.0

var inventory: Array[String] = []
var backpack: Array[String] = []
var inventory_counts: Dictionary = {}
var equipped_item := ""
var hotbar_slots := HOTBAR_BASE   # 当前物品栏容量（5~9）
var max_depth := 0               # 本轮已下潜到的最深区域层数

var cards := {"d": false, "researcher": false, "mtf": false, "o5": false}
var flags: Dictionary = {}
var region_states: Dictionary = {}
var current_region := ""
var unlocked_endings: Array[String] = []
var alarm_level := 0               # 0 绿 / 1 黄 / 2 红
var random_breach_timer := 0.0


func _ready() -> void:
	randomize()
	_load_item_db()
	_reset_run_state()


func _process(delta: float) -> void:
	if dead:
		return
	play_time += delta
	if poison_dps > 0.0 and hp > 0.0:
		_tick_poison(delta)
	_tick_timers(delta)
	_tick_breaches(delta)


func _tick_poison(delta: float) -> void:
	hp = maxf(hp - poison_dps * delta, 0.0)
	EventBus.emit_hp_changed(hp, max_hp)
	if hp <= 0.0:
		kill("毒素侵蚀")


func _tick_timers(delta: float) -> void:
	immunity_time = maxf(immunity_time - delta, 0.0)
	painkiller_time = maxf(painkiller_time - delta, 0.0)
	invisibility_time = maxf(invisibility_time - delta, 0.0)
	stun_time = maxf(stun_time - delta, 0.0)
	slow_time = maxf(slow_time - delta, 0.0)
	if contamination >= CONTAMINATION_MAX:
		EventBus.hallucination_triggered.emit()
		contamination = 60.0
		EventBus.emit_contamination(contamination)


func _tick_breaches(delta: float) -> void:
	# 随机事件：每 45-90 秒有概率发生局部收容突破
	random_breach_timer -= delta
	if random_breach_timer <= 0.0:
		random_breach_timer = randf_range(45.0, 90.0)
		if randf() < 0.55:
			var ids := region_states.keys()
			if not ids.is_empty():
				var region_id: String = ids[randi() % ids.size()]
				modify_containment(region_id, -randf_range(3.0, 8.0))
				EventBus.broadcast_received.emit(
					"[Site-19广播] 检测到 %s 异常活动，收容强度下降。" % region_display_name(region_id), false
				)
	# 红警区域会周期性自行降低收容强度，形成压力循环
	for region_id in region_states:
		var state: Dictionary = region_states[region_id]
		if state.get("breached", false):
			continue
		if int(state.get("alarm", 0)) < 2:
			continue
		state["containment"] = maxf(float(state["containment"]) - 0.6 * delta, 0.0)
		if float(state["containment"]) <= 0.0:
			_set_breached(region_id)


func _reset_run_state() -> void:
	hp = max_hp
	contamination = 0.0
	poison_dps = 0.0
	stun_time = 0.0
	slow_time = 0.0
	slow_ratio = 1.0
	invisibility_time = 0.0
	immunity_time = 0.0
	painkiller_time = 0.0
	cognitive_immunity = false
	speed_multiplier = 1.0
	dead = false
	death_cause = ""
	inventory.clear()
	backpack.clear()
	inventory_counts.clear()
	equipped_item = ""
	hotbar_slots = HOTBAR_BASE
	max_depth = 0
	cards = {"d": false, "researcher": false, "mtf": false, "o5": false}
	flags = {}
	region_states = {}
	current_region = ""
	alarm_level = 0
	random_breach_timer = randf_range(30.0, 60.0)
	for region_id in ["dorm", "light", "heavy", "power", "o5"]:
		region_states[region_id] = {
			"containment": REGION_CONTAINMENT_MAX,
			"alarm": 0,
			"breached": false,
		}


# --- 玩家数值 ---

func damage(amount: float, cause := "不明") -> void:
	if dead:
		return
	if immunity_time > 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	EventBus.player_damaged.emit(amount, cause)
	EventBus.emit_hp_changed(hp, max_hp)
	if hp <= 0.0:
		kill(cause)


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)
	EventBus.emit_hp_changed(hp, max_hp)


func kill(cause: String) -> void:
	if dead:
		return
	dead = true
	death_cause = cause
	deaths += 1
	EventBus.player_died.emit(cause)


func add_contamination(amount: float) -> void:
	contamination = clampf(contamination + amount, 0.0, CONTAMINATION_MAX)
	EventBus.emit_contamination(contamination)


func clear_poison() -> void:
	poison_dps = 0.0


func add_speed_penalty(ratio: float) -> void:
	speed_multiplier = clampf(speed_multiplier - ratio, 0.3, 2.0)


# --- 背包 ---

func has_item(item_id: String) -> bool:
	return item_count(item_id) > 0


func item_count(item_id: String) -> int:
	return int(inventory_counts.get(item_id, 0))


func is_hotbar_item(item_id: String) -> bool:
	# 功能类（门禁卡/工具/武器/饰品）放物品栏，其余道具与材料放背包
	var def := item_definition(item_id)
	return HOTBAR_TYPES.has(str(def.get("type", "")))


func hotbar_capacity() -> int:
	return hotbar_slots


func hotbar_count() -> int:
	return inventory.size()


func backpack_count() -> int:
	return backpack.size()


func hotbar_full() -> bool:
	return inventory.size() >= hotbar_slots


func backpack_full() -> bool:
	return backpack.size() >= BACKPACK_SIZE


func enter_depth(region_id: String) -> void:
	# 每往下一层区域，物品栏扩容 +1（只增不减，死亡时由 revive 重置）
	var depth: int = int({
		"dorm": 0, "light": 1, "heavy": 2, "power": 3, "o5": 4,
	}.get(region_id, 0))
	if depth <= max_depth:
		return
	max_depth = depth
	var target := mini(HOTBAR_BASE + max_depth, HOTBAR_MAX)
	if target == hotbar_slots:
		return
	hotbar_slots = target
	EventBus.emit_toast("物品栏扩容至 %d 格（死亡后扩容失效）" % hotbar_slots)
	EventBus.inventory_changed.emit()


func item_container(item_id: String) -> String:
	# 返回 "hotbar" / "backpack" / ""
	if inventory.has(item_id):
		return "hotbar"
	if backpack.has(item_id):
		return "backpack"
	return ""


func add_item(item_id: String, count := 1) -> bool:
	if count <= 0 or item_definition(item_id).is_empty():
		return false
	if item_count(item_id) > 0:
		inventory_counts[item_id] = item_count(item_id) + count
		EventBus.inventory_changed.emit()
		EventBus.item_picked.emit(item_id)
		return true
	var prefer_hotbar := is_hotbar_item(item_id)
	var placed := false
	if prefer_hotbar and not hotbar_full():
		inventory.append(item_id)
		placed = true
	elif not prefer_hotbar and not backpack_full():
		backpack.append(item_id)
		placed = true
	elif not hotbar_full():
		# 首选的容器满了，自动落到另一个容器
		inventory.append(item_id)
		placed = true
	elif not backpack_full():
		backpack.append(item_id)
		placed = true
	if not placed:
		return false
	inventory_counts[item_id] = count
	EventBus.inventory_changed.emit()
	EventBus.item_picked.emit(item_id)
	return true


func remove_item(item_id: String, count := 1) -> bool:
	if not has_item(item_id):
		return false
	var left := item_count(item_id) - count
	if left <= 0:
		inventory_counts.erase(item_id)
		inventory.erase(item_id)
		backpack.erase(item_id)
		if equipped_item == item_id:
			equipped_item = ""
	else:
		inventory_counts[item_id] = left
	EventBus.inventory_changed.emit()
	return true


func place_item(item_id: String, count: int, to_hotbar: bool) -> bool:
	# 鼠标拾起后放到指定容器（物品已从原容器取出）；目标满了返回 false
	if item_id == "" or count <= 0:
		return false
	if item_count(item_id) > 0:
		inventory_counts[item_id] = item_count(item_id) + count
		EventBus.inventory_changed.emit()
		return true
	if to_hotbar:
		if hotbar_full():
			return false
		inventory.append(item_id)
	else:
		if backpack_full():
			return false
		backpack.append(item_id)
	inventory_counts[item_id] = count
	EventBus.inventory_changed.emit()
	return true


func move_item(item_id: String, to_hotbar: bool) -> bool:
	# 玩家手动在物品栏与背包之间搬运
	if not has_item(item_id):
		return false
	if to_hotbar == inventory.has(item_id):
		return true
	if to_hotbar:
		if hotbar_full():
			return false
		backpack.erase(item_id)
		inventory.append(item_id)
	else:
		if backpack_full():
			return false
		inventory.erase(item_id)
		backpack.append(item_id)
	EventBus.inventory_changed.emit()
	return true


func drop_item(item_id: String, count := 1) -> bool:
	# 丢弃到地上：由 GameController 监听 item_dropped 生成掉落物
	if not has_item(item_id):
		return false
	var n := mini(count, item_count(item_id))
	remove_item(item_id, n)
	EventBus.item_dropped.emit(item_id, n)
	return true


func drop_random_item() -> String:
	# 死亡惩罚：随机丢失一件物品（整叠）
	if inventory_counts.is_empty():
		return ""
	var ids := inventory_counts.keys()
	var item_id := str(ids[randi() % ids.size()])
	var n := item_count(item_id)
	remove_item(item_id, n)
	return item_id


func _shrink_hotbar_on_death() -> void:
	# 死亡后扩容失效：物品栏回到 5 格，扩容部分的物品转入背包（背包满则留在物品栏避免丢失）
	var overflow: Array[String] = []
	while inventory.size() > HOTBAR_BASE:
		var item_id: String = inventory[inventory.size() - 1]
		inventory.remove_at(inventory.size() - 1)
		overflow.append(item_id)
	hotbar_slots = HOTBAR_BASE
	max_depth = 0
	for item_id in overflow:
		if backpack.size() < BACKPACK_SIZE:
			backpack.append(item_id)
		else:
			inventory.append(item_id)
	if not overflow.is_empty():
		EventBus.emit_toast("物品栏扩容失效，%d 件物品已转入背包" % overflow.size())
	EventBus.inventory_changed.emit()


func item_definition(item_id: String) -> Dictionary:
	return item_db.get(item_id, {})


# --- 门禁与区域 ---

func has_card(level: String) -> bool:
	return bool(cards.get(level, false))


func grant_card(level: String) -> void:
	cards[level] = true


func region_state(region_id: String) -> Dictionary:
	return region_states.get(region_id, {})


func set_alarm(level: int, region_id := "") -> void:
	alarm_level = clampi(level, 0, 2)
	if region_id != "" and region_states.has(region_id):
		region_states[region_id]["alarm"] = level
	EventBus.alarm_changed.emit(alarm_level, region_id)


func modify_containment(region_id: String, delta: float) -> void:
	if not region_states.has(region_id):
		return
	var state: Dictionary = region_states[region_id]
	var value := clampf(float(state["containment"]) + delta, 0.0, REGION_CONTAINMENT_MAX)
	state["containment"] = value
	EventBus.containment_changed.emit(region_id, value)
	_update_alarm_for(region_id, value)
	if value <= 0.0:
		_set_breached(region_id)


func _update_alarm_for(region_id: String, value: float) -> void:
	# 收容强度跌破阈值自动升级警报：<70 黄，<30 红
	var ratio := value / REGION_CONTAINMENT_MAX
	var target := 0
	if ratio < 0.3:
		target = 2
	elif ratio < 0.7:
		target = 1
	var state: Dictionary = region_states[region_id]
	if target > int(state.get("alarm", 0)):
		state["alarm"] = target
		alarm_level = target
		EventBus.alarm_changed.emit(target, region_id)
		if target == 2:
			EventBus.broadcast_received.emit(
				"[Site-19广播] %s 收容强度危急，警报升为红色。" % region_display_name(region_id), true
			)


func _set_breached(region_id: String) -> void:
	var state: Dictionary = region_states[region_id]
	if state.get("breached", false):
		return
	state["breached"] = true
	state["alarm"] = 2
	EventBus.region_breached.emit(region_id)
	EventBus.broadcast_received.emit(
		"[Site-19广播] %s 收容强度归零，区域收容失效。" % region_display_name(region_id), true
	)


func region_display_name(region_id: String) -> String:
	return {
		"dorm": "D级宿舍区",
		"light": "轻收容区",
		"heavy": "重收容区",
		"power": "地下供能层",
		"o5": "O5应急室",
	}.get(region_id, region_id)


# --- 存档 ---

func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"hp": hp,
		"max_hp": max_hp,
		"contamination": contamination,
		"inventory": inventory,
		"backpack": backpack,
		"inventory_counts": inventory_counts,
		"hotbar_slots": hotbar_slots,
		"max_depth": max_depth,
		"equipped_item": equipped_item,
		"cards": cards,
		"flags": flags,
		"region_states": region_states,
		"current_region": current_region,
		"unlocked_endings": unlocked_endings,
		"deaths": deaths,
		"play_time": play_time,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	var version := int(data.get("version", 0))
	if version < 1 or version > SAVE_VERSION:
		return false
	hp = float(data.get("hp", max_hp))
	max_hp = float(data.get("max_hp", DEFAULT_MAX_HP))
	contamination = float(data.get("contamination", 0.0))
	inventory.clear()
	backpack.clear()
	inventory_counts.clear()
	if version == 1:
		# 旧存档只有单栏 inventory：按新规则拆分到物品栏/背包
		var old_counts: Dictionary = data.get("inventory_counts", {})
		for item_id in data.get("inventory", []):
			var n := int(old_counts.get(str(item_id), 1))
			add_item(str(item_id), maxi(n, 1))
	else:
		inventory.assign(data.get("inventory", []))
		backpack.assign(data.get("backpack", []))
		inventory_counts = data.get("inventory_counts", {})
	hotbar_slots = clampi(int(data.get("hotbar_slots", HOTBAR_BASE)), HOTBAR_BASE, HOTBAR_MAX)
	max_depth = int(data.get("max_depth", 0))
	equipped_item = str(data.get("equipped_item", ""))
	cards = data.get("cards", cards)
	flags = data.get("flags", {})
	region_states = data.get("region_states", region_states)
	current_region = str(data.get("current_region", ""))
	unlocked_endings.assign(data.get("unlocked_endings", []))
	deaths = int(data.get("deaths", 0))
	play_time = float(data.get("play_time", 0.0))
	dead = false
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_contamination(contamination)
	EventBus.inventory_changed.emit()
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _load_item_db() -> void:
	var path := "res://data/items.json"
	if not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		item_db = parsed.get("items", {})


# --- 流程控制 ---

func new_game() -> void:
	_reset_run_state()
	play_time = 0.0
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_contamination(contamination)
	EventBus.inventory_changed.emit()


func revive() -> void:
	# D级重生：保留区域进度，随机丢失一件物品；物品栏扩容失效
	dead = false
	death_cause = ""
	hp = max_hp
	poison_dps = 0.0
	contamination = 0.0
	stun_time = 0.0
	slow_time = 0.0
	slow_ratio = 1.0
	invisibility_time = 0.0
	painkiller_time = 0.0
	speed_multiplier = 1.0
	cognitive_immunity = false
	_shrink_hotbar_on_death()
	var lost := drop_random_item()
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_contamination(contamination)
	if lost != "":
		var def := item_definition(lost)
		EventBus.emit_toast("重生时丢失了：" + str(def.get("name", lost)))
	EventBus.player_respawned.emit()
